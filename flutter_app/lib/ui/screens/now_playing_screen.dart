import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:webview_flutter/webview_flutter.dart';
import 'package:webview_flutter_android/webview_flutter_android.dart';
import 'package:webview_flutter_wkwebview/webview_flutter_wkwebview.dart';
import '../../core/config/app_config.dart';
import '../../core/theme/app_theme.dart';
import '../../models/music_models.dart';
import '../../services/chord_engine.dart';
import '../../services/device_permissions_service.dart';
import '../../services/innertube_service.dart';
import '../../state/dynamic_island_provider.dart';
import '../../state/library_provider.dart';
import '../../state/player_provider.dart';
import '../../state/settings_provider.dart';
import '../widgets/animated_eq.dart';
import '../widgets/artwork_image.dart';
import '../widgets/liquid_glass.dart';
import '../widgets/marquee_text.dart';
import '../widgets/track_tile.dart';
import 'detail_screens.dart';

String _formatPlayerDuration(Duration d) {
  final totalSec = d.inSeconds.clamp(0, 359999);
  final h = totalSec ~/ 3600;
  final m = (totalSec % 3600) ~/ 60;
  final s = totalSec % 60;
  if (h > 0) {
    return '$h:${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}';
  }
  return '$m:${s.toString().padLeft(2, '0')}';
}

int _findActiveLyricIndex(
  LyricsResult? lyrics,
  Duration position,
  int offsetMs,
) {
  if (lyrics == null || !lyrics.synced || lyrics.lines.isEmpty) return -1;
  final posMs = position.inMilliseconds + offsetMs;
  var active = 0;
  for (var i = 0; i < lyrics.lines.length; i++) {
    final t = lyrics.lines[i].timeMs;
    if (t != null && t <= posMs) {
      active = i;
    } else if (t != null && t > posMs) {
      break;
    }
  }
  return active;
}

double _lyricLineProgress(
  LyricsResult? lyrics,
  int idx,
  Duration position,
  int offsetMs,
) {
  if (lyrics == null ||
      !lyrics.synced ||
      idx < 0 ||
      idx >= lyrics.lines.length) {
    return 1.0;
  }
  final curMs = lyrics.lines[idx].timeMs ?? 0;
  final nextMs =
      (idx + 1 < lyrics.lines.length && lyrics.lines[idx + 1].timeMs != null)
          ? lyrics.lines[idx + 1].timeMs!
          : (curMs + 4200);
  final span = (nextMs - curMs).clamp(600, 14000);
  final posMs = position.inMilliseconds + offsetMs;
  return ((posMs - curMs) / span).clamp(0.0, 1.0);
}

class NowPlayingScreen extends ConsumerStatefulWidget {
  const NowPlayingScreen({super.key});

  @override
  ConsumerState<NowPlayingScreen> createState() => _NowPlayingScreenState();
}

class _NowPlayingScreenState extends ConsumerState<NowPlayingScreen>
    with WidgetsBindingObserver {
  final ScrollController _lyricsScrollCtrl = ScrollController();
  int _panelMode = 0; // 0 = Player, 1 = Lyrics, 2 = Queue
  bool _lyricsFullscreen = false;
  bool _vinylMode = false;
  bool _videoMode = false;
  WebViewController? _videoController;
  String? _videoTrackId;
  String? _videoActiveId;
  String? _matchedVideoTrackId;
  String? _matchedVideoId;
  String? _matchedVideoTitle;
  bool _matchedVideoIsOfficial = false;
  double _matchedAutoOffsetSec = 0.0;
  String? _overrideVideoId;
  String? _overrideVideoTitle;
  double _videoSyncOffsetSec = 0.0;
  bool _videoBoxFitCover = true;
  bool _videoReady = false;
  String _videoStatusText = 'Menyiapkan video...';
  List<MusicItem> _mvCandidates = const [];
  bool _loadingMvCandidates = false;
  String? _momentsTrackId;
  List<({int ms, String label})> _momentBookmarks = const [];
  DateTime _lastVideoSyncAt = DateTime.fromMillisecondsSinceEpoch(0);
  double _lastSyncedVideoSec = -1;
  bool? _lastSyncedVideoPlaying;
  Timer? _musicAlarmTimer;
  Timer? _videoDirectTimeoutTimer;
  int? _musicAlarmMinutes;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final track = ref.read(playerProvider).currentTrack;
      final settings = ref.read(settingsProvider);
      final shouldStartVideo = track != null &&
          !track.isLocalFile &&
          (settings.videoModeDefault ||
              (track.type == 'video' &&
                  settings.playVideoResultsAsVideo &&
                  !settings.preferAudioVersion));
      if (track != null) {
        _loadTrackLocalExtras(track.id);
        if (shouldStartVideo && !_videoMode) {
          setState(() {
            _videoMode = true;
            _vinylMode = false;
          });
          unawaited(_ensureVideoController(track));
        } else if (!track.isLocalFile) {
          unawaited(_prefetchMatchedVideo(track));
        }
      }
    });
  }

  Future<void> _prefetchMatchedVideo(MusicItem track) async {
    if (track.isLocalFile) return;
    if (_matchedVideoTrackId == track.id && _matchedVideoId != null) return;
    try {
      final match = await ref
          .read(apiClientProvider)
          .resolveMatchingMusicVideo(track);
      if (!mounted) return;
      final currentId = ref.read(playerProvider).currentTrack?.id;
      if (currentId != track.id) return;
      setState(() {
        _matchedVideoTrackId = track.id;
        _matchedVideoId = match.videoId;
        _matchedVideoTitle = match.title;
        _matchedVideoIsOfficial = match.isOfficialCounterpart;
        _matchedAutoOffsetSec = match.autoOffsetSec;
        if (_mvCandidates.isEmpty && match.candidates.isNotEmpty) {
          _mvCandidates = match.candidates;
        }
      });
    } catch (_) {}
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState appState) {
    if (appState == AppLifecycleState.paused ||
        appState == AppLifecycleState.inactive ||
        appState == AppLifecycleState.hidden ||
        appState == AppLifecycleState.detached) {
      _pauseHiddenVideoWebView();
    } else if (appState == AppLifecycleState.resumed && _videoMode) {
      _syncVideoToAudio(forceSeek: true);
    }
  }

  void _pauseHiddenVideoWebView() {
    final ctrl = _videoController;
    if (ctrl == null) return;
    _lastSyncedVideoPlaying = false;
    final targetSec = ((_lastSyncedVideoSec < 0 ? 0.0 : _lastSyncedVideoSec) +
            _videoSyncOffsetSec)
        .clamp(0.0, 86400.0);
    unawaited(
      ctrl
          .runJavaScript(
            'if (window.archysSync) window.archysSync(${targetSec.toStringAsFixed(2)}, false, 1.0, false);'
            'document.querySelectorAll("video").forEach(function(v){try{v.muted=true;v.pause();}catch(e){}});',
          )
          .catchError((_) {}),
    );
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _musicAlarmTimer?.cancel();
    _videoDirectTimeoutTimer?.cancel();
    _pauseHiddenVideoWebView();
    _lyricsScrollCtrl.dispose();
    super.dispose();
  }

  String _videoOffsetPrefKey(String trackId, String videoId) =>
      'archys_video_offset_${trackId}_$videoId';

  String _momentsPrefKey(String trackId) => 'archys_moments_v1_$trackId';

  void _loadTrackLocalExtras(String trackId) {
    final prefs = ref.read(sharedPreferencesProvider);
    final activeVid = _overrideVideoId ?? trackId;
    final savedOffset = prefs.getDouble(_videoOffsetPrefKey(trackId, activeVid)) ?? 0.0;
    final rawMoments = prefs.getString(_momentsPrefKey(trackId));
    final parsed = <({int ms, String label})>[];
    if (rawMoments != null && rawMoments.isNotEmpty) {
      try {
        final decoded = jsonDecode(rawMoments);
        if (decoded is List) {
          for (final item in decoded) {
            if (item is Map) {
              final ms = (item['ms'] as num?)?.toInt();
              final label = (item['label'] as String?)?.trim() ?? '';
              if (ms != null && ms >= 0) {
                parsed.add((
                  ms: ms,
                  label: label.isEmpty ? _formatPlayerDuration(Duration(milliseconds: ms)) : label,
                ));
              }
            }
          }
        }
      } catch (_) {}
    }
    parsed.sort((a, b) => a.ms.compareTo(b.ms));
    setState(() {
      _momentsTrackId = trackId;
      _momentBookmarks = parsed;
      _videoSyncOffsetSec = savedOffset.clamp(-30.0, 30.0);
    });
  }

  Future<void> _saveVideoSyncOffset(String trackId, String videoId, double offsetSec) async {
    final clamped = (offsetSec.clamp(-30.0, 30.0) * 10).round() / 10.0;
    final prefs = ref.read(sharedPreferencesProvider);
    await prefs.setDouble(_videoOffsetPrefKey(trackId, videoId), clamped);
    if (!mounted) return;
    setState(() => _videoSyncOffsetSec = clamped);
    _syncVideoToAudio(forceSeek: true);
  }

  Future<void> _saveTrackMoments(
    String trackId,
    List<({int ms, String label})> list,
  ) async {
    final sorted = List<({int ms, String label})>.from(list)
      ..sort((a, b) => a.ms.compareTo(b.ms));
    final prefs = ref.read(sharedPreferencesProvider);
    await prefs.setString(
      _momentsPrefKey(trackId),
      jsonEncode(
        sorted.map((m) => {'ms': m.ms, 'label': m.label}).toList(),
      ),
    );
    if (!mounted) return;
    setState(() {
      _momentsTrackId = trackId;
      _momentBookmarks = sorted;
    });
  }

  Future<WebViewController> _ensureWebViewInstance() async {
    if (_videoController != null) return _videoController!;
    late final PlatformWebViewControllerCreationParams params;
    if (WebViewPlatform.instance is WebKitWebViewPlatform) {
      params = WebKitWebViewControllerCreationParams(
        allowsInlineMediaPlayback: true,
        mediaTypesRequiringUserAction: const <PlaybackMediaTypes>{},
      );
    } else {
      params = const PlatformWebViewControllerCreationParams();
    }

    final ctrl = WebViewController.fromPlatformCreationParams(params)
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setBackgroundColor(Colors.black)
      ..setUserAgent(
        'Mozilla/5.0 (Linux; Android 14; Pixel 8) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/131.0.0.0 Mobile Safari/537.36',
      )
      ..addJavaScriptChannel(
        'ArchysVideoBridge',
        onMessageReceived: (JavaScriptMessage msg) {
          if (!mounted) return;
          try {
            final data = jsonDecode(msg.message);
            if (data is Map) {
              final type = data['type']?.toString();
              if (type == 'ready') {
                _videoDirectTimeoutTimer?.cancel();
                final src = data['source']?.toString() ?? '';
                setState(() {
                  _videoReady = true;
                  _videoStatusText = src == 'mp4'
                      ? 'Video HD Sinkron'
                      : (src == 'mweb'
                          ? 'Video Web Sinkron'
                          : 'Video YouTube Sinkron');
                });
                _syncVideoToAudio(forceSeek: true);
              } else if (type == 'buffering') {
                setState(() {
                  _videoStatusText = 'Memuat video...';
                });
              } else if (type == 'fallback') {
                setState(() {
                  _videoStatusText = 'Menghubungkan pemutar YouTube...';
                });
              } else if (type == 'yt_error') {
                final vid = _videoActiveId;
                if (vid != null && vid.isNotEmpty && _videoMode) {
                  setState(() {
                    _videoReady = false;
                    _videoStatusText = 'Membuka stream alternatif...';
                  });
                  unawaited(_loadMWebVideoFallback(vid));
                }
              }
            }
          } catch (_) {}
        },
      )
      ..setNavigationDelegate(
        NavigationDelegate(
          onPageFinished: (String url) {
            if (!mounted || !_videoMode) return;
            if (url.contains('youtube.com/watch') ||
                url.contains('consent.youtube.com') ||
                url.contains('consent.google.com')) {
              unawaited(_injectMWebPlayerController());
            }
          },
          onNavigationRequest: (req) {
            final url = req.url;
            if (url.startsWith('https://www.youtube.com') ||
                url.startsWith('https://m.youtube.com') ||
                url.startsWith('https://music.youtube.com') ||
                url.startsWith('https://www.youtube-nocookie.com') ||
                url.contains('consent.youtube.com') ||
                url.contains('consent.google.com') ||
                url.contains('youtu.be') ||
                url.contains('ytimg.com') ||
                url.contains('ggpht.com') ||
                url.contains('gstatic.com') ||
                url.contains('googlevideo.com') ||
                url.contains('googleapis.com') ||
                url.contains('google.com') ||
                url.startsWith('about:') ||
                url.startsWith('data:') ||
                url.startsWith('blob:')) {
              return NavigationDecision.navigate;
            }
            return NavigationDecision.prevent;
          },
        ),
      );

    if (ctrl.platform is AndroidWebViewController) {
      final androidCtrl = ctrl.platform as AndroidWebViewController;
      await androidCtrl.setMediaPlaybackRequiresUserGesture(false);
    }

    _videoController = ctrl;
    return ctrl;
  }

  Future<void> _loadMWebVideoFallback(String videoId) async {
    final ctrl = _videoController;
    if (ctrl == null || !mounted || !_videoMode) return;
    final st = ref.read(playerProvider);
    final posSec = ((st.position.inMilliseconds / 1000.0) + _videoSyncOffsetSec)
        .clamp(0.0, 86400.0)
        .round();
    final uri = Uri.parse(
      'https://m.youtube.com/watch?v=${Uri.encodeComponent(videoId)}&t=${posSec}s',
    );
    await ctrl.loadRequest(uri);
  }

  Future<void> _injectMWebPlayerController() async {
    final ctrl = _videoController;
    if (ctrl == null || !mounted || !_videoMode) return;
    final st = ref.read(playerProvider);
    final initPos = ((st.position.inMilliseconds / 1000.0) + _videoSyncOffsetSec)
        .clamp(0.0, 86400.0)
        .toStringAsFixed(2);
    final initPlay = st.isPlaying ? 'true' : 'false';
    final initRate = st.playbackSpeed.toStringAsFixed(2);
    final initFit = _videoBoxFitCover ? 'cover' : 'contain';

    final js = '''
      (function() {
        window.__archysState = { pos: $initPos, playing: $initPlay, rate: $initRate, fit: '$initFit' };

        try {
          var acceptBtn = document.querySelector('form[action*="consent"] button[aria-label*="Accept"], button[aria-label*="Accept all"], button[aria-label*="Terima semua"]');
          if (acceptBtn) acceptBtn.click();
        } catch (e) {}

        if (window.__archysMwebHooked) {
          if (window.archysSync) window.archysSync($initPos, $initPlay, $initRate, true);
          if (window.archysSetFit) window.archysSetFit(${_videoBoxFitCover ? 'true' : 'false'});
          return;
        }
        window.__archysMwebHooked = true;
        var notified = false;

        try {
          var css = document.createElement('style');
          css.id = 'archys-mweb-css';
          css.textContent =
            'html, body { background: #000 !important; overflow: hidden !important; margin: 0 !important; padding: 0 !important; width: 100vw !important; height: 100vh !important; }' +
            'ytm-mobile-topbar-renderer, ytm-pivot-bar-renderer, .related-chips-slot-wrapper, ytm-watch-metadata, ytm-item-section-renderer, ytm-comments-entry-point-header-renderer, .ytp-chrome-top, .ytp-chrome-bottom, .player-controls-top, .player-controls-bottom, .ytm-autonav-bar, ytm-mealbar-promo-renderer, tp-yt-paper-dialog, .ytp-unmute, ytm-promoted-sparkles-web-renderer { display: none !important; opacity: 0 !important; pointer-events: none !important; }' +
            '#player-container-id, #player, .html5-video-player, .html5-video-container { position: fixed !important; inset: 0 !important; width: 100vw !important; height: 100vh !important; background: #000 !important; z-index: 99990 !important; }' +
            'video.video-stream, video { position: fixed !important; inset: 0 !important; width: 100vw !important; height: 100vh !important; object-fit: ' + window.__archysState.fit + ' !important; background: #000 !important; z-index: 99999 !important; }';
          document.head.appendChild(css);
        } catch (e) {}

        function findVideo() {
          return document.querySelector('video.video-stream') || document.querySelector('video');
        }

        function handleAdsAndOverlays() {
          try {
            var skip = document.querySelector('.ytp-skip-ad-button, .ytp-ad-skip-button, .ytp-ad-skip-button-modern');
            if (skip) skip.click();
            var playBtn = document.querySelector('.ytp-large-play-button, button[aria-label="Play"]');
            var v = findVideo();
            if (playBtn && window.__archysState.playing && (!v || v.paused)) {
              playBtn.click();
            }
          } catch (e) {}
        }

        function syncVid(forceSeek) {
          handleAdsAndOverlays();
          var v = findVideo();
          if (!v) return false;
          var st = window.__archysState;
          try {
            v.muted = true;
            v.volume = 0;
            v.playsInline = true;
            v.setAttribute('playsinline', '');
            v.style.position = 'fixed';
            v.style.inset = '0';
            v.style.width = '100vw';
            v.style.height = '100vh';
            v.style.objectFit = st.fit;
            v.style.zIndex = '99999';
            v.style.background = '#000';

            var isAdPlaying = !!document.querySelector('.ad-showing, .ytp-ad-player-overlay');
            if (isAdPlaying && v.duration && isFinite(v.duration) && v.duration > 1 && v.currentTime < v.duration - 0.5) {
              v.currentTime = v.duration;
              return true;
            }

            if (v.readyState >= 1 && !isAdPlaying) {
              var diff = Math.abs((v.currentTime || 0) - st.pos);
              if (forceSeek || diff > 0.85) {
                v.currentTime = Math.max(0, st.pos);
              }
              if (Math.abs((v.playbackRate || 1) - st.rate) > 0.02) {
                v.playbackRate = st.rate;
              }
            }
            if (st.playing) {
              if (v.paused) {
                var p = v.play();
                if (p && p.catch) p.catch(function(){});
              }
            } else if (!v.paused) {
              v.pause();
            }
            if (!notified && (v.readyState >= 2 || v.videoWidth > 0 || !v.paused)) {
              notified = true;
              if (window.ArchysVideoBridge && window.ArchysVideoBridge.postMessage) {
                window.ArchysVideoBridge.postMessage(JSON.stringify({ type: 'ready', source: 'mweb' }));
              }
            }
          } catch (e) {}
          return true;
        }

        window.archysSync = function(posSec, isPlaying, rate, forceSeek) {
          window.__archysState.pos = Math.max(0, Number(posSec) || 0);
          window.__archysState.playing = !!isPlaying;
          window.__archysState.rate = Number(rate) || 1.0;
          syncVid(!!forceSeek);
        };
        window.archysSetFit = function(isCover) {
          window.__archysState.fit = isCover ? 'cover' : 'contain';
          var v = findVideo();
          if (v) v.style.objectFit = window.__archysState.fit;
        };

        var lastHookedVid = null;
        if (window.__archysMwebTimer) clearInterval(window.__archysMwebTimer);
        window.__archysMwebTimer = setInterval(function() {
          var v = findVideo();
          if (v && v !== lastHookedVid) {
            lastHookedVid = v;
            v.addEventListener('playing', function() {
              v.muted = true;
              v.volume = 0;
              if (!notified && window.ArchysVideoBridge && window.ArchysVideoBridge.postMessage) {
                notified = true;
                window.ArchysVideoBridge.postMessage(JSON.stringify({ type: 'ready', source: 'mweb' }));
              }
            });
            syncVid(true);
          } else {
            syncVid(false);
          }
        }, 450);
      })();
    ''';
    unawaited(ctrl.runJavaScript(js).catchError((_) {}));
  }

  Future<void> _ensureVideoController(
    MusicItem track, {
    bool forceReload = false,
  }) async {
    final trackId = track.id;
    final api = ref.read(apiClientProvider);

    String activeVideoId;
    if (_overrideVideoId != null && _overrideVideoId!.isNotEmpty) {
      activeVideoId = _overrideVideoId!;
    } else if (_matchedVideoTrackId == trackId && _matchedVideoId != null) {
      activeVideoId = _matchedVideoId!;
    } else {
      if (mounted) {
        setState(() {
          _videoReady = false;
          _videoStatusText = 'Mencari video musik yang cocok...';
        });
      }
      var resolvedId = trackId;
      try {
        final match = await api.resolveMatchingMusicVideo(track);
        if (!mounted || !_videoMode) return;
        final curTrackId = ref.read(playerProvider).currentTrack?.id;
        if (curTrackId != trackId) return;
        _matchedVideoTrackId = trackId;
        _matchedVideoId = match.videoId;
        _matchedVideoTitle = match.title;
        _matchedVideoIsOfficial = match.isOfficialCounterpart;
        _matchedAutoOffsetSec = match.autoOffsetSec;
        if (_mvCandidates.isEmpty && match.candidates.isNotEmpty) {
          _mvCandidates = match.candidates;
        }
        resolvedId = match.videoId;
      } catch (_) {}
      activeVideoId = _overrideVideoId ?? resolvedId;
    }

    if (!forceReload &&
        _videoTrackId == trackId &&
        _videoActiveId == activeVideoId &&
        _videoController != null) {
      _syncVideoToAudio(forceSeek: true);
      return;
    }

    _videoTrackId = trackId;
    _videoActiveId = activeVideoId;
    _lastSyncedVideoSec = -1;
    _lastSyncedVideoPlaying = null;

    if (mounted) {
      final prefs = ref.read(sharedPreferencesProvider);
      final prefKey = _videoOffsetPrefKey(trackId, activeVideoId);
      final hasCustomOffset = prefs.containsKey(prefKey);
      final savedOffset = hasCustomOffset
          ? (prefs.getDouble(prefKey) ?? 0.0)
          : (_overrideVideoId == null ? _matchedAutoOffsetSec : 0.0);
      setState(() {
        _videoReady = false;
        _videoStatusText = _overrideVideoId != null
            ? 'Menghubungkan video pilihan...'
            : (activeVideoId != trackId
                ? (_matchedVideoIsOfficial
                    ? 'Memutar MV Resmi...'
                    : 'Memutar video cocok...')
                : 'Menyiapkan stream video...');
        _videoSyncOffsetSec = savedOffset.clamp(-30.0, 30.0);
      });
    }

    final ctrl = await _ensureWebViewInstance();
    if (!mounted ||
        !_videoMode ||
        _videoTrackId != trackId ||
        _videoActiveId != activeVideoId) {
      return;
    }

    String videoUrl = '';
    bool isHlsStream = false;
    try {
      final resolved = await api.resolveVideoStream(
        activeVideoId,
        quality: 'medium',
        forWebView: true,
      );
      videoUrl = resolved?.url ?? '';
      isHlsStream = resolved?.extension == 'm3u8' || videoUrl.contains('.m3u8');
    } catch (_) {}

    if (!mounted ||
        !_videoMode ||
        _videoTrackId != trackId ||
        _videoActiveId != activeVideoId) {
      return;
    }

    // If direct Chromium stream isn't available (e.g. ciphered/DRM-restricted OMV),
    // go straight to YouTube Mobile watch player instead of failing on Error-150 iframe.
    if (videoUrl.isEmpty) {
      if (mounted) {
        setState(() {
          _videoStatusText = 'Membuka pemutar YouTube...';
        });
      }
      await _loadMWebVideoFallback(activeVideoId);
      return;
    }

    final thumbUrl = track.bestThumbUrl(size: 720) ?? '';
    final playerState = ref.read(playerProvider);
    final initPosSec = ((playerState.position.inMilliseconds / 1000.0) +
            _videoSyncOffsetSec)
        .clamp(0.0, 86400.0)
        .toStringAsFixed(2);
    final initPlaying = playerState.isPlaying ? 'true' : 'false';
    final initRate = playerState.playbackSpeed.toStringAsFixed(2);
    final initFit = _videoBoxFitCover ? 'cover' : 'contain';
    final safeIdJson = jsonEncode(activeVideoId);
    final videoUrlJson = jsonEncode(videoUrl);
    final thumbUrlJson = jsonEncode(thumbUrl);

    final html = '''
<!DOCTYPE html>
<html>
<head>
  <meta name="viewport" content="width=device-width, initial-scale=1.0, maximum-scale=1.0, user-scalable=no">
  <style>
    * { margin: 0; padding: 0; box-sizing: border-box; }
    html, body { width: 100%; height: 100%; background: #000; overflow: hidden; }
    #stage { position: relative; width: 100%; height: 100%; background: #000; }
    video { position: absolute; inset: 0; width: 100%; height: 100%; border: 0; object-fit: $initFit; display: block; background: #000; }
    #posterOverlay { position: absolute; inset: 0; width: 100%; height: 100%; object-fit: cover; opacity: 1; transition: opacity 0.28s ease; pointer-events: none; z-index: 2; }
  </style>
</head>
<body>
  <div id="stage">
    <video id="archysVideo" muted playsinline webkit-playsinline preload="auto" autoplay></video>
    <img id="posterOverlay" alt="" style="display:none;" />
  </div>
  <script>
    (function() {
      var video = document.getElementById('archysVideo');
      var poster = document.getElementById('posterOverlay');
      var videoId = $safeIdJson;
      var streamUrl = $videoUrlJson;
      var isHls = ${isHlsStream ? 'true' : 'false'};
      var posterUrl = $thumbUrlJson;
      if (poster && posterUrl) {
        poster.src = posterUrl;
        poster.style.display = 'block';
      }
      var fallbackTriggered = false;
      var hlsInstance = null;
      var syncState = { pos: $initPosSec, playing: $initPlaying, rate: $initRate };

      function notify(payload) {
        try {
          if (window.ArchysVideoBridge && window.ArchysVideoBridge.postMessage) {
            window.ArchysVideoBridge.postMessage(JSON.stringify(payload));
          }
        } catch (e) {}
      }

      function applyHtml5Sync(forceSeek) {
        if (fallbackTriggered || !video) return;
        try {
          video.muted = true;
          video.volume = 0;
          if (video.readyState >= 1) {
            var diff = Math.abs((video.currentTime || 0) - syncState.pos);
            if (forceSeek || diff > 0.55) {
              video.currentTime = Math.max(0, syncState.pos);
            }
            if (Math.abs((video.playbackRate || 1) - syncState.rate) > 0.02) {
              video.playbackRate = syncState.rate;
            }
          }
          if (syncState.playing) {
            if (video.paused) {
              var p = video.play();
              if (p && p.catch) p.catch(function(){});
            }
          } else if (!video.paused) {
            video.pause();
          }
        } catch (e) {}
      }

      function triggerMwebFallback() {
        if (fallbackTriggered) return;
        fallbackTriggered = true;
        try {
          if (hlsInstance) { hlsInstance.destroy(); hlsInstance = null; }
          video.pause();
          video.removeAttribute('src');
        } catch (e) {}
        notify({ type: 'yt_error' });
      }

      video.addEventListener('loadedmetadata', function() {
        applyHtml5Sync(true);
      });
      video.addEventListener('playing', function() {
        if (poster) poster.style.opacity = '0';
        notify({ type: 'ready', source: 'mp4' });
        applyHtml5Sync(false);
      });
      video.addEventListener('canplay', function() {
        if (poster) poster.style.opacity = '0';
        notify({ type: 'ready', source: 'mp4' });
        applyHtml5Sync(false);
      });
      video.addEventListener('waiting', function() {
        notify({ type: 'buffering' });
      });
      video.addEventListener('error', triggerMwebFallback);

      setTimeout(function() {
        if (!fallbackTriggered && video.readyState === 0) {
          triggerMwebFallback();
        }
      }, 4000);

      if (isHls) {
        if (video.canPlayType('application/vnd.apple.mpegurl')) {
          video.src = streamUrl;
        } else {
          var s = document.createElement('script');
          s.src = 'https://cdn.jsdelivr.net/npm/hls.js@1/dist/hls.min.js';
          s.onload = function() {
            if (window.Hls && window.Hls.isSupported()) {
              hlsInstance = new window.Hls({ startPosition: syncState.pos });
              hlsInstance.loadSource(streamUrl);
              hlsInstance.attachMedia(video);
              hlsInstance.on(window.Hls.Events.MANIFEST_PARSED, function() {
                applyHtml5Sync(true);
              });
              hlsInstance.on(window.Hls.Events.ERROR, function(ev, data) {
                if (data && data.fatal) triggerMwebFallback();
              });
            } else {
              triggerMwebFallback();
            }
          };
          s.onerror = triggerMwebFallback;
          document.head.appendChild(s);
        }
      } else {
        video.src = streamUrl;
      }

      window.archysSync = function(posSec, isPlaying, rate, forceSeek) {
        syncState.pos = Math.max(0, Number(posSec) || 0);
        syncState.playing = !!isPlaying;
        syncState.rate = Number(rate) || 1.0;
        applyHtml5Sync(!!forceSeek);
      };

      window.archysSetFit = function(isCover) {
        var mode = isCover ? 'cover' : 'contain';
        if (video) video.style.objectFit = mode;
      };
    })();
  </script>
</body>
</html>
''';

    _videoDirectTimeoutTimer?.cancel();
    await ctrl.loadHtmlString(
      html,
      baseUrl: 'https://www.youtube.com',
    );
    _videoDirectTimeoutTimer = Timer(const Duration(milliseconds: 5200), () {
      if (!mounted || !_videoMode || _videoReady) return;
      if (_videoTrackId == trackId && _videoActiveId == activeVideoId) {
        setState(() {
          _videoStatusText = 'Beralih ke pemutar YouTube otomatis...';
        });
        unawaited(_loadMWebVideoFallback(activeVideoId));
      }
    });
    if (mounted) {
      setState(() {});
    }
  }

  void _syncVideoToAudio({bool forceSeek = false}) {
    if (!_videoMode || _videoController == null || !mounted) return;
    final st = ref.read(playerProvider);
    final rawPosSec = (st.position.inMilliseconds / 1000.0).clamp(0.0, 86400.0);
    final targetVideoSec = (rawPosSec + _videoSyncOffsetSec).clamp(0.0, 86400.0);
    final playing = st.isPlaying;
    final rate = st.playbackSpeed;
    final now = DateTime.now();
    final bigJump = _lastSyncedVideoSec >= 0 &&
        (rawPosSec - _lastSyncedVideoSec).abs() > 1.0;
    final playChanged = _lastSyncedVideoPlaying != playing;

    if (!forceSeek &&
        !bigJump &&
        !playChanged &&
        now.difference(_lastVideoSyncAt).inMilliseconds < 650) {
      return;
    }
    _lastVideoSyncAt = now;
    _lastSyncedVideoSec = rawPosSec;
    _lastSyncedVideoPlaying = playing;

    final js =
        'if (window.archysSync) window.archysSync(${targetVideoSec.toStringAsFixed(2)}, ${playing ? 'true' : 'false'}, ${rate.toStringAsFixed(2)}, ${forceSeek || bigJump ? 'true' : 'false'});';
    unawaited(_videoController!.runJavaScript(js).catchError((_) {}));
  }

  void _scheduleMusicAlarm(int minutes, MusicItem track) {
    _musicAlarmTimer?.cancel();
    setState(() => _musicAlarmMinutes = minutes);
    _musicAlarmTimer = Timer(Duration(minutes: minutes), () {
      if (!mounted) return;
      setState(() => _musicAlarmMinutes = null);
      final p = ref.read(playerProvider);
      if (!p.isPlaying) {
        ref.read(playerProvider.notifier).togglePlayPause();
      }
      ref.read(dynamicIslandEventProvider.notifier).show(
            DynamicIslandEvent(
              icon: CupertinoIcons.alarm_fill,
              title: 'Alarm Musik Berbunyi',
              subtitle: track.title,
              accent: const Color(0xFF0A84FF),
            ),
          );
    });
  }

  void _cancelMusicAlarm() {
    _musicAlarmTimer?.cancel();
    _musicAlarmTimer = null;
    setState(() => _musicAlarmMinutes = null);
  }

  void _toggleLyricsPanel() {
    setState(() {
      if (_panelMode == 1) {
        _panelMode = 0;
        _lyricsFullscreen = false;
      } else {
        _panelMode = 1;
      }
    });
  }

  void _toggleQueuePanel() {
    setState(() {
      _lyricsFullscreen = false;
      _panelMode = _panelMode == 2 ? 0 : 2;
    });
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<String?>(playerProvider.select((s) => s.currentTrack?.id), (prevId, nextId) {
      if (nextId != null && nextId != prevId) {
        setState(() {
          _matchedVideoTrackId = null;
          _matchedVideoId = null;
          _matchedVideoTitle = null;
          _matchedVideoIsOfficial = false;
          _matchedAutoOffsetSec = 0.0;
          _overrideVideoId = null;
          _overrideVideoTitle = null;
          _mvCandidates = const [];
          _loadingMvCandidates = false;
          _videoReady = false;
        });
        _loadTrackLocalExtras(nextId);
        final nextTrack = ref.read(playerProvider).currentTrack;
        final settings = ref.read(settingsProvider);
        if (nextTrack != null && !nextTrack.isLocalFile) {
          final autoVideo = settings.videoModeDefault ||
              (nextTrack.type == 'video' &&
                  settings.playVideoResultsAsVideo &&
                  !settings.preferAudioVersion);
          if (_videoMode || autoVideo) {
            if (!_videoMode) {
              setState(() {
                _videoMode = true;
                _vinylMode = false;
              });
            }
            unawaited(_ensureVideoController(nextTrack, forceReload: true));
          } else {
            unawaited(_prefetchMatchedVideo(nextTrack));
          }
        } else if (_videoMode && nextTrack != null && nextTrack.isLocalFile) {
          setState(() => _videoMode = false);
        }
      }
    });
    ref.listen(playerProvider.select((s) => s.isPlaying), (_, __) {
      _syncVideoToAudio(forceSeek: true);
    });
    ref.listen(playerProvider.select((s) => s.playbackSpeed), (_, __) {
      _syncVideoToAudio();
    });
    ref.listen(playerProvider.select((s) => s.position), (_, __) {
      _syncVideoToAudio();
    });

    final track = ref.watch(playerProvider.select((s) => s.currentTrack));
    if (track == null) {
      return Scaffold(
        appBar: AppBar(),
        body: const Center(child: Text('Belum ada lagu yang diputar')),
      );
    }

    final dynamicColor =
        ref.watch(playerProvider.select((s) => s.dynamicColor));
    final playingContext =
        ref.watch(playerProvider.select((s) => s.playingContext));
    final sleepActive = ref.watch(
      playerProvider.select(
        (s) => s.sleepTimerRemaining != null || s.stopAfterCurrentTrack,
      ),
    ) || _musicAlarmMinutes != null;
    final dynamicAlbumColors =
        ref.watch(settingsProvider.select((s) => s.dynamicAlbumColors));
    final playerBgStyle =
        ref.watch(settingsProvider.select((s) => s.playerBackgroundStyle));
    final isLiked =
        ref.watch(libraryProvider.select((s) => s.isLiked(track.id)));

    final isDark = AppColors.isDark(context);
    final ink = AppColors.inkOf(context);
    final sub = AppColors.subOf(context);

    final baseAccent = dynamicAlbumColors
        ? (dynamicColor ?? const Color(0xFF9AA189))
        : const Color(0xFF9AA189);

    return Scaffold(
      body: GestureDetector(
        onVerticalDragEnd: (d) {
          if (_panelMode == 0 && (d.primaryVelocity ?? 0) > 450) {
            Navigator.of(context).pop();
          } else if (_panelMode == 1 &&
              _lyricsFullscreen &&
              (d.primaryVelocity ?? 0) > 450) {
            setState(() => _lyricsFullscreen = false);
          }
        },
        child: _NowPlayingBackdrop(
          style: playerBgStyle,
          track: track,
          baseAccent: baseAccent,
          isDark: isDark,
          child: SafeArea(
            top: _panelMode != 0,
            child: Column(
              children: [
                if (_panelMode == 2)
                  Expanded(
                    child: _QueuePanelView(
                      isDark: isDark,
                      ink: ink,
                      sub: sub,
                      onCollapse: () => setState(() => _panelMode = 0),
                    ),
                  )
                else if (_panelMode == 1)
                  Expanded(
                    child: _LyricsPanelView(
                      scrollController: _lyricsScrollCtrl,
                      track: track,
                      fullscreen: _lyricsFullscreen,
                      isDark: isDark,
                      ink: ink,
                      sub: sub,
                      onToggleFullscreen: () {
                        final nextFs = !_lyricsFullscreen;
                        setState(() => _lyricsFullscreen = nextFs);
                        final hideBar = ref
                            .read(settingsProvider)
                            .lyricsHideStatusBarFullscreen;
                        if (hideBar) {
                          SystemChrome.setEnabledSystemUIMode(
                            nextFs
                                ? SystemUiMode.immersiveSticky
                                : SystemUiMode.edgeToEdge,
                          );
                        }
                      },
                      onOpenOptions: () => _showLyricsOptionsSheet(
                        context,
                        track,
                        ref.read(playerProvider),
                      ),
                      onOpenAudioOutput: () => _showAudioOutputSheet(context),
                      onOpenAudioQuality: () => _showAudioQualitySheet(context),
                      onShareQuote: (quote) => _showShareSongCardModal(
                        context,
                        track,
                        quotedLyric: quote,
                      ),
                    ),
                  )
                else
                  Expanded(
                    child: _buildMainPlayerPanel(
                      context,
                      track: track,
                      playingContext: playingContext,
                      baseAccent: baseAccent,
                      isLiked: isLiked,
                      isDark: isDark,
                      ink: ink,
                      sub: sub,
                    ),
                  ),
                if (!(_panelMode == 1 && _lyricsFullscreen))
                  _buildBottomDock(
                    context,
                    track: track,
                    sleepActive: sleepActive,
                    isDark: isDark,
                    ink: ink,
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildMainPlayerPanel(
    BuildContext context, {
    required MusicItem track,
    required String playingContext,
    required Color baseAccent,
    required bool isLiked,
    required bool isDark,
    required Color ink,
    required Color sub,
  }) {
    final topPad = MediaQuery.of(context).padding.top;
    final isPlaying = ref.watch(playerProvider.select((s) => s.isPlaying));
    final contextLabel = playingContext.isNotEmpty
        ? playingContext
        : track.title;

    return Column(
      children: [
        // True Edge-to-Edge Full-Bleed Artwork OR Synced 16:9 Video Companion OR Vinyl Stage
        Expanded(
          child: RepaintBoundary(
            child: Stack(
              fit: StackFit.expand,
              children: [
                AnimatedSwitcher(
                  duration: const Duration(milliseconds: 300),
                  switchInCurve: Curves.easeOutCubic,
                  switchOutCurve: Curves.easeInCubic,
                  child: _videoMode
                      ? Container(
                          key: ValueKey('video_${track.id}_${_overrideVideoId ?? _matchedVideoId ?? track.id}'),
                          padding: EdgeInsets.only(top: topPad + 64, bottom: 44),
                          alignment: Alignment.center,
                          child: AspectRatio(
                            aspectRatio: 16 / 9,
                            child: Stack(
                              fit: StackFit.expand,
                              children: [
                                ColoredBox(
                                  color: Colors.black,
                                  child: _videoController != null
                                      ? WebViewWidget(controller: _videoController!)
                                      : const Center(
                                          child: CupertinoActivityIndicator(
                                            color: Colors.white,
                                          ),
                                        ),
                                ),
                                if (!_videoReady)
                                  Positioned(
                                    left: 12,
                                    top: 10,
                                    child: GestureDetector(
                                      onTap: () => unawaited(
                                        _ensureVideoController(
                                          track,
                                          forceReload: true,
                                        ),
                                      ),
                                      child: Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 9,
                                          vertical: 4,
                                        ),
                                        decoration: BoxDecoration(
                                          color: Colors.black.withAlpha(148),
                                          borderRadius: BorderRadius.circular(999),
                                          border: Border.all(
                                            color: Colors.white.withAlpha(36),
                                            width: 0.7,
                                          ),
                                        ),
                                        child: Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            const CupertinoActivityIndicator(
                                              radius: 6,
                                              color: Colors.white,
                                            ),
                                            const SizedBox(width: 6),
                                            Text(
                                              _videoStatusText,
                                              style: const TextStyle(
                                                fontSize: 11,
                                                color: Colors.white,
                                                fontWeight: FontWeight.w600,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ),
                                GestureDetector(
                                  behavior: HitTestBehavior.translucent,
                                  onTap: () => ref
                                      .read(playerProvider.notifier)
                                      .togglePlayPause(),
                                  onLongPress: () => _showSelectMusicVideoSheet(
                                    context,
                                    track,
                                  ),
                                ),
                                Positioned(
                                  right: 10,
                                  bottom: 10,
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      GestureDetector(
                                        onTap: () {
                                          final next = !_videoBoxFitCover;
                                          setState(() => _videoBoxFitCover = next);
                                          unawaited(
                                            _videoController
                                                    ?.runJavaScript(
                                                      'if (window.archysSetFit) window.archysSetFit(${next ? 'true' : 'false'});',
                                                    )
                                                    .catchError((_) {}) ??
                                                Future<void>.value(),
                                          );
                                        },
                                        child: Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 9,
                                            vertical: 5,
                                          ),
                                          decoration: BoxDecoration(
                                            color: Colors.black.withAlpha(148),
                                            borderRadius: BorderRadius.circular(999),
                                            border: Border.all(
                                              color: Colors.white.withAlpha(42),
                                              width: 0.7,
                                            ),
                                          ),
                                          child: Text(
                                            _videoBoxFitCover ? 'Isi' : 'Pas',
                                            style: const TextStyle(
                                              fontSize: 11,
                                              color: Colors.white,
                                              fontWeight: FontWeight.w600,
                                            ),
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 6),
                                      GestureDetector(
                                        onTap: () => _showSelectMusicVideoSheet(
                                          context,
                                          track,
                                        ),
                                        child: Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 9,
                                            vertical: 5,
                                          ),
                                          decoration: BoxDecoration(
                                            color: Colors.black.withAlpha(148),
                                            borderRadius: BorderRadius.circular(999),
                                            border: Border.all(
                                              color: Colors.white.withAlpha(42),
                                              width: 0.7,
                                            ),
                                          ),
                                          child: const Row(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              Icon(
                                                CupertinoIcons.film,
                                                size: 12,
                                                color: Colors.white,
                                              ),
                                              SizedBox(width: 4),
                                              Text(
                                                'MV',
                                                style: TextStyle(
                                                  fontSize: 11,
                                                  color: Colors.white,
                                                  fontWeight: FontWeight.w600,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        )
                      : _vinylMode
                          ? Container(
                              key: const ValueKey('vinyl_stage'),
                              alignment: Alignment.center,
                              padding: EdgeInsets.fromLTRB(0, topPad + 54, 0, 26),
                              child: LayoutBuilder(
                                builder: (ctx, c) {
                                  final maxDim = math.min(
                                    c.maxWidth * 0.72,
                                    c.maxHeight - 54,
                                  );
                                  final discSize = maxDim.clamp(140.0, 268.0);
                                  return Column(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      SpinningVinylDisc(
                                        artworkUrl: track.bestThumbUrl(size: 700),
                                        size: discSize,
                                        isPlaying: isPlaying,
                                        accentColor: baseAccent,
                                        showTonearm: true,
                                        onTap: () => ref
                                            .read(playerProvider.notifier)
                                            .togglePlayPause(),
                                      ),
                                      const SizedBox(height: 12),
                                      HarmonicSpectrumBars(
                                        isPlaying: isPlaying,
                                        color: AppColors.readableAccent(
                                          baseAccent,
                                          Theme.of(context).brightness,
                                        ),
                                        barCount: 22,
                                        height: 24,
                                      ),
                                    ],
                                  );
                                },
                              ),
                            )
                          : LayoutBuilder(
                              key: const ValueKey('cover_stage'),
                              builder: (ctx, c) {
                                final screenSz = MediaQuery.sizeOf(ctx);
                                final w = c.maxWidth.isFinite && c.maxWidth > 0
                                    ? c.maxWidth
                                    : screenSz.width;
                                final h = c.maxHeight.isFinite && c.maxHeight > 0
                                    ? c.maxHeight
                                    : screenSz.height * 0.5;
                                return ShaderMask(
                                  blendMode: BlendMode.dstIn,
                                  shaderCallback: (rect) => const LinearGradient(
                                    begin: Alignment.topCenter,
                                    end: Alignment.bottomCenter,
                                    colors: [
                                      Colors.white,
                                      Colors.white,
                                      Colors.transparent,
                                    ],
                                    stops: [0.0, 0.74, 1.0],
                                  ).createShader(rect),
                                  child: ArtworkImage(
                                    url: track.bestThumbUrl(size: 900),
                                    width: w,
                                    height: h,
                                    size: w,
                                    radius: 0,
                                    fit: BoxFit.cover,
                                    preserveFull: false,
                                  ),
                                );
                              },
                            ),
                ),

                // Subtle Top Scrim & Overlaid "Sedang diputar / Title" matching screenshot 18-46-24-58
                Positioned(
                  top: 0,
                  left: 0,
                  right: 0,
                  child: IgnorePointer(
                    child: Container(
                      padding: EdgeInsets.fromLTRB(20, topPad + 8, 20, 28),
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [
                            Colors.black.withAlpha(115),
                            Colors.black.withAlpha(45),
                            Colors.transparent,
                          ],
                          stops: const [0.0, 0.58, 1.0],
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            'Sedang diputar',
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                              color: Colors.white.withAlpha(230),
                              shadows: [
                                Shadow(
                                  color: Colors.black.withAlpha(90),
                                  blurRadius: 8,
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 1),
                          Text(
                            contextLabel,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: GoogleFonts.inter(
                              fontSize: 21.5,
                              fontWeight: FontWeight.w800,
                              fontStyle: FontStyle.italic,
                              letterSpacing: -0.5,
                              color: Colors.white,
                              shadows: [
                                Shadow(
                                  color: Colors.black.withAlpha(110),
                                  blurRadius: 10,
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),

                // Centered [Audio | Video] crystal glass switcher pill
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 10,
                  child: Center(
                    child: Container(
                      padding: const EdgeInsets.all(3),
                      decoration: BoxDecoration(
                        color: isDark
                            ? const Color(0xFF0A0D16).withAlpha(115)
                            : const Color(0xFFC8CCD0).withAlpha(170),
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(
                          color: isDark
                              ? Colors.white.withAlpha(48)
                              : Colors.white.withAlpha(165),
                          width: 0.85,
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withAlpha(isDark ? 65 : 16),
                            blurRadius: 14,
                            offset: const Offset(0, 4),
                          ),
                        ],
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          _audioVideoSegment(
                            label: 'Audio',
                            selected: !_videoMode,
                            isDark: isDark,
                            onTap: () {
                              if (_videoMode) {
                                HapticFeedback.selectionClick();
                                _pauseHiddenVideoWebView();
                                setState(() => _videoMode = false);
                              }
                            },
                          ),
                          _audioVideoSegment(
                            label: 'Video',
                            selected: _videoMode,
                            isDark: isDark,
                            onTap: () {
                              if (!_videoMode) {
                                HapticFeedback.selectionClick();
                                setState(() {
                                  _videoMode = true;
                                  _vinylMode = false;
                                });
                                unawaited(_ensureVideoController(track));
                                WidgetsBinding.instance.addPostFrameCallback((_) {
                                  _syncVideoToAudio(forceSeek: true);
                                });
                              }
                            },
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),

        // Lower Control Deck (isolated ticking sub-widgets)
        Padding(
          padding: const EdgeInsets.fromLTRB(22, 4, 22, 6),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        MarqueeText(
                          text: track.title,
                          style: TextStyle(
                            fontSize: 22,
                            fontWeight: FontWeight.w800,
                            letterSpacing: -0.5,
                            color: ink,
                          ),
                        ),
                        const SizedBox(height: 2),
                        GestureDetector(
                          onTap: () {
                            if (track.artists.isNotEmpty &&
                                track.artists.first.id != null) {
                              Navigator.of(context).push(
                                MaterialPageRoute<void>(
                                  builder: (_) => ArtistScreen(
                                    artistId: track.artists.first.id!,
                                  ),
                                ),
                              );
                            }
                          },
                          child: Text(
                            track.artistDisplay,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 15.5,
                              fontWeight: FontWeight.w500,
                              color: sub,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  _FrostedRoundAction(
                    icon: isLiked
                        ? CupertinoIcons.heart_fill
                        : CupertinoIcons.heart,
                    color: isLiked ? AppColors.iosPink : ink,
                    onTap: () =>
                        ref.read(libraryProvider.notifier).toggleLike(track),
                  ),
                  const SizedBox(width: 8),
                  _FrostedRoundAction(
                    icon: CupertinoIcons.ellipsis_vertical,
                    color: ink,
                    onTap: () => _showFullNowPlayingOptions(context, track),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              _PlayerPlaybackErrorBanner(ink: ink, sub: sub),
              if (ref.watch(settingsProvider.select((s) => s.lyricsMiniOnPlayer)))
                _PlayerLyricSnippetPreview(
                  ink: ink,
                  sub: sub,
                  onTap: () => setState(() => _panelMode = 1),
                ),
              if (_momentsTrackId == track.id && _momentBookmarks.isNotEmpty) ...[
                const SizedBox(height: 6),
                SizedBox(
                  height: 28,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    itemCount: _momentBookmarks.length + 1,
                    separatorBuilder: (_, __) => const SizedBox(width: 6),
                    itemBuilder: (_, idx) {
                      if (idx == _momentBookmarks.length) {
                        return GestureDetector(
                          onTap: () => _showMomentsSheet(context, track),
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10),
                            decoration: BoxDecoration(
                              color: isDark
                                  ? Colors.white.withAlpha(16)
                                  : Colors.black.withAlpha(12),
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(CupertinoIcons.bookmark, size: 12, color: sub),
                                const SizedBox(width: 4),
                                Text(
                                  'Kelola',
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                    color: sub,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        );
                      }
                      final m = _momentBookmarks[idx];
                      return GestureDetector(
                        onTap: () {
                          HapticFeedback.selectionClick();
                          ref
                              .read(playerProvider.notifier)
                              .seek(Duration(milliseconds: m.ms));
                        },
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10),
                          decoration: BoxDecoration(
                            color: AppColors.horizonBlue.withAlpha(isDark ? 44 : 26),
                            borderRadius: BorderRadius.circular(999),
                            border: Border.all(
                              color: AppColors.horizonBlue.withAlpha(80),
                              width: 0.7,
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(
                                CupertinoIcons.bookmark_fill,
                                size: 11,
                                color: AppColors.horizonBlue,
                              ),
                              const SizedBox(width: 4),
                              Text(
                                '${m.label} · ${_formatPlayerDuration(Duration(milliseconds: m.ms))}',
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                  color: ink,
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ],
              const SizedBox(height: 6),
              _PlayerSeekBarDeck(
                ink: ink,
                sub: sub,
                onOpenAudioQuality: () => _showAudioQualitySheet(context),
              ),
              const SizedBox(height: 6),
              _PlayerTransportButtons(ink: ink, sub: sub),
              const SizedBox(height: 2),
              _PlayerVolumeDeck(
                ink: ink,
                sub: sub,
                onOpenAudioOutput: () => _showAudioOutputSheet(context),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildBottomDock(
    BuildContext context, {
    required MusicItem track,
    required bool sleepActive,
    required bool isDark,
    required Color ink,
  }) {
    final pillBg =
        isDark ? Colors.white.withAlpha(30) : Colors.black.withAlpha(20);
    return Padding(
      padding: const EdgeInsets.fromLTRB(26, 4, 26, 10),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          _dockBtn(
            icon: CupertinoIcons.quote_bubble,
            active: _panelMode == 1,
            pillBg: pillBg,
            ink: ink,
            onTap: _toggleLyricsPanel,
          ),
          _dockBtn(
            icon: CupertinoIcons.list_bullet,
            active: _panelMode == 2,
            pillBg: pillBg,
            ink: ink,
            onTap: _toggleQueuePanel,
          ),
          _dockBtn(
            icon: CupertinoIcons.share,
            active: false,
            pillBg: pillBg,
            ink: ink,
            onTap: () => _showShareLinkSheet(context, track),
          ),
          _dockBtn(
            icon: sleepActive ? CupertinoIcons.moon_fill : CupertinoIcons.moon,
            active: sleepActive,
            pillBg: pillBg,
            ink: ink,
            onTap: () => _showSleepTimerDialog(context),
          ),
        ],
      ),
    );
  }

  Widget _dockBtn({
    required IconData icon,
    required bool active,
    required Color pillBg,
    required Color ink,
    required VoidCallback onTap,
  }) {
    return LiquidGlassTap(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        curve: Curves.easeOutCubic,
        padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 8),
        decoration: BoxDecoration(
          color: active ? pillBg : Colors.transparent,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Icon(icon, color: ink, size: 22),
      ),
    );
  }

  void _showShareLinkSheet(BuildContext context, MusicItem track) {
    final url = 'https://music.youtube.com/watch?v=${track.id}';
    final ink = AppColors.inkOf(context);
    final sub = AppColors.subOf(context);
    final pill = AppColors.pillOf(context);

    showLiquidGlassSheet<void>(
      context: context,
      builder: (ctx) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 6, 20, 22),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                TextButton(
                  onPressed: () => Navigator.pop(ctx),
                  child: const Text('Batalkan'),
                ),
                Expanded(
                  child: Text(
                    'Bagikan tautan',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                      color: ink,
                    ),
                  ),
                ),
                TextButton(
                  onPressed: () {
                    Navigator.pop(ctx);
                    Share.share(
                        '${track.title} — ${track.artistDisplay}\n$url');
                  },
                  child: const Text('Lainnya'),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
              decoration: BoxDecoration(
                color: pill,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Text(
                url,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: GoogleFonts.jetBrainsMono(fontSize: 13, color: sub),
              ),
            ),
            const SizedBox(height: 14),
            SizedBox(
              width: double.infinity,
              height: 48,
              child: FilledButton(
                onPressed: () {
                  Clipboard.setData(ClipboardData(text: url));
                  Navigator.pop(ctx);
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('Tautan disalin ke papan klip'),
                    ),
                  );
                },
                child: const Text('Salin'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _showAudioQualitySheet(BuildContext context) {
    final ink = AppColors.inkOf(context);
    final sub = AppColors.subOf(context);
    final border = AppColors.borderOf(context);
    unawaited(ref.read(playerProvider.notifier).refreshAudioOutputInfo());
    showLiquidGlassSheet<void>(
      context: context,
      builder: (ctx) => Consumer(
        builder: (ctx, modalRef, _) {
          final pState = modalRef.watch(playerProvider);
          final st = modalRef.watch(settingsProvider);
          final bitrate = pState.bitrateKbps ?? 136;
          final sr = ((pState.sampleRateHz ?? 48000) / 1000)
              .toStringAsFixed((pState.sampleRateHz ?? 48000) % 1000 == 0 ? 0 : 1);
          final isLossy = !pState.isLossless;
          final wifiLabel = switch (st.audioQuality) {
            AudioQuality.hires => 'Tertinggi',
            AudioQuality.high => 'Tinggi',
            AudioQuality.medium => 'Sedang',
            AudioQuality.low => 'Hemat',
          };

          Widget row(String label, String value, {String? note}) {
            return Padding(
              padding: const EdgeInsets.symmetric(vertical: 11),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          label,
                          style: TextStyle(fontSize: 15, color: sub),
                        ),
                        if (note != null) ...[
                          const SizedBox(height: 2),
                          Text(
                            note,
                            style: TextStyle(
                              fontSize: 12,
                              color: sub.withAlpha(180),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  Text(
                    value,
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: ink,
                    ),
                  ),
                ],
              ),
            );
          }

          return SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(22, 8, 22, 26),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Kualitas audio',
                  style: TextStyle(
                    fontSize: 21,
                    fontWeight: FontWeight.w800,
                    color: ink,
                  ),
                ),
                const SizedBox(height: 10),
                row('Format', pState.audioCodecLabel),
                Divider(height: 1, color: border),
                row(
                  'Laju bit',
                  '$bitrate kbps',
                  note: 'Rata-rata dari ukuran file',
                ),
                Divider(height: 1, color: border),
                row('Laju sampel', '$sr kHz'),
                Divider(height: 1, color: border),
                row('Saluran', 'Stereo (2 ch)'),
                Divider(height: 1, color: border),
                row('Kompresi', isLossy ? 'Lossy' : 'Lossless'),
                Divider(height: 1, color: border),
                row(
                  'Sumber',
                  pState.currentTrack?.isLocalFile == true
                      ? 'File Perangkat'
                      : 'YouTube Music',
                ),
                Divider(height: 1, color: border),
                row('Kualitas di Wi-Fi', wifiLabel),
                Divider(height: 1, color: border),
                row('Keluaran', pState.outputDeviceName),
                const SizedBox(height: 10),
                Text(
                  'Kualitas tertinggi dari sumber ini.',
                  style: TextStyle(fontSize: 13, color: sub),
                ),
                const SizedBox(height: 14),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    onPressed: () {
                      Navigator.pop(ctx);
                      _showAudioOutputSheet(context);
                    },
                    icon: const Icon(CupertinoIcons.speaker_2_fill, size: 17),
                    label: const Text('Perangkat Keluaran & USB DAC'),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  void _showAudioOutputSheet(BuildContext context) {
    final ink = AppColors.inkOf(context);
    final sub = AppColors.subOf(context);
    unawaited(ref.read(playerProvider.notifier).refreshAudioOutputInfo());
    showLiquidGlassSheet<void>(
      context: context,
      builder: (ctx) => Consumer(
        builder: (ctx, modalRef, _) {
          final pState = modalRef.watch(playerProvider);
          final settings = modalRef.watch(settingsProvider);
          return FutureBuilder<AudioOutputSnapshot>(
            future: modalRef.read(devicePermissionsProvider.notifier).getAudioOutputInfo(),
            builder: (_, snap) {
              final output = snap.data;
              final devices = output?.devices ?? const <AudioOutputDevice>[];
              final usbConnected = output?.usbDacConnected ?? pState.usbDacConnected;
              final activeName = output?.activeDeviceName ?? pState.outputDeviceName;
              final sampleRate = output?.maxSampleRateHz ?? 48000;
              final bitDepth = output?.maxBitDepth ?? 16;

              return Padding(
                padding: const EdgeInsets.fromLTRB(20, 6, 20, 24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Center(
                      child: Text(
                        'Output & Arsitektur Audio',
                        style: TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w800,
                          color: ink,
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: AppColors.pillOf(ctx),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            usbConnected
                                ? CupertinoIcons.waveform_path_ecg
                                : CupertinoIcons.speaker_2_fill,
                            color: usbConnected ? AppColors.iosGreen : AppColors.horizonBlue,
                            size: 20,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  activeName,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontWeight: FontWeight.w700,
                                    color: ink,
                                  ),
                                ),
                                Text(
                                  'Codec: ${pState.audioCodecLabel}'
                                  '${pState.bitDepth != null ? ' · ${pState.bitDepth}-bit' : ' · $bitDepth-bit'}'
                                  ' · ${(pState.sampleRateHz ?? sampleRate) ~/ 1000} kHz'
                                  '${pState.bitrateKbps != null ? ' (${pState.bitrateKbps} kbps)' : ''}',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(fontSize: 12, color: sub),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (devices.isNotEmpty) ...[
                      const SizedBox(height: 10),
                      for (final dev in devices.take(4))
                        ListTile(
                          dense: true,
                          contentPadding: EdgeInsets.zero,
                          leading: Icon(
                            dev.isUsbDac
                                ? Icons.usb_rounded
                                : (dev.kind.contains('Bluetooth')
                                    ? Icons.bluetooth_audio_rounded
                                    : Icons.speaker_rounded),
                            color: dev.name == activeName ? AppColors.horizonBlue : ink,
                          ),
                          title: Text(
                            dev.name,
                            style: TextStyle(fontWeight: FontWeight.w600, color: ink),
                          ),
                          subtitle: Text(
                            '${dev.kind} · maks ${(dev.maxSampleRateHz / 1000).toStringAsFixed(1)} kHz / ${dev.maxBitDepth}-bit',
                            style: TextStyle(fontSize: 12, color: sub),
                          ),
                          trailing: dev.name == activeName
                              ? const Icon(Icons.check_circle_rounded, color: AppColors.horizonBlue, size: 19)
                              : null,
                        ),
                    ],
                    const Divider(height: 14),
                    SwitchListTile.adaptive(
                      contentPadding: EdgeInsets.zero,
                      title: Text(
                        'Bit-Perfect USB DAC',
                        style: TextStyle(fontWeight: FontWeight.w700, color: ink),
                      ),
                      subtitle: Text(
                        usbConnected
                            ? (output?.bitPerfectSupported == true
                                ? 'Bypass mixer Android untuk output PCM/Lossless langsung ke DAC'
                                : 'USB DAC terdeteksi · mode langsung aktif bila didukung DAC')
                            : 'Colok USB DAC untuk mengaktifkan jalur Bit-Perfect',
                        style: TextStyle(fontSize: 12, color: sub),
                      ),
                      value: settings.bitPerfectUsbDac,
                      onChanged: (v) async {
                        await modalRef
                            .read(playerProvider.notifier)
                            .setBitPerfectUsbDac(v);
                      },
                    ),
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: Icon(CupertinoIcons.slider_horizontal_3, color: ink),
                      title: Text(
                        'Ekualiser, Preamp & DSP 5-Band',
                        style: TextStyle(fontWeight: FontWeight.w700, color: ink),
                      ),
                      subtitle: Text(
                        settings.eqEnabled
                            ? '${settings.eqPreset} aktif'
                            : 'Atur frekuensi, bass boost & spatializer',
                        style: TextStyle(fontSize: 12, color: sub),
                      ),
                      trailing: Icon(CupertinoIcons.chevron_forward, size: 16, color: sub),
                      onTap: () {
                        Navigator.pop(ctx);
                        Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => const EqualizerScreen(),
                          ),
                        );
                      },
                    ),
                  ],
                ),
              );
            },
          );
        },
      ),
    );
  }


  Future<void> _showSelectMusicVideoSheet(
    BuildContext context,
    MusicItem track,
  ) async {
    void Function()? refreshModal;
    if (_mvCandidates.length <= 1 && !_loadingMvCandidates) {
      _loadingMvCandidates = true;
      unawaited(
        ref
            .read(apiClientProvider)
            .searchMusicVideos(track.title, track.artistDisplay)
            .then((items) {
          if (!mounted) return;
          final merged = <MusicItem>[];
          final seen = <String>{};
          for (final existing in _mvCandidates) {
            if (seen.add(existing.id)) merged.add(existing);
          }
          for (final item in items) {
            if (seen.add(item.id)) merged.add(item);
          }
          setState(() {
            _mvCandidates = merged;
            _loadingMvCandidates = false;
          });
          refreshModal?.call();
        }).catchError((_) {
          if (!mounted) return;
          setState(() => _loadingMvCandidates = false);
          refreshModal?.call();
        }),
      );
    }

    final ink = AppColors.inkOf(context);
    final sub = AppColors.subOf(context);
    final searchCtrl = TextEditingController();

    await showLiquidGlassSheet<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) {
          refreshModal = () {
            if (ctx.mounted) setModalState(() {});
          };
          final maxH = MediaQuery.of(ctx).size.height * 0.72;
          return SizedBox(
            height: maxH,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(18, 6, 18, 18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Pilih Video Musik',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                            color: ink,
                          ),
                        ),
                      ),
                      if (_overrideVideoId != null)
                        TextButton(
                          onPressed: () {
                            Navigator.pop(ctx);
                            setState(() {
                              _overrideVideoId = null;
                              _overrideVideoTitle = null;
                            });
                            unawaited(
                              _ensureVideoController(track, forceReload: true),
                            );
                          },
                          child: const Text('Bawaan'),
                        ),
                    ],
                  ),
                  Text(
                    'Video yang dipilih tetap sinkron otomatis dengan audio yang diputar.',
                    style: TextStyle(fontSize: 12.5, color: sub),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: searchCtrl,
                          style: TextStyle(fontSize: 14, color: ink),
                          decoration: InputDecoration(
                            hintText: 'Cari video / MV / live version...',
                            hintStyle: TextStyle(color: sub, fontSize: 13.5),
                            isDense: true,
                            filled: true,
                            fillColor: AppColors.pillOf(ctx),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                              borderSide: BorderSide.none,
                            ),
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 10,
                            ),
                          ),
                          onSubmitted: (q) async {
                            final query = q.trim();
                            if (query.isEmpty) return;
                            setModalState(() => _loadingMvCandidates = true);
                            final items = await ref
                                .read(apiClientProvider)
                                .searchMusicVideos(query, '')
                                .catchError((_) => <MusicItem>[]);
                            if (!ctx.mounted) return;
                            setModalState(() {
                              _mvCandidates = items;
                              _loadingMvCandidates = false;
                            });
                          },
                        ),
                      ),
                      const SizedBox(width: 8),
                      IconButton.filled(
                        onPressed: () async {
                          final q = searchCtrl.text.trim();
                          setModalState(() => _loadingMvCandidates = true);
                          final items = await ref
                              .read(apiClientProvider)
                              .searchMusicVideos(
                                q.isEmpty ? track.title : q,
                                q.isEmpty ? track.artistDisplay : '',
                              )
                              .catchError((_) => <MusicItem>[]);
                          if (!ctx.mounted) return;
                          setModalState(() {
                            _mvCandidates = items;
                            _loadingMvCandidates = false;
                          });
                        },
                        icon: const Icon(CupertinoIcons.search, size: 18),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Expanded(
                    child: _loadingMvCandidates
                        ? const Center(
                            child: CupertinoActivityIndicator(radius: 13),
                          )
                        : _mvCandidates.isEmpty
                            ? Center(
                                child: Text(
                                  'Ketik judul MV atau tekan cari di atas',
                                  style: TextStyle(color: sub),
                                ),
                              )
                            : ListView.separated(
                                itemCount: _mvCandidates.length,
                                separatorBuilder: (_, __) =>
                                    const SizedBox(height: 6),
                                itemBuilder: (_, i) {
                                  final mv = _mvCandidates[i];
                                  final curActiveVid = _overrideVideoId ??
                                      (_matchedVideoTrackId == track.id
                                          ? _matchedVideoId
                                          : null) ??
                                      track.id;
                                  final active = curActiveVid == mv.id;
                                  return ListTile(
                                    contentPadding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                      vertical: 2,
                                    ),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(14),
                                    ),
                                    tileColor: active
                                        ? AppColors.horizonBlue.withAlpha(32)
                                        : AppColors.pillOf(ctx),
                                    leading: ClipRRect(
                                      borderRadius: BorderRadius.circular(8),
                                      child: ArtworkImage(
                                        url: mv.bestThumbUrl(size: 200),
                                        width: 68,
                                        height: 44,
                                        size: 68,
                                        radius: 8,
                                      ),
                                    ),
                                    title: Text(
                                      mv.title,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontWeight: FontWeight.w700,
                                        fontSize: 13.5,
                                        color: ink,
                                      ),
                                    ),
                                    subtitle: Text(
                                      '${mv.artistDisplay}${mv.duration != null ? ' • ${mv.duration}' : ''}',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(fontSize: 12, color: sub),
                                    ),
                                    trailing: active
                                        ? const Icon(
                                            Icons.check_circle_rounded,
                                            color: AppColors.horizonBlue,
                                          )
                                        : Icon(
                                            CupertinoIcons.play_circle,
                                            color: sub,
                                          ),
                                    onTap: () {
                                      HapticFeedback.selectionClick();
                                      Navigator.pop(ctx);
                                      setState(() {
                                        _overrideVideoId = mv.id;
                                        _overrideVideoTitle = mv.title;
                                      });
                                      unawaited(
                                        _ensureVideoController(
                                          track,
                                          forceReload: true,
                                        ),
                                      );
                                    },
                                  );
                                },
                              ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    ).whenComplete(searchCtrl.dispose);
  }

  void _showVideoSyncSheet(BuildContext context, MusicItem track) {
    final activeVid = _overrideVideoId ??
        (_matchedVideoTrackId == track.id ? _matchedVideoId : null) ??
        track.id;
    final ink = AppColors.inkOf(context);
    final sub = AppColors.subOf(context);
    var tempOffset = _videoSyncOffsetSec;

    showLiquidGlassSheet<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) => Padding(
          padding: const EdgeInsets.fromLTRB(20, 6, 20, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Sinkronisasi Video & Audio',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                        color: ink,
                      ),
                    ),
                  ),
                  TextButton(
                    onPressed: () {
                      setModalState(() => tempOffset = 0.0);
                      unawaited(_saveVideoSyncOffset(track.id, activeVid, 0.0));
                    },
                    child: const Text('Reset 0s'),
                  ),
                ],
              ),
              Text(
                'Cocokkan waktu video jika kamu memakai video musik yang intro-nya lebih panjang atau lebih cepat dari lagu.',
                style: TextStyle(fontSize: 12.5, color: sub),
              ),
              const SizedBox(height: 14),
              Center(
                child: Text(
                  '${tempOffset >= 0 ? '+' : ''}${tempOffset.toStringAsFixed(1)} detik',
                  style: GoogleFonts.jetBrainsMono(
                    fontSize: 22,
                    fontWeight: FontWeight.w800,
                    color: AppColors.horizonBlue,
                  ),
                ),
              ),
              LiquidGlassRangeSlider(
                value: tempOffset.clamp(-30.0, 30.0),
                min: -30.0,
                max: 30.0,
                activeColor: AppColors.horizonBlue,
                onChanged: (v) {
                  setModalState(() => tempOffset = v);
                  unawaited(_saveVideoSyncOffset(track.id, activeVid, v));
                },
              ),
              const SizedBox(height: 8),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  for (final delta in [-5.0, -1.0, -0.5, 0.5, 1.0, 5.0])
                    ActionChip(
                      label: Text(
                        '${delta >= 0 ? '+' : ''}${delta.toStringAsFixed(delta % 1 == 0 ? 0 : 1)}s',
                        style: const TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      onPressed: () {
                        final next = (tempOffset + delta).clamp(-30.0, 30.0);
                        setModalState(() => tempOffset = next);
                        unawaited(
                          _saveVideoSyncOffset(track.id, activeVid, next),
                        );
                      },
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showMomentsSheet(BuildContext context, MusicItem track) {
    final ink = AppColors.inkOf(context);
    final sub = AppColors.subOf(context);
    final labelCtrl = TextEditingController();

    showLiquidGlassSheet<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) {
          final pos = ref.read(playerProvider).position;
          return Padding(
            padding: const EdgeInsets.fromLTRB(20, 6, 20, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Penanda Momen Lagu',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    color: ink,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Tandai bagian favorit (${_formatPlayerDuration(pos)}) untuk lompat instan kapan saja.',
                  style: TextStyle(fontSize: 12.5, color: sub),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: labelCtrl,
                        style: TextStyle(color: ink, fontSize: 14),
                        decoration: InputDecoration(
                          hintText: 'Label momen (cth: Reff, Solo, Drop)...',
                          hintStyle: TextStyle(color: sub, fontSize: 13),
                          isDense: true,
                          filled: true,
                          fillColor: AppColors.pillOf(ctx),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: BorderSide.none,
                          ),
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 11,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    FilledButton.icon(
                      icon: const Icon(CupertinoIcons.bookmark_fill, size: 16),
                      label: const Text('Tandai'),
                      onPressed: () async {
                        final curMs = ref.read(playerProvider).position.inMilliseconds;
                        final text = labelCtrl.text.trim();
                        final label = text.isEmpty
                            ? 'Momen ${_momentBookmarks.length + 1}'
                            : text;
                        final next = [
                          ..._momentBookmarks.where(
                            (m) => (m.ms - curMs).abs() > 800,
                          ),
                          (ms: curMs, label: label),
                        ];
                        labelCtrl.clear();
                        await _saveTrackMoments(track.id, next);
                        if (ctx.mounted) setModalState(() {});
                      },
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                if (_momentBookmarks.isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    child: Center(
                      child: Text(
                        'Belum ada momen yang ditandai di lagu ini.',
                        style: TextStyle(color: sub, fontSize: 13),
                      ),
                    ),
                  )
                else
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxHeight: 240),
                    child: ListView.separated(
                      shrinkWrap: true,
                      itemCount: _momentBookmarks.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 6),
                      itemBuilder: (_, idx) {
                        final m = _momentBookmarks[idx];
                        return ListTile(
                          dense: true,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                          tileColor: AppColors.pillOf(ctx),
                          leading: const Icon(
                            CupertinoIcons.bookmark_fill,
                            color: AppColors.horizonBlue,
                            size: 18,
                          ),
                          title: Text(
                            m.label,
                            style: TextStyle(
                              fontWeight: FontWeight.w700,
                              color: ink,
                            ),
                          ),
                          subtitle: Text(
                            _formatPlayerDuration(Duration(milliseconds: m.ms)),
                            style: GoogleFonts.jetBrainsMono(
                              fontSize: 11.5,
                              color: sub,
                            ),
                          ),
                          trailing: IconButton(
                            icon: Icon(
                              CupertinoIcons.trash,
                              size: 17,
                              color: sub,
                            ),
                            onPressed: () async {
                              final next = _momentBookmarks
                                  .where((item) => item.ms != m.ms)
                                  .toList();
                              await _saveTrackMoments(track.id, next);
                              if (ctx.mounted) setModalState(() {});
                            },
                          ),
                          onTap: () {
                            Navigator.pop(ctx);
                            ref
                                .read(playerProvider.notifier)
                                .seek(Duration(milliseconds: m.ms));
                          },
                        );
                      },
                    ),
                  ),
              ],
            ),
          );
        },
      ),
    ).whenComplete(labelCtrl.dispose);
  }

  Widget _audioVideoSegment({
    required String label,
    required bool selected,
    required bool isDark,
    required VoidCallback onTap,
  }) {
    final activeBg = isDark
        ? Colors.white.withAlpha(235)
        : Colors.white;
    const activeText = Colors.black;
    final inactiveText =
        isDark ? Colors.white.withAlpha(220) : const Color(0xFF1F2329);
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 7),
        decoration: BoxDecoration(
          color: selected ? activeBg : Colors.transparent,
          borderRadius: BorderRadius.circular(999),
          boxShadow: selected
              ? [
                  BoxShadow(
                    color: Colors.black.withAlpha(18),
                    blurRadius: 6,
                    offset: const Offset(0, 2),
                  ),
                ]
              : null,
        ),
        child: Text(
          label,
          style: TextStyle(
            color: selected ? activeText : inactiveText,
            fontSize: 13,
            fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
          ),
        ),
      ),
    );
  }

  void _showSleepTimerDialog(BuildContext context) {
    final settings = ref.read(settingsProvider);
    final player = ref.read(playerProvider);
    final track = player.currentTrack;
    var minutes =
        (player.sleepTimerRemaining?.inMinutes ?? settings.defaultSleepMinutes)
            .clamp(5, 120);
    var alarmMinutes = _musicAlarmMinutes ?? 30;
    var showAlarmSection = _musicAlarmMinutes != null;
    final isDark = AppColors.isDark(context);
    final ink = AppColors.inkOf(context);
    final sub = AppColors.subOf(context);
    final border = AppColors.borderOf(context);

    showDialog<void>(
      context: context,
      barrierColor: Colors.black.withAlpha(isDark ? 150 : 95),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) => Dialog(
          backgroundColor: Colors.transparent,
          surfaceTintColor: Colors.transparent,
          insetPadding: const EdgeInsets.symmetric(horizontal: 26),
          child: LiquidGlassSurface(
            borderRadius: BorderRadius.circular(28),
            blurSigma: 28,
            chromaticAccent: const Color(0xFFF59E0B),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(22, 22, 22, 18),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          'Timer tidur',
                          style: TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.w800,
                            color: ink,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          '$minutes menit',
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w500,
                            color: ink.withAlpha(210),
                          ),
                        ),
                        const SizedBox(height: 14),
                        LiquidGlassRangeSlider(
                          min: 5,
                          max: 120,
                          value: minutes.toDouble(),
                          activeColor: isDark ? Colors.white : const Color(0xFF111315),
                          onChanged: (v) =>
                              setModalState(() => minutes = v.round()),
                        ),
                        const SizedBox(height: 16),
                        SizedBox(
                          width: 210,
                          child: FilledButton(
                            style: FilledButton.styleFrom(
                              backgroundColor: isDark
                                  ? Colors.white
                                  : const Color(0xFF111315),
                              foregroundColor:
                                  isDark ? Colors.black : Colors.white,
                              shape: const StadiumBorder(),
                              padding: const EdgeInsets.symmetric(vertical: 13),
                            ),
                            onPressed: () {
                              ref
                                  .read(settingsProvider.notifier)
                                  .setDefaultSleepMinutes(minutes);
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text('$minutes menit dijadikan bawaan'),
                                ),
                              );
                            },
                            child: const Text(
                              'Jadikan bawaan',
                              style: TextStyle(
                                fontSize: 14.5,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 10),
                        SizedBox(
                          width: 150,
                          child: OutlinedButton(
                            style: OutlinedButton.styleFrom(
                              foregroundColor: ink,
                              side: BorderSide(color: border),
                              shape: const StadiumBorder(),
                              padding: const EdgeInsets.symmetric(vertical: 12),
                            ),
                            onPressed: () {
                              ref
                                  .read(playerProvider.notifier)
                                  .setSleepAfterTrack(true);
                              ref.read(dynamicIslandEventProvider.notifier).show(
                                    const DynamicIslandEvent(
                                      icon: Icons.bedtime_rounded,
                                      title: 'Berhenti di Akhir Lagu',
                                      accent: Color(0xFFF59E0B),
                                    ),
                                  );
                              Navigator.pop(ctx);
                            },
                            child: const Text(
                              'Akhir lagu',
                              style: TextStyle(
                                fontSize: 14.5,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ),
                        ),
                        if (track != null) ...[
                          const SizedBox(height: 8),
                          TextButton.icon(
                            onPressed: () => setModalState(
                              () => showAlarmSection = !showAlarmSection,
                            ),
                            icon: Icon(
                              CupertinoIcons.alarm,
                              size: 15,
                              color: sub,
                            ),
                            label: Text(
                              _musicAlarmMinutes != null
                                  ? 'Alarm aktif (${_musicAlarmMinutes}m)'
                                  : (showAlarmSection ? 'Tutup Alarm Musik' : 'Alarm Musik'),
                              style: TextStyle(fontSize: 12.5, color: sub),
                            ),
                          ),
                          if (showAlarmSection) ...[
                            Wrap(
                              spacing: 6,
                              runSpacing: 6,
                              alignment: WrapAlignment.center,
                              children: [
                                for (final m in const [15, 30, 60, 120])
                                  ChoiceChip(
                                    label: Text('${m}m'),
                                    selected: alarmMinutes == m,
                                    onSelected: (_) =>
                                        setModalState(() => alarmMinutes = m),
                                  ),
                                FilledButton.tonal(
                                  onPressed: () {
                                    _scheduleMusicAlarm(alarmMinutes, track);
                                    ref.read(dynamicIslandEventProvider.notifier).show(
                                          DynamicIslandEvent(
                                            icon: CupertinoIcons.alarm_fill,
                                            title: 'Alarm Musik $alarmMinutes menit',
                                            subtitle: track.title,
                                            accent: AppColors.iosBlue,
                                          ),
                                        );
                                    Navigator.pop(ctx);
                                  },
                                  child: const Text('Setel Alarm'),
                                ),
                              ],
                            ),
                          ],
                        ],
                      ],
                    ),
                  ),
                  Divider(height: 1, thickness: 0.7, color: border),
                  InkWell(
                    onTap: () {
                      ref
                          .read(playerProvider.notifier)
                          .setSleepTimer(Duration(minutes: minutes));
                      ref.read(dynamicIslandEventProvider.notifier).show(
                            DynamicIslandEvent(
                              icon: Icons.bedtime_rounded,
                              title: 'Timer Tidur $minutes menit',
                              accent: const Color(0xFFF59E0B),
                            ),
                          );
                      Navigator.pop(ctx);
                    },
                    child: SizedBox(
                      width: double.infinity,
                      height: 48,
                      child: Center(
                        child: Text(
                          'Oke',
                          style: TextStyle(
                            fontSize: 15.5,
                            fontWeight: FontWeight.w700,
                            color: ink,
                          ),
                        ),
                      ),
                    ),
                  ),
                  Divider(height: 1, thickness: 0.7, color: border),
                  InkWell(
                    onTap: () {
                      ref.read(playerProvider.notifier).setSleepTimer(null);
                      _cancelMusicAlarm();
                      ref.read(dynamicIslandEventProvider.notifier).show(
                            const DynamicIslandEvent(
                              icon: Icons.bedtime_off_rounded,
                              title: 'Timer Tidur Dimatikan',
                              accent: Color(0xFFF59E0B),
                            ),
                          );
                      Navigator.pop(ctx);
                    },
                    child: SizedBox(
                      width: double.infinity,
                      height: 48,
                      child: Center(
                        child: Text(
                          'Atur ulang',
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w500,
                            color: ink,
                          ),
                        ),
                      ),
                    ),
                  ),
                  Divider(height: 1, thickness: 0.7, color: border),
                  InkWell(
                    onTap: () => Navigator.pop(ctx),
                    child: SizedBox(
                      width: double.infinity,
                      height: 48,
                      child: Center(
                        child: Text(
                          'Batal',
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w500,
                            color: sub,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  void _showLyricsOptionsSheet(
    BuildContext context,
    MusicItem track,
    PlayerState player,
  ) {
    final ink = AppColors.inkOf(context);
    final sub = AppColors.subOf(context);
    showLiquidGlassSheet<void>(
      context: context,
      builder: (ctx) => Consumer(
        builder: (ctx, modalRef, _) {
          final st = modalRef.watch(settingsProvider);
          return SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(18, 6, 18, 22),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    _lOptionBtn(
                      context,
                      icon: Icons.edit_outlined,
                      label: 'Ubah lirik',
                      onTap: () {
                        Navigator.pop(ctx);
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text('Menggunakan lirik tersinkronisasi'),
                          ),
                        );
                      },
                    ),
                    const SizedBox(width: 8),
                    _lOptionBtn(
                      context,
                      icon: Icons.refresh_rounded,
                      label: 'Muat ulang\nlirik',
                      onTap: () {
                        Navigator.pop(ctx);
                        ref.read(playerProvider.notifier).refreshLyrics();
                      },
                    ),
                    const SizedBox(width: 8),
                    _lOptionBtn(
                      context,
                      icon: Icons.search_rounded,
                      label: 'Cari lirik',
                      onTap: () {
                        Navigator.pop(ctx);
                        ref.read(playerProvider.notifier).refreshLyrics();
                      },
                    ),
                    const SizedBox(width: 8),
                    _lOptionBtn(
                      context,
                      icon: Icons.copy_rounded,
                      label: 'Salin lirik',
                      onTap: () {
                        final txt =
                            player.lyrics?.lines.map((l) => l.text).join('\n') ??
                                '';
                        if (txt.isNotEmpty) {
                          Clipboard.setData(ClipboardData(text: txt));
                        }
                        Navigator.pop(ctx);
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(content: Text('Lirik disalin')),
                        );
                      },
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                ListTile(
                  leading: Icon(Icons.blur_on_rounded, color: ink),
                  title: Text(
                    'Mode ambient',
                    style: TextStyle(color: ink, fontWeight: FontWeight.w600),
                  ),
                  subtitle: Text(
                    'Tampilan fokus sampul layar penuh',
                    style: TextStyle(color: sub, fontSize: 12),
                  ),
                  trailing: Icon(Icons.chevron_right_rounded, color: sub),
                  onTap: () {
                    Navigator.pop(ctx);
                    Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => const AmbientModeScreen(),
                      ),
                    );
                  },
                ),
                LiquidGlassSwitchTile(
                  title: const Text('Terjemahan lirik AI'),
                  subtitle: const Text('Tampilkan terjemahan bahasa pilihan'),
                  value: st.aiTranslateLyrics,
                  onChanged: (v) async {
                    await modalRef
                        .read(settingsProvider.notifier)
                        .setAiTranslateLyrics(v);
                    if (v) {
                      unawaited(ref.read(playerProvider.notifier).enrichLyrics());
                    }
                  },
                ),
                LiquidGlassSwitchTile(
                  title: const Text('Ikuti posisi agen'),
                  value: st.agentPositionSync,
                  onChanged: (v) => modalRef
                      .read(settingsProvider.notifier)
                      .setAgentPositionSync(v),
                ),
                LiquidGlassSwitchTile(
                  title: const Text('Tampilkan indikator interval'),
                  value: st.showIntervalIndicator,
                  onChanged: (v) => modalRef
                      .read(settingsProvider.notifier)
                      .setShowIntervalIndicator(v),
                ),
                ListTile(
                  title: Text(
                    'Sumber lirik',
                    style: TextStyle(color: ink, fontWeight: FontWeight.w600),
                  ),
                  subtitle: Text(
                    st.lyricsSourceName,
                    style: TextStyle(color: sub),
                  ),
                  trailing: Icon(Icons.chevron_right_rounded, color: sub),
                  onTap: () {
                    final idx = kLyricsSources.indexOf(st.lyricsSourceName);
                    final next =
                        kLyricsSources[(idx + 1) % kLyricsSources.length];
                    modalRef
                        .read(settingsProvider.notifier)
                        .setLyricsSourceName(next);
                  },
                ),
                ListTile(
                  title: Text(
                    'Waktu lirik',
                    style: TextStyle(color: ink, fontWeight: FontWeight.w600),
                  ),
                  subtitle: Text(
                    '${st.lyricsOffsetMs} ms',
                    style: TextStyle(color: sub),
                  ),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(
                        icon: const Icon(Icons.remove_circle_outline_rounded),
                        onPressed: () => modalRef
                            .read(settingsProvider.notifier)
                            .setLyricsOffsetMs(st.lyricsOffsetMs - 250),
                      ),
                      IconButton(
                        icon: const Icon(Icons.add_circle_outline_rounded),
                        onPressed: () => modalRef
                            .read(settingsProvider.notifier)
                            .setLyricsOffsetMs(st.lyricsOffsetMs + 250),
                      ),
                    ],
                  ),
                ),
                LiquidGlassSwitchTile(
                  title: const Text('Romanisasi lirik'),
                  value: st.romanizeLyrics,
                  onChanged: (v) async {
                    await modalRef
                        .read(settingsProvider.notifier)
                        .setRomanizeLyrics(v);
                    if (v) {
                      unawaited(ref.read(playerProvider.notifier).enrichLyrics());
                    }
                  },
                ),
                LiquidGlassSwitchTile(
                  title: const Text('Tampilkan di Lock Screen'),
                  subtitle: const Text(
                    'Buka panel lirik langsung dari notifikasi layar kunci',
                  ),
                  value: st.lockScreenLyricsEnabled,
                  onChanged: (v) async {
                    await modalRef
                        .read(settingsProvider.notifier)
                        .setLockScreenLyricsEnabled(v);
                    if (v &&
                        !modalRef
                            .read(devicePermissionsProvider)
                            .notificationsGranted) {
                      await modalRef
                          .read(devicePermissionsProvider.notifier)
                          .requestNotifications();
                    }
                  },
                ),
                ListTile(
                  leading: Icon(CupertinoIcons.lock_fill, color: ink),
                  title: Text(
                    'Pratinjau Lock Screen',
                    style: TextStyle(color: ink, fontWeight: FontWeight.w600),
                  ),
                  trailing: Icon(Icons.chevron_right_rounded, color: sub),
                  onTap: () {
                    Navigator.pop(ctx);
                    modalRef
                        .read(devicePermissionsProvider.notifier)
                        .openLockScreenPreview();
                  },
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _lOptionBtn(
    BuildContext context, {
    required IconData icon,
    required String label,
    required VoidCallback onTap,
  }) {
    final ink = AppColors.inkOf(context);
    final pill = AppColors.pillOf(context);
    return Expanded(
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
          decoration: BoxDecoration(
            color: pill,
            borderRadius: BorderRadius.circular(14),
          ),
          child: Column(
            children: [
              Icon(icon, size: 20, color: ink),
              const SizedBox(height: 5),
              Text(
                label,
                textAlign: TextAlign.center,
                maxLines: 2,
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: ink,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showFullNowPlayingOptions(BuildContext context, MusicItem track) {
    final isDark = AppColors.isDark(context);
    final ink = AppColors.inkOf(context);
    final sub = AppColors.subOf(context);
    final dividerColor = isDark
        ? Colors.white.withAlpha(26)
        : Colors.black.withAlpha(22);
    final panelBg = isDark
        ? const Color(0xCC22262E)
        : const Color(0xCFE6E8E8);
    final circleBg = isDark
        ? const Color(0xFF343942)
        : Colors.white.withAlpha(245);
    final screenW = MediaQuery.sizeOf(context).width;
    final panelWidth = math.min(screenW * 0.74, 316.0);

    showGeneralDialog<void>(
      context: context,
      barrierDismissible: true,
      barrierLabel: 'Tutup menu',
      barrierColor: Colors.black.withAlpha(isDark ? 105 : 42),
      transitionDuration: const Duration(milliseconds: 240),
      transitionBuilder: (_, anim, __, child) {
        final curved = CurvedAnimation(
          parent: anim,
          curve: Curves.easeOutCubic,
          reverseCurve: Curves.easeInCubic,
        );
        return FadeTransition(
          opacity: curved,
          child: SlideTransition(
            position: Tween<Offset>(
              begin: const Offset(0.14, 0),
              end: Offset.zero,
            ).animate(curved),
            child: child,
          ),
        );
      },
      pageBuilder: (dialogCtx, _, __) => SafeArea(
        child: Align(
          alignment: Alignment.centerRight,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(0, 6, 10, 6),
            child: Material(
              color: Colors.transparent,
              child: Consumer(
                builder: (modalCtx, modalRef, _) {
                  final isLiked = modalRef.watch(
                    libraryProvider.select((s) => s.isLiked(track.id)),
                  );
                  final soundStyle = modalRef.watch(
                    playerProvider.select((s) => s.soundStyle),
                  );
                  final playbackSpeed = modalRef.watch(
                    playerProvider.select((s) => s.playbackSpeed),
                  );
                  final speedStr =
                      '${playbackSpeed.toStringAsFixed(1).replaceAll('.', ',')}×';

                  Widget circleBtn(
                    IconData icon,
                    String label,
                    VoidCallback onTap,
                  ) {
                    return Expanded(
                      child: LiquidGlassTap(
                        onTap: onTap,
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              width: 48,
                              height: 48,
                              decoration: BoxDecoration(
                                color: circleBg,
                                shape: BoxShape.circle,
                                boxShadow: [
                                  BoxShadow(
                                    color: Colors.black.withAlpha(
                                      isDark ? 40 : 12,
                                    ),
                                    blurRadius: 8,
                                    offset: const Offset(0, 2),
                                  ),
                                ],
                              ),
                              child: Icon(icon, size: 21, color: ink),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              label,
                              textAlign: TextAlign.center,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w500,
                                color: sub,
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  }

                  Widget menuRow({
                    required String title,
                    required IconData icon,
                    String? trailingValue,
                    required VoidCallback onTap,
                  }) {
                    return InkWell(
                      onTap: onTap,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 18,
                          vertical: 13.5,
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: Text(
                                title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 15.5,
                                  fontWeight: FontWeight.w400,
                                  color: ink,
                                ),
                              ),
                            ),
                            if (trailingValue != null) ...[
                              Text(
                                trailingValue,
                                style: TextStyle(
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w500,
                                  color: sub,
                                ),
                              ),
                              const SizedBox(width: 10),
                            ],
                            Icon(icon, size: 21, color: ink),
                          ],
                        ),
                      ),
                    );
                  }

                  Widget sectionHeader(String label) {
                    return Padding(
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      child: Center(
                        child: Text(
                          label,
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w500,
                            color: sub,
                          ),
                        ),
                      ),
                    );
                  }

                  return ClipRRect(
                    borderRadius: BorderRadius.circular(26),
                    child: BackdropFilter(
                      filter: ImageFilter.blur(sigmaX: 28, sigmaY: 28),
                      child: Container(
                        width: panelWidth,
                        decoration: BoxDecoration(
                          color: panelBg,
                          borderRadius: BorderRadius.circular(26),
                          border: Border.all(
                            color: Colors.white.withAlpha(isDark ? 36 : 165),
                            width: 0.9,
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withAlpha(isDark ? 90 : 32),
                              blurRadius: 32,
                              offset: const Offset(-4, 10),
                            ),
                          ],
                        ),
                        child: SingleChildScrollView(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Padding(
                                padding: const EdgeInsets.fromLTRB(
                                  14,
                                  12,
                                  8,
                                  12,
                                ),
                                child: Row(
                                  children: [
                                    ArtworkImage(
                                      url: track.bestThumbUrl(size: 160),
                                      size: 40,
                                      radius: 9,
                                    ),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            track.title,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: TextStyle(
                                              fontWeight: FontWeight.w700,
                                              fontSize: 15.5,
                                              color: ink,
                                            ),
                                          ),
                                          Text(
                                            track.artistDisplay,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: TextStyle(
                                              fontSize: 13.5,
                                              color: sub,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    IconButton(
                                      onPressed: () => modalRef
                                          .read(libraryProvider.notifier)
                                          .toggleLike(track),
                                      icon: Icon(
                                        isLiked
                                            ? CupertinoIcons.heart_fill
                                            : CupertinoIcons.heart,
                                        color: isLiked
                                            ? AppColors.iosPink
                                            : ink,
                                        size: 22,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              Divider(
                                height: 1,
                                thickness: 0.7,
                                color: dividerColor,
                              ),
                              Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 14,
                                ),
                                child: Row(
                                  children: [
                                    circleBtn(
                                      Icons.playlist_add_rounded,
                                      'Playlist',
                                      () {
                                        Navigator.pop(dialogCtx);
                                        showTrackPlaylistPicker(
                                          context,
                                          ref,
                                          track,
                                        );
                                      },
                                    ),
                                    circleBtn(
                                      CupertinoIcons.share,
                                      'Bagikan',
                                      () {
                                        Navigator.pop(dialogCtx);
                                        _showShareLinkSheet(context, track);
                                      },
                                    ),
                                    circleBtn(
                                      CupertinoIcons
                                          .antenna_radiowaves_left_right,
                                      'Radio',
                                      () {
                                        Navigator.pop(dialogCtx);
                                        ref
                                            .read(playerProvider.notifier)
                                            .startRadio(track);
                                      },
                                    ),
                                    circleBtn(
                                      CupertinoIcons.timer,
                                      'Timer',
                                      () {
                                        Navigator.pop(dialogCtx);
                                        _showSleepTimerDialog(context);
                                      },
                                    ),
                                  ],
                                ),
                              ),
                              Divider(
                                height: 1,
                                thickness: 0.7,
                                color: dividerColor,
                              ),
                              sectionHeader('Lagu'),
                              menuRow(
                                title: 'Buka album',
                                icon: Icons.album_outlined,
                                onTap: () {
                                  Navigator.pop(dialogCtx);
                                  if (track.album?.id != null) {
                                    Navigator.of(context).push(
                                      MaterialPageRoute<void>(
                                        builder: (_) => AlbumScreen(
                                          albumId: track.album!.id!,
                                        ),
                                      ),
                                    );
                                  } else {
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      const SnackBar(
                                        content: Text(
                                          'Info album tidak tersedia untuk trek ini',
                                        ),
                                      ),
                                    );
                                  }
                                },
                              ),
                              Divider(
                                height: 1,
                                thickness: 0.7,
                                color: dividerColor,
                              ),
                              menuRow(
                                title: 'Buka artis',
                                icon: Icons.person_add_alt_1_outlined,
                                onTap: () {
                                  Navigator.pop(dialogCtx);
                                  if (track.artists.isNotEmpty &&
                                      track.artists.first.id != null) {
                                    Navigator.of(context).push(
                                      MaterialPageRoute<void>(
                                        builder: (_) => ArtistScreen(
                                          artistId: track.artists.first.id!,
                                        ),
                                      ),
                                    );
                                  } else {
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      const SnackBar(
                                        content: Text(
                                          'Info artis tidak tersedia untuk trek ini',
                                        ),
                                      ),
                                    );
                                  }
                                },
                              ),
                              Divider(
                                height: 1,
                                thickness: 0.7,
                                color: dividerColor,
                              ),
                              menuRow(
                                title: 'Salin tautan',
                                icon: CupertinoIcons.link,
                                onTap: () {
                                  Clipboard.setData(
                                    ClipboardData(
                                      text:
                                          'https://music.youtube.com/watch?v=${track.id}',
                                    ),
                                  );
                                  Navigator.pop(dialogCtx);
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    const SnackBar(
                                      content: Text('Tautan disalin'),
                                    ),
                                  );
                                },
                              ),
                              Divider(
                                height: 1,
                                thickness: 0.7,
                                color: dividerColor,
                              ),
                              menuRow(
                                title: 'Dengar bersama',
                                icon: CupertinoIcons.person_2,
                                onTap: () {
                                  Navigator.pop(dialogCtx);
                                  Navigator.of(context).push(
                                    MaterialPageRoute<void>(
                                      builder: (_) =>
                                          const ListenTogetherScreen(),
                                    ),
                                  );
                                },
                              ),
                              Divider(
                                height: 1,
                                thickness: 0.7,
                                color: dividerColor,
                              ),
                              sectionHeader('Suara'),
                              menuRow(
                                title: 'Ekualiser',
                                icon: CupertinoIcons.slider_horizontal_3,
                                onTap: () {
                                  Navigator.pop(dialogCtx);
                                  Navigator.of(context).push(
                                    MaterialPageRoute<void>(
                                      builder: (_) => const EqualizerScreen(),
                                    ),
                                  );
                                },
                              ),
                              Divider(
                                height: 1,
                                thickness: 0.7,
                                color: dividerColor,
                              ),
                              menuRow(
                                title: 'Gaya suara',
                                trailingValue: soundStyle.label,
                                icon: CupertinoIcons.sparkles,
                                onTap: () {
                                  Navigator.pop(dialogCtx);
                                  _showSoundStylesSheet(context);
                                },
                              ),
                              Divider(
                                height: 1,
                                thickness: 0.7,
                                color: dividerColor,
                              ),
                              menuRow(
                                title: 'Tempo dan nada',
                                trailingValue: speedStr,
                                icon: CupertinoIcons.speedometer,
                                onTap: () {
                                  Navigator.pop(dialogCtx);
                                  _showAdvancedTempoPitchSheet(context);
                                },
                              ),
                              Divider(
                                height: 1,
                                thickness: 0.7,
                                color: dividerColor,
                              ),
                              menuRow(
                                title: 'Mode ambient',
                                icon: CupertinoIcons.moon,
                                onTap: () {
                                  Navigator.pop(dialogCtx);
                                  Navigator.of(context).push(
                                    MaterialPageRoute<void>(
                                      builder: (_) => const AmbientModeScreen(),
                                    ),
                                  );
                                },
                              ),
                              Divider(
                                height: 1,
                                thickness: 0.7,
                                color: dividerColor,
                              ),
                              menuRow(
                                title: 'Ekualiser sistem',
                                icon: Icons.tune_rounded,
                                onTap: () {
                                  Navigator.pop(dialogCtx);
                                  Navigator.of(context).push(
                                    MaterialPageRoute<void>(
                                      builder: (_) => const EqualizerScreen(),
                                    ),
                                  );
                                },
                              ),
                              Divider(
                                height: 1,
                                thickness: 0.7,
                                color: dividerColor,
                              ),
                              menuRow(
                                title: 'Tindakan lain',
                                icon: Icons.more_horiz_rounded,
                                onTap: () {
                                  Navigator.pop(dialogCtx);
                                  _showMoreTrackActionsSheet(context, track);
                                },
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
        ),
      ),
    );
  }

  void _showMoreTrackActionsSheet(BuildContext context, MusicItem track) {
    final isDark = AppColors.isDark(context);
    final ink = AppColors.inkOf(context);
    final sub = AppColors.subOf(context);
    final border = AppColors.borderOf(context);
    final library = ref.read(libraryProvider);
    final isLiked = library.isLiked(track.id);
    final isPinned = library.isPinnedSpeedDial(track.id);
    final isDownloaded = library.isDownloaded(track.id);

    Widget actionRow(IconData icon, String label, VoidCallback onTap) {
      return InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 13),
          child: Row(
            children: [
              Icon(icon, size: 20, color: ink),
              const SizedBox(width: 14),
              Expanded(
                child: Text(
                  label,
                  style: TextStyle(
                    fontSize: 15.5,
                    fontWeight: FontWeight.w500,
                    color: ink,
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    }

    showDialog<void>(
      context: context,
      barrierColor: Colors.black.withAlpha(isDark ? 120 : 60),
      builder: (dctx) => SafeArea(
        child: Align(
          alignment: Alignment.topRight,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(48, 24, 14, 24),
            child: Material(
              color: Colors.transparent,
              child: Container(
                width: 268,
                decoration: BoxDecoration(
                  color: isDark
                      ? const Color(0xFF1F2329)
                      : Colors.white.withAlpha(246),
                  borderRadius: BorderRadius.circular(22),
                  border: Border.all(color: border.withAlpha(120), width: 0.7),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withAlpha(55),
                      blurRadius: 28,
                      offset: const Offset(0, 12),
                    ),
                  ],
                ),
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      actionRow(
                        CupertinoIcons.pencil,
                        _vinylMode ? 'Tampilan Sampul' : 'Tampilan Piringan',
                        () {
                          Navigator.pop(dctx);
                          if (_videoMode) _pauseHiddenVideoWebView();
                          setState(() {
                            _videoMode = false;
                            _vinylMode = !_vinylMode;
                          });
                        },
                      ),
                      if (_videoMode) ...[
                        Divider(height: 1, color: border),
                        actionRow(
                          CupertinoIcons.film,
                          (_overrideVideoTitle ??
                                      (_matchedVideoTrackId == track.id
                                          ? _matchedVideoTitle
                                          : null)) !=
                                  null
                              ? 'Video: ${_overrideVideoTitle ?? _matchedVideoTitle!}'
                              : 'Pilih video musik',
                          () {
                            Navigator.pop(dctx);
                            _showSelectMusicVideoSheet(context, track);
                          },
                        ),
                        Divider(height: 1, color: border),
                        actionRow(
                          CupertinoIcons.timer,
                          _videoSyncOffsetSec.abs() < 0.05
                              ? 'Sinkron video (±0s)'
                              : 'Sinkron video (${_videoSyncOffsetSec >= 0 ? '+' : ''}${_videoSyncOffsetSec.toStringAsFixed(1)}s)',
                          () {
                            Navigator.pop(dctx);
                            _showVideoSyncSheet(context, track);
                          },
                        ),
                        Divider(height: 1, color: border),
                        actionRow(
                          _videoBoxFitCover
                              ? CupertinoIcons.arrow_down_right_arrow_up_left
                              : CupertinoIcons.arrow_up_left_arrow_down_right,
                          _videoBoxFitCover
                              ? 'Video: Tampilan Utuh'
                              : 'Video: Layar Penuh',
                          () {
                            Navigator.pop(dctx);
                            final next = !_videoBoxFitCover;
                            setState(() => _videoBoxFitCover = next);
                            unawaited(
                              _videoController
                                      ?.runJavaScript(
                                        'if (window.archysSetFit) window.archysSetFit(${next ? 'true' : 'false'});',
                                      )
                                      .catchError((_) {}) ??
                                  Future<void>.value(),
                            );
                          },
                        ),
                        Divider(height: 1, color: border),
                        actionRow(
                          CupertinoIcons.arrow_clockwise,
                          'Muat ulang video',
                          () {
                            Navigator.pop(dctx);
                            unawaited(
                              _ensureVideoController(track, forceReload: true),
                            );
                          },
                        ),
                      ],
                      Divider(height: 1, color: border),
                      actionRow(
                        CupertinoIcons.music_note_list,
                        'Tambah ke playlist',
                        () {
                          Navigator.pop(dctx);
                          showTrackPlaylistPicker(context, ref, track);
                        },
                      ),
                      Divider(height: 1, color: border),
                      actionRow(CupertinoIcons.share, 'Bagikan', () {
                        Navigator.pop(dctx);
                        _showShareLinkSheet(context, track);
                      }),
                      Divider(height: 1, color: border),
                      actionRow(
                        CupertinoIcons.antenna_radiowaves_left_right,
                        'Mulai radio',
                        () {
                          Navigator.pop(dctx);
                          ref.read(playerProvider.notifier).startRadio(track);
                        },
                      ),
                      Divider(height: 1, color: border),
                      actionRow(
                        CupertinoIcons.play_rectangle,
                        'Putar berikutnya',
                        () {
                          Navigator.pop(dctx);
                          ref.read(playerProvider.notifier).playNextInQueue(track);
                        },
                      ),
                      Divider(height: 1, color: border),
                      actionRow(
                        CupertinoIcons.plus_square_on_square,
                        'Tambah ke antrean',
                        () {
                          Navigator.pop(dctx);
                          ref.read(playerProvider.notifier).addToQueue(track);
                        },
                      ),
                      Divider(height: 1, color: border),
                      actionRow(
                        isPinned ? CupertinoIcons.pin_fill : CupertinoIcons.pin,
                        isPinned ? 'Lepas dari Beranda' : 'Sematkan ke Beranda',
                        () {
                          Navigator.pop(dctx);
                          ref
                              .read(libraryProvider.notifier)
                              .togglePinSpeedDial(track);
                        },
                      ),
                      Divider(height: 1, color: border),
                      actionRow(
                        isLiked
                            ? CupertinoIcons.checkmark_circle
                            : CupertinoIcons.plus_circle,
                        isLiked ? 'Hapus dari Pustaka' : 'Tambah ke Pustaka',
                        () {
                          Navigator.pop(dctx);
                          ref.read(libraryProvider.notifier).toggleLike(track);
                        },
                      ),
                      Divider(height: 1, color: border),
                      actionRow(
                        isDownloaded
                            ? CupertinoIcons.trash
                            : CupertinoIcons.arrow_down_to_line,
                        isDownloaded ? 'Hapus unduhan' : 'Unduh',
                        () async {
                          Navigator.pop(dctx);
                          if (isDownloaded) {
                            await ref
                                .read(libraryProvider.notifier)
                                .removeDownload(track.id);
                          } else {
                            await ref
                                .read(libraryProvider.notifier)
                                .downloadTrack(track);
                          }
                        },
                      ),
                      if (track.artists.isNotEmpty &&
                          track.artists.first.id != null) ...[
                        Divider(height: 1, color: border),
                        actionRow(CupertinoIcons.person, 'Lihat artis', () {
                          Navigator.pop(dctx);
                          Navigator.of(context).push(
                            MaterialPageRoute<void>(
                              builder: (_) =>
                                  ArtistScreen(artistId: track.artists.first.id!),
                            ),
                          );
                        }),
                      ],
                      if (track.album?.id != null) ...[
                        Divider(height: 1, color: border),
                        actionRow(CupertinoIcons.music_albums, 'Lihat album', () {
                          Navigator.pop(dctx);
                          Navigator.of(context).push(
                            MaterialPageRoute<void>(
                              builder: (_) =>
                                  AlbumScreen(albumId: track.album!.id!),
                            ),
                          );
                        }),
                      ],
                      Divider(height: 1, color: border),
                      actionRow(CupertinoIcons.arrow_clockwise, 'Muat ulang', () {
                        Navigator.pop(dctx);
                        ref.read(playerProvider.notifier).refreshLyrics();
                      }),
                      Divider(height: 1, color: border),
                      actionRow(CupertinoIcons.info_circle, 'Rincian', () {
                        Navigator.pop(dctx);
                        _showSongMetadataDialog(context, track);
                      }),
                      Padding(
                        padding: const EdgeInsets.only(bottom: 6),
                        child: TextButton(
                          onPressed: () => Navigator.pop(dctx),
                          child: Text('Tutup', style: TextStyle(color: sub)),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _sheetGridBtn(
    BuildContext context, {
    required Color pill,
    required Color ink,
    required IconData icon,
    required String label,
    required VoidCallback onTap,
  }) {
    return Expanded(
      child: LiquidGlassTap(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 4),
          child: Column(
            children: [
              Icon(icon, size: 25, color: ink),
              const SizedBox(height: 7),
              Text(
                label,
                textAlign: TextAlign.center,
                maxLines: 2,
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w500,
                  height: 1.2,
                  color: ink,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _bentoTile({
    required Color pill,
    required Color ink,
    required IconData icon,
    required String label,
    required VoidCallback onTap,
  }) {
    return Expanded(
      child: LiquidGlassTap(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
          decoration: BoxDecoration(
            color: pill,
            borderRadius: BorderRadius.circular(16),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 21, color: ink),
              const SizedBox(height: 5),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w700,
                  color: ink,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showSoundStylesSheet(BuildContext context) {
    final ink = AppColors.inkOf(context);
    final sub = AppColors.subOf(context);
    showLiquidGlassSheet<void>(
      context: context,
      builder: (ctx) => Consumer(
        builder: (ctx, modalRef, _) {
          final current =
              modalRef.watch(playerProvider.select((s) => s.soundStyle));
          final maxH = MediaQuery.of(ctx).size.height * 0.72;
          return ConstrainedBox(
            constraints: BoxConstraints(maxHeight: maxH),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(18, 6, 18, 18),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Gaya suara',
                    style: TextStyle(
                      fontSize: 19,
                      fontWeight: FontWeight.w800,
                      color: ink,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Ubah nuansa tempo dan nada lagu secara instan',
                    style: TextStyle(fontSize: 13, color: sub),
                  ),
                  const SizedBox(height: 10),
                  Flexible(
                    child: ListView(
                      shrinkWrap: true,
                      children: SoundStylePreset.values
                          .map(
                            (preset) => ListTile(
                              contentPadding: EdgeInsets.zero,
                              title: Text(
                                preset.label,
                                style: TextStyle(
                                  fontWeight: FontWeight.w700,
                                  color: ink,
                                ),
                              ),
                              subtitle: Text(
                                preset.description,
                                style: TextStyle(color: sub, fontSize: 12.5),
                              ),
                              trailing: current == preset
                                  ? const Icon(
                                      Icons.check_circle_rounded,
                                      color: AppColors.iosBlue,
                                    )
                                  : Icon(
                                      Icons.radio_button_unchecked_rounded,
                                      color: sub.withAlpha(110),
                                    ),
                              onTap: () async {
                                HapticFeedback.selectionClick();
                                await modalRef
                                    .read(playerProvider.notifier)
                                    .setSoundStyle(preset);
                                ref.read(dynamicIslandEventProvider.notifier).show(
                                      DynamicIslandEvent(
                                        icon: Icons.speed_rounded,
                                        title: 'Gaya Audio: ${preset.label}',
                                        subtitle: preset.description,
                                        accent: const Color(0xFFEC4899),
                                      ),
                                    );
                              },
                            ),
                          )
                          .toList(),
                    ),
                  ),
                  const SizedBox(height: 10),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton(
                      style: FilledButton.styleFrom(
                        backgroundColor: AppColors.iosBlue,
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                        padding: const EdgeInsets.symmetric(vertical: 13),
                      ),
                      onPressed: () => Navigator.pop(ctx),
                      child: const Text(
                        'Oke',
                        style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  void _showAdvancedTempoPitchSheet(BuildContext context) {
    final ink = AppColors.inkOf(context);
    final sub = AppColors.subOf(context);
    showLiquidGlassSheet<void>(
      context: context,
      builder: (ctx) => Consumer(
        builder: (ctx, modalRef, _) {
          final speed =
              modalRef.watch(playerProvider.select((s) => s.playbackSpeed));
          final pitch = modalRef.watch(playerProvider.select((s) => s.pitch));
          return Padding(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 26),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text(
                      'Lanjutan',
                      style: TextStyle(
                        fontSize: 19,
                        fontWeight: FontWeight.w800,
                        color: ink,
                      ),
                    ),
                    const Spacer(),
                    TextButton(
                      onPressed: () =>
                          modalRef.read(playerProvider.notifier).resetTempoPitch(),
                      child: const Text('Setel ulang'),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Text(
                  'Tempo (${speed.toStringAsFixed(2)}x)',
                  style: TextStyle(fontWeight: FontWeight.w700, color: ink),
                ),
                const SizedBox(height: 6),
                LiquidGlassRangeSlider(
                  min: 0.5,
                  max: 2.0,
                  value: speed,
                  onChanged: (v) => modalRef
                      .read(playerProvider.notifier)
                      .setPlaybackSpeed(v),
                ),
                const SizedBox(height: 12),
                Text(
                  'Nada / Pitch (${pitch.toStringAsFixed(2)}x)',
                  style: TextStyle(fontWeight: FontWeight.w700, color: ink),
                ),
                const SizedBox(height: 6),
                LiquidGlassRangeSlider(
                  min: 0.5,
                  max: 1.5,
                  value: pitch,
                  onChanged: (v) =>
                      modalRef.read(playerProvider.notifier).setPitch(v),
                ),
                const SizedBox(height: 6),
                Text(
                  'Geser ke kiri untuk lebih berat, ke kanan untuk lebih tinggi.',
                  style: TextStyle(fontSize: 12, color: sub),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  void _showSongMetadataDialog(BuildContext context, MusicItem track) {
    showArchysGlassDialog<void>(
      context: context,
      title: const Text('Rincian lagu'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _metaRow('Judul', track.title),
          _metaRow('Artis', track.artistDisplay),
          if (track.album?.name.isNotEmpty == true)
            _metaRow('Album', track.album!.name),
          _metaRow('ID Track', track.id),
          if (track.duration != null) _metaRow('Durasi', track.duration!),
        ],
      ),
      actionsBuilder: (ctx) => [
        FilledButton(
          onPressed: () => Navigator.pop(ctx),
          child: const Text('Tutup'),
        ),
      ],
    );
  }

  Widget _metaRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600),
          ),
          Text(
            value,
            style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700),
          ),
        ],
      ),
    );
  }

  void _showShareSongCardModal(
    BuildContext context,
    MusicItem track, {
    String? quotedLyric,
  }) {
    final accent = ref.read(playerProvider).dynamicColor ?? AppColors.iosBlue;
    final lyrics = ref.read(playerProvider).lyrics;
    final allLines = lyrics?.lines
            .map((l) => l.text.trim())
            .where((t) => t.isNotEmpty && t != '•••')
            .toList() ??
        const <String>[];

    showDialog<void>(
      context: context,
      barrierColor: Colors.black.withAlpha(190),
      builder: (ctx) => _ShareLyricsStudioModal(
        track: track,
        accent: accent,
        initialQuote: quotedLyric,
        lyricLines: allLines,
      ),
    );
  }
}

class _VerticalVolumeBentoBar extends StatelessWidget {
  final double volume;
  final Color ink;
  final Color pill;
  final ValueChanged<double> onChanged;

  const _VerticalVolumeBentoBar({
    required this.volume,
    required this.ink,
    required this.pill,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final pct = (volume.clamp(0.0, 1.0) * 100).round();
    return SizedBox(
      width: 64,
      child: LayoutBuilder(
        builder: (ctx, c) {
          final h = c.maxHeight > 0 ? c.maxHeight : 200.0;
          void updateFromDy(double dy) {
            final next = (1.0 - (dy / h)).clamp(0.0, 1.0);
            onChanged(next);
          }

          return GestureDetector(
            behavior: HitTestBehavior.opaque,
            onVerticalDragStart: (d) => updateFromDy(d.localPosition.dy),
            onVerticalDragUpdate: (d) => updateFromDy(d.localPosition.dy),
            onTapDown: (d) => updateFromDy(d.localPosition.dy),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(20),
              child: Stack(
                fit: StackFit.expand,
                children: [
                  Container(color: pill),
                  Align(
                    alignment: Alignment.bottomCenter,
                    child: FractionallySizedBox(
                      heightFactor: volume.clamp(0.04, 1.0),
                      widthFactor: 1.0,
                      child: Container(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [
                              AppColors.iosBlue.withAlpha(220),
                              AppColors.iosBlue,
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                  Column(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Padding(
                        padding: const EdgeInsets.only(top: 10),
                        child: Text(
                          '$pct%',
                          style: GoogleFonts.jetBrainsMono(
                            fontSize: 11,
                            fontWeight: FontWeight.w800,
                            color: pct > 78 ? Colors.white : ink,
                          ),
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: Icon(
                          volume <= 0.02
                              ? CupertinoIcons.volume_off
                              : CupertinoIcons.volume_up,
                          color: Colors.white,
                          size: 20,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

class _ShareLyricsStudioModal extends StatefulWidget {
  final MusicItem track;
  final Color accent;
  final String? initialQuote;
  final List<String> lyricLines;

  const _ShareLyricsStudioModal({
    required this.track,
    required this.accent,
    this.initialQuote,
    this.lyricLines = const [],
  });

  @override
  State<_ShareLyricsStudioModal> createState() =>
      _ShareLyricsStudioModalState();
}

class _ShareLyricsStudioModalState extends State<_ShareLyricsStudioModal>
    with SingleTickerProviderStateMixin {
  final GlobalKey _captureKey = GlobalKey();
  late final AnimationController _karaokeCtrl;

  String _mode = 'Lirik'; // 'Fokus' | 'Lirik' | 'Kartu pemutar'
  String _ratio = '4:5'; // '1:1' | '4:5' | '9:16' | '16:9'
  String _bgStyle = 'Gradasi'; // 'Kaca' | 'Polos' | 'Buram' | 'Gradasi'
  String _fontFamily = 'Plus Jakarta Sans';
  bool _boldWeight = true;
  bool _centerAlign = false;
  double _startOffsetSec = 0.0;
  bool _animateKaraoke = true;
  bool _exporting = false;
  late List<String> _selectedLines;

  static const _modes = ['Fokus', 'Lirik', 'Kartu pemutar'];
  static const _ratios = ['1:1', '4:5', '9:16', '16:9'];
  static const _bgStyles = ['Kaca', 'Polos', 'Buram', 'Gradasi'];
  static const _fonts = [
    'Plus Jakarta Sans',
    'Inter',
    'Playfair',
    'JetBrains Mono',
  ];

  @override
  void initState() {
    super.initState();
    _karaokeCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 3400),
    )..repeat();

    if (widget.initialQuote != null && widget.initialQuote!.trim().isNotEmpty) {
      final idx = widget.lyricLines.indexWhere(
        (l) => l.toLowerCase() == widget.initialQuote!.trim().toLowerCase(),
      );
      if (idx != -1) {
        _selectedLines = widget.lyricLines
            .skip(idx)
            .take(2)
            .toList();
      } else {
        _selectedLines = [widget.initialQuote!.trim()];
      }
      _mode = 'Lirik';
    } else if (widget.lyricLines.isNotEmpty) {
      _selectedLines = widget.lyricLines.take(2).toList();
      _mode = 'Lirik';
    } else {
      _selectedLines = ['${widget.track.title} — ${widget.track.artistDisplay}'];
      _mode = 'Kartu pemutar';
    }
  }

  @override
  void dispose() {
    _karaokeCtrl.dispose();
    super.dispose();
  }

  double get _aspectRatioValue {
    switch (_ratio) {
      case '1:1':
        return 1.0;
      case '9:16':
        return 9 / 16;
      case '16:9':
        return 16 / 9;
      case '4:5':
      default:
        return 4 / 5;
    }
  }

  TextStyle _quoteTextStyle(Color fg) {
    final weight = _boldWeight ? FontWeight.w800 : FontWeight.w500;
    final baseSize = _mode == 'Fokus' ? 20.0 : 16.5;
    switch (_fontFamily) {
      case 'Playfair':
        return GoogleFonts.playfairDisplay(
          fontSize: baseSize + 1,
          fontWeight: weight,
          height: 1.28,
          color: fg,
        );
      case 'JetBrains Mono':
        return GoogleFonts.jetBrainsMono(
          fontSize: baseSize - 1.5,
          fontWeight: weight,
          height: 1.32,
          color: fg,
        );
      case 'Inter':
        return GoogleFonts.inter(
          fontSize: baseSize,
          fontWeight: weight,
          height: 1.28,
          color: fg,
        );
      case 'Plus Jakarta Sans':
      default:
        return GoogleFonts.plusJakartaSans(
          fontSize: baseSize,
          fontWeight: weight,
          height: 1.28,
          color: fg,
        );
    }
  }

  Future<void> _exportAndShare({bool saveOnly = false}) async {
    if (_exporting) return;
    setState(() => _exporting = true);
    try {
      final boundary = _captureKey.currentContext?.findRenderObject()
          as RenderRepaintBoundary?;
      if (boundary == null) return;
      final img = await boundary.toImage(pixelRatio: 2.5);
      final byteData = await img.toByteData(format: ImageByteFormat.png);
      if (byteData == null) return;
      final dir = await getTemporaryDirectory();
      final outPath =
          '${dir.path}/archys_lirik_${DateTime.now().millisecondsSinceEpoch}.png';
      final file = File(outPath);
      await file.writeAsBytes(byteData.buffer.asUint8List());
      if (saveOnly) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Kartu lirik tersimpan di ${file.path}')),
          );
        }
      } else {
        final quote = _selectedLines.join('\n');
        await Share.shareXFiles(
          [XFile(outPath)],
          text:
              '"$quote"\n\n🎵 ${widget.track.title} — ${widget.track.artistDisplay}',
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Gagal ekspor gambar: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = AppColors.isDark(context);
    final ink = AppColors.inkOf(context);
    final sub = AppColors.subOf(context);
    final pill = AppColors.pillOf(context);
    final quoteText = _selectedLines.join('\n');

    final List<Color> gradColors = switch (_bgStyle) {
      'Polos' => [const Color(0xFF101319), const Color(0xFF07090D)],
      'Kaca' => [
          Color.lerp(const Color(0xFF1E293B), widget.accent, 0.25)!,
          Color.lerp(const Color(0xFF0F172A), widget.accent, 0.14)!,
        ],
      _ => [
          Color.lerp(const Color(0xFF1D283A), widget.accent, 0.56)!,
          Color.lerp(const Color(0xFF0C111B), widget.accent, 0.18)!,
        ],
    };

    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 20),
      child: LiquidGlassSurface(
        borderRadius: BorderRadius.circular(28),
        blurSigma: 26,
        chromaticAccent: widget.accent,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 18),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Text(
                    'Studio Bagikan Lirik',
                    style: TextStyle(
                      fontSize: 17.5,
                      fontWeight: FontWeight.w800,
                      color: ink,
                    ),
                  ),
                  const Spacer(),
                  IconButton(
                    visualDensity: VisualDensity.compact,
                    icon: Icon(CupertinoIcons.xmark_circle_fill, color: sub),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              // Live Card Preview Stage
              Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxHeight: 280),
                  child: AspectRatio(
                    aspectRatio: _aspectRatioValue,
                    child: RepaintBoundary(
                      key: _captureKey,
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(22),
                        child: Stack(
                          fit: StackFit.expand,
                          children: [
                            if (_bgStyle == 'Buram')
                              Positioned.fill(
                                child: ImageFiltered(
                                  imageFilter: ImageFilter.blur(
                                    sigmaX: 18,
                                    sigmaY: 18,
                                    tileMode: TileMode.clamp,
                                  ),
                                  child: FittedBox(
                                    fit: BoxFit.cover,
                                    child: ArtworkImage(
                                      url: widget.track.bestThumbUrl(size: 500),
                                      size: 320,
                                      radius: 0,
                                    ),
                                  ),
                                ),
                              )
                            else
                              DecoratedBox(
                                decoration: BoxDecoration(
                                  gradient: LinearGradient(
                                    begin: Alignment.topLeft,
                                    end: Alignment.bottomRight,
                                    colors: gradColors,
                                  ),
                                ),
                              ),
                            Container(
                              color: Colors.black.withAlpha(
                                _bgStyle == 'Buram' ? 115 : (_bgStyle == 'Kaca' ? 40 : 20),
                              ),
                            ),
                            Padding(
                              padding: const EdgeInsets.all(18),
                              child: Column(
                                crossAxisAlignment: _centerAlign
                                    ? CrossAxisAlignment.center
                                    : CrossAxisAlignment.start,
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                children: [
                                  // Header track info
                                  Row(
                                    mainAxisAlignment: _centerAlign
                                        ? MainAxisAlignment.center
                                        : MainAxisAlignment.start,
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      ArtworkImage(
                                        url: widget.track.bestThumbUrl(size: 200),
                                        size: _mode == 'Kartu pemutar' ? 54 : 38,
                                        radius: 10,
                                        preserveFull: true,
                                      ),
                                      const SizedBox(width: 10),
                                      Flexible(
                                        child: Column(
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            Text(
                                              widget.track.title,
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: const TextStyle(
                                                color: Colors.white,
                                                fontSize: 13.5,
                                                fontWeight: FontWeight.w800,
                                              ),
                                            ),
                                            Text(
                                              widget.track.artistDisplay,
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: const TextStyle(
                                                color: Colors.white70,
                                                fontSize: 11.5,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ],
                                  ),
                                  // Quote body or Player Card bar
                                  if (_mode != 'Kartu pemutar')
                                    Flexible(
                                      child: AnimatedBuilder(
                                        animation: _karaokeCtrl,
                                        builder: (_, __) {
                                          final p = _animateKaraoke
                                              ? _karaokeCtrl.value
                                              : 1.0;
                                          final split = (quoteText.length * p)
                                              .round()
                                              .clamp(0, quoteText.length);
                                          final baseStyle =
                                              _quoteTextStyle(Colors.white);
                                          return RichText(
                                            textAlign: _centerAlign
                                                ? TextAlign.center
                                                : TextAlign.left,
                                            maxLines: 5,
                                            overflow: TextOverflow.ellipsis,
                                            text: TextSpan(
                                              style: baseStyle,
                                              children: [
                                                TextSpan(
                                                  text: quoteText.substring(0, split),
                                                  style: const TextStyle(
                                                    color: Colors.white,
                                                  ),
                                                ),
                                                TextSpan(
                                                  text: quoteText.substring(split),
                                                  style: TextStyle(
                                                    color: Colors.white.withAlpha(118),
                                                  ),
                                                ),
                                              ],
                                            ),
                                          );
                                        },
                                      ),
                                    )
                                  else
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 12,
                                        vertical: 9,
                                      ),
                                      decoration: BoxDecoration(
                                        color: Colors.white.withAlpha(24),
                                        borderRadius: BorderRadius.circular(14),
                                        border: Border.all(
                                          color: Colors.white.withAlpha(55),
                                        ),
                                      ),
                                      child: Row(
                                        children: [
                                          const Icon(
                                            CupertinoIcons.play_fill,
                                            color: Colors.white,
                                            size: 16,
                                          ),
                                          const SizedBox(width: 8),
                                          Expanded(
                                            child: LinearProgressIndicator(
                                              value: 0.42,
                                              backgroundColor: Colors.white24,
                                              color: Colors.white,
                                              minHeight: 3,
                                              borderRadius: BorderRadius.circular(99),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  // Bottom Archys watermark
                                  Row(
                                    mainAxisAlignment: _centerAlign
                                        ? MainAxisAlignment.center
                                        : MainAxisAlignment.spaceBetween,
                                    children: [
                                      Text(
                                        AppConfig.appName,
                                        style: TextStyle(
                                          color: Colors.white.withAlpha(190),
                                          fontSize: 11.5,
                                          fontWeight: FontWeight.w800,
                                        ),
                                      ),
                                      if (_startOffsetSec != 0 && !_centerAlign)
                                        Text(
                                          '${_startOffsetSec > 0 ? '+' : ''}${_startOffsetSec.toStringAsFixed(1)} dtk',
                                          style: TextStyle(
                                            color: Colors.white.withAlpha(145),
                                            fontSize: 10.5,
                                          ),
                                        ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              // Mode selector
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    for (final m in _modes) ...[
                      ChoiceChip(
                        label: Text(m),
                        selected: _mode == m,
                        onSelected: (_) => setState(() => _mode = m),
                      ),
                      const SizedBox(width: 6),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 6),
              // Ratio + Background + Font controls
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    for (final r in _ratios) ...[
                      _miniChip(
                        label: r,
                        selected: _ratio == r,
                        pill: pill,
                        ink: ink,
                        onTap: () => setState(() => _ratio = r),
                      ),
                      const SizedBox(width: 5),
                    ],
                    const SizedBox(width: 6),
                    for (final b in _bgStyles) ...[
                      _miniChip(
                        label: b,
                        selected: _bgStyle == b,
                        pill: pill,
                        ink: ink,
                        onTap: () => setState(() => _bgStyle = b),
                      ),
                      const SizedBox(width: 5),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 8),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    for (final f in _fonts) ...[
                      _miniChip(
                        label: f,
                        selected: _fontFamily == f,
                        pill: pill,
                        ink: ink,
                        onTap: () => setState(() => _fontFamily = f),
                      ),
                      const SizedBox(width: 5),
                    ],
                    const SizedBox(width: 6),
                    _miniChip(
                      label: _boldWeight ? 'Tebal' : 'Normal',
                      selected: _boldWeight,
                      pill: pill,
                      ink: ink,
                      onTap: () => setState(() => _boldWeight = !_boldWeight),
                    ),
                    const SizedBox(width: 5),
                    _miniChip(
                      label: _centerAlign ? 'Tengah' : 'Kiri',
                      selected: _centerAlign,
                      pill: pill,
                      ink: ink,
                      onTap: () => setState(() => _centerAlign = !_centerAlign),
                    ),
                    const SizedBox(width: 5),
                    _miniChip(
                      label: _animateKaraoke ? 'Karaoke' : 'Statis',
                      selected: _animateKaraoke,
                      pill: pill,
                      ink: ink,
                      onTap: () {
                        setState(() {
                          _animateKaraoke = !_animateKaraoke;
                          if (_animateKaraoke) {
                            _karaokeCtrl.repeat();
                          } else {
                            _karaokeCtrl.stop();
                          }
                        });
                      },
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              // Start offset (-0,5 dtk / +0,5 dtk) & Lyric lines picker
              Row(
                children: [
                  Text(
                    'Mulai: ${_startOffsetSec.toStringAsFixed(1)} dtk',
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: sub),
                  ),
                  const SizedBox(width: 8),
                  _miniChip(
                    label: '-0,5 dtk',
                    selected: false,
                    pill: pill,
                    ink: ink,
                    onTap: () => setState(
                      () => _startOffsetSec = (_startOffsetSec - 0.5).clamp(-5.0, 5.0),
                    ),
                  ),
                  const SizedBox(width: 5),
                  _miniChip(
                    label: '+0,5 dtk',
                    selected: false,
                    pill: pill,
                    ink: ink,
                    onTap: () => setState(
                      () => _startOffsetSec = (_startOffsetSec + 0.5).clamp(-5.0, 5.0),
                    ),
                  ),
                ],
              ),
              if (widget.lyricLines.isNotEmpty) ...[
                const SizedBox(height: 8),
                SizedBox(
                  height: 32,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    itemCount: widget.lyricLines.take(18).length,
                    separatorBuilder: (_, __) => const SizedBox(width: 6),
                    itemBuilder: (_, i) {
                      final l = widget.lyricLines[i];
                      final sel = _selectedLines.contains(l);
                      return GestureDetector(
                        onTap: () {
                          setState(() {
                            if (sel && _selectedLines.length > 1) {
                              _selectedLines.remove(l);
                            } else if (!sel) {
                              if (_selectedLines.length >= 3) {
                                _selectedLines.removeAt(0);
                              }
                              _selectedLines.add(l);
                            }
                          });
                        },
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                          decoration: BoxDecoration(
                            color: sel ? AppColors.iosBlue : pill,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Text(
                            l,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              color: sel ? Colors.white : ink,
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ],
              const SizedBox(height: 14),
              // Save & Share Action Buttons
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _exporting
                          ? null
                          : () => _exportAndShare(saveOnly: true),
                      icon: const Icon(CupertinoIcons.arrow_down_to_line, size: 17),
                      label: const Text('Simpan gambar'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: FilledButton.icon(
                      style: FilledButton.styleFrom(
                        backgroundColor: isDark ? Colors.white : AppColors.iosBlue,
                        foregroundColor: isDark ? Colors.black : Colors.white,
                      ),
                      onPressed: _exporting ? null : () => _exportAndShare(),
                      icon: _exporting
                          ? const CupertinoActivityIndicator(radius: 8)
                          : const Icon(CupertinoIcons.share, size: 17),
                      label: const Text('Bagikan'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _miniChip({
    required String label,
    required bool selected,
    required Color pill,
    required Color ink,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: () {
        HapticFeedback.selectionClick();
        onTap();
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: selected ? AppColors.iosBlue : pill,
          borderRadius: BorderRadius.circular(10),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 11.5,
            fontWeight: FontWeight.w700,
            color: selected ? Colors.white : ink,
          ),
        ),
      ),
    );
  }
}

class _NowPlayingBackdrop extends ConsumerStatefulWidget {
  final PlayerBackgroundStyle style;
  final MusicItem track;
  final Color baseAccent;
  final bool isDark;
  final Widget child;

  const _NowPlayingBackdrop({
    required this.style,
    required this.track,
    required this.baseAccent,
    required this.isDark,
    required this.child,
  });

  @override
  ConsumerState<_NowPlayingBackdrop> createState() => _NowPlayingBackdropState();
}

class _NowPlayingBackdropState extends ConsumerState<_NowPlayingBackdrop>
    with SingleTickerProviderStateMixin {
  late final AnimationController _glowCtrl;
  bool _tickerActive = true;

  @override
  void initState() {
    super.initState();
    _glowCtrl = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 5),
    );
  }

  void _syncGlow() {
    final shouldRun =
        widget.style == PlayerBackgroundStyle.glowAnimated && _tickerActive;
    if (shouldRun && !_glowCtrl.isAnimating) {
      _glowCtrl.repeat(reverse: true);
    } else if (!shouldRun && _glowCtrl.isAnimating) {
      _glowCtrl.stop();
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _tickerActive = TickerMode.valuesOf(context).enabled;
    _syncGlow();
  }

  @override
  void didUpdateWidget(covariant _NowPlayingBackdrop oldWidget) {
    super.didUpdateWidget(oldWidget);
    _syncGlow();
  }

  @override
  void dispose() {
    _glowCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final bgTop = widget.isDark
        ? Color.lerp(const Color(0xFF0A0D12), widget.baseAccent, 0.34)!
        : Color.lerp(const Color(0xFFF2F4F8), widget.baseAccent, 0.24)!;
    final bgBottom = widget.isDark
        ? const Color(0xFF000000)
        : Color.lerp(const Color(0xFFF6F7FB), widget.baseAccent, 0.08)!;

    final glassBlurEnabled = ref.watch(
      settingsProvider.select((s) => s.glassBlurEnabled),
    );
    if (widget.style == PlayerBackgroundStyle.blur) {
      final thumb = widget.track.bestThumbUrl(size: 400);
      return Stack(
        fit: StackFit.expand,
        children: [
          DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [bgTop, bgBottom],
              ),
            ),
          ),
          if (thumb != null && glassBlurEnabled)
            Positioned.fill(
              child: ImageFiltered(
                imageFilter: ImageFilter.blur(
                  sigmaX: 24,
                  sigmaY: 24,
                  tileMode: TileMode.clamp,
                ),
                child: Opacity(
                  opacity: widget.isDark ? 0.52 : 0.34,
                  child: ArtworkImage(
                    url: thumb,
                    size: MediaQuery.of(context).size.height,
                    radius: 0,
                  ),
                ),
              ),
            ),
          DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: widget.isDark
                    ? [
                        Color.lerp(
                          const Color(0xFF0E121B),
                          widget.baseAccent,
                          0.26,
                        )!
                            .withAlpha(118),
                        Color.lerp(
                          const Color(0xFF0B0E16),
                          widget.baseAccent,
                          0.18,
                        )!
                            .withAlpha(156),
                      ]
                    : [
                        Colors.white.withAlpha(76),
                        const Color(0xE8F3F5F9),
                      ],
              ),
            ),
          ),
          widget.child,
        ],
      );
    }

    if (widget.style == PlayerBackgroundStyle.liveMesh) {
      final hsl = HSLColor.fromColor(widget.baseAccent);
      final altAccent = hsl
          .withHue((hsl.hue + 145) % 360)
          .withSaturation(0.60)
          .toColor();
      return Stack(
        fit: StackFit.expand,
        children: [
          DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [bgTop, bgBottom],
              ),
            ),
          ),
          Positioned(
            top: -80,
            left: -60,
            width: 300,
            height: 300,
            child: IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(
                    colors: [
                      widget.baseAccent.withAlpha(widget.isDark ? 120 : 88),
                      Colors.transparent,
                    ],
                  ),
                ),
              ),
            ),
          ),
          Positioned(
            bottom: 40,
            right: -60,
            width: 320,
            height: 320,
            child: IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(
                    colors: [
                      altAccent.withAlpha(widget.isDark ? 95 : 70),
                      Colors.transparent,
                    ],
                  ),
                ),
              ),
            ),
          ),
          widget.child,
        ],
      );
    }

    if (widget.style == PlayerBackgroundStyle.glowAnimated) {
      return Stack(
        fit: StackFit.expand,
        children: [
          DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [bgTop, bgBottom],
              ),
            ),
          ),
          AnimatedBuilder(
            animation: _glowCtrl,
            builder: (_, __) {
              final pulse = 0.72 + _glowCtrl.value * 0.45;
              return IgnorePointer(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: RadialGradient(
                      center: const Alignment(0, -0.35),
                      radius: 0.9 * pulse,
                      colors: [
                        widget.baseAccent.withAlpha(
                          ((widget.isDark ? 125 : 85) * pulse).round().clamp(0, 255),
                        ),
                        Colors.transparent,
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
          widget.child,
        ],
      );
    }

    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [bgTop, bgBottom],
        ),
      ),
      child: widget.child,
    );
  }
}

// ---------------------------------------------------------------------------
// ISOLATED TICKING SUB-WIDGETS (prevents 5Hz full-screen rebuild lag)
// ---------------------------------------------------------------------------

class _PlayerSeekBarDeck extends ConsumerStatefulWidget {
  final Color ink;
  final Color sub;
  final VoidCallback? onOpenAudioQuality;

  const _PlayerSeekBarDeck({
    required this.ink,
    required this.sub,
    this.onOpenAudioQuality,
  });

  @override
  ConsumerState<_PlayerSeekBarDeck> createState() => _PlayerSeekBarDeckState();
}

class _PlayerSeekBarDeckState extends ConsumerState<_PlayerSeekBarDeck>
    with SingleTickerProviderStateMixin {
  double? _draggingValue;
  late final AnimationController _waveCtrl;
  bool _tickerActive = true;

  @override
  void initState() {
    super.initState();
    _waveCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1600),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _tickerActive = TickerMode.valuesOf(context).enabled;
  }

  @override
  void dispose() {
    _waveCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final posDur = ref.watch(
      playerProvider.select(
        (s) => (s.position, s.duration, s.isPlaying, s.loopStart, s.loopEnd, s.playbackSpeed),
      ),
    );
    final sliderStyle =
        ref.watch(settingsProvider.select((s) => s.sliderStyle));

    final totalMs = posDur.$2.inMilliseconds.toDouble();
    final safeTotal = totalMs > 0 ? totalMs : 1.0;
    final currentMs = (_draggingValue ?? posDur.$1.inMilliseconds.toDouble())
        .clamp(0.0, safeTotal);
    final fraction = (currentMs / safeTotal).clamp(0.0, 1.0);
    final remainingDur = Duration(
      milliseconds:
          ((totalMs - currentMs).clamp(0.0, double.infinity)).round(),
    );

    final isPlaying = posDur.$3;
    final loopA = posDur.$4;
    final loopB = posDur.$5;
    final speed = posDur.$6;

    final shouldWave =
        sliderStyle == PlayerSliderStyle.squiggly && isPlaying && _tickerActive;
    if (shouldWave && !_waveCtrl.isAnimating) {
      _waveCtrl.repeat();
    } else if (!shouldWave && _waveCtrl.isAnimating) {
      _waveCtrl.stop();
    }

    Widget seekWidget;
    if (sliderStyle == PlayerSliderStyle.wavy ||
        sliderStyle == PlayerSliderStyle.squiggly) {
      seekWidget = SizedBox(
        height: 30,
        child: LayoutBuilder(
          builder: (ctx, c) {
            final maxW = c.maxWidth > 0 ? c.maxWidth : 1.0;
            void handleDx(double dx) {
              final f = (dx / maxW).clamp(0.0, 1.0);
              setState(() => _draggingValue = f * safeTotal);
            }

            return GestureDetector(
              behavior: HitTestBehavior.opaque,
              onHorizontalDragStart: (d) => handleDx(d.localPosition.dx),
              onHorizontalDragUpdate: (d) => handleDx(d.localPosition.dx),
              onHorizontalDragEnd: (_) async {
                final v = _draggingValue;
                setState(() => _draggingValue = null);
                if (v != null) {
                  await ref.read(playerProvider.notifier).seek(
                        Duration(milliseconds: v.round()),
                      );
                }
              },
              onTapDown: (d) async {
                final f = (d.localPosition.dx / maxW).clamp(0.0, 1.0);
                await ref.read(playerProvider.notifier).seek(
                      Duration(milliseconds: (f * safeTotal).round()),
                    );
              },
              child: AnimatedBuilder(
                animation: _waveCtrl,
                builder: (_, __) => CustomPaint(
                  size: Size(maxW, 30),
                  painter: _WaveSeekPainter(
                    progress: fraction,
                    color: widget.ink,
                    trackBg: widget.ink.withAlpha(42),
                    squiggly: sliderStyle == PlayerSliderStyle.squiggly,
                    phase: _waveCtrl.value * math.pi * 2,
                    loopAFraction: loopA != null && totalMs > 0
                        ? (loopA.inMilliseconds / totalMs).clamp(0.0, 1.0)
                        : null,
                    loopBFraction: loopB != null && totalMs > 0
                        ? (loopB.inMilliseconds / totalMs).clamp(0.0, 1.0)
                        : null,
                  ),
                ),
              ),
            );
          },
        ),
      );
    } else {
      final baseH = sliderStyle == PlayerSliderStyle.slim ? 3.5 : 5.5;
      final trackH = _draggingValue != null ? baseH + 2.5 : baseH;
      seekWidget = SizedBox(
        height: 26,
        child: LayoutBuilder(
          builder: (ctx, c) {
            final maxW = c.maxWidth > 0 ? c.maxWidth : 1.0;
            void handleDx(double dx) {
              final f = (dx / maxW).clamp(0.0, 1.0);
              setState(() => _draggingValue = f * safeTotal);
            }

            return GestureDetector(
              behavior: HitTestBehavior.opaque,
              onHorizontalDragStart: (d) => handleDx(d.localPosition.dx),
              onHorizontalDragUpdate: (d) => handleDx(d.localPosition.dx),
              onHorizontalDragEnd: (_) async {
                final v = _draggingValue;
                setState(() => _draggingValue = null);
                if (v != null) {
                  await ref.read(playerProvider.notifier).seek(
                        Duration(milliseconds: v.round()),
                      );
                }
              },
              onTapDown: (d) async {
                final f = (d.localPosition.dx / maxW).clamp(0.0, 1.0);
                await ref.read(playerProvider.notifier).seek(
                      Duration(milliseconds: (f * safeTotal).round()),
                    );
              },
              child: Center(
                child: Stack(
                  clipBehavior: Clip.none,
                  alignment: Alignment.centerLeft,
                  children: [
                    AnimatedContainer(
                      duration: const Duration(milliseconds: 120),
                      height: trackH,
                      width: maxW,
                      decoration: BoxDecoration(
                        color: widget.ink.withAlpha(36),
                        borderRadius: BorderRadius.circular(999),
                      ),
                    ),
                    AnimatedContainer(
                      duration: _draggingValue != null
                          ? Duration.zero
                          : const Duration(milliseconds: 120),
                      height: trackH,
                      width: (maxW * fraction).clamp(0.0, maxW),
                      decoration: BoxDecoration(
                        color: widget.ink.withAlpha(205),
                        borderRadius: BorderRadius.circular(999),
                      ),
                    ),
                    if (loopA != null && totalMs > 0)
                      Positioned(
                        left: (maxW * (loopA.inMilliseconds / totalMs).clamp(0.0, 1.0)) - 2,
                        child: Container(
                          width: 4,
                          height: trackH + 4,
                          decoration: BoxDecoration(
                            color: AppColors.horizonBlue,
                            borderRadius: BorderRadius.circular(2),
                          ),
                        ),
                      ),
                    if (loopB != null && totalMs > 0)
                      Positioned(
                        left: (maxW * (loopB.inMilliseconds / totalMs).clamp(0.0, 1.0)) - 2,
                        child: Container(
                          width: 4,
                          height: trackH + 4,
                          decoration: BoxDecoration(
                            color: AppColors.horizonBlue,
                            borderRadius: BorderRadius.circular(2),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            );
          },
        ),
      );
    }

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        seekWidget,
        const SizedBox(height: 2),
        Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Text(
              _formatPlayerDuration(
                Duration(milliseconds: currentMs.round()),
              ),
              style: GoogleFonts.inter(
                fontSize: 12,
                fontWeight: FontWeight.w500,
                color: widget.sub,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
            const Spacer(),
            if (loopA != null || loopB != null)
              GestureDetector(
                onTap: () => ref.read(playerProvider.notifier).clearABLoop(),
                child: Container(
                  margin: const EdgeInsets.only(right: 6),
                  padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                  decoration: BoxDecoration(
                    color: widget.ink.withAlpha(20),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    loopB != null ? 'Loop A–B ×' : 'Loop A… ×',
                    style: TextStyle(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w700,
                      color: widget.ink,
                    ),
                  ),
                ),
              ),
            if ((speed - 1.0).abs() > 0.02)
              Container(
                margin: const EdgeInsets.only(right: 6),
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                decoration: BoxDecoration(
                  color: widget.ink.withAlpha(18),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  '${speed.toStringAsFixed(2)}×',
                  style: TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w700,
                    color: widget.ink,
                  ),
                ),
              ),
            if (widget.onOpenAudioQuality != null)
              _PlayerAudioSpecStrip(
                ink: widget.ink,
                sub: widget.sub,
                onTap: widget.onOpenAudioQuality!,
              ),
            const Spacer(),
            Text(
              '-${_formatPlayerDuration(remainingDur)}',
              style: GoogleFonts.inter(
                fontSize: 12,
                fontWeight: FontWeight.w500,
                color: widget.sub,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _WaveSeekPainter extends CustomPainter {
  final double progress;
  final Color color;
  final Color trackBg;
  final bool squiggly;
  final double phase;
  final double? loopAFraction;
  final double? loopBFraction;

  const _WaveSeekPainter({
    required this.progress,
    required this.color,
    required this.trackBg,
    required this.squiggly,
    required this.phase,
    this.loopAFraction,
    this.loopBFraction,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final cy = size.height / 2;
    const pad = 6.0;
    final usableW = (size.width - pad * 2).clamp(1.0, size.width);
    final activeX = pad + usableW * progress.clamp(0.0, 1.0);

    final bgPaint = Paint()
      ..color = trackBg
      ..strokeWidth = 3.2
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;
    canvas.drawLine(Offset(activeX, cy), Offset(size.width - pad, cy), bgPaint);

    if (loopAFraction != null) {
      final ax = pad + usableW * loopAFraction!;
      canvas.drawCircle(Offset(ax, cy), 3.2, Paint()..color = AppColors.horizonBlue);
    }
    if (loopBFraction != null) {
      final bx = pad + usableW * loopBFraction!;
      canvas.drawCircle(Offset(bx, cy), 3.2, Paint()..color = AppColors.horizonBlue);
    }

    final activePath = Path();
    const step = 3.0;
    final amp = squiggly ? 3.2 : 2.1;
    final freq = squiggly ? 0.22 : 0.11;
    for (double x = pad; x <= activeX; x += step) {
      final t = (x - pad) * freq + phase;
      final y = cy + math.sin(t) * amp;
      if (x == pad) {
        activePath.moveTo(x, y);
      } else {
        activePath.lineTo(x, y);
      }
    }
    if (activeX > pad) {
      final endY = cy + math.sin((activeX - pad) * freq + phase) * amp;
      activePath.lineTo(activeX, endY);
      canvas.drawPath(
        activePath,
        Paint()
          ..color = color
          ..strokeWidth = 3.2
          ..strokeCap = StrokeCap.round
          ..style = PaintingStyle.stroke,
      );
    }

    canvas.drawCircle(
      Offset(activeX, cy),
      5.5,
      Paint()..color = color,
    );
  }

  @override
  bool shouldRepaint(covariant _WaveSeekPainter oldDelegate) =>
      oldDelegate.progress != progress ||
      oldDelegate.phase != phase ||
      oldDelegate.squiggly != squiggly ||
      oldDelegate.color != color ||
      oldDelegate.loopAFraction != loopAFraction ||
      oldDelegate.loopBFraction != loopBFraction;
}

class _PlayerTransportButtons extends ConsumerWidget {
  final Color ink;
  final Color sub;

  const _PlayerTransportButtons({required this.ink, required this.sub});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final controls = ref.watch(
      playerProvider.select(
        (s) => (s.isPlaying, s.isBuffering, s.shuffle, s.repeat, s.errorMessage),
      ),
    );
    final hasError = controls.$5 != null && controls.$5!.isNotEmpty && !controls.$2;
    final shuffleActive = controls.$3;
    final repeatActive = controls.$4 != RepeatSetting.off;

    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        IconButton(
          icon: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                CupertinoIcons.shuffle,
                size: 21,
                color: shuffleActive ? ink : sub.withAlpha(175),
              ),
              if (shuffleActive)
                Container(
                  margin: const EdgeInsets.only(top: 3),
                  width: 4,
                  height: 4,
                  decoration: BoxDecoration(color: ink, shape: BoxShape.circle),
                ),
            ],
          ),
          onPressed: () => ref.read(playerProvider.notifier).toggleShuffle(),
        ),
        IconButton(
          icon: Icon(CupertinoIcons.backward_fill, size: 32, color: ink),
          onPressed: () => ref.read(playerProvider.notifier).skipPrevious(),
        ),
        LiquidGlassTap(
          onTap: () => ref.read(playerProvider.notifier).togglePlayPause(),
          child: Padding(
            padding: const EdgeInsets.all(8),
            child: (controls.$2 && !controls.$1)
                ? SizedBox(
                    width: 34,
                    height: 34,
                    child: CupertinoActivityIndicator(radius: 14, color: ink),
                  )
                : Icon(
                    hasError
                        ? CupertinoIcons.arrow_clockwise
                        : (controls.$1
                            ? CupertinoIcons.pause_fill
                            : CupertinoIcons.play_fill),
                    color: hasError ? AppColors.iosRed : ink,
                    size: 42,
                  ),
          ),
        ),
        IconButton(
          icon: Icon(CupertinoIcons.forward_fill, size: 32, color: ink),
          onPressed: () => ref.read(playerProvider.notifier).skipNext(),
        ),
        IconButton(
          icon: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                controls.$4 == RepeatSetting.one
                    ? CupertinoIcons.repeat_1
                    : CupertinoIcons.repeat,
                size: 21,
                color: repeatActive ? ink : sub.withAlpha(175),
              ),
              if (repeatActive)
                Container(
                  margin: const EdgeInsets.only(top: 3),
                  width: 4,
                  height: 4,
                  decoration: BoxDecoration(color: ink, shape: BoxShape.circle),
                ),
            ],
          ),
          onPressed: () => ref.read(playerProvider.notifier).cycleRepeat(),
        ),
      ],
    );
  }
}

class _PlayerPlaybackErrorBanner extends ConsumerWidget {
  final Color ink;
  final Color sub;

  const _PlayerPlaybackErrorBanner({required this.ink, required this.sub});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final err = ref.watch(
      playerProvider.select((s) => s.isBuffering ? null : s.errorMessage),
    );
    if (err == null || err.trim().isEmpty) {
      return const SizedBox.shrink();
    }
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: () => ref.read(playerProvider.notifier).togglePlayPause(),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            color: AppColors.iosRed.withAlpha(32),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: AppColors.iosRed.withAlpha(105)),
          ),
          child: Row(
            children: [
              const Icon(
                CupertinoIcons.exclamationmark_triangle_fill,
                size: 16,
                color: AppColors.iosRed,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  err,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: ink,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              const Text(
                'Coba Lagi',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                  color: AppColors.iosRed,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PlayerVolumeDeck extends ConsumerStatefulWidget {
  final Color ink;
  final Color sub;
  final VoidCallback onOpenAudioOutput;

  const _PlayerVolumeDeck({
    required this.ink,
    required this.sub,
    required this.onOpenAudioOutput,
  });

  @override
  ConsumerState<_PlayerVolumeDeck> createState() => _PlayerVolumeDeckState();
}

class _PlayerVolumeDeckState extends ConsumerState<_PlayerVolumeDeck> {
  double? _draggingVol;

  @override
  Widget build(BuildContext context) {
    final watchedVolume = ref.watch(playerProvider.select((s) => s.volume));
    final volume = (_draggingVol ?? watchedVolume).clamp(0.0, 1.0);
    final trackH = _draggingVol != null ? 7.0 : 5.0;

    return Row(
      children: [
        Icon(CupertinoIcons.volume_down, size: 17, color: widget.sub),
        const SizedBox(width: 10),
        Expanded(
          child: SizedBox(
            height: 28,
            child: LayoutBuilder(
              builder: (ctx, c) {
                final maxW = c.maxWidth > 0 ? c.maxWidth : 1.0;
                void updateDx(double dx) {
                  final next = (dx / maxW).clamp(0.0, 1.0);
                  setState(() => _draggingVol = next);
                  ref.read(playerProvider.notifier).setVolume(next);
                }

                return GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onHorizontalDragStart: (d) => updateDx(d.localPosition.dx),
                  onHorizontalDragUpdate: (d) => updateDx(d.localPosition.dx),
                  onHorizontalDragEnd: (_) =>
                      setState(() => _draggingVol = null),
                  onTapDown: (d) {
                    final next = (d.localPosition.dx / maxW).clamp(0.0, 1.0);
                    ref.read(playerProvider.notifier).setVolume(next);
                  },
                  child: Center(
                    child: Stack(
                      alignment: Alignment.centerLeft,
                      children: [
                        AnimatedContainer(
                          duration: const Duration(milliseconds: 120),
                          height: trackH,
                          width: maxW,
                          decoration: BoxDecoration(
                            color: widget.ink.withAlpha(36),
                            borderRadius: BorderRadius.circular(999),
                          ),
                        ),
                        AnimatedContainer(
                          duration: _draggingVol != null
                              ? Duration.zero
                              : const Duration(milliseconds: 120),
                          height: trackH,
                          width: (maxW * volume).clamp(0.0, maxW),
                          decoration: BoxDecoration(
                            color: widget.ink.withAlpha(205),
                            borderRadius: BorderRadius.circular(999),
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
        ),
        const SizedBox(width: 10),
        Icon(CupertinoIcons.volume_up, size: 17, color: widget.sub),
        const SizedBox(width: 6),
        IconButton(
          visualDensity: VisualDensity.compact,
          icon: Icon(CupertinoIcons.bluetooth, size: 19, color: widget.ink),
          tooltip: 'Output audio',
          onPressed: widget.onOpenAudioOutput,
        ),
      ],
    );
  }
}

class _PlayerLyricSnippetPreview extends ConsumerWidget {
  final Color ink;
  final Color sub;
  final VoidCallback onTap;

  const _PlayerLyricSnippetPreview({
    required this.ink,
    required this.sub,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final lyricState = ref.watch(
      playerProvider.select((s) => (s.lyrics, s.loadingLyrics, s.position)),
    );
    final lyricsOffsetMs =
        ref.watch(settingsProvider.select((s) => s.lyricsOffsetMs));
    final lyrics = lyricState.$1;
    final loadingLyrics = lyricState.$2;
    final position = lyricState.$3;

    final activeIdx = _findActiveLyricIndex(lyrics, position, lyricsOffsetMs);
    final activeLine =
        (activeIdx >= 0 && lyrics != null && activeIdx < lyrics.lines.length)
            ? lyrics.lines[activeIdx].text
            : null;
    final activeProgress =
        _lyricLineProgress(lyrics, activeIdx, position, lyricsOffsetMs);

    return GestureDetector(
      onTap: onTap,
      child: SizedBox(
        height: 22,
        child: activeLine != null
            ? _ContrastSweepText(
                text: activeLine,
                progress: activeProgress,
                activeColor: ink,
                inactiveColor: ink.withAlpha(115),
                fontSize: 14.5,
                fontWeight: FontWeight.w600,
                syllableMode: ref.watch(
                  settingsProvider.select((s) => s.syllableLyricsEnabled),
                ),
              )
            : Text(
                loadingLyrics ? 'Memuat lirik...' : 'Ketuk untuk lihat lirik',
                style: TextStyle(
                  fontSize: 13.5,
                  color: sub.withAlpha(180),
                ),
              ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// LYRICS PANEL (Supports normal & fullscreen mode matching screenshot 16-23-10)
// ---------------------------------------------------------------------------

class _LyricsPanelView extends ConsumerStatefulWidget {
  final ScrollController scrollController;
  final MusicItem track;
  final bool fullscreen;
  final bool isDark;
  final Color ink;
  final Color sub;
  final VoidCallback onToggleFullscreen;
  final VoidCallback onOpenOptions;
  final VoidCallback onOpenAudioOutput;
  final VoidCallback onOpenAudioQuality;
  final ValueChanged<String>? onShareQuote;

  const _LyricsPanelView({
    required this.scrollController,
    required this.track,
    required this.fullscreen,
    required this.isDark,
    required this.ink,
    required this.sub,
    required this.onToggleFullscreen,
    required this.onOpenOptions,
    required this.onOpenAudioOutput,
    required this.onOpenAudioQuality,
    this.onShareQuote,
  });

  @override
  ConsumerState<_LyricsPanelView> createState() => _LyricsPanelViewState();
}

class _LyricsPanelViewState extends ConsumerState<_LyricsPanelView> {
  bool _userScrollingLyrics = false;
  int _lastActiveLyricIndex = -1;

  void _syncLyricsScroll(int activeIdx) {
    if (_userScrollingLyrics || activeIdx < 0) return;
    if (activeIdx == _lastActiveLyricIndex) return;
    _lastActiveLyricIndex = activeIdx;
    if (!widget.scrollController.hasClients) return;
    final offsetBias = widget.fullscreen ? 140.0 : 105.0;
    final target = (activeIdx * 68.0 - offsetBias).clamp(
      0.0,
      widget.scrollController.position.maxScrollExtent,
    );
    widget.scrollController.animateTo(
      target,
      duration: const Duration(milliseconds: 360),
      curve: Curves.easeOutCubic,
    );
  }

  @override
  Widget build(BuildContext context) {
    final lyricState = ref.watch(
      playerProvider.select((s) => (s.lyrics, s.loadingLyrics, s.position)),
    );
    final lyricOpts = ref.watch(
      settingsProvider.select(
        (s) => (
          s.lyricsOffsetMs,
          s.romanizeLyrics,
          s.aiTranslateLyrics,
          s.chordsEnabled,
          s.chordMode,
          s.chordTranspose,
          s.chordCapo,
          s.syllableLyricsEnabled,
          s.lyricsFontSize,
          s.lyricsLineSpacing,
          s.lyricsAlignment,
          s.lyricsBlurOtherLines,
          s.lyricsTapToSeek,
          s.lyricsAutoScroll,
        ),
      ),
    );
    final lyricsOffsetMs = lyricOpts.$1;
    final showRoman = lyricOpts.$2;
    final showTranslate = lyricOpts.$3;
    final chordsEnabled = lyricOpts.$4;
    final chordMode = ChordMode.fromString(lyricOpts.$5);
    final chordTranspose = lyricOpts.$6;
    final chordCapo = lyricOpts.$7;
    final syllableMode = lyricOpts.$8;
    final prefFontSize = lyricOpts.$9;
    final prefLineSpacing = lyricOpts.$10;
    final prefAlign = lyricOpts.$11;
    final blurOtherLines = lyricOpts.$12;
    final tapToSeek = lyricOpts.$13;
    final autoScroll = lyricOpts.$14;
    final lyrics = lyricState.$1;
    final loadingLyrics = lyricState.$2;
    final position = lyricState.$3;

    final chordAnalysis = (chordsEnabled && lyrics != null && lyrics.lines.isNotEmpty)
        ? ChordEngine.analyzeTrack(
            widget.track,
            lyrics.lines,
            mode: chordMode,
            transpose: chordTranspose,
            capo: chordCapo,
          )
        : null;

    final activeLyricIdx =
        _findActiveLyricIndex(lyrics, position, lyricsOffsetMs);
    if (autoScroll) {
      WidgetsBinding.instance
          .addPostFrameCallback((_) => _syncLyricsScroll(activeLyricIdx));
    }

    return Column(
      children: [
        if (chordAnalysis != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 6, 24, 4),
            child: GestureDetector(
              onTap: () {
                HapticFeedback.selectionClick();
                showChordSettingsSheet(
                  context,
                  ref,
                  progression: chordAnalysis.progression,
                  baseKey: chordAnalysis.baseKey,
                  accentColor: const Color(0xFF4FD1C5),
                );
              },
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                decoration: BoxDecoration(
                  color: const Color(0xFF14181F).withAlpha(widget.isDark ? 195 : 32),
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(
                    color: (widget.isDark ? Colors.white : Colors.black).withAlpha(46),
                    width: 0.8,
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      CupertinoIcons.guitars,
                      size: 15,
                      color: Color(0xFF5CE1E6),
                    ),
                    const SizedBox(width: 7),
                    Flexible(
                      child: Text(
                        chordAnalysis.summaryLabel,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                          color: widget.ink,
                        ),
                      ),
                    ),
                    const SizedBox(width: 4),
                    Icon(
                      CupertinoIcons.chevron_down,
                      size: 13,
                      color: widget.sub,
                    ),
                  ],
                ),
              ),
            ),
          ),
        Expanded(
          child: Stack(
            children: [
              if (loadingLyrics)
                Center(child: CircularProgressIndicator(color: widget.ink))
              else if (lyrics == null || lyrics.lines.isEmpty)
                Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.lyrics_outlined, size: 46, color: widget.sub),
                      const SizedBox(height: 10),
                      Text(
                        'Lirik tidak tersedia untuk lagu ini',
                        style: TextStyle(color: widget.sub),
                      ),
                      const SizedBox(height: 12),
                      OutlinedButton.icon(
                        onPressed: () =>
                            ref.read(playerProvider.notifier).refreshLyrics(),
                        icon: const Icon(Icons.refresh_rounded, size: 18),
                        label: const Text('Muat ulang lirik'),
                      ),
                    ],
                  ),
                )
              else
                RepaintBoundary(
                  child: NotificationListener<UserScrollNotification>(
                    onNotification: (n) {
                      if (!_userScrollingLyrics) {
                        setState(() => _userScrollingLyrics = true);
                      }
                      return false;
                    },
                    child: ListView.builder(
                      controller: widget.scrollController,
                      padding: EdgeInsets.fromLTRB(
                        30,
                        widget.fullscreen ? 36 : 24,
                        30,
                        48,
                      ),
                        itemCount: lyrics.lines.length,
                        itemBuilder: (_, idx) {
                          final line = lyrics.lines[idx];
                          final isActive =
                              !lyrics.synced || idx == activeLyricIdx;
                          final progress = _lyricLineProgress(
                            lyrics,
                            idx,
                            position,
                            lyricsOffsetMs,
                          );
                          final fontSize = widget.fullscreen
                              ? (prefFontSize + 2.0)
                              : prefFontSize;
                          final textAlign = switch (prefAlign) {
                            'center' => TextAlign.center,
                            'right' => TextAlign.right,
                            _ => TextAlign.left,
                          };
                          final crossAlign = switch (prefAlign) {
                            'center' => CrossAxisAlignment.center,
                            'right' => CrossAxisAlignment.end,
                            _ => CrossAxisAlignment.start,
                          };
                          final placements = (chordAnalysis != null &&
                                  idx < chordAnalysis.lineChords.length)
                              ? chordAnalysis.lineChords[idx]
                              : const <ChordPlacement>[];

                          final Widget rawMainLineWidget;
                          if (placements.isNotEmpty) {
                            final words = line.text
                                .trim()
                                .split(RegExp(r'\s+'))
                                .where((w) => w.isNotEmpty)
                                .toList();
                            final chordMap = <int, ChordPlacement>{
                              for (final p in placements) p.wordIndex: p,
                            };
                            rawMainLineWidget = Wrap(
                              spacing: 6,
                              runSpacing: 6,
                              crossAxisAlignment: WrapCrossAlignment.end,
                              children: [
                                for (var wi = 0; wi < words.length; wi++)
                                  Builder(
                                    builder: (_) {
                                      final cp = chordMap[wi];
                                      final wordFraction =
                                          (wi + 1) / math.max(words.length, 1);
                                      final wordDone = !lyrics.synced ||
                                          (isActive && progress >= wordFraction);
                                      final wordCol = isActive
                                          ? (wordDone
                                              ? widget.ink
                                              : widget.ink.withAlpha(118))
                                          : widget.ink.withAlpha(88);
                                      return Column(
                                        mainAxisSize: MainAxisSize.min,
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          if (cp != null)
                                            GestureDetector(
                                              onTap: () {
                                                HapticFeedback.selectionClick();
                                                showGuitarChordDiagramDialog(
                                                  context,
                                                  chordName: cp.displayChord,
                                                  accentColor: const Color(0xFF4FD1C5),
                                                );
                                              },
                                              child: Container(
                                                margin: const EdgeInsets.only(
                                                  bottom: 3,
                                                ),
                                                padding: EdgeInsets.symmetric(
                                                  horizontal: isActive ? 7 : 2,
                                                  vertical: isActive ? 1.5 : 1,
                                                ),
                                                decoration: isActive
                                                    ? BoxDecoration(
                                                        color: const Color(0xFF4FD1C5)
                                                            .withAlpha(38),
                                                        borderRadius:
                                                            BorderRadius.circular(8),
                                                        border: Border.all(
                                                          color: const Color(0xFF5CE1E6)
                                                              .withAlpha(110),
                                                          width: 0.75,
                                                        ),
                                                      )
                                                    : null,
                                                child: Text(
                                                  cp.displayChord,
                                                  style: GoogleFonts
                                                      .jetBrainsMono(
                                                    fontSize: 12,
                                                    fontWeight: FontWeight.w800,
                                                    color: widget.isDark
                                                        ? const Color(0xFF5CE1E6)
                                                            .withAlpha(isActive ? 255 : 135)
                                                        : AppColors.iosTeal
                                                            .withAlpha(isActive ? 255 : 145),
                                                  ),
                                                ),
                                              ),
                                            )
                                          else
                                            const SizedBox(height: 19),
                                          Text(
                                            words[wi],
                                            style: TextStyle(
                                              fontSize: fontSize - 2,
                                              height: prefLineSpacing,
                                              letterSpacing: -0.4,
                                              fontWeight: isActive
                                                  ? FontWeight.w800
                                                  : FontWeight.w600,
                                              color: wordCol,
                                            ),
                                          ),
                                        ],
                                      );
                                    },
                                  ),
                              ],
                            );
                          } else if (isActive && lyrics.synced) {
                            rawMainLineWidget = _ContrastSweepText(
                              text: line.text,
                              progress: progress,
                              activeColor: widget.ink,
                              inactiveColor: widget.ink.withAlpha(115),
                              fontSize: fontSize + 0.5,
                              fontWeight: FontWeight.w800,
                              textAlign: textAlign,
                              syllableMode: syllableMode,
                            );
                          } else {
                            rawMainLineWidget = Text(
                              line.text,
                              textAlign: textAlign,
                              style: TextStyle(
                                fontSize: fontSize,
                                height: prefLineSpacing,
                                letterSpacing: -0.5,
                                fontWeight: isActive
                                    ? FontWeight.w800
                                    : FontWeight.w600,
                                color: isActive
                                    ? widget.ink
                                    : widget.ink.withAlpha(88),
                              ),
                            );
                          }

                          final Widget mainLineWidget =
                              (!isActive && blurOtherLines)
                                  ? ImageFiltered(
                                      imageFilter: ImageFilter.blur(
                                        sigmaX: 1.5,
                                        sigmaY: 1.5,
                                      ),
                                      child: rawMainLineWidget,
                                    )
                                  : rawMainLineWidget;

                          final hasRoman = showRoman &&
                              line.romanized != null &&
                              line.romanized!.isNotEmpty;
                          final hasTrans = showTranslate &&
                              line.translated != null &&
                              line.translated!.isNotEmpty;

                          return GestureDetector(
                            onTap: (tapToSeek && line.timeMs != null)
                                ? () {
                                    setState(() => _userScrollingLyrics = false);
                                    ref.read(playerProvider.notifier).seek(
                                          Duration(milliseconds: line.timeMs!),
                                        );
                                  }
                                : null,
                            onLongPress: widget.onShareQuote != null
                                ? () {
                                    HapticFeedback.mediumImpact();
                                    widget.onShareQuote!(line.text);
                                  }
                                : null,
                            child: Padding(
                              padding: EdgeInsets.symmetric(
                                vertical: 8 * prefLineSpacing,
                              ),
                              child: Column(
                                crossAxisAlignment: crossAlign,
                                children: [
                                  mainLineWidget,
                                  if (hasRoman) ...[
                                    const SizedBox(height: 3),
                                    Text(
                                      line.romanized!,
                                      textAlign: textAlign,
                                      style: TextStyle(
                                        fontSize: 13.5,
                                        fontStyle: FontStyle.italic,
                                        color: isActive
                                            ? widget.ink.withAlpha(200)
                                            : widget.ink.withAlpha(76),
                                      ),
                                    ),
                                  ],
                                  if (hasTrans) ...[
                                    const SizedBox(height: 2),
                                    Text(
                                      line.translated!,
                                      textAlign: textAlign,
                                      style: TextStyle(
                                        fontSize: 14,
                                        fontWeight: FontWeight.w500,
                                        color: isActive
                                            ? widget.sub
                                            : widget.sub.withAlpha(82),
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                ),
              if (_userScrollingLyrics && lyrics != null && lyrics.synced)
                Positioned(
                  bottom: 12,
                  left: 0,
                  right: 0,
                  child: Center(
                    child: ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.white,
                        foregroundColor: Colors.black,
                        elevation: 6,
                        shape: const StadiumBorder(),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 18,
                          vertical: 10,
                        ),
                      ),
                      onPressed: () {
                        setState(() {
                          _userScrollingLyrics = false;
                          _lastActiveLyricIndex = -1;
                        });
                        _syncLyricsScroll(activeLyricIdx);
                      },
                      icon: const Icon(Icons.sync_rounded, size: 17),
                      label: const Text(
                        'Sinkron ulang',
                        style: TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
        // Compact Track Header + Seek/Volume Deck matching 16-23-07 & 16-23-10
        Padding(
          padding: EdgeInsets.fromLTRB(
            22,
            4,
            22,
            widget.fullscreen ? 16 : 6,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  ArtworkImage(
                    url: widget.track.bestThumbUrl(size: 160),
                    size: 46,
                    radius: 10,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          widget.track.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 16.5,
                            fontWeight: FontWeight.w800,
                            color: widget.ink,
                          ),
                        ),
                        const SizedBox(height: 1),
                        Text(
                          widget.track.artistDisplay,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: 13.5, color: widget.sub),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    icon: Icon(
                      CupertinoIcons.guitars,
                      color: chordsEnabled ? widget.ink : widget.ink.withAlpha(215),
                      size: 21,
                    ),
                    tooltip: chordsEnabled ? 'Sembunyikan chord' : 'Tampilkan chord',
                    onPressed: () {
                      HapticFeedback.selectionClick();
                      ref
                          .read(settingsProvider.notifier)
                          .setChordsEnabled(!chordsEnabled);
                    },
                  ),
                  IconButton(
                    icon: Icon(
                      widget.fullscreen
                          ? Icons.fullscreen_exit_rounded
                          : Icons.fullscreen_rounded,
                      color: widget.ink,
                      size: 24,
                    ),
                    tooltip: widget.fullscreen
                        ? 'Keluar layar penuh'
                        : 'Lirik layar penuh',
                    onPressed: widget.onToggleFullscreen,
                  ),
                  IconButton(
                    icon: Icon(
                      Icons.more_horiz_rounded,
                      color: widget.ink,
                      size: 22,
                    ),
                    tooltip: 'Opsi lirik',
                    onPressed: widget.onOpenOptions,
                  ),
                ],
              ),
              const SizedBox(height: 8),
              _PlayerSeekBarDeck(
                ink: widget.ink,
                sub: widget.sub,
                onOpenAudioQuality: widget.onOpenAudioQuality,
              ),
              if (!widget.fullscreen) ...[
                const SizedBox(height: 6),
                _PlayerTransportButtons(ink: widget.ink, sub: widget.sub),
              ],
              const SizedBox(height: 4),
              _PlayerVolumeDeck(
                ink: widget.ink,
                sub: widget.sub,
                onOpenAudioOutput: widget.onOpenAudioOutput,
              ),
            ],
          ),
        ),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// QUEUE PANEL (Fixed "Antrean" header never truncating like screenshot 16-23-14)
// ---------------------------------------------------------------------------

class _QueuePanelView extends ConsumerWidget {
  final bool isDark;
  final Color ink;
  final Color sub;
  final VoidCallback onCollapse;

  const _QueuePanelView({
    required this.isDark,
    required this.ink,
    required this.sub,
    required this.onCollapse,
  });

  String _formatTotalQueueDuration(List<MusicItem> queue) {
    var total = 0;
    for (final q in queue) {
      total += q.durationSeconds ?? 210;
    }
    return _formatPlayerDuration(Duration(seconds: total));
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(
      playerProvider.select(
        (s) => (
          s.queue,
          s.currentIndex,
          s.queueLocked,
          s.playingContext,
          s.isPlaying,
          s.shuffle,
          s.repeat,
          s.currentTrack,
        ),
      ),
    );
    final queue = state.$1;
    final currentIndex = state.$2;
    final queueLocked = state.$3;
    final playingContext = state.$4;
    final isPlaying = state.$5;
    final shuffle = state.$6;
    final repeat = state.$7;
    final currentTrack = state.$8;

    final circleBg = isDark
        ? Colors.white.withAlpha(24)
        : Colors.black.withAlpha(14);
    final activeCardBg = isDark
        ? Colors.white.withAlpha(22)
        : Colors.black.withAlpha(14);

    return Column(
      children: [
        const SizedBox(height: 6),
        Center(
          child: Container(
            width: 38,
            height: 4,
            decoration: BoxDecoration(
              color: sub.withAlpha(85),
              borderRadius: BorderRadius.circular(99),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(18, 10, 16, 10),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Antrean',
                      style: TextStyle(
                        fontSize: 25,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.4,
                        color: ink,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${queue.length} lagu · ${_formatTotalQueueDuration(queue)}'
                      '${playingContext.isNotEmpty ? ' · $playingContext' : ''}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w500,
                        color: sub,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Material(
                color: queueLocked
                    ? AppColors.iosBlue.withAlpha(32)
                    : circleBg,
                shape: const CircleBorder(),
                child: InkWell(
                  customBorder: const CircleBorder(),
                  onTap: () =>
                      ref.read(playerProvider.notifier).toggleQueueLock(),
                  child: SizedBox(
                    width: 40,
                    height: 40,
                    child: Icon(
                      queueLocked
                          ? Icons.lock_rounded
                          : Icons.lock_open_rounded,
                      color: queueLocked ? AppColors.iosBlue : ink,
                      size: 19,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              PopupMenuButton<String>(
                tooltip: 'Aksi antrean',
                onSelected: (action) async {
                  if (action == 'history') {
                    Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => const HistoryScreen(),
                      ),
                    );
                  } else if (action == 'add_current' && currentTrack != null) {
                    showTrackPlaylistPicker(context, ref, currentTrack);
                  } else if (action == 'save_pl' && queue.isNotEmpty) {
                    final title = currentTrack?.title.isNotEmpty == true
                        ? '${currentTrack!.title} Mix'
                        : 'Antrean ${DateTime.now().hour}:${DateTime.now().minute.toString().padLeft(2, '0')}';
                    final created = await ref
                        .read(libraryProvider.notifier)
                        .createPlaylist(title, initialTracks: queue);
                    if (created != null && context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(
                            'Antrean disimpan ke "${created.name}"',
                          ),
                        ),
                      );
                    }
                  } else if (action == 'clear_upcoming') {
                    ref.read(playerProvider.notifier).clearUpcomingQueue();
                  }
                },
                itemBuilder: (_) => [
                  const PopupMenuItem<String>(
                    value: 'history',
                    child: Text('Riwayat putar'),
                  ),
                  if (currentTrack != null)
                    const PopupMenuItem<String>(
                      value: 'add_current',
                      child: Text('Simpan lagu ke playlist'),
                    ),
                  const PopupMenuItem<String>(
                    value: 'save_pl',
                    child: Text('Simpan antrean jadi playlist'),
                  ),
                  const PopupMenuItem<String>(
                    value: 'clear_upcoming',
                    child: Text('Hapus lagu berikutnya'),
                  ),
                ],
                child: Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: circleBg,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(Icons.more_horiz_rounded, color: ink, size: 20),
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: ReorderableListView.builder(
            buildDefaultDragHandles: false,
            padding: const EdgeInsets.fromLTRB(12, 2, 12, 16),
            itemCount: queue.length,
            onReorder: (oldIndex, newIndex) {
              if (!queueLocked) {
                ref.read(playerProvider.notifier).reorderQueue(oldIndex, newIndex);
              }
            },
            itemBuilder: (_, idx) {
              final item = queue[idx];
              final isCurrent = idx == currentIndex;
              final showNextHeader =
                  idx == currentIndex + 1 || (currentIndex < 0 && idx == 0);
              return Column(
                key: ValueKey('q_${item.id}_$idx'),
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (showNextHeader)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(6, 12, 6, 8),
                      child: Text(
                        'Berikutnya',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                          color: ink,
                        ),
                      ),
                    ),
                  Container(
                    margin: const EdgeInsets.symmetric(vertical: 2),
                    decoration: BoxDecoration(
                      color: isCurrent ? activeCardBg : Colors.transparent,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: ListTile(
                      contentPadding: const EdgeInsets.fromLTRB(10, 4, 8, 4),
                      onTap: () => ref.read(playerProvider.notifier).playTrack(
                            item,
                            queue: queue,
                            contextName: playingContext,
                          ),
                      leading: Stack(
                        alignment: Alignment.center,
                        children: [
                          ArtworkImage(
                            url: item.bestThumbUrl(size: 140),
                            size: 46,
                            radius: 8,
                          ),
                          if (isCurrent)
                            Container(
                              width: 46,
                              height: 46,
                              decoration: BoxDecoration(
                                color: Colors.black.withAlpha(96),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Center(
                                child: AnimatedEqualizer(
                                  color: Colors.white,
                                  isPlaying: isPlaying,
                                  size: 17,
                                ),
                              ),
                            ),
                        ],
                      ),
                      title: Text(
                        item.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          color: ink,
                        ),
                      ),
                      subtitle: Text(
                        isCurrent || item.duration == null
                            ? item.artistDisplay
                            : '${item.artistDisplay} · ${item.duration}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 12.5, color: sub),
                      ),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          IconButton(
                            visualDensity: VisualDensity.compact,
                            icon: Icon(
                              Icons.more_vert_rounded,
                              size: 19,
                              color: sub,
                            ),
                            onPressed: () =>
                                showTrackOptionsSheet(context, ref, item),
                          ),
                          if (!queueLocked)
                            ReorderableDragStartListener(
                              index: idx,
                              child: Padding(
                                padding: const EdgeInsets.all(6),
                                child: Icon(
                                  Icons.drag_handle_rounded,
                                  color: sub,
                                  size: 20,
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                ],
              );
            },
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
          child: Row(
            children: [
              Expanded(
                child: Material(
                  color: shuffle
                      ? ink
                      : (isDark
                          ? Colors.white.withAlpha(20)
                          : Colors.black.withAlpha(14)),
                  borderRadius: BorderRadius.circular(999),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(999),
                    onTap: () =>
                        ref.read(playerProvider.notifier).toggleShuffle(),
                    child: Container(
                      height: 46,
                      alignment: Alignment.center,
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            Icons.shuffle_rounded,
                            size: 19,
                            color: shuffle
                                ? (isDark ? Colors.black : Colors.white)
                                : ink,
                          ),
                          const SizedBox(width: 8),
                          Text(
                            'Acak',
                            style: TextStyle(
                              fontSize: 14.5,
                              fontWeight: FontWeight.w700,
                              color: shuffle
                                  ? (isDark ? Colors.black : Colors.white)
                                  : ink,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Material(
                color: circleBg,
                shape: const CircleBorder(),
                child: InkWell(
                  customBorder: const CircleBorder(),
                  onTap: onCollapse,
                  child: SizedBox(
                    width: 46,
                    height: 46,
                    child: Icon(
                      Icons.keyboard_arrow_down_rounded,
                      color: ink,
                      size: 26,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Material(
                  color: repeat != RepeatSetting.off
                      ? ink
                      : (isDark
                          ? Colors.white.withAlpha(20)
                          : Colors.black.withAlpha(14)),
                  borderRadius: BorderRadius.circular(999),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(999),
                    onTap: () =>
                        ref.read(playerProvider.notifier).cycleRepeat(),
                    child: Container(
                      height: 46,
                      alignment: Alignment.center,
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            repeat == RepeatSetting.one
                                ? Icons.repeat_one_rounded
                                : Icons.repeat_rounded,
                            size: 19,
                            color: repeat != RepeatSetting.off
                                ? (isDark ? Colors.black : Colors.white)
                                : ink,
                          ),
                          const SizedBox(width: 8),
                          Text(
                            repeat == RepeatSetting.one ? 'Ulangi 1' : 'Ulangi',
                            style: TextStyle(
                              fontSize: 14.5,
                              fontWeight: FontWeight.w700,
                              color: repeat != RepeatSetting.off
                                  ? (isDark ? Colors.black : Colors.white)
                                  : ink,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _FrostedRoundAction extends StatelessWidget {
  final IconData icon;
  final Color color;
  final VoidCallback onTap;

  const _FrostedRoundAction({
    required this.icon,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = AppColors.isDark(context);
    return LiquidGlassTap(
      onTap: onTap,
      child: Container(
        width: 44,
        height: 44,
        decoration: BoxDecoration(
          color: isDark
              ? Colors.white.withAlpha(26)
              : Colors.black.withAlpha(16),
          shape: BoxShape.circle,
          border: Border.all(
            color: isDark
                ? Colors.white.withAlpha(36)
                : Colors.white.withAlpha(135),
            width: 0.7,
          ),
        ),
        child: Icon(icon, color: color, size: 21),
      ),
    );
  }
}

class _PlayerAudioSpecStrip extends ConsumerWidget {
  final Color ink;
  final Color sub;
  final VoidCallback onTap;

  const _PlayerAudioSpecStrip({
    required this.ink,
    required this.sub,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final spec = ref.watch(
      playerProvider.select(
        (s) => (
          s.audioCodecLabel,
          s.sampleRateHz,
          s.bitDepth,
          s.bitrateKbps,
          s.isLossless,
          s.isHiRes,
          s.usbDacConnected,
          s.bitPerfectActive,
        ),
      ),
    );
    final isDark = AppColors.isDark(context);

    final rawCodec = spec.$1.trim();
    final codecLabel = rawCodec.isEmpty
        ? 'Opus'
        : (rawCodec.toLowerCase() == 'opus' ? 'Opus' : rawCodec.toUpperCase());
    final sampleRateText = spec.$2 != null && spec.$2! > 0
        ? '${(spec.$2! / 1000).toStringAsFixed(spec.$2! % 1000 == 0 ? 0 : 1)}kHz'
        : null;
    final bitText = spec.$3 != null && spec.$3! > 0 ? '${spec.$3}-bit' : null;
    final parts = <String>[
      codecLabel,
      if ((spec.$5 || spec.$6 || spec.$8) && bitText != null) bitText,
      if ((spec.$5 || spec.$6 || spec.$8) && sampleRateText != null)
        sampleRateText,
      if (!spec.$5 && !spec.$6) '${spec.$4 ?? 136} kbps',
      if (spec.$8) 'Bit-Perfect',
    ];

    final isHighlight = spec.$5 || spec.$6 || spec.$8;
    final outlineColor = isHighlight
        ? (spec.$6 ? const Color(0xFFF59E0B) : AppColors.iosGreen)
            .withAlpha(isDark ? 160 : 140)
        : sub.withAlpha(isDark ? 110 : 105);
    final textColor = isHighlight
        ? (spec.$6 ? const Color(0xFFF59E0B) : AppColors.iosGreen)
        : ink.withAlpha(185);

    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2.5),
        decoration: BoxDecoration(
          color: Colors.transparent,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(
            color: outlineColor,
            width: 0.9,
          ),
        ),
        child: Text(
          parts.join(' · '),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: GoogleFonts.inter(
            fontSize: 11.5,
            fontWeight: FontWeight.w500,
            color: textColor,
          ),
        ),
      ),
    );
  }
}

class _ContrastSweepText extends StatelessWidget {
  final String text;
  final double progress;
  final Color activeColor;
  final Color inactiveColor;
  final double fontSize;
  final FontWeight fontWeight;
  final TextAlign textAlign;
  final bool syllableMode;

  const _ContrastSweepText({
    required this.text,
    required this.progress,
    required this.activeColor,
    required this.inactiveColor,
    required this.fontSize,
    required this.fontWeight,
    this.textAlign = TextAlign.start,
    this.syllableMode = true,
  });

  static List<String> _splitSyllables(String input) {
    final chunks = <String>[];
    final vowelRe = RegExp(r'[aeiouyAEIOUYáéíóúàèìòù]');
    var buf = StringBuffer();
    for (var i = 0; i < input.length; i++) {
      final ch = input[i];
      buf.write(ch);
      if (ch == ' ' || ch == '-' || ch == ',' || ch == '.') {
        chunks.add(buf.toString());
        buf = StringBuffer();
        continue;
      }
      if (vowelRe.hasMatch(ch) &&
          buf.length >= 2 &&
          i + 1 < input.length &&
          input[i + 1] != ' ') {
        chunks.add(buf.toString());
        buf = StringBuffer();
      }
    }
    if (buf.isNotEmpty) chunks.add(buf.toString());
    return chunks.isEmpty ? [input] : chunks;
  }

  @override
  Widget build(BuildContext context) {
    if (text.isEmpty) return const SizedBox.shrink();
    final clampedProgress = progress.clamp(0.0, 1.0);

    if (!syllableMode) {
      final split = (text.length * clampedProgress).round().clamp(0, text.length);
      return RichText(
        maxLines: 3,
        overflow: TextOverflow.ellipsis,
        textAlign: textAlign,
        text: TextSpan(
          style: GoogleFonts.inter(
            fontSize: fontSize,
            fontWeight: fontWeight,
            letterSpacing: -0.25,
            height: 1.28,
          ),
          children: [
            TextSpan(text: text.substring(0, split), style: TextStyle(color: activeColor)),
            TextSpan(text: text.substring(split), style: TextStyle(color: inactiveColor)),
          ],
        ),
      );
    }

    final syllables = _splitSyllables(text);
    final totalLen = text.length.clamp(1, 10000);
    var cursor = 0;
    final spans = <InlineSpan>[];

    for (final syl in syllables) {
      final startFrac = cursor / totalLen;
      cursor += syl.length;
      final endFrac = cursor / totalLen;
      final localSpan = (endFrac - startFrac).clamp(0.01, 1.0);
      final localT = ((clampedProgress - startFrac) / localSpan).clamp(0.0, 1.0);
      final col = Color.lerp(inactiveColor, activeColor, Curves.easeOut.transform(localT)) ??
          activeColor;

      spans.add(
        TextSpan(
          text: syl,
          style: TextStyle(color: col),
        ),
      );
    }

    return RichText(
      maxLines: 3,
      overflow: TextOverflow.ellipsis,
      textAlign: textAlign,
      text: TextSpan(
        style: GoogleFonts.inter(
          fontSize: fontSize,
          fontWeight: fontWeight,
          letterSpacing: -0.25,
          height: 1.28,
        ),
        children: spans,
      ),
    );
  }
}

class AmbientModeScreen extends ConsumerStatefulWidget {
  const AmbientModeScreen({super.key});

  @override
  ConsumerState<AmbientModeScreen> createState() => _AmbientModeScreenState();
}

class _AmbientModeScreenState extends ConsumerState<AmbientModeScreen> {
  bool _showVinyl = true;

  @override
  Widget build(BuildContext context) {
    final track = ref.watch(playerProvider.select((s) => s.currentTrack));
    final accent =
        ref.watch(playerProvider.select((s) => s.dynamicColor)) ??
            AppColors.horizonBlue;
    final isPlaying = ref.watch(playerProvider.select((s) => s.isPlaying));
    final lyrics = ref.watch(playerProvider.select((s) => s.lyrics));
    final position = ref.watch(playerProvider.select((s) => s.position));
    final lyricsOffsetMs =
        ref.watch(settingsProvider.select((s) => s.lyricsOffsetMs));
    final activeIdx = _findActiveLyricIndex(lyrics, position, lyricsOffsetMs);
    final activeLine =
        (activeIdx >= 0 && lyrics != null && activeIdx < lyrics.lines.length)
            ? lyrics.lines[activeIdx].text
            : null;
    final size = MediaQuery.of(context).size;
    final discSize = math.min(size.width * 0.64, size.height * 0.34).clamp(150.0, 276.0);

    return Scaffold(
      backgroundColor: Colors.black,
      body: GestureDetector(
        onTap: () => Navigator.of(context).pop(),
        child: Container(
          decoration: BoxDecoration(
            gradient: RadialGradient(
              center: const Alignment(0, -0.2),
              radius: 1.25,
              colors: [
                accent.withAlpha(118),
                const Color(0xFF0A0D12),
                Colors.black,
              ],
            ),
          ),
          child: SafeArea(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 18),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      LiquidGlassTap(
                        onTap: () => setState(() => _showVinyl = !_showVinyl),
                        child: LiquidGlassCapsule(
                          blurSigma: 18,
                          tintColor: Colors.white.withAlpha(24),
                          chromaticAccent: accent,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 7,
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                _showVinyl
                                    ? CupertinoIcons.photo_fill
                                    : CupertinoIcons.circle_grid_hex_fill,
                                color: Colors.white,
                                size: 14,
                              ),
                              const SizedBox(width: 6),
                              Text(
                                _showVinyl ? 'Sampul' : 'Piringan',
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      LiquidGlassTap(
                        onTap: () => Navigator.of(context).pop(),
                        child: LiquidGlassCapsule(
                          blurSigma: 18,
                          tintColor: Colors.white.withAlpha(24),
                          padding: const EdgeInsets.all(8),
                          child: const Icon(
                            CupertinoIcons.xmark,
                            color: Colors.white,
                            size: 16,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const Spacer(),
                  if (track != null) ...[
                    AnimatedSwitcher(
                      duration: const Duration(milliseconds: 360),
                      child: _showVinyl
                          ? SpinningVinylDisc(
                              key: const ValueKey('ambient_vinyl'),
                              artworkUrl: track.bestThumbUrl(size: 800),
                              size: discSize,
                              isPlaying: isPlaying,
                              accentColor: accent,
                              showTonearm: true,
                              onTap: () => ref
                                  .read(playerProvider.notifier)
                                  .togglePlayPause(),
                            )
                          : ClipRRect(
                              key: const ValueKey('ambient_cover'),
                              borderRadius: BorderRadius.circular(24),
                              child: ArtworkImage(
                                url: track.bestThumbUrl(size: 800),
                                size: discSize,
                                radius: 24,
                              ),
                            ),
                    ),
                    const SizedBox(height: 18),
                    HarmonicSpectrumBars(
                      isPlaying: isPlaying,
                      color: accent,
                      barCount: 22,
                      height: 28,
                    ),
                    const SizedBox(height: 18),
                    Text(
                      track.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 23,
                        fontWeight: FontWeight.w800,
                        color: Colors.white,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      track.artistDisplay,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 15.5,
                        color: Colors.white70,
                      ),
                    ),
                    if (activeLine != null && activeLine.trim().isNotEmpty) ...[
                      const SizedBox(height: 14),
                      AnimatedSwitcher(
                        duration: const Duration(milliseconds: 260),
                        child: Text(
                          activeLine,
                          key: ValueKey(activeLine),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                            color: Color.lerp(Colors.white, accent, 0.35),
                          ),
                        ),
                      ),
                    ],
                    const SizedBox(height: 26),
                    LiquidGlassCapsule(
                      blurSigma: 20,
                      tintColor: Colors.white.withAlpha(22),
                      chromaticAccent: accent,
                      interactiveFlex: true,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 6,
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          IconButton(
                            icon: const Icon(
                              CupertinoIcons.backward_fill,
                              color: Colors.white,
                              size: 28,
                            ),
                            onPressed: () =>
                                ref.read(playerProvider.notifier).skipPrevious(),
                          ),
                          const SizedBox(width: 10),
                          IconButton(
                            icon: Icon(
                              isPlaying
                                  ? CupertinoIcons.pause_circle_fill
                                  : CupertinoIcons.play_circle_fill,
                              color: Colors.white,
                              size: 54,
                            ),
                            onPressed: () => ref
                                .read(playerProvider.notifier)
                                .togglePlayPause(),
                          ),
                          const SizedBox(width: 10),
                          IconButton(
                            icon: const Icon(
                              CupertinoIcons.forward_fill,
                              color: Colors.white,
                              size: 28,
                            ),
                            onPressed: () =>
                                ref.read(playerProvider.notifier).skipNext(),
                          ),
                        ],
                      ),
                    ),
                  ],
                  const Spacer(),
                  const Text(
                    'Ketuk area kosong untuk keluar dari Mode ambient',
                    style: TextStyle(fontSize: 12.5, color: Colors.white38),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
