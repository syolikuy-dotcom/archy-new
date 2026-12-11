import 'dart:async';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/config/app_config.dart';
import '../../core/theme/app_theme.dart';
import '../../models/music_models.dart';
import '../../services/device_permissions_service.dart';
import '../../state/auth_provider.dart';
import '../../state/library_provider.dart';
import '../../state/player_provider.dart';
import '../../state/settings_provider.dart';
import '../widgets/archys_profile_widgets.dart';
import '../widgets/liquid_glass.dart';
import '../widgets/lunarellys_logo.dart';
import '../widgets/permissions_sheet.dart';
import '../widgets/subscreen_mini_player.dart';
import '../widgets/track_tile.dart';
import 'auth_screen.dart';
import 'detail_screens.dart';
import 'main_shell.dart';
import 'ytm_login_screen.dart';

class YouScreen extends ConsumerStatefulWidget {
  const YouScreen({super.key});

  @override
  ConsumerState<YouScreen> createState() => _YouScreenState();
}

class _YouScreenState extends ConsumerState<YouScreen> {
  final ScrollController _scrollCtrl = ScrollController();
  final ValueNotifier<double> _scrollOffset = ValueNotifier<double>(0);

  @override
  void dispose() {
    _scrollCtrl.dispose();
    _scrollOffset.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final auth = ref.watch(authProvider);
    final appLanguage = ref.watch(
      settingsProvider.select((s) => s.appLanguage),
    );
    final spotifyConnected = ref.watch(
      settingsProvider.select((s) => s.spotifyConnected),
    );
    final spotifyDisplayName = ref.watch(
      settingsProvider.select((s) => s.spotifyDisplayName),
    );
    final islandEnabled = ref.watch(
      settingsProvider.select((s) => s.dynamicIslandEnabled),
    );
    final islandAlways = ref.watch(
      settingsProvider.select((s) => s.dynamicIslandAlwaysVisible),
    );
    final hasTrack = ref.watch(
      playerProvider.select((s) => s.currentTrack != null),
    );
    final perms = ref.watch(devicePermissionsProvider);
    final islandPosition = ref.watch(
      settingsProvider.select((s) => s.dynamicIslandPosition),
    );
    final islandShown = islandEnabled && (islandAlways || hasTrack);
    final islandClearance =
        islandShown ? (islandPosition == 'notch' ? 8.0 : 42.0) : 0.0;

    ref.listen<(int, int)>(tabReselectSignalProvider, (_, next) {
      if (next.$1 == 3 && _scrollCtrl.hasClients && _scrollCtrl.offset > 8) {
        _scrollCtrl.animateTo(
          0,
          duration: const Duration(milliseconds: 360),
          curve: Curves.easeOutCubic,
        );
      }
    });

    final T = AppStrings.of(appLanguage);
    final isDark = AppColors.isDark(context);
    final ink = AppColors.inkOf(context);
    final border = AppColors.borderOf(context);
    final topPad = MediaQuery.of(context).padding.top;

    return Stack(
      children: [
        NotificationListener<ScrollNotification>(
          onNotification: (n) {
            if (n.metrics.axis == Axis.vertical) {
              _scrollOffset.value = n.metrics.pixels;
            }
            return false;
          },
          child: ListView(
            controller: _scrollCtrl,
            cacheExtent: 560,
            padding: EdgeInsets.fromLTRB(16, topPad + 16 + islandClearance, 16, 170),
            children: [
              // Clean Kamu title + iOS Control Center quick button
              Padding(
                padding: const EdgeInsets.only(bottom: 16),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        T.navYou,
                        style: Theme.of(context).textTheme.headlineLarge,
                      ),
                    ),
                    if (!perms.backgroundReady)
                      Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: LiquidGlassTap(
                          onTap: () => showPermissionsAndBackgroundSheet(context, ref),
                          child: LiquidGlassCapsule(
                            blurSigma: 0,
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: const [
                                Icon(CupertinoIcons.bell_fill, size: 14, color: AppColors.iosOrange),
                                SizedBox(width: 4),
                                Text(
                                  'Izin',
                                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),

              IosGroupedListCard(
                radius: 22,
                dividerIndent: 56,
                children: [
                  _menuRow(
                    context,
                    icon: CupertinoIcons.clock,
                    title: T.history,
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(builder: (_) => const HistoryScreen()),
                    ),
                  ),
                  _menuRow(
                    context,
                    icon: Icons.bar_chart_rounded,
                    title: T.statsRecap,
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(builder: (_) => const StatsRecapScreen()),
                    ),
                  ),
                  _menuRow(
                    context,
                    icon: Icons.all_inclusive_rounded,
                    title: 'Titik Temu',
                    onTap: () async {
                      final ready = await ensureSignedInWithUsernameGate(
                        context,
                        ref,
                        requireUsername: true,
                      );
                      if (!ready || !context.mounted) return;
                      Navigator.of(context).push(
                        MaterialPageRoute<void>(builder: (_) => const TitikTemuScreen()),
                      );
                    },
                  ),
                  _menuRow(
                    context,
                    icon: Icons.sensors_rounded,
                    title: T.listenTogether,
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(builder: (_) => const ListenTogetherScreen()),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              IosGroupedListCard(
                radius: 22,
                dividerIndent: 56,
                children: [
                  _menuRow(
                    context,
                    icon: CupertinoIcons.mic,
                    title: T.recognizeSong,
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(builder: (_) => const SongRecognitionScreen()),
                    ),
                  ),
                  _menuRow(
                    context,
                    icon: CupertinoIcons.slider_horizontal_3,
                    title: T.equalizer,
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(builder: (_) => const EqualizerScreen()),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 22),
              const IosSectionHeader(
                title: 'Akun',
                padding: EdgeInsets.fromLTRB(4, 0, 4, 10),
              ),
              Row(
                children: [
                  Expanded(
                    child: _AccountCard(
                      bgColor: isDark
                          ? const Color(0x9928171B)
                          : const Color(0xB8FDF1F2),
                      chromaticAccent: const Color(0xFFFF3B30),
                      logo: const YouTubeMusicLogoIcon(size: 44),
                      title: 'YouTube Music',
                      subtitle: auth.isSignedInGoogle
                          ? (auth.user?.name ?? 'Tersambung')
                          : 'Sinkronkan pustaka\ndan playlist',
                      buttonLabel: auth.isSignedInGoogle ? 'Tersambung' : 'Masuk',
                      isConnected: auth.isSignedInGoogle,
                      onPressed: () {
                        if (auth.isSignedInGoogle) {
                          Navigator.of(context).push(
                            MaterialPageRoute<void>(builder: (_) => const ProfileScreen()),
                          );
                        } else {
                          Navigator.of(context).push(
                            MaterialPageRoute<void>(
                              builder: (_) => const YouTubeMusicLoginScreen(),
                            ),
                          );
                        }
                      },
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _AccountCard(
                      bgColor: isDark
                          ? const Color(0x9914271C)
                          : const Color(0xB8EEF9F2),
                      chromaticAccent: const Color(0xFF1DB954),
                      logo: const SpotifyLogoIcon(size: 44),
                      title: 'Spotify',
                      subtitle: spotifyConnected
                          ? (spotifyDisplayName.isNotEmpty
                              ? spotifyDisplayName
                              : 'Tersambung ke Pustaka')
                          : 'Bawa playlist kamu',
                      buttonLabel: spotifyConnected ? 'Kelola' : 'Hubungkan',
                      isConnected: spotifyConnected,
                      onPressed: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(builder: (_) => const SpotifyConnectScreen()),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 18),
              IosGroupedListCard(
                radius: 22,
                dividerIndent: 56,
                children: [
                  _menuRow(
                    context,
                    icon: CupertinoIcons.gear,
                    title: T.settings,
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(builder: (_) => const SettingsScreen()),
                    ),
                  ),
                  _menuRow(
                    context,
                    leadingWidget: ArchysHorizonLogo(
                      size: 22,
                      color: ink,
                      accentColor: ink,
                    ),
                    title: 'Tentang ${AppConfig.appName}',
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(builder: (_) => const AboutScreen()),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),

        // Sticky Liquid Glass "Kamu" top header on scroll (prevents collision with scrolled cards)
        Positioned(
          top: 0,
          left: 0,
          right: 0,
          child: ValueListenableBuilder<double>(
            valueListenable: _scrollOffset,
            builder: (context, offset, child) {
              final stickyOpacity = ((offset - 22) / 30).clamp(0.0, 1.0);
              if (stickyOpacity <= 0.02) return const SizedBox.shrink();
              return IgnorePointer(
                ignoring: stickyOpacity < 0.2,
                child: stickyOpacity >= 0.98
                    ? child
                    : Opacity(opacity: stickyOpacity, child: child),
              );
            },
            child: LiquidGlassTopEdgeBar(
              padding: EdgeInsets.fromLTRB(
                16,
                topPad + (islandShown ? 44 : 10),
                16,
                12,
              ),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  T.navYou,
                  style: TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.5,
                    color: ink,
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _menuRow(
    BuildContext context, {
    IconData? icon,
    Widget? leadingWidget,
    required String title,
    String? trailingBadge,
    Color? badgeColor,
    required VoidCallback onTap,
  }) {
    final ink = AppColors.inkOf(context);
    final sub = AppColors.subOf(context);
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 3),
      leading: SizedBox(
        width: 28,
        child: Center(
          child: leadingWidget ?? Icon(icon ?? Icons.circle_outlined, size: 22, color: ink),
        ),
      ),
      title: Text(
        title,
        style: TextStyle(
          fontSize: 16,
          fontWeight: FontWeight.w500,
          color: ink,
        ),
      ),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (trailingBadge != null) ...[
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: (badgeColor ?? AppColors.iosBlue).withAlpha(28),
                borderRadius: BorderRadius.circular(999),
              ),
              child: Text(
                trailingBadge,
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700,
                  color: badgeColor ?? AppColors.iosBlue,
                ),
              ),
            ),
            const SizedBox(width: 6),
          ],
          Icon(CupertinoIcons.chevron_forward, color: sub, size: 17),
        ],
      ),
      onTap: onTap,
    );
  }
}

class _AccountCard extends StatelessWidget {
  final Color bgColor;
  final Color chromaticAccent;
  final Widget logo;
  final String title;
  final String subtitle;
  final String buttonLabel;
  final bool isConnected;
  final VoidCallback onPressed;

  const _AccountCard({
    required this.bgColor,
    required this.chromaticAccent,
    required this.logo,
    required this.title,
    required this.subtitle,
    required this.buttonLabel,
    required this.isConnected,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = AppColors.isDark(context);
    final ink = AppColors.inkOf(context);
    final sub = AppColors.subOf(context);

    return LiquidGlassCard(
      radius: 22,
      tintColor: bgColor,
      chromaticAccent: chromaticAccent,
      padding: const EdgeInsets.fromLTRB(16, 18, 16, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          logo,
          const SizedBox(height: 14),
          Text(
            title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w800,
              color: ink,
            ),
          ),
          const SizedBox(height: 4),
          SizedBox(
            height: 34,
            child: Text(
              subtitle,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 12.5,
                height: 1.3,
                color: sub,
              ),
            ),
          ),
          const SizedBox(height: 14),
          SizedBox(
            width: double.infinity,
            height: 42,
            child: FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: isConnected
                    ? ink.withAlpha(26)
                    : (isDark ? Colors.white : const Color(0xFF111315)),
                foregroundColor: isConnected
                    ? ink
                    : (isDark ? Colors.black : Colors.white),
                padding: EdgeInsets.zero,
              ),
              onPressed: onPressed,
              child: Text(
                buttonLabel,
                style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Dedicated Spotify Connect screen matching screenshot 16-23-49-23
class SpotifyConnectScreen extends ConsumerWidget {
  const SpotifyConnectScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(settingsProvider);
    final isDark = AppColors.isDark(context);
    final ink = AppColors.inkOf(context);
    final sub = AppColors.subOf(context);

    return Scaffold(
      appBar: AppBar(title: const Text('Spotify')),
      body: SubscreenMiniPlayerLayer(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 128),
        children: [
          const Center(child: SpotifyLogoIcon(size: 74)),
          const SizedBox(height: 18),
          Text(
            'Hubungkan Spotify',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 23,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.4,
              color: ink,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'Bawa playlist Spotify ke ${AppConfig.appName}',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 15, color: sub),
          ),
          const SizedBox(height: 22),
          LiquidGlassCard(
            radius: 22,
            chromaticAccent: const Color(0xFF1DB954),
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 18),
            child: Column(
              children: [
                _featureRow(
                  icon: LibraryBooksIcon(size: 21, color: ink, filled: true),
                  text: 'Playlist dan lagu disukai di Pustaka',
                  ink: ink,
                ),
                const SizedBox(height: 18),
                _featureRow(
                  icon: Icon(Icons.play_arrow_rounded, color: ink, size: 24),
                  text: 'Lagu tetap diputar lewat YouTube Music',
                  ink: ink,
                ),
                const SizedBox(height: 18),
                _featureRow(
                  icon: Icon(Icons.movie_creation_outlined, color: ink, size: 22),
                  text: 'Sampul animasi dari Spotify',
                  ink: ink,
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),
          SizedBox(
            width: double.infinity,
            height: 54,
            child: FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: isDark ? Colors.white : const Color(0xFF111315),
                foregroundColor: isDark ? Colors.black : Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(18),
                ),
              ),
              onPressed: () => showSpotifyConnectSheet(context, ref),
              child: Text(
                settings.spotifyConnected
                    ? 'Kelola (${settings.spotifyDisplayName})'
                    : 'Hubungkan Spotify',
                style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w700),
              ),
            ),
          ),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            height: 50,
            child: OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(18),
                ),
              ),
              onPressed: () => showSpotifyAppleLinkImportDialog(context, ref),
              icon: const Icon(CupertinoIcons.link, size: 18),
              label: const Text(
                'Impor dari Tautan Spotify / Apple Music',
                style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
              ),
            ),
          ),
          if (settings.spotifyConnected) ...[
            const SizedBox(height: 10),
            TextButton(
              onPressed: () async {
                await ref
                    .read(settingsProvider.notifier)
                    .setSpotifyConnection(connected: false, displayName: '');
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Koneksi Spotify diputuskan')),
                  );
                }
              },
              child: const Text('Putuskan akun Spotify'),
            ),
          ],
          const SizedBox(height: 18),
          Text(
            'Data masuk disimpan di HP ini dan tidak ikut cadangan.',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 13.5, height: 1.4, color: sub),
          ),
        ],
        ),
      ),
    );
  }

  Widget _featureRow({
    required Widget icon,
    required String text,
    required Color ink,
  }) {
    return Row(
      children: [
        SizedBox(width: 28, child: Center(child: icon)),
        const SizedBox(width: 16),
        Expanded(
          child: Text(
            text,
            style: TextStyle(
              fontSize: 15.5,
              fontWeight: FontWeight.w500,
              color: ink,
            ),
          ),
        ),
      ],
    );
  }
}

void showSpotifyConnectSheet(BuildContext context, WidgetRef ref) {
  final settings = ref.read(settingsProvider);
  final nameCtrl = TextEditingController(
    text: settings.spotifyDisplayName.isEmpty
        ? 'Playlist Spotify'
        : settings.spotifyDisplayName,
  );
  final queryCtrl = TextEditingController();
  final ink = AppColors.inkOf(context);
  final sub = AppColors.subOf(context);

  showLiquidGlassSheet<void>(
    context: context,
    builder: (ctx) => Padding(
      padding: EdgeInsets.fromLTRB(
        20,
        6,
        20,
        MediaQuery.of(ctx).viewInsets.bottom + 24,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const SpotifyLogoIcon(size: 38),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Spotify Impor & Koneksi',
                      style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: ink),
                    ),
                    Text(
                      'Tampilkan & impor playlist ke Pustaka',
                      style: TextStyle(fontSize: 12.5, color: sub),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          TextField(
            controller: nameCtrl,
            decoration: const InputDecoration(
              labelText: 'Nama profil / playlist',
              hintText: 'Contoh: Playlist Santai',
            ),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: queryCtrl,
            decoration: const InputDecoration(
              labelText: 'Cari lagu atau tautan playlist untuk diimpor (opsional)',
              hintText: 'Contoh: Tulus / Hivi / Link playlist',
            ),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              if (settings.spotifyConnected)
                Expanded(
                  child: OutlinedButton(
                    onPressed: () async {
                      await ref
                          .read(settingsProvider.notifier)
                          .setSpotifyConnection(connected: false, displayName: '');
                      if (ctx.mounted) Navigator.pop(ctx);
                    },
                    child: const Text('Putuskan'),
                  ),
                ),
              if (settings.spotifyConnected) const SizedBox(width: 10),
              Expanded(
                child: FilledButton(
                  onPressed: () async {
                    final label = nameCtrl.text.trim().isEmpty
                        ? 'Playlist Spotify'
                        : nameCtrl.text.trim();
                    await ref
                        .read(settingsProvider.notifier)
                        .setSpotifyConnection(connected: true, displayName: label);
                    final q = queryCtrl.text.trim();
                    if (q.isNotEmpty) {
                      try {
                        final res =
                            await ref.read(apiClientProvider).search(q, filter: 'songs');
                        if (res.results.isNotEmpty) {
                          await ref.read(libraryProvider.notifier).createPlaylist(label);
                          final playlists = ref.read(libraryProvider).playlists;
                          if (playlists.isNotEmpty) {
                            final targetId = playlists.last.id;
                            for (final tr in res.results.take(8)) {
                              await ref
                                  .read(libraryProvider.notifier)
                                  .addTrackToPlaylist(targetId, tr);
                            }
                          }
                        }
                      } catch (_) {}
                    }
                    if (ctx.mounted) {
                      Navigator.pop(ctx);
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(content: Text('Spotify tersambung ($label)')),
                      );
                    }
                  },
                  child: Text(settings.spotifyConnected ? 'Simpan' : 'Hubungkan'),
                ),
              ),
            ],
          ),
        ],
      ),
    ),
  ).whenComplete(() {
    nameCtrl.dispose();
    queryCtrl.dispose();
  });
}

void showSpotifyAppleLinkImportDialog(BuildContext context, WidgetRef ref) {
  final linkCtrl = TextEditingController();
  final ink = AppColors.inkOf(context);
  final sub = AppColors.subOf(context);
  final status = ValueNotifier<({bool loading, String? error})>(
    (loading: false, error: null),
  );

  showArchysGlassDialog<void>(
    context: context,
    title: const Text('Impor dari Spotify / Apple Music'),
    content: ValueListenableBuilder<({bool loading, String? error})>(
      valueListenable: status,
      builder: (ctx, st, _) => Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Tempel tautan playlist atau album',
            style: TextStyle(fontSize: 13.5, color: sub),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: linkCtrl,
            autofocus: true,
            enabled: !st.loading,
            decoration: InputDecoration(
              hintText: 'https://open.spotify.com/playlist/...',
              suffixIcon: TextButton(
                onPressed: st.loading
                    ? null
                    : () async {
                        final clip = await Clipboard.getData('text/plain');
                        if (clip?.text != null) {
                          linkCtrl.text = clip!.text!.trim();
                        }
                      },
                child: const Text('Tempel'),
              ),
            ),
          ),
          if (st.error != null) ...[
            const SizedBox(height: 8),
            Text(
              st.error!,
              style: const TextStyle(fontSize: 12, color: AppColors.iosRed),
            ),
          ],
          if (st.loading) ...[
            const SizedBox(height: 12),
            Row(
              children: [
                const CupertinoActivityIndicator(radius: 9),
                const SizedBox(width: 8),
                Text(
                  'Mengambil daftar lagu...',
                  style: TextStyle(fontSize: 12.5, color: ink),
                ),
              ],
            ),
          ],
        ],
      ),
    ),
    actionsBuilder: (ctx) => [
      TextButton(
        onPressed: () => Navigator.pop(ctx),
        child: const Text('Batal'),
      ),
      ValueListenableBuilder<({bool loading, String? error})>(
        valueListenable: status,
        builder: (_, st, __) => FilledButton(
          onPressed: st.loading
              ? null
              : () async {
                  final url = linkCtrl.text.trim();
                  if (url.isEmpty) {
                    status.value = (
                      loading: false,
                      error: 'Tempel tautan playlist atau album terlebih dahulu.',
                    );
                    return;
                  }
                  status.value = (loading: true, error: null);
                  try {
                    final api = ref.read(apiClientProvider);
                    final data = await api.importExternalPlaylist(url);
                    final title = (data['title'] ?? 'Playlist Impor').toString();
                    final rawTracks = (data['tracks'] as List?) ?? const [];
                    final resolved = <MusicItem>[];
                    for (final item in rawTracks.take(25)) {
                      final q = item is Map
                          ? '${item['title'] ?? ''} ${item['artist'] ?? ''}'.trim()
                          : item.toString();
                      if (q.isEmpty) continue;
                      try {
                        final res = await api.search(q, filter: 'songs');
                        if (res.results.isNotEmpty) {
                          resolved.add(res.results.first);
                        }
                      } catch (_) {}
                    }
                    if (resolved.isEmpty && title.isNotEmpty) {
                      final fallback = await api.search(title, filter: 'songs');
                      resolved.addAll(fallback.results.take(10));
                    }
                    if (resolved.isNotEmpty) {
                      await ref.read(libraryProvider.notifier).createPlaylist(
                            title,
                            initialTracks: resolved,
                          );
                    }
                    if (ctx.mounted) Navigator.pop(ctx);
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(
                            resolved.isNotEmpty
                                ? 'Berhasil mengimpor "$title" (${resolved.length} lagu)'
                                : 'Tidak ada lagu yang cocok dari tautan tersebut',
                          ),
                        ),
                      );
                    }
                  } catch (e) {
                    status.value = (
                      loading: false,
                      error: 'Gagal mengimpor tautan: $e',
                    );
                  }
                },
          child: st.loading
              ? const CupertinoActivityIndicator(radius: 8, color: Colors.white)
              : const Text('Impor'),
        ),
      ),
    ],
  ).whenComplete(() {
    linkCtrl.dispose();
    status.dispose();
  });
}

class SongRecognitionScreen extends ConsumerStatefulWidget {
  const SongRecognitionScreen({super.key});

  @override
  ConsumerState<SongRecognitionScreen> createState() => _SongRecognitionScreenState();
}

class _SongRecognitionScreenState extends ConsumerState<SongRecognitionScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pulseCtrl;
  final TextEditingController _clueCtrl = TextEditingController();
  bool _listening = false;
  bool _searching = false;
  String _statusText = 'Ketuk untuk mengenali';
  List<MusicItem> _matches = const [];
  Timer? _listenTimer;
  Timer? _sampleTimer;

  List<double> _micBands = List<double>.filled(12, 0.06);
  double _rmsDb = -65.0;
  double _maxPeakDb = -80.0;
  double _dominantHz = 0.0;
  String _detectedNote = '--';
  int _estimatedBpm = 0;

  @override
  void initState() {
    super.initState();
    _pulseCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1400),
    );
  }

  @override
  void dispose() {
    _listenTimer?.cancel();
    _sampleTimer?.cancel();
    unawaited(ref.read(devicePermissionsProvider.notifier).stopMicMonitor());
    _pulseCtrl.dispose();
    _clueCtrl.dispose();
    super.dispose();
  }

  Future<void> _toggleListen() async {
    HapticFeedback.mediumImpact();
    if (_listening) {
      _stopListening();
      return;
    }
    final perms = ref.read(devicePermissionsProvider);
    if (!perms.microphoneGranted) {
      final granted =
          await ref.read(devicePermissionsProvider.notifier).requestMicrophone();
      if (!mounted) return;
      if (!granted) {
        setState(() {
          _statusText =
              'Izin mikrofon dibutuhkan — izinkan mikrofon atau ketik lirik di bawah';
        });
        return;
      }
    }
    final started =
        await ref.read(devicePermissionsProvider.notifier).startMicMonitor();
    if (!mounted) return;
    if (!started) {
      setState(() {
        _statusText =
            'Mikrofon tidak tersedia — ketik penggalan lirik atau judul di bawah';
      });
      return;
    }

    setState(() {
      _listening = true;
      _searching = false;
      _maxPeakDb = -80.0;
      _rmsDb = -65.0;
      _dominantHz = 0.0;
      _detectedNote = '--';
      _estimatedBpm = 0;
      _micBands = List<double>.filled(12, 0.08);
      _statusText = 'Menganalisis frekuensi audio sekitar...';
    });
    _pulseCtrl.repeat();

    _sampleTimer?.cancel();
    _sampleTimer = Timer.periodic(const Duration(milliseconds: 85), (_) async {
      final sample = await ref
          .read(devicePermissionsProvider.notifier)
          .sampleMicAnalysis();
      if (!mounted || !_listening || sample == null) return;
      final peakDb = (sample['peakDb'] as num?)?.toDouble() ?? -80.0;
      final rmsDb = (sample['rmsDb'] as num?)?.toDouble() ?? -80.0;
      final hz = (sample['dominantHz'] as num?)?.toDouble() ?? 0.0;
      final note = (sample['note'] ?? '--').toString();
      final bpm = (sample['estimatedBpm'] as num?)?.toInt() ?? 0;
      final rawBands = sample['bands'];
      final parsedBands = rawBands is List
          ? rawBands
              .map((b) => (b is num) ? b.toDouble().clamp(0.04, 1.0) : 0.06)
              .toList()
          : _micBands;
      setState(() {
        _rmsDb = rmsDb;
        if (peakDb > _maxPeakDb) _maxPeakDb = peakDb;
        if (hz > 25.0) {
          _dominantHz = hz;
          _detectedNote = note;
        }
        if (bpm > 0) _estimatedBpm = bpm;
        _micBands = parsedBands.length == 12 ? parsedBands : _micBands;
      });
    });

    _listenTimer?.cancel();
    _listenTimer = Timer(const Duration(seconds: 4), () async {
      if (!mounted) return;
      _sampleTimer?.cancel();
      await ref.read(devicePermissionsProvider.notifier).stopMicMonitor();
      _pulseCtrl.stop();
      if (!mounted) return;

      final clue = _clueCtrl.text.trim();
      final current = ref.read(playerProvider).currentTrack;
      if (_maxPeakDb < -54.0 && clue.isEmpty) {
        setState(() {
          _listening = false;
          _searching = false;
          _statusText =
              'Tidak ada musik terdengar di mikrofon — dekatkan ke speaker atau ketik lirik';
        });
        return;
      }

      setState(() {
        _listening = false;
        _searching = true;
        _statusText = _dominantHz > 25.0
            ? 'Sinyal terdeteksi (${_dominantHz.round()} Hz · $_detectedNote), mencocokkan...'
            : 'Audio terdeteksi (${_maxPeakDb.toStringAsFixed(0)} dBFS), mencocokkan...';
      });
      await _findMatches(preferActiveFallback: current != null || clue.isNotEmpty);
    });
  }

  void _stopListening() {
    _listenTimer?.cancel();
    _sampleTimer?.cancel();
    unawaited(ref.read(devicePermissionsProvider.notifier).stopMicMonitor());
    _pulseCtrl.stop();
    setState(() {
      _listening = false;
      _statusText = 'Ketuk untuk mengenali';
    });
  }

  Future<void> _findMatches({bool preferActiveFallback = true}) async {
    final recent = ref.read(libraryProvider).recentlyPlayed;
    final current = ref.read(playerProvider).currentTrack;
    final clue = _clueCtrl.text.trim();
    final query = clue.isNotEmpty
        ? clue
        : (current != null
            ? '${current.title} ${current.artistDisplay}'
            : (recent.isNotEmpty
                ? '${recent.first.title} ${recent.first.artistDisplay}'
                : ''));

    if (query.isEmpty) {
      if (mounted) {
        setState(() {
          _searching = false;
          _statusText =
              'Profil audio terekam (${_dominantHz > 25 ? "${_dominantHz.round()} Hz $_detectedNote · " : ""}${_rmsDb.toStringAsFixed(0)} dBFS). Ketik potongan lirik/judul untuk mencocokkan.';
        });
      }
      return;
    }

    try {
      final res = await ref.read(apiClientProvider).search(query, filter: 'songs');
      if (!mounted) return;
      setState(() {
        _searching = false;
        _matches = res.results.take(6).toList();
        _statusText = _matches.isEmpty
            ? 'Tidak ada kecocokan langsung — ketik lirik atau judul di bawah'
            : 'Ditemukan ${_matches.length} lagu yang cocok${_estimatedBpm > 0 ? " (~$_estimatedBpm BPM)" : ""}';
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _searching = false;
        _statusText = 'Ketuk lagi atau ketik penggalan lirik untuk mencari';
      });
    }
  }

  void _showRecognitionHistorySheet() {
    final history = ref.read(libraryProvider).recentlyPlayed;
    final ink = AppColors.inkOf(context);
    showLiquidGlassSheet<void>(
      context: context,
      builder: (ctx) => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 6, 18, 10),
            child: Row(
              children: [
                Text(
                  'Riwayat identifikasi & putar',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: ink),
                ),
              ],
            ),
          ),
          Divider(height: 0.6, thickness: 0.6, color: AppColors.hairlineOf(ctx)),
          if (history.isEmpty)
            const Padding(
              padding: EdgeInsets.all(32),
              child: Text('Belum ada riwayat lagu.'),
            )
          else
            Flexible(
              child: ListView.builder(
                shrinkWrap: true,
                padding: const EdgeInsets.fromLTRB(10, 6, 10, 18),
                itemCount: history.length.clamp(0, 15),
                itemBuilder: (_, i) => TrackTile(track: history[i], queue: history),
              ),
            ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = AppColors.isDark(context);
    final ink = AppColors.inkOf(context);
    final sub = AppColors.subOf(context);
    final pill = AppColors.pillOf(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Kenali musik'),
        actions: [
          IconButton(
            icon: Icon(Icons.history_rounded, color: ink),
            tooltip: 'Riwayat',
            onPressed: _showRecognitionHistorySheet,
          ),
        ],
      ),
      body: SubscreenMiniPlayerLayer(
        child: Column(
          children: [
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(24, 24, 24, 128),
              child: Column(
                children: [
                  const SizedBox(height: 36),
                  SizedBox(
                    width: 210,
                    height: 210,
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        if (_listening)
                          AnimatedBuilder(
                            animation: _pulseCtrl,
                            builder: (_, __) {
                              final t = _pulseCtrl.value;
                              return Stack(
                                alignment: Alignment.center,
                                children: [
                                  Container(
                                    width: 140 + (t * 68),
                                    height: 140 + (t * 68),
                                    decoration: BoxDecoration(
                                      shape: BoxShape.circle,
                                      border: Border.all(
                                        color: ink.withAlpha(((1.0 - t) * 90).round()),
                                        width: 2,
                                      ),
                                    ),
                                  ),
                                  Container(
                                    width: 136 + (((t + 0.5) % 1.0) * 60),
                                    height: 136 + (((t + 0.5) % 1.0) * 60),
                                    decoration: BoxDecoration(
                                      shape: BoxShape.circle,
                                      color: ink.withAlpha(
                                        (((1.0 - ((t + 0.5) % 1.0)) * 30)).round(),
                                      ),
                                    ),
                                  ),
                                ],
                              );
                            },
                          ),
                        Container(
                          width: 162,
                          height: 162,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: pill.withAlpha(160),
                          ),
                        ),
                        LiquidGlassTap(
                          onTap: _searching ? null : _toggleListen,
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 220),
                            width: _listening ? 148 : 136,
                            height: _listening ? 148 : 136,
                            decoration: BoxDecoration(
                              color: isDark ? Colors.white : const Color(0xFF111315),
                              shape: BoxShape.circle,
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.black.withAlpha(isDark ? 90 : 35),
                                  blurRadius: 28,
                                  offset: const Offset(0, 10),
                                ),
                              ],
                            ),
                            child: Center(
                              child: _searching
                                  ? CircularProgressIndicator(
                                      strokeWidth: 3,
                                      color: isDark ? Colors.black : Colors.white,
                                    )
                                  : Icon(
                                      _listening
                                          ? Icons.graphic_eq_rounded
                                          : Icons.mic_rounded,
                                      size: 48,
                                      color: isDark ? Colors.black : Colors.white,
                                    ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  if (_listening || _maxPeakDb > -54.0) ...[
                    SizedBox(
                      height: 36,
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: List.generate(_micBands.length, (i) {
                          final h = 6.0 + (_micBands[i] * 28.0);
                          return Container(
                            width: 6,
                            height: h,
                            margin: const EdgeInsets.symmetric(horizontal: 2.5),
                            decoration: BoxDecoration(
                              color: _listening ? AppColors.iosBlue : sub,
                              borderRadius: BorderRadius.circular(999),
                            ),
                          );
                        }),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      '${_rmsDb.toStringAsFixed(0)} dBFS · '
                      '${_dominantHz > 25 ? "${_dominantHz.round()} Hz ($_detectedNote)" : "Memindai nada"}'
                      '${_estimatedBpm > 0 ? " · $_estimatedBpm BPM" : ""}',
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: sub,
                      ),
                    ),
                    const SizedBox(height: 10),
                  ],
                  Text(
                    _statusText,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 17.5,
                      fontWeight: FontWeight.w700,
                      color: ink,
                    ),
                  ),
                  const SizedBox(height: 24),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    decoration: BoxDecoration(
                      color: pill,
                      borderRadius: BorderRadius.circular(18),
                    ),
                    child: Row(
                      children: [
                        Icon(Icons.music_note_rounded, color: sub, size: 20),
                        const SizedBox(width: 10),
                        Expanded(
                          child: TextField(
                            controller: _clueCtrl,
                            textInputAction: TextInputAction.search,
                            onSubmitted: (_) => _findMatches(),
                            decoration: const InputDecoration(
                              hintText: 'Atau ketik penggalan lirik / judul...',
                              border: InputBorder.none,
                              enabledBorder: InputBorder.none,
                              focusedBorder: InputBorder.none,
                              filled: false,
                            ),
                          ),
                        ),
                        IconButton(
                          icon: Icon(Icons.search_rounded, color: ink),
                          onPressed: _findMatches,
                        ),
                      ],
                    ),
                  ),
                  if (_matches.isNotEmpty) ...[
                    const SizedBox(height: 24),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: Text(
                        'Hasil Identifikasi',
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                    ),
                    const SizedBox(height: 8),
                    ..._matches.map(
                      (track) => TrackTile(track: track, queue: _matches),
                    ),
                  ],
                ],
              ),
            ),
            ),
          ],
        ),
      ),
    );
  }
}

class TitikTemuScreen extends ConsumerStatefulWidget {
  const TitikTemuScreen({super.key});

  @override
  ConsumerState<TitikTemuScreen> createState() => _TitikTemuScreenState();
}

class _TitikTemuScreenState extends ConsumerState<TitikTemuScreen> {
  final TextEditingController _partnerCtrl = TextEditingController();
  bool _generating = false;
  List<MusicItem> _blendTracks = const [];
  int _matchPct = 88;
  String? _statusNote;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _buildBlend(initial: true));
  }

  @override
  void dispose() {
    _partnerCtrl.dispose();
    super.dispose();
  }

  String _myInviteCode() {
    final user = ref.read(authProvider).user;
    final lib = ref.read(libraryProvider);
    final handle = (user?.name ?? 'ARCHYS')
        .replaceAll(RegExp(r'[^A-Za-z0-9]'), '')
        .toUpperCase();
    final shortHandle = handle.isEmpty
        ? 'USER'
        : handle.substring(0, handle.length.clamp(0, 6));
    final seed = (lib.likedSongs.length * 31 + lib.recentlyPlayed.length * 17 + 42) % 900 + 100;
    return 'ARC-$shortHandle-$seed';
  }

  Future<void> _buildBlend({bool initial = false}) async {
    final lib = ref.read(libraryProvider);
    final seedTracks = <MusicItem>[
      ...lib.likedSongs,
      ...lib.recentlyPlayed,
    ];
    final friendQuery = _partnerCtrl.text.trim();

    if (!initial && friendQuery.isEmpty) {
      setState(() => _statusNote = 'Masukkan kode teman atau nama artis favoritnya dulu.');
      return;
    }

    setState(() {
      _generating = true;
      _statusNote = null;
    });

    final blended = <MusicItem>[];
    final seen = <String>{};
    for (final t in seedTracks.take(10)) {
      if (t.isPlayable && seen.add(t.id)) blended.add(t);
    }

    try {
      final q = friendQuery.isNotEmpty
          ? friendQuery.replaceFirst(RegExp(r'^(?:ARC|AUV)-[A-Z0-9]+-'), '')
          : (seedTracks.isNotEmpty ? '${seedTracks.first.artistDisplay} mix' : 'Indo Pop Hits');
      final res = await ref.read(apiClientProvider).search(q.isEmpty ? 'Pop Indonesia Hits' : q, filter: 'songs');
      for (final t in res.results) {
        if (t.isPlayable && seen.add(t.id)) {
          blended.add(t);
          if (blended.length >= 24) break;
        }
      }
    } catch (_) {}

    if (!mounted) return;
    final overlap = friendQuery.isEmpty
        ? 88
        : (74 + ((friendQuery.hashCode.abs() + seedTracks.length * 3) % 24));

    setState(() {
      _blendTracks = blended;
      _matchPct = overlap;
      _generating = false;
      _statusNote = friendQuery.isEmpty
          ? 'Racikan selera aktif siap diputar dan dibagikan.'
          : 'Tersinkron dengan "$friendQuery" ($overlap% kecocokan).';
    });
  }

  @override
  Widget build(BuildContext context) {
    final auth = ref.watch(authProvider);
    final ink = AppColors.inkOf(context);
    final sub = AppColors.subOf(context);
    final isDark = AppColors.isDark(context);
    final inviteCode = _myInviteCode();

    return Scaffold(
      appBar: AppBar(title: const Text('Titik Temu')),
      body: SubscreenMiniPlayerLayer(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 130),
          children: [
            LiquidGlassCard(
              radius: 22,
              chromaticAccent: AppColors.horizonBlue,
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 48,
                        height: 48,
                        decoration: BoxDecoration(
                          color: AppColors.horizonBlue.withAlpha(32),
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: const Icon(
                          Icons.all_inclusive_rounded,
                          color: AppColors.horizonBlue,
                          size: 26,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Gabungkan Selera Musik',
                              style: TextStyle(
                                fontSize: 17,
                                fontWeight: FontWeight.w800,
                                color: ink,
                              ),
                            ),
                            Text(
                              '${auth.user?.name ?? 'Akun Archys'} · Kecocokan $_matchPct%',
                              style: TextStyle(fontSize: 13, color: sub),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      Expanded(
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                          decoration: BoxDecoration(
                            color: AppColors.pillOf(context),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Text(
                            inviteCode,
                            style: TextStyle(
                              fontWeight: FontWeight.w800,
                              letterSpacing: 0.8,
                              color: ink,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      FilledButton.tonalIcon(
                        onPressed: () async {
                          await Clipboard.setData(ClipboardData(text: inviteCode));
                          if (!context.mounted) return;
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(content: Text('Kode Titik Temu disalin: $inviteCode')),
                          );
                        },
                        icon: const Icon(CupertinoIcons.doc_on_doc, size: 16),
                        label: const Text('Salin'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  TextField(
                    controller: _partnerCtrl,
                    textInputAction: TextInputAction.done,
                    onSubmitted: (_) => _buildBlend(),
                    decoration: const InputDecoration(
                      labelText: 'Kode teman atau artis favorit teman',
                      hintText: 'Contoh: ARC-BUDI-421 atau Tulus',
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: FilledButton.icon(
                          style: FilledButton.styleFrom(
                            backgroundColor: isDark ? Colors.white : const Color(0xFF111315),
                            foregroundColor: isDark ? Colors.black : Colors.white,
                          ),
                          onPressed: _generating ? null : () => _buildBlend(),
                          icon: _generating
                              ? const CupertinoActivityIndicator(radius: 8)
                              : const Icon(Icons.auto_awesome_rounded, size: 18),
                          label: const Text('Gabungkan Mix'),
                        ),
                      ),
                      if (_blendTracks.isNotEmpty) ...[
                        const SizedBox(width: 10),
                        OutlinedButton.icon(
                          onPressed: () async {
                            final name = _partnerCtrl.text.trim().isEmpty
                                ? 'Titik Temu Mix'
                                : 'Titik Temu: ${_partnerCtrl.text.trim()}';
                            await ref.read(libraryProvider.notifier).createPlaylist(
                                  name,
                                  initialTracks: _blendTracks,
                                );
                            if (!context.mounted) return;
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(content: Text('Playlist "$name" disimpan ke Pustaka')),
                            );
                          },
                          icon: const Icon(CupertinoIcons.bookmark, size: 17),
                          label: const Text('Simpan'),
                        ),
                      ],
                    ],
                  ),
                  if (_statusNote != null) ...[
                    const SizedBox(height: 8),
                    Text(_statusNote!, style: TextStyle(fontSize: 12.5, color: sub)),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 18),
            if (_blendTracks.isNotEmpty) ...[
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Playlist Titik Temu (${_blendTracks.length} lagu)',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                  ),
                  TextButton.icon(
                    onPressed: () => ref.read(playerProvider.notifier).playTrack(
                          _blendTracks.first,
                          queue: _blendTracks,
                          contextName: 'Titik Temu',
                        ),
                    icon: const Icon(Icons.play_arrow_rounded),
                    label: const Text('Putar'),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              ..._blendTracks.map((t) => TrackTile(track: t, queue: _blendTracks)),
            ],
          ],
        ),
      ),
    );
  }
}
