import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/cupertino.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/config/app_config.dart';
import '../../core/theme/app_theme.dart';
import '../../models/music_models.dart';
import '../../services/archys_network_client.dart';
import '../../services/device_permissions_service.dart';
import '../../state/dynamic_island_provider.dart';
import '../../state/library_provider.dart';
import '../../state/player_provider.dart';
import '../../state/settings_provider.dart';
import '../widgets/app_update_sheet.dart';
import '../widgets/archys_profile_widgets.dart';
import '../widgets/dynamic_island.dart';
import '../widgets/ios_control_center.dart';
import '../widgets/liquid_glass.dart';
import '../widgets/lunarellys_drawer.dart';
import '../widgets/mini_player.dart';
import '../widgets/subscreen_mini_player.dart';
import 'detail_screens.dart';
import 'home_screen.dart';
import 'library_screen.dart';
import 'search_screen.dart';
import 'you_screen.dart';

/// Shared scroll-collapse state so tab FABs smoothly reposition with the
/// morphing Liquid Glass bottom navigation capsule.
final navCollapsedProvider = StateProvider<bool>((ref) => false);

/// Emits `(tabIndex, tick)` whenever the user taps the already-active tab so
/// scrollable tabs can glide smoothly back to top.
final tabReselectSignalProvider = StateProvider<(int, int)>((ref) => (-1, 0));

class MainShell extends ConsumerStatefulWidget {
  const MainShell({super.key});

  @override
  ConsumerState<MainShell> createState() => _MainShellState();
}

class _MainShellState extends ConsumerState<MainShell>
    with WidgetsBindingObserver {
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();
  int _selectedIndex = 0;
  bool _navCollapsed = false;
  double _lastScrollPixels = 0;
  double _scrollAccumDelta = 0;
  String _lastSyncedLyricsTrackId = '';
  Object? _lastSyncedLyricsRef;
  DateTime _lastPositionSyncAt = DateTime.fromMillisecondsSinceEpoch(0);
  int _lastSyncedPositionMs = 0;
  bool _updateCheckedThisSession = false;
  HttpClient? _sseHttpClient;
  StreamSubscription<String>? _sseLineSub;
  Timer? _sseReconnectTimer;
  int _sseRetrySeconds = 3;
  bool _notifFetchInFlight = false;
  static const String _deliveredNotifsKey = 'delivered_os_notif_ids_v1';

  @override
  void initState() {
    super.initState();
    final startTab = ref.read(settingsProvider).startTab;
    _selectedIndex = switch (startTab) {
      'search' => 1,
      'library' => 2,
      'you' => 3,
      _ => 0,
    };
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _registerOverlayActions();
      _syncSystemDynamicIsland(forceLyrics: true);
      unawaited(_ensureInitialPermissions());
      if (!kIsWeb) {
        unawaited(_pollAndDeliverNotifications(limit: 10));
        _connectNotificationsSse();
      }
    });
  }

  @override
  void dispose() {
    _sseReconnectTimer?.cancel();
    _sseLineSub?.cancel();
    _sseHttpClient?.close(force: true);
    final perms = ref.read(devicePermissionsProvider.notifier);
    perms.setDynamicIslandActionHandler(null);
    perms.setNotificationActionHandler(null);
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      unawaited(ref.read(devicePermissionsProvider.notifier).refresh());
      unawaited(ref.read(playerProvider.notifier).onAppResumed());
      _syncSystemDynamicIsland(forceLyrics: true);
      if (!kIsWeb) {
        unawaited(_pollAndDeliverNotifications(limit: 10));
        if (_sseLineSub == null) {
          _connectNotificationsSse();
        }
      }
    } else if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.inactive) {
      _syncSystemDynamicIsland(forceLyrics: true);
    }
  }

  void _registerOverlayActions() {
    if (!mounted) return;
    final perms = ref.read(devicePermissionsProvider.notifier);
    perms.setDynamicIslandActionHandler(
      (action) {
        if (!mounted) return;
        final player = ref.read(playerProvider.notifier);
        if (action.startsWith('seek:')) {
          final ms = int.tryParse(action.substring(5));
          if (ms != null) {
            unawaited(player.seek(Duration(milliseconds: ms)));
          }
          return;
        }
        switch (action) {
          case 'toggle':
            unawaited(player.togglePlayPause());
            break;
          case 'next':
            unawaited(player.skipNext());
            break;
          case 'prev':
            unawaited(player.skipPrevious());
            break;
          case 'open':
            if (ref.read(playerProvider).currentTrack != null) {
              _openNowPlaying();
            }
            break;
        }
      },
    );
    perms.setNotificationActionHandler(_handleOsNotificationTap);
  }

  Future<void> _handleOsNotificationTap(Map<String, dynamic> payload) async {
    if (!mounted) return;
    final type = (payload['type'] ?? '').toString().trim().toLowerCase();
    final roomCode = (payload['roomCode'] ?? '').toString().trim().toUpperCase();
    final syncCode = (payload['syncCode'] ?? '').toString().trim().toUpperCase();

    if (type == 'room' && roomCode.isNotEmpty) {
      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => ListenTogetherScreen(initialRoomCode: roomCode),
        ),
      );
      return;
    }

    if (type == 'sync') {
      if (syncCode.isNotEmpty) {
        try {
          await ref.read(apiClientProvider).claimPcSyncPair(syncCode);
          if (mounted) {
            showIosCenterHudToast(
              context,
              message: 'Terhubung ke Archys PC ($syncCode)',
              icon: CupertinoIcons.checkmark_circle_fill,
            );
          }
        } catch (err) {
          if (mounted) {
            showIosCenterHudToast(
              context,
              message: err.toString(),
              icon: CupertinoIcons.exclamationmark_circle,
            );
          }
        }
      } else {
        await showPcSyncQrSheet(context, ref);
      }
      return;
    }

    if (type == 'update' || type == 'announcement') {
      try {
        final info = await ref.read(apiClientProvider).getAppUpdate();
        if (!mounted) return;
        await showAppUpdateModal(context, ref, info);
      } catch (_) {}
    }
  }

  Future<void> _deliverOsNotificationIfNew(ServerNotificationItem item) async {
    if (!mounted || kIsWeb || item.id.isEmpty) return;
    final settings = ref.read(settingsProvider);
    if (!settings.notifyUpdates && item.type == 'update') return;

    final prefs = ref.read(sharedPreferencesProvider);
    final delivered = List<String>.from(
      prefs.getStringList(_deliveredNotifsKey) ?? const [],
    );
    if (delivered.contains(item.id)) return;

    final perms = ref.read(devicePermissionsProvider);
    if (!perms.notificationsGranted) return;

    final channelKey = item.type == 'room' ? 'social' : 'updates';
    final ok = await ref
        .read(devicePermissionsProvider.notifier)
        .showSystemNotification(
          id: item.id.hashCode & 0x7fffffff,
          notificationId: item.id,
          title: item.title,
          body: item.body,
          type: item.type,
          apkUrl: item.apkUrl,
          roomCode: item.roomCode,
          channelKey: channelKey,
        );
    if (ok) {
      delivered.add(item.id);
      if (delivered.length > 60) {
        delivered.removeRange(0, delivered.length - 60);
      }
      await prefs.setStringList(_deliveredNotifsKey, delivered);
    }
  }

  Future<void> _pollAndDeliverNotifications({int limit = 15}) async {
    if (!mounted || kIsWeb || _notifFetchInFlight) return;
    _notifFetchInFlight = true;
    try {
      final prefs = ref.read(sharedPreferencesProvider);
      final sinceMs = prefs.getInt('notif_last_seen_ms') ?? 0;
      final res = await ref
          .read(apiClientProvider)
          .getNotifications(sinceMs: sinceMs > 0 ? sinceMs : null, limit: limit);
      if (!mounted) return;
      final items = res.notifications;
      var newestMs = sinceMs;
      // Deliver newest few only on first bootstrap so user isn't flooded
      final toDeliver = sinceMs == 0 ? items.take(2).toList() : items;
      for (final item in toDeliver.reversed) {
        await _deliverOsNotificationIfNew(item);
      }
      for (final item in items) {
        if (item.createdAtMs > newestMs) {
          newestMs = item.createdAtMs;
        }
      }
      final fallbackTs = res.serverTimeMs > newestMs ? res.serverTimeMs : newestMs;
      if (fallbackTs > 0) {
        await prefs.setInt('notif_last_seen_ms', fallbackTs);
      }
    } catch (_) {
    } finally {
      _notifFetchInFlight = false;
    }
  }

  void _connectNotificationsSse() {
    if (!mounted || kIsWeb) return;
    _sseReconnectTimer?.cancel();
    _sseLineSub?.cancel();
    _sseLineSub = null;
    _sseHttpClient?.close(force: true);
    _sseHttpClient = null;

    final uri = ref.read(apiClientProvider).buildNotificationsStreamUri();
    if (uri.host.isEmpty) return;

    unawaited(() async {
      try {
        final client = ArchysNetworkClient.createHttpClient(
          connectTimeout: const Duration(seconds: 12),
        );
        _sseHttpClient = client;
        final req = await client.getUrl(uri);
        req.headers.set('Accept', 'text/event-stream');
        req.headers.set('Cache-Control', 'no-cache');
        final res = await req.close();
        if (res.statusCode < 200 || res.statusCode >= 300 || !mounted) {
          _scheduleSseReconnect();
          return;
        }
        _sseRetrySeconds = 3;
        var currentEvent = 'message';
        final dataBuf = StringBuffer();

        _sseLineSub = res
            .transform(utf8.decoder)
            .transform(const LineSplitter())
            .listen(
          (line) {
            if (!mounted) return;
            if (line.isEmpty) {
              if (dataBuf.isNotEmpty) {
                final payload = dataBuf.toString().trim();
                dataBuf.clear();
                _handleSseFrame(currentEvent, payload);
              }
              currentEvent = 'message';
              return;
            }
            if (line.startsWith(':')) return;
            if (line.startsWith('event:')) {
              currentEvent = line.substring(6).trim();
            } else if (line.startsWith('data:')) {
              if (dataBuf.isNotEmpty) dataBuf.write('\n');
              dataBuf.write(line.substring(5).trim());
            }
          },
          onError: (_) {
            _sseLineSub = null;
            _scheduleSseReconnect();
          },
          onDone: () {
            _sseLineSub = null;
            _scheduleSseReconnect();
          },
          cancelOnError: true,
        );
      } catch (_) {
        _sseLineSub = null;
        _scheduleSseReconnect();
      }
    }());
  }

  void _handleSseFrame(String eventName, String jsonStr) {
    if (!mounted || jsonStr.isEmpty) return;
    try {
      final decoded = jsonDecode(jsonStr);
      if (decoded is! Map) return;
      final map = Map<String, dynamic>.from(decoded);
      if (eventName == 'notification') {
        final item = ServerNotificationItem.fromJson(map);
        unawaited(_deliverOsNotificationIfNew(item));
        final prefs = ref.read(sharedPreferencesProvider);
        if (item.createdAtMs > 0) {
          unawaited(prefs.setInt('notif_last_seen_ms', item.createdAtMs));
        }
        if (item.type == 'update' && mounted) {
          unawaited(_syncAppTelemetryAndUpdates());
        }
      } else if (eventName == 'init') {
        final rawList = map['notifications'];
        if (rawList is List && rawList.isNotEmpty) {
          final first = rawList.first;
          if (first is Map) {
            final item =
                ServerNotificationItem.fromJson(Map<String, dynamic>.from(first));
            final lastMs =
                ref.read(sharedPreferencesProvider).getInt('notif_last_seen_ms') ?? 0;
            if (item.createdAtMs > lastMs) {
              unawaited(_deliverOsNotificationIfNew(item));
            }
          }
        }
      }
    } catch (_) {}
  }

  void _scheduleSseReconnect() {
    if (!mounted || kIsWeb) return;
    _sseReconnectTimer?.cancel();
    final delay = _sseRetrySeconds;
    _sseRetrySeconds = (_sseRetrySeconds * 2).clamp(3, 25);
    _sseReconnectTimer = Timer(Duration(seconds: delay), () {
      if (mounted) _connectNotificationsSse();
    });
  }

  void _syncSystemDynamicIsland({bool forceLyrics = false}) {
    if (!mounted || kIsWeb) return;
    final player = ref.read(playerProvider);
    final settings = ref.read(settingsProvider);
    final track = player.currentTrack;
    final trackId = track?.id ?? '';
    final customAccentVal = settings.dynamicIslandAccentValue;
    final accent = customAccentVal != 0
        ? Color(customAccentVal)
        : ((settings.dynamicAlbumColors ? player.dynamicColor : null) ??
            const Color(0xFF5DA7E8));

    List<Map<String, dynamic>>? serializedLyrics;
    final lyricsObj = player.lyrics;
    final lyricsChanged = forceLyrics ||
        trackId != _lastSyncedLyricsTrackId ||
        !identical(lyricsObj, _lastSyncedLyricsRef);
    if (lyricsChanged) {
      _lastSyncedLyricsTrackId = trackId;
      _lastSyncedLyricsRef = lyricsObj;
      if (lyricsObj != null && lyricsObj.lines.isNotEmpty) {
        serializedLyrics = lyricsObj.lines.map((l) {
          final secondary = settings.aiTranslateLyrics &&
                  (l.translated?.trim().isNotEmpty ?? false)
              ? l.translated!.trim()
              : (settings.romanizeLyrics &&
                      (l.romanized?.trim().isNotEmpty ?? false)
                  ? l.romanized!.trim()
                  : null);
          return <String, dynamic>{
            if (l.timeMs != null) 'timeMs': l.timeMs,
            'text': l.text,
            if (secondary != null) 'secondary': secondary,
          };
        }).toList(growable: false);
      } else {
        serializedLyrics = const <Map<String, dynamic>>[];
      }
    }

    final posMs = player.position.inMilliseconds;
    final durMs = player.duration.inMilliseconds;
    _lastPositionSyncAt = DateTime.now();
    _lastSyncedPositionMs = posMs;

    unawaited(
      ref.read(devicePermissionsProvider.notifier).updatePlaybackAndLyrics(
            enabled: settings.dynamicIslandEnabled,
            alwaysVisible: settings.dynamicIslandAlwaysVisible,
            systemOverlayEnabled: settings.dynamicIslandSystemOverlay,
            positionMode: settings.dynamicIslandPosition,
            lockScreenLyricsEnabled: settings.lockScreenLyricsEnabled,
            presetKey: settings.dynamicIslandPreset.key,
            islandScale: settings.dynamicIslandScale,
            islandYOffset: settings.dynamicIslandYOffset,
            showLyrics: settings.dynamicIslandShowLyrics,
            hasTrack: track != null,
            trackId: trackId,
            title: track?.title ?? AppConfig.appName,
            artist: track?.artistDisplay ?? 'Siap memutar musik',
            artUrl: track?.bestThumbUrl(size: 400) ?? '',
            isPlaying: player.isPlaying,
            positionMs: posMs,
            durationMs: durMs,
            lyricsOffsetMs: settings.lyricsOffsetMs,
            accentColor: accent.toARGB32(),
            lyrics: serializedLyrics,
          ),
    );
  }

  Future<void> _ensureInitialPermissions() async {
    if (!mounted || kIsWeb) return;
    final permsNotifier = ref.read(devicePermissionsProvider.notifier);
    await permsNotifier.refresh();
    if (!mounted) return;
    final perms = ref.read(devicePermissionsProvider);
    final prefs = ref.read(sharedPreferencesProvider);
    const promptedKey = 'prompted_notifications_ios27_v1';
    final alreadyPrompted = prefs.getBool(promptedKey) ?? false;

    if (!alreadyPrompted && !perms.notificationsGranted) {
      await prefs.setBool(promptedKey, true);
      final granted = await permsNotifier.requestNotifications();
      if (mounted && granted) {
        ref.read(dynamicIslandEventProvider.notifier).show(
              const DynamicIslandEvent(
                icon: Icons.verified_rounded,
                title: 'Notifikasi Sistem Aktif',
                subtitle: 'Pembaruan & undangan Dengar Bersama siap diterima',
                accent: Color(0xFF22C55E),
              ),
            );
        unawaited(_pollAndDeliverNotifications(limit: 5));
      }
    }

    if (!_updateCheckedThisSession && mounted) {
      _updateCheckedThisSession = true;
      unawaited(_syncAppTelemetryAndUpdates());
    }
  }

  Future<void> _syncAppTelemetryAndUpdates() async {
    if (!mounted || kIsWeb) return;
    final settings = ref.read(settingsProvider);
    final api = ref.read(apiClientProvider);
    unawaited(
      api.sendAppHeartbeat(
        clientId: settings.installClientId,
        appVersion: AppConfig.appVersion,
        buildCode: AppConfig.appBuildCode,
        platform: Platform.operatingSystem,
        iconKey: settings.appIconKey,
        theme: settings.themePreference.key,
      ),
    );

    AppUpdateInfo? info;
    try {
      info = await api.getAppUpdate();
    } catch (_) {
      return;
    }
    if (!mounted) return;

    final hasUpdate = info.isUpdateAvailable(
      AppConfig.appBuildCode,
      AppConfig.appVersion,
    );
    final hasAnnouncement = info.announcementEnabled &&
        (info.announcementTitle.isNotEmpty || info.announcementMessage.isNotEmpty);

    final shouldShowForce = hasUpdate && info.forceUpdate;
    final shouldShowOptionalUpdate = hasUpdate &&
        settings.notifyUpdates &&
        info.latestBuildCode > settings.dismissedUpdateBuildCode;
    final shouldShowAnnouncement = hasAnnouncement && settings.notifyUpdates;

    if (shouldShowForce || shouldShowOptionalUpdate || shouldShowAnnouncement) {
      await showAppUpdateModal(context, ref, info);
    }
  }

  void _openNowPlaying() => openNowPlayingSheet(context);

  void _shuffleFromHome(AppStrings T) {
    final library = ref.read(libraryProvider);
    final homePool = ref.read(homePlayablePoolProvider);
    final hideExplicit = ref.read(settingsProvider).hideExplicitContent;
    final seen = <String>{};
    final pool = <MusicItem>[];
    for (final item in [
      ...homePool,
      ...library.recentlyPlayed,
      ...library.likedSongs,
      ...library.top50Tracks,
    ]) {
      if (item.isPlayable &&
          item.id.isNotEmpty &&
          !(hideExplicit && item.isExplicitContent) &&
          seen.add(item.id)) {
        pool.add(item);
      }
    }
    if (pool.isNotEmpty) {
      if (ref.read(settingsProvider).hapticsEnabled) {
        HapticFeedback.selectionClick();
      }
      ref.read(playerProvider.notifier).playShuffled(
            pool,
            contextName: T.navHome,
          );
    }
  }

  void _setCollapsed(bool collapsed) {
    if (_navCollapsed == collapsed) return;
    setState(() => _navCollapsed = collapsed);
    ref.read(navCollapsedProvider.notifier).state = collapsed;
  }

  void _selectTab(int idx) {
    if (idx == _selectedIndex) {
      _onReselectTab(idx);
      return;
    }
    if (ref.read(settingsProvider).hapticsEnabled) {
      HapticFeedback.selectionClick();
    }
    setState(() {
      _selectedIndex = idx;
      _navCollapsed = false;
      _lastScrollPixels = 0;
      _scrollAccumDelta = 0;
    });
    ref.read(navCollapsedProvider.notifier).state = false;
  }

  void _onReselectTab(int idx) {
    if (ref.read(settingsProvider).hapticsEnabled) {
      HapticFeedback.lightImpact();
    }
    _setCollapsed(false);
    final prev = ref.read(tabReselectSignalProvider);
    ref.read(tabReselectSignalProvider.notifier).state = (idx, prev.$2 + 1);
  }

  bool _onScrollNotification(ScrollNotification notification) {
    if (notification.metrics.axis != Axis.vertical) return false;
    if (!ref.read(settingsProvider).collapseNavOnScroll) {
      if (_navCollapsed) _setCollapsed(false);
      return false;
    }
    final pixels = notification.metrics.pixels;
    final delta = pixels - _lastScrollPixels;
    _lastScrollPixels = pixels;

    if (pixels <= 24) {
      _scrollAccumDelta = 0;
      if (_navCollapsed) _setCollapsed(false);
      return false;
    }
    if (delta.abs() < 0.8) return false;

    if ((delta > 0 && _scrollAccumDelta < 0) ||
        (delta < 0 && _scrollAccumDelta > 0)) {
      _scrollAccumDelta = delta;
    } else {
      _scrollAccumDelta += delta;
    }

    if (_scrollAccumDelta > 18 && !_navCollapsed && pixels > 68) {
      _scrollAccumDelta = 0;
      _setCollapsed(true);
    } else if (_scrollAccumDelta < -18 && _navCollapsed) {
      _scrollAccumDelta = 0;
      _setCollapsed(false);
    }
    return false;
  }

  IconData _activeIconFor(int index) {
    return switch (index) {
      0 => CupertinoIcons.house_fill,
      1 => CupertinoIcons.search,
      2 => CupertinoIcons.music_note_2,
      _ => CupertinoIcons.person_fill,
    };
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(playerProvider.select((s) => s.currentTrack?.id), (_, __) {
      _syncSystemDynamicIsland(forceLyrics: true);
    });
    ref.listen(playerProvider.select((s) => s.lyrics), (_, __) {
      _syncSystemDynamicIsland(forceLyrics: true);
    });
    ref.listen(playerProvider.select((s) => s.isPlaying), (_, __) {
      _syncSystemDynamicIsland();
    });
    ref.listen(playerProvider.select((s) => s.duration), (_, __) {
      _syncSystemDynamicIsland();
    });
    ref.listen(playerProvider.select((s) => s.position), (_, nextPos) {
      final now = DateTime.now();
      final deltaMs = (nextPos.inMilliseconds - _lastSyncedPositionMs).abs();
      final elapsedSince = now.difference(_lastPositionSyncAt).inMilliseconds;
      if (deltaMs > 1800 || elapsedSince >= 1500) {
        _syncSystemDynamicIsland();
      }
    });
    ref.listen(playerProvider.select((s) => s.dynamicColor), (_, __) {
      _syncSystemDynamicIsland();
    });
    ref.listen(settingsProvider.select((s) => s.dynamicIslandEnabled), (_, __) {
      _syncSystemDynamicIsland();
    });
    ref.listen(
      settingsProvider.select((s) => s.dynamicIslandAlwaysVisible),
      (_, __) => _syncSystemDynamicIsland(),
    );
    ref.listen(
      settingsProvider.select((s) => s.dynamicIslandSystemOverlay),
      (_, __) => _syncSystemDynamicIsland(),
    );
    ref.listen(
      settingsProvider.select((s) => s.dynamicIslandPosition),
      (_, __) => _syncSystemDynamicIsland(),
    );
    ref.listen(
      settingsProvider.select((s) => s.lockScreenLyricsEnabled),
      (_, __) => _syncSystemDynamicIsland(),
    );
    ref.listen(
      settingsProvider.select((s) => s.lyricsOffsetMs),
      (_, __) => _syncSystemDynamicIsland(),
    );
    ref.listen(
      settingsProvider.select((s) => s.dynamicAlbumColors),
      (_, __) => _syncSystemDynamicIsland(),
    );

    final hasTrack = ref.watch(
      playerProvider.select((s) => s.currentTrack != null),
    );
    final dynamicColor = ref.watch(
      playerProvider.select((s) => s.dynamicColor),
    );
    final appLanguage = ref.watch(
      settingsProvider.select((s) => s.appLanguage),
    );
    final dynamicAlbumColors = ref.watch(
      settingsProvider.select((s) => s.dynamicAlbumColors),
    );
    final isGlass = ref.watch(
      settingsProvider.select((s) => s.appearanceStyle == AppAppearanceStyle.glass),
    );
    final glassBlurEnabled = ref.watch(
      settingsProvider.select((s) => s.glassBlurEnabled),
    );
    final iosAnimations = ref.watch(
      settingsProvider.select((s) => s.iosAnimationsEnabled),
    );
    final collapseOnScroll = ref.watch(
      settingsProvider.select((s) => s.collapseNavOnScroll),
    );
    final T = AppStrings.of(appLanguage);
    final bottomInset = MediaQuery.of(context).padding.bottom;
    final isDark = AppColors.isDark(context);
    final ink = AppColors.inkOf(context);
    final sub = AppColors.subOf(context);

    final accent = dynamicAlbumColors ? dynamicColor : null;
    final glassAccent = accent ?? AppColors.horizonBlue;
    final showCompactInline = collapseOnScroll && _navCollapsed;
    final showHomeFabs = _selectedIndex == 0;
    final showLibraryFab = _selectedIndex == 2;
    final fabBottom = showCompactInline
        ? bottomInset + (hasTrack ? 86.0 : 22.0)
        : bottomInset + (hasTrack ? 158.0 : 88.0);

    final pagesBody = RepaintBoundary(
      child: NotificationListener<ScrollNotification>(
        onNotification: _onScrollNotification,
        child: IndexedStack(
          index: _selectedIndex,
          children: [
            TickerMode(enabled: _selectedIndex == 0, child: const HomeScreen()),
            TickerMode(enabled: _selectedIndex == 1, child: const SearchScreen()),
            TickerMode(enabled: _selectedIndex == 2, child: const LibraryScreen()),
            TickerMode(enabled: _selectedIndex == 3, child: const YouScreen()),
          ],
        ),
      ),
    );

    final screenW = MediaQuery.of(context).size.width;
    final barWidth = (screenW - 28).clamp(240.0, 440.0);

    final navOverlayWidgets = <Widget>[
      // Floating Mic & Shuffle action buttons above the TabBar / MiniPlayer (Beranda)
      AnimatedPositioned(
        duration: const Duration(milliseconds: 280),
        curve: Curves.easeOutCubic,
        right: showHomeFabs ? 16 : -72,
        bottom: fabBottom,
        child: IgnorePointer(
          ignoring: !showHomeFabs,
          child: AnimatedOpacity(
            duration: const Duration(milliseconds: 200),
            curve: Curves.easeOutCubic,
            opacity: showHomeFabs ? 1.0 : 0.0,
            child: AnimatedScale(
              duration: const Duration(milliseconds: 240),
              curve: Curves.easeOutCubic,
              scale: showHomeFabs ? 1.0 : 0.84,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  LiquidGlassTap(
                    onTap: () {
                      Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => const SongRecognitionScreen(),
                        ),
                      );
                    },
                    child: _FrostedCircleButton(
                      size: 50,
                      blurEnabled: isGlass && glassBlurEnabled,
                      isDark: isDark,
                      child: Icon(
                        CupertinoIcons.mic_fill,
                        color: ink,
                        size: 21,
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  LiquidGlassTap(
                    onTap: () => _shuffleFromHome(T),
                    child: _FrostedCircleButton(
                      size: 50,
                      blurEnabled: isGlass && glassBlurEnabled,
                      isDark: isDark,
                      child: Icon(
                        CupertinoIcons.shuffle,
                        color: ink,
                        size: 21,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),

      // Floating '+' action button above the TabBar / MiniPlayer (Pustaka)
      AnimatedPositioned(
        duration: const Duration(milliseconds: 280),
        curve: Curves.easeOutCubic,
        right: showLibraryFab ? 16 : -72,
        bottom: fabBottom,
        child: IgnorePointer(
          ignoring: !showLibraryFab,
          child: AnimatedOpacity(
            duration: const Duration(milliseconds: 200),
            curve: Curves.easeOutCubic,
            opacity: showLibraryFab ? 1.0 : 0.0,
            child: AnimatedScale(
              duration: const Duration(milliseconds: 240),
              curve: Curves.easeOutCubic,
              scale: showLibraryFab ? 1.0 : 0.84,
              child: LiquidGlassTap(
                onTap: () => showCreatePlaylistDialog(context, ref),
                child: _FrostedCircleButton(
                  size: 52,
                  blurEnabled: isGlass && glassBlurEnabled,
                  isDark: isDark,
                  child: Icon(
                    CupertinoIcons.plus,
                    color: ink,
                    size: 23,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),

      // Smooth spring morphing MiniPlayer between floating expanded & inline compact pill
      if (hasTrack)
        AnimatedPositioned(
          duration: const Duration(milliseconds: 280),
          curve: Curves.easeOutCubic,
          left: showCompactInline ? 78 : 12,
          right: showCompactInline ? 14 : 12,
          bottom: bottomInset + (showCompactInline ? 10 : 82),
          child: MiniPlayer(
            compact: showCompactInline,
            onTap: _openNowPlaying,
          ),
        ),

      // Collapsed state: left circular active-tab orb animated cleanly in Flat & Glass
      AnimatedPositioned(
        duration: const Duration(milliseconds: 280),
        curve: Curves.easeOutCubic,
        left: showCompactInline ? 14 : -76,
        bottom: bottomInset + 10,
        child: IgnorePointer(
          ignoring: !showCompactInline,
          child: AnimatedOpacity(
            duration: const Duration(milliseconds: 200),
            curve: Curves.easeOutCubic,
            opacity: showCompactInline ? 1.0 : 0.0,
            child: AnimatedScale(
              duration: const Duration(milliseconds: 240),
              curve: Curves.easeOutCubic,
              scale: showCompactInline ? 1.0 : 0.72,
              child: LiquidGlassTap(
                onTap: () => _setCollapsed(false),
                child: LiquidGlassSurface(
                  borderRadius: BorderRadius.circular(999),
                  blurSigma: isGlass ? 12 : 0,
                  useBackdropBlur: isGlass && glassBlurEnabled,
                  enableRgbRim: isGlass,
                  chromaticAccent: isGlass ? glassAccent : null,
                  child: SizedBox(
                    width: 56,
                    height: 56,
                    child: Center(
                      child: Icon(
                        _activeIconFor(_selectedIndex),
                        color: isGlass
                            ? (isDark ? Colors.white : const Color(0xFF101216))
                            : ink,
                        size: 23,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),

      // Floating bottom capsule Navigation Bar (120fps frosted Glass with corner RGB rim OR crisp Flat)
      AnimatedPositioned(
        duration: const Duration(milliseconds: 280),
        curve: Curves.easeOutCubic,
        left: (screenW - barWidth) * 0.5,
        right: (screenW - barWidth) * 0.5,
        bottom: bottomInset + (showCompactInline ? -88 : 10),
        child: IgnorePointer(
          ignoring: showCompactInline,
          child: AnimatedOpacity(
            duration: const Duration(milliseconds: 200),
            curve: Curves.easeOutCubic,
            opacity: showCompactInline ? 0.0 : 1.0,
            child: AnimatedScale(
              duration: const Duration(milliseconds: 240),
              curve: Curves.easeOutCubic,
              alignment: Alignment.bottomCenter,
              scale: showCompactInline ? 0.90 : 1.0,
              child: _buildFloatingNavCapsule(
                T: T,
                ink: ink,
                sub: sub,
                isDark: isDark,
                isGlass: isGlass,
                blurEnabled: isGlass && glassBlurEnabled,
                glassAccent: glassAccent,
                iosAnimations: iosAnimations,
              ),
            ),
          ),
        ),
      ),

      // Authentic iPhone top-right swipe-down gesture for Control Center
      Positioned(
        top: 0,
        right: 0,
        width: 88,
        height: MediaQuery.of(context).padding.top + 38,
        child: GestureDetector(
          behavior: HitTestBehavior.translucent,
          onVerticalDragEnd: (details) {
            if ((details.primaryVelocity ?? 0) > 160) {
              showIosControlCenter(
                context,
                ref,
                onOpenEqualizer: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => const EqualizerScreen(),
                  ),
                ),
              );
            }
          },
        ),
      ),

      // Floating iOS Dynamic Island & Live Activity Overlay
      DynamicIslandOverlay(
        onOpenEqualizer: () => Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => const EqualizerScreen(),
          ),
        ),
      ),
    ];

    final Widget scaffoldBody = LiquidGlassAmbientBackground(
      accentColor: accent,
      child: Stack(
        fit: StackFit.expand,
        children: [
          pagesBody,
          ...navOverlayWidgets,
        ],
      ),
    );

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        if (showCompactInline) {
          _setCollapsed(false);
        } else if (_selectedIndex != 0) {
          _selectTab(0);
        } else {
          unawaited(
            ref.read(devicePermissionsProvider.notifier).moveToBackground(),
          );
        }
      },
      child: Scaffold(
        key: _scaffoldKey,
        extendBody: true,
        drawer: LunarellysDrawer(
          onNavigateTab: (tabIdx) => _selectTab(tabIdx),
        ),
        body: scaffoldBody,
      ),
    );
  }

  Widget _buildFloatingNavCapsule({
    required AppStrings T,
    required Color ink,
    required Color sub,
    required bool isDark,
    required bool isGlass,
    required bool blurEnabled,
    required Color glassAccent,
    required bool iosAnimations,
  }) {
    final activeColor = isDark ? Colors.white : AppColors.lightTextPrimary;
    final alignX = -1.0 + (_selectedIndex * (2.0 / 3.0));

    return LiquidGlassCapsule(
      blurSigma: isGlass ? 12 : 0,
      useBackdropBlur: isGlass && blurEnabled,
      enableRgbRim: isGlass,
      chromaticAccent: isGlass ? glassAccent : null,
      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 4),
      child: SizedBox(
        height: 54,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final slotW = constraints.maxWidth / 4.0;
            return Stack(
              children: [
                AnimatedAlign(
                  duration: Duration(milliseconds: iosAnimations ? 240 : 120),
                  curve: Curves.easeOutCubic,
                  alignment: Alignment(alignX, 0),
                  child: Container(
                    width: slotW,
                    height: 50,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(999),
                      color: isGlass
                          ? (isDark
                              ? Colors.white.withAlpha(24)
                              : Colors.black.withAlpha(14))
                          : (isDark
                              ? Colors.white.withAlpha(22)
                              : AppColors.lightTextPrimary.withAlpha(14)),
                      border: isGlass
                          ? Border.all(
                              color: isDark
                                  ? Colors.white.withAlpha(38)
                                  : Colors.white.withAlpha(205),
                              width: 0.75,
                            )
                          : null,
                    ),
                  ),
                ),
                Row(
                  children: [
                    _CapsuleNavTabItem(
                      selected: _selectedIndex == 0,
                      label: T.navHome,
                      activeColor: activeColor,
                      sub: sub,
                      animateScale: iosAnimations,
                      iconData: _selectedIndex == 0
                          ? CupertinoIcons.house_fill
                          : CupertinoIcons.house,
                      onTap: () => _selectTab(0),
                    ),
                    _CapsuleNavTabItem(
                      selected: _selectedIndex == 1,
                      label: T.navSearch,
                      activeColor: activeColor,
                      sub: sub,
                      animateScale: iosAnimations,
                      iconData: CupertinoIcons.search,
                      onTap: () => _selectTab(1),
                    ),
                    _CapsuleNavTabItem(
                      selected: _selectedIndex == 2,
                      label: T.navLibrary,
                      activeColor: activeColor,
                      sub: sub,
                      animateScale: iosAnimations,
                      iconData: CupertinoIcons.music_note_2,
                      onTap: () => _selectTab(2),
                    ),
                    _CapsuleNavTabItem(
                      selected: _selectedIndex == 3,
                      label: T.navYou,
                      activeColor: activeColor,
                      sub: sub,
                      animateScale: iosAnimations,
                      iconData: _selectedIndex == 3
                          ? CupertinoIcons.person_fill
                          : CupertinoIcons.person,
                      onTap: () => _selectTab(3),
                    ),
                  ],
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _CapsuleNavTabItem extends StatelessWidget {
  final bool selected;
  final String label;
  final Color activeColor;
  final Color sub;
  final bool animateScale;
  final IconData iconData;
  final VoidCallback onTap;

  const _CapsuleNavTabItem({
    required this.selected,
    required this.label,
    required this.activeColor,
    required this.sub,
    required this.animateScale,
    required this.iconData,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final color = selected ? activeColor : sub;
    return Expanded(
      child: LiquidGlassTap(
        onTap: onTap,
        pressedScale: 0.92,
        haptic: false,
        child: SizedBox(
          height: 54,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              AnimatedScale(
                duration: Duration(milliseconds: animateScale ? 200 : 80),
                curve: Curves.easeOutBack,
                scale: (selected && animateScale) ? 1.07 : 1.0,
                child: Icon(iconData, color: color, size: 22),
              ),
              const SizedBox(height: 2),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 10.6,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                  color: color,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Lightweight frosted circular overlay button for Home Mic/Shuffle & Library '+' FABs.
class _FrostedCircleButton extends StatelessWidget {
  final double size;
  final bool blurEnabled;
  final bool isDark;
  final Widget child;

  const _FrostedCircleButton({
    required this.size,
    required this.blurEnabled,
    required this.isDark,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withAlpha(isDark ? 68 : 18),
            blurRadius: 14,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: ClipOval(
        child: BackdropFilter(
          filter: ui.ImageFilter.blur(
            sigmaX: blurEnabled ? 14 : 0,
            sigmaY: blurEnabled ? 14 : 0,
          ),
          child: DecoratedBox(
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: isDark
                  ? const Color(0xCC171B26)
                  : Colors.white.withAlpha(206),
              border: Border.all(
                color: isDark
                    ? Colors.white.withAlpha(32)
                    : Colors.white.withAlpha(235),
                width: 0.9,
              ),
            ),
            child: Center(child: child),
          ),
        ),
      ),
    );
  }
}
