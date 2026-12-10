import 'dart:async';
import 'dart:math' as math;
import 'dart:ui';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../core/config/app_config.dart';
import '../../core/theme/app_theme.dart';
import '../../services/device_permissions_service.dart';
import '../../state/dynamic_island_provider.dart';
import '../../state/library_provider.dart';
import '../../state/player_provider.dart';
import '../../state/settings_provider.dart';
import 'animated_eq.dart';
import 'artwork_image.dart';
import 'ios_control_center.dart';
import 'liquid_glass.dart';
import 'lunarellys_logo.dart';
import 'marquee_text.dart';
import 'permissions_sheet.dart';
import 'subscreen_mini_player.dart';

String _formatCompactDuration(Duration d) {
  final total = d.inSeconds.clamp(0, 359999);
  final m = total ~/ 60;
  final s = total % 60;
  return '$m:${s.toString().padLeft(2, '0')}';
}

double _coverRadiusForShape(String shape, double size) {
  switch (shape) {
    case 'lingkaran':
      return size / 2;
    case 'kotak':
      return 4.0;
    case 'bulat':
    default:
      return (size * 0.26).clamp(6.0, 16.0);
  }
}

/// Floating Apple iOS Dynamic Island & Live Activities overlay anchored
/// inside SafeArea at top of MainShell, controlled live by Dynamic Island & Widget settings.
class DynamicIslandOverlay extends ConsumerStatefulWidget {
  final VoidCallback? onOpenEqualizer;

  const DynamicIslandOverlay({
    super.key,
    this.onOpenEqualizer,
  });

  @override
  ConsumerState<DynamicIslandOverlay> createState() =>
      _DynamicIslandOverlayState();
}

class _DynamicIslandOverlayState extends ConsumerState<DynamicIslandOverlay> {
  bool _expanded = false;
  Timer? _autoCollapseTimer;

  @override
  void dispose() {
    _autoCollapseTimer?.cancel();
    super.dispose();
  }

  void _scheduleAutoCollapse() {
    _autoCollapseTimer?.cancel();
    final sec = ref.read(settingsProvider).diAutoCollapseSec;
    if (_expanded && sec > 0) {
      _autoCollapseTimer = Timer(Duration(seconds: sec), () {
        if (mounted && _expanded) {
          setState(() => _expanded = false);
        }
      });
    }
  }

  void _toggleExpanded() {
    if (ref.read(settingsProvider).hapticsEnabled) {
      HapticFeedback.mediumImpact();
    }
    setState(() => _expanded = !_expanded);
    if (_expanded) {
      _scheduleAutoCollapse();
    } else {
      _autoCollapseTimer?.cancel();
    }
  }

  void _collapse() {
    _autoCollapseTimer?.cancel();
    if (!_expanded) return;
    setState(() => _expanded = false);
  }

  void _handleGestureAction(String action) {
    if (ref.read(settingsProvider).hapticsEnabled) {
      HapticFeedback.mediumImpact();
    }
    switch (action) {
      case 'putar_jeda':
        ref.read(playerProvider.notifier).togglePlayPause();
        break;
      case 'berikutnya':
        ref.read(playerProvider.notifier).skipNext();
        break;
      case 'buka_pemutar':
        _collapse();
        openNowPlayingSheet(context);
        break;
      case 'perluas':
      default:
        _toggleExpanded();
        break;
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(settingsProvider);
    if (!s.dynamicIslandEnabled) return const SizedBox.shrink();

    final track = ref.watch(playerProvider.select((p) => p.currentTrack));
    final isPlaying = ref.watch(playerProvider.select((p) => p.isPlaying));
    final sleepRem = ref.watch(playerProvider.select((p) => p.sleepTimerRemaining));
    final stopAfter = ref.watch(playerProvider.select((p) => p.stopAfterCurrentTrack));
    final lyricsObj = ref.watch(playerProvider.select((p) => p.lyrics));
    final position = ref.watch(playerProvider.select((p) => p.position));
    final event = ref.watch(dynamicIslandEventProvider);

    final hasActivity =
        track != null || sleepRem != null || stopAfter || event != null;
    if (!s.dynamicIslandAlwaysVisible && !hasActivity) {
      return const SizedBox.shrink();
    }

    String? activeLyric;
    if (s.dynamicIslandShowLyrics &&
        lyricsObj != null &&
        lyricsObj.lines.isNotEmpty &&
        isPlaying) {
      final posMs = position.inMilliseconds + s.lyricsOffsetMs;
      var activeIdx = -1;
      for (var i = 0; i < lyricsObj.lines.length; i++) {
        final t = lyricsObj.lines[i].timeMs;
        if (t == null) continue;
        if (t <= posMs) {
          activeIdx = i;
        } else {
          break;
        }
      }
      if (activeIdx >= 0 && activeIdx < lyricsObj.lines.length) {
        activeLyric = lyricsObj.lines[activeIdx].text.trim();
      }
    }

    final media = MediaQuery.of(context);
    final topInset = math.max(media.padding.top, media.viewPadding.top);
    final screenW = media.size.width;
    final isDark = AppColors.isDark(context);
    final bool notchCompact =
        (s.dynamicIslandPosition == 'notch' || s.diMatchFrontCamera) &&
            !_expanded &&
            event == null;

    final double baseWidth;
    if (_expanded) {
      baseWidth = math.min(screenW - 24, s.diExpandedWidthDp.toDouble());
    } else if (event != null) {
      baseWidth = math.min(screenW - 44, 308);
    } else if (notchCompact) {
      baseWidth = math.min(screenW * 0.32, s.diCompactWidthDp.toDouble());
    } else if (track != null) {
      baseWidth = math.min(screenW - 36, s.diCompactWidthDp.toDouble());
    } else {
      baseWidth = math.min(screenW - 80, s.diCompactWidthDp.toDouble());
    }
    final double targetWidth = _expanded
        ? baseWidth
        : (baseWidth * s.dynamicIslandScale).clamp(96.0, screenW - 24);

    final double topOffset = (notchCompact
            ? ((topInset - 28) * 0.5).clamp(4.0, topInset)
            : topInset + s.diTopGapDp) +
        s.dynamicIslandYOffset;

    final dynamicColor = ref.watch(playerProvider.select((p) => p.dynamicColor));
    final rawAccent = s.dynamicIslandAccentValue != 0
        ? Color(s.dynamicIslandAccentValue)
        : ((s.dynamicAlbumColors ? dynamicColor : null) ??
            const Color(0xFF60A5FA));
    final isLightPreset = s.dynamicIslandPreset == DynamicIslandPreset.minimalLight;
    final accent = AppColors.readableAccent(
      rawAccent,
      isLightPreset ? Brightness.light : Brightness.dark,
    );
    final eqAccent = s.diEqColorValue != 0 ? Color(s.diEqColorValue) : accent;
    final glowColor = event?.accent ??
        (s.diGlowColorValue != 0 ? Color(s.diGlowColorValue) : accent);

    final cornerFactor = (s.diCornerRadiusPct / 100.0).clamp(0.0, 1.0);
    final double compactRadius =
        s.diStyleMode == 'datar' ? 14.0 * cornerFactor : 999.0 * cornerFactor;
    final double expandedRadius = s.diExpandedMatchCorner
        ? (34.0 * cornerFactor).clamp(10.0, 38.0)
        : 32.0;
    final double cornerRadius = _expanded ? expandedRadius : compactRadius;

    final opacityScale = (s.diOpacityPct / 100.0).clamp(0.2, 1.0);

    Color baseTint;
    switch (s.dynamicIslandPreset) {
      case DynamicIslandPreset.minimalLight:
        baseTint = const Color(0xFFF4F8FE);
        break;
      case DynamicIslandPreset.iosBlue:
        baseTint = const Color(0xFF0A2452);
        break;
      case DynamicIslandPreset.aurora:
        baseTint = const Color(0xFF0D2330);
        break;
      case DynamicIslandPreset.ultraGlass:
        baseTint = _expanded
            ? const Color(0xFF0C111A).withAlpha(232)
            : const Color(0xFF0A0D16).withAlpha(168);
        break;
      case DynamicIslandPreset.dynamicCover:
        baseTint = Color.lerp(const Color(0xFF090D14), rawAccent, 0.24)!;
        break;
      case DynamicIslandPreset.classicBlack:
        baseTint = const Color(0xFF000000);
        break;
    }
    final surfaceTint = baseTint.withAlpha((baseTint.a * 255 * opacityScale).round());

    final bool useGlassBody =
        (s.dynamicIslandPreset == DynamicIslandPreset.ultraGlass ||
                s.diStyleMode == 'kaca') &&
            !_expanded;

    final Color borderColor = s.diBorderColorValue != 0
        ? Color(s.diBorderColorValue)
        : (isLightPreset
            ? Colors.black.withAlpha(22)
            : Colors.white.withAlpha(_expanded ? 28 : 34));

    final Alignment horizontalAlign;
    switch (s.diHorizontalAlign) {
      case 'kiri':
        horizontalAlign = Alignment.topLeft;
        break;
      case 'kanan':
        horizontalAlign = Alignment.topRight;
        break;
      case 'tengah':
      default:
        horizontalAlign = Alignment.topCenter;
        break;
    }

    final Widget islandInner = AnimatedSize(
      duration: const Duration(milliseconds: 280),
      curve: Curves.easeOutCubic,
      alignment: Alignment.topCenter,
      child: _expanded
          ? _ExpandedIslandContent(
              accent: glowColor,
              eqAccent: eqAccent,
              lightSurface: isLightPreset,
              activeLyric: activeLyric,
              onCollapse: _collapse,
              onOpenNowPlaying: () {
                _collapse();
                openNowPlayingSheet(context);
              },
              onOpenControlCenter: () {
                _collapse();
                showIosControlCenter(
                  context,
                  ref,
                  onOpenEqualizer: widget.onOpenEqualizer,
                );
              },
              onOpenPermissions: () {
                _collapse();
                showPermissionsAndBackgroundSheet(context, ref);
              },
              onOpenLockScreenPreview: () {
                _collapse();
                ref.read(devicePermissionsProvider.notifier).openLockScreenPreview();
              },
            )
          : (event != null
              ? _TransientEventPill(
                  event: event,
                  lightSurface: isLightPreset,
                )
              : _CompactIslandPill(
                  accent: eqAccent,
                  lightSurface: isLightPreset,
                  microMode: notchCompact,
                  activeLyric: activeLyric,
                )),
    );

    return Positioned.fill(
      child: Stack(
        children: [
          if (_expanded)
            Positioned.fill(
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: _collapse,
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 220),
                  color: Colors.black.withAlpha(isDark ? 128 : 72),
                ),
              ),
            ),
          AnimatedPositioned(
            duration: const Duration(milliseconds: 280),
            curve: Curves.easeOutCubic,
            top: topOffset.clamp(2.0, 260.0),
            left: 12,
            right: 12,
            child: Align(
              alignment: horizontalAlign,
              child: Transform.translate(
                offset: Offset(_expanded ? 0.0 : s.diHorizontalShiftDp, 0.0),
                child: GestureDetector(
                  onTap: () => _handleGestureAction(s.diTapAction),
                  onLongPress: () => _handleGestureAction(s.diLongPressAction),
                  onVerticalDragEnd: (details) {
                    final v = details.primaryVelocity ?? 0;
                    if (v > 180 && !_expanded) {
                      _toggleExpanded();
                    } else if (v < -180) {
                      _collapse();
                    }
                  },
                  child: RepaintBoundary(
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 300),
                      curve: Curves.easeOutCubic,
                      width: targetWidth,
                      decoration: BoxDecoration(
                        color: useGlassBody ? null : surfaceTint,
                        borderRadius: BorderRadius.circular(cornerRadius),
                        border: useGlassBody || s.diBorderWidth <= 0.05
                            ? null
                            : Border.all(
                                color: borderColor,
                                width: s.diBorderWidth,
                              ),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withAlpha(
                              isLightPreset ? 45 : (isDark ? 190 : 102),
                            ),
                            blurRadius: _expanded ? 32 : 16,
                            spreadRadius: _expanded ? 2 : -2,
                            offset: Offset(0, _expanded ? 14 : 6),
                          ),
                          if (s.diGlowEnabled && s.diGlowIntensityPct > 0)
                            BoxShadow(
                              color: glowColor.withAlpha(
                                ((s.diGlowIntensityPct / 100.0) * (_expanded ? 110 : 75))
                                    .round()
                                    .clamp(0, 160),
                              ),
                              blurRadius: _expanded ? 24 : 14,
                              spreadRadius: -2,
                            ),
                        ],
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: useGlassBody
                          ? LiquidGlassSurface(
                              borderRadius: BorderRadius.circular(cornerRadius),
                              blurSigma: 12,
                              refractionIndex: 1.16,
                              refractionWidth: 14,
                              useBackdropBlur: s.glassBlurEnabled,
                              tintColor: surfaceTint.withAlpha(
                                lerpDouble(42, 120, s.liquidGlassOpacity)!.round(),
                              ),
                              chromaticAccent: glowColor,
                              interactiveFlex: false,
                              child: islandInner,
                            )
                          : Material(
                              type: MaterialType.transparency,
                              child: islandInner,
                            ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _CompactIslandPill extends ConsumerWidget {
  final Color accent;
  final bool lightSurface;
  final bool microMode;
  final String? activeLyric;
  const _CompactIslandPill({
    required this.accent,
    this.lightSurface = false,
    this.microMode = false,
    this.activeLyric,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(settingsProvider);
    final track = ref.watch(playerProvider.select((p) => p.currentTrack));
    final isPlaying = ref.watch(playerProvider.select((p) => p.isPlaying));
    final sleepRem = ref.watch(playerProvider.select((p) => p.sleepTimerRemaining));
    final loopActive = ref.watch(
      playerProvider.select((p) => p.loopStart != null && p.loopEnd != null),
    );
    final permsReady = ref.watch(
      devicePermissionsProvider.select((p) => p.backgroundReady),
    );
    final fgColor = s.diTextColorValue != 0
        ? Color(s.diTextColorValue)
        : (lightSurface ? const Color(0xFF0F172A) : Colors.white);
    final pillH = s.diCompactHeightDp.toDouble().clamp(28.0, 56.0);

    if (microMode) {
      final coverSize = (pillH - 12).clamp(16.0, 28.0);
      return SizedBox(
        height: pillH - 4,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 6),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              if (track != null)
                ArtworkImage(
                  url: track.bestThumbUrl(size: 100),
                  size: coverSize,
                  radius: _coverRadiusForShape(s.diCoverShape, coverSize),
                )
              else
                ArchysHorizonLogo(size: 15, color: fgColor),
              SizedBox(width: s.diCameraGapDp * 0.25),
              AnimatedEqualizer(
                color: track != null ? accent : AppColors.iosGreen,
                isPlaying: track != null && isPlaying,
                size: 12,
              ),
            ],
          ),
        ),
      );
    }

    if (track == null) {
      return SizedBox(
        height: pillH,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              ArchysHorizonLogo(size: 18, color: fgColor),
              const SizedBox(width: 7),
              Expanded(
                child: Text(
                  AppConfig.appName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: fgColor,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -0.2,
                  ),
                ),
              ),
              Container(
                width: 7,
                height: 7,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: permsReady ? AppColors.iosGreen : AppColors.iosOrange,
                ),
              ),
            ],
          ),
        ),
      );
    }

    final displayLabel =
        (activeLyric != null && activeLyric!.isNotEmpty)
            ? activeLyric!
            : track.title;
    final coverSize = (pillH - 11).clamp(20.0, 38.0);

    if (s.diCompactContent == 'eq_saja') {
      return SizedBox(
        height: pillH,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              ArtworkImage(
                url: track.bestThumbUrl(size: 120),
                size: coverSize,
                radius: _coverRadiusForShape(s.diCoverShape, coverSize),
              ),
              AnimatedEqualizer(color: accent, isPlaying: isPlaying, size: 15),
            ],
          ),
        ),
      );
    }

    return SizedBox(
      height: pillH,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 7),
        child: Row(
          children: [
            if (s.diCoverShape == 'lingkaran' && s.perfVinylSpinEnabled)
              MiniSpinningVinyl(
                artworkUrl: track.bestThumbUrl(size: 120),
                size: coverSize,
                isPlaying: isPlaying,
                accentColor: accent,
              )
            else
              ArtworkImage(
                url: track.bestThumbUrl(size: 120),
                size: coverSize,
                radius: _coverRadiusForShape(s.diCoverShape, coverSize),
              ),
            const SizedBox(width: 8),
            Expanded(
              child: MarqueeText(
                text: displayLabel,
                style: TextStyle(
                  color: fgColor,
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  letterSpacing: -0.2,
                ),
              ),
            ),
            const SizedBox(width: 6),
            if (sleepRem != null && s.diCompactContent == 'lengkap')
              Container(
                margin: const EdgeInsets.only(right: 5),
                padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
                decoration: BoxDecoration(
                  color: const Color(0xFFF59E0B).withAlpha(46),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  '${(sleepRem.inSeconds / 60).ceil()}m',
                  style: GoogleFonts.jetBrainsMono(
                    fontSize: 9.5,
                    fontWeight: FontWeight.w700,
                    color: lightSurface
                        ? const Color(0xFFB45309)
                        : const Color(0xFFFCD34D),
                  ),
                ),
              )
            else if (loopActive && s.diCompactContent == 'lengkap')
              Container(
                margin: const EdgeInsets.only(right: 5),
                padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
                decoration: BoxDecoration(
                  color: accent.withAlpha(56),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  'A-B',
                  style: TextStyle(
                    fontSize: 9,
                    fontWeight: FontWeight.w800,
                    color: fgColor,
                  ),
                ),
              ),
            Padding(
              padding: const EdgeInsets.only(right: 4),
              child: AnimatedEqualizer(
                color: accent,
                isPlaying: isPlaying,
                size: 14,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _TransientEventPill extends StatelessWidget {
  final DynamicIslandEvent event;
  final bool lightSurface;
  const _TransientEventPill({
    required this.event,
    this.lightSurface = false,
  });

  @override
  Widget build(BuildContext context) {
    final badgeColor = event.accent ?? const Color(0xFF60A5FA);
    final fgColor = lightSurface ? const Color(0xFF0F172A) : Colors.white;
    final subColor = lightSurface ? const Color(0xFF475569) : Colors.white60;
    return SizedBox(
      height: 40,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10),
        child: Row(
          children: [
            Container(
              width: 24,
              height: 24,
              decoration: BoxDecoration(
                color: badgeColor.withAlpha(55),
                shape: BoxShape.circle,
              ),
              child: Icon(event.icon, color: badgeColor, size: 14),
            ),
            const SizedBox(width: 9),
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    event.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: fgColor,
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  if (event.subtitle != null && event.subtitle!.isNotEmpty)
                    Text(
                      event.subtitle!,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: subColor,
                        fontSize: 10,
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ExpandedIslandContent extends ConsumerWidget {
  final Color accent;
  final Color eqAccent;
  final bool lightSurface;
  final String? activeLyric;
  final VoidCallback onCollapse;
  final VoidCallback onOpenNowPlaying;
  final VoidCallback onOpenControlCenter;
  final VoidCallback onOpenPermissions;
  final VoidCallback onOpenLockScreenPreview;

  const _ExpandedIslandContent({
    required this.accent,
    required this.eqAccent,
    this.lightSurface = false,
    this.activeLyric,
    required this.onCollapse,
    required this.onOpenNowPlaying,
    required this.onOpenControlCenter,
    required this.onOpenPermissions,
    required this.onOpenLockScreenPreview,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(settingsProvider);
    final track = ref.watch(playerProvider.select((p) => p.currentTrack));
    final isPlaying = ref.watch(playerProvider.select((p) => p.isPlaying));
    final isBuffering = ref.watch(playerProvider.select((p) => p.isBuffering));
    final position = ref.watch(playerProvider.select((p) => p.position));
    final duration = ref.watch(playerProvider.select((p) => p.duration));
    final soundStyle = ref.watch(playerProvider.select((p) => p.soundStyle));
    final sleepRem = ref.watch(playerProvider.select((p) => p.sleepTimerRemaining));
    final perms = ref.watch(devicePermissionsProvider);
    final isLiked = track != null &&
        ref.watch(libraryProvider.select((l) => l.isLiked(track.id)));

    final pNotifier = ref.read(playerProvider.notifier);
    final fgColor = s.diTextColorValue != 0
        ? Color(s.diTextColorValue)
        : (lightSurface ? const Color(0xFF0F172A) : Colors.white);
    final subColor = fgColor.withAlpha(185);
    final mutedColor = fgColor.withAlpha(135);
    final coverSize = (50.0 * (s.diExpandedCoverPct / 100.0)).clamp(32.0, 66.0);
    final textScale = (s.diExpandedTextPct / 100.0).clamp(0.75, 1.25);

    if (track == null) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                ArchysHorizonLogo(size: 32, color: fgColor),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${AppConfig.appName} Dynamic Island',
                        style: TextStyle(
                          color: fgColor,
                          fontSize: 15 * textScale,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      Text(
                        'Siap memutar musik',
                        style: TextStyle(color: mutedColor, fontSize: 12 * textScale),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  visualDensity: VisualDensity.compact,
                  onPressed: onCollapse,
                  icon: Icon(
                    CupertinoIcons.chevron_up,
                    color: subColor,
                    size: 19,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: _islandPillButton(
                    icon: CupertinoIcons.slider_horizontal_3,
                    label: 'Pusat Kontrol',
                    accent: accent,
                    fgColor: fgColor,
                    onTap: onOpenControlCenter,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _islandPillButton(
                    icon: perms.backgroundReady
                        ? CupertinoIcons.checkmark_seal_fill
                        : CupertinoIcons.bell_fill,
                    label: perms.backgroundReady ? 'Izin Siap' : 'Atur Izin',
                    accent: perms.backgroundReady
                        ? AppColors.iosGreen
                        : AppColors.iosOrange,
                    fgColor: fgColor,
                    onTap: onOpenPermissions,
                  ),
                ),
              ],
            ),
          ],
        ),
      );
    }

    final totalMs = duration.inMilliseconds.clamp(1, 1 << 30);
    final progress = (position.inMilliseconds / totalMs).clamp(0.0, 1.0);
    final remDuration = duration > position ? (duration - position) : Duration.zero;
    final Color sliderTrackColor =
        lightSurface ? const Color(0xFF111827) : Colors.white;

    return Padding(
      padding: EdgeInsets.fromLTRB(
        18,
        s.diExpandedLayout == 'kompak' ? 12 : 16,
        18,
        s.diExpandedLayout == 'kompak' ? 10 : 14,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: onOpenNowPlaying,
            child: Row(
              children: [
                ArtworkImage(
                  url: track.bestThumbUrl(size: 220),
                  size: coverSize,
                  radius: _coverRadiusForShape(s.diCoverShape, coverSize),
                  fit: BoxFit.cover,
                ),
                const SizedBox(width: 13),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      MarqueeText(
                        text: track.title,
                        style: TextStyle(
                          color: fgColor,
                          fontSize: 15.5 * textScale,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.3,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        track.artistDisplay,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: subColor,
                          fontSize: 13 * textScale,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 10),
                AnimatedEqualizer(
                  color: eqAccent,
                  isPlaying: isPlaying,
                  size: 20,
                ),
              ],
            ),
          ),
          if (activeLyric != null &&
              activeLyric!.isNotEmpty &&
              s.diExpandedLayout != 'kompak') ...[
            const SizedBox(height: 10),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: (lightSurface ? Colors.black : Colors.white).withAlpha(14),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                activeLyric!,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: fgColor.withAlpha(232),
                  fontSize: 12.2 * textScale,
                  fontWeight: FontWeight.w600,
                  height: 1.25,
                ),
              ),
            ),
          ],
          const SizedBox(height: 12),
          Row(
            children: [
              Text(
                _formatCompactDuration(position),
                style: GoogleFonts.inter(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: mutedColor,
                ),
              ),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  child: LiquidGlassRangeSlider(
                    value: progress,
                    compact: true,
                    activeColor: sliderTrackColor,
                    inactiveColor:
                        (lightSurface ? Colors.black : Colors.white).withAlpha(46),
                    onChanged: (v) {
                      if (duration.inMilliseconds > 0) {
                        pNotifier.seek(
                          Duration(
                            milliseconds: (duration.inMilliseconds * v).round(),
                          ),
                        );
                      }
                    },
                  ),
                ),
              ),
              Text(
                '-${_formatCompactDuration(remDuration)}',
                style: GoogleFonts.inter(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: mutedColor,
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              IconButton(
                visualDensity: VisualDensity.compact,
                onPressed: () {
                  HapticFeedback.selectionClick();
                  ref.read(libraryProvider.notifier).toggleLike(track);
                },
                icon: Icon(
                  isLiked ? CupertinoIcons.heart_fill : CupertinoIcons.heart,
                  color: isLiked ? AppColors.iosPink : subColor,
                  size: 19,
                ),
              ),
              IconButton(
                visualDensity: VisualDensity.compact,
                onPressed: () {
                  HapticFeedback.selectionClick();
                  pNotifier.skipPrevious();
                },
                icon: Icon(
                  CupertinoIcons.backward_end_fill,
                  color: fgColor,
                  size: 25,
                ),
              ),
              IconButton(
                visualDensity: VisualDensity.compact,
                onPressed: () {
                  HapticFeedback.mediumImpact();
                  pNotifier.togglePlayPause();
                },
                icon: (isBuffering && !isPlaying)
                    ? CupertinoActivityIndicator(radius: 12, color: fgColor)
                    : Icon(
                        isPlaying
                            ? CupertinoIcons.pause_fill
                            : CupertinoIcons.play_fill,
                        color: fgColor,
                        size: 30,
                      ),
              ),
              IconButton(
                visualDensity: VisualDensity.compact,
                onPressed: () {
                  HapticFeedback.selectionClick();
                  pNotifier.skipNext();
                },
                icon: Icon(
                  CupertinoIcons.forward_end_fill,
                  color: fgColor,
                  size: 25,
                ),
              ),
              GestureDetector(
                onLongPress: onOpenLockScreenPreview,
                child: IconButton(
                  visualDensity: VisualDensity.compact,
                  tooltip: 'Pemutar Penuh',
                  onPressed: onOpenNowPlaying,
                  icon: Icon(
                    CupertinoIcons.quote_bubble,
                    color: subColor,
                    size: 20,
                  ),
                ),
              ),
            ],
          ),
          if (soundStyle != SoundStylePreset.normal ||
              sleepRem != null ||
              !perms.backgroundReady ||
              !perms.overlayGranted) ...[
            const SizedBox(height: 4),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              alignment: WrapAlignment.center,
              children: [
                if (soundStyle != SoundStylePreset.normal)
                  _miniStatusChip(
                    icon: CupertinoIcons.waveform,
                    label: soundStyle.label,
                    color: fgColor,
                    onTap: onOpenControlCenter,
                  ),
                if (sleepRem != null)
                  _miniStatusChip(
                    icon: CupertinoIcons.moon_fill,
                    label: '${(sleepRem.inSeconds / 60).ceil()}m',
                    color: fgColor,
                    onTap: onOpenControlCenter,
                  ),
                if (!perms.backgroundReady || !perms.overlayGranted)
                  _miniStatusChip(
                    icon: CupertinoIcons.layers_alt_fill,
                    label: !perms.overlayGranted
                        ? 'Izinkan Island Luar App'
                        : 'Izinkan Latar Belakang',
                    color: subColor,
                    onTap: onOpenPermissions,
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _islandPillButton({
    required IconData icon,
    required String label,
    required Color accent,
    required Color fgColor,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
        decoration: BoxDecoration(
          color: accent.withAlpha(42),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: accent.withAlpha(90), width: 0.8),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, color: fgColor, size: 16),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: fgColor,
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _miniStatusChip({
    required IconData icon,
    required String label,
    Color? color,
    required VoidCallback onTap,
  }) {
    final tint = color ?? Colors.white;
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
        decoration: BoxDecoration(
          color: tint.withAlpha(28),
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: tint.withAlpha(62), width: 0.7),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 12, color: tint),
            const SizedBox(width: 5),
            Text(
              label,
              style: TextStyle(
                fontSize: 10.8,
                fontWeight: FontWeight.w600,
                color: tint,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Interactive live preview widget displayed inside "Dynamic Island dan widget" settings screen.
class DynamicIslandSettingsPreviewCard extends ConsumerWidget {
  const DynamicIslandSettingsPreviewCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(settingsProvider);
    final track = ref.watch(playerProvider.select((p) => p.currentTrack));
    final isPlaying = ref.watch(playerProvider.select((p) => p.isPlaying));
    final dynamicColor = ref.watch(playerProvider.select((p) => p.dynamicColor));
    final isLight = s.dynamicIslandPreset == DynamicIslandPreset.minimalLight;
    final bgColor = isLight
        ? const Color(0xFFF4F8FE)
        : (s.dynamicIslandPreset == DynamicIslandPreset.iosBlue
            ? const Color(0xFF0A2452)
            : (s.dynamicIslandPreset == DynamicIslandPreset.aurora
                ? const Color(0xFF0D2330)
                : const Color(0xFF080A0D)));
    final fg = s.diTextColorValue != 0
        ? Color(s.diTextColorValue)
        : (isLight ? const Color(0xFF101216) : Colors.white);
    final accent = s.dynamicIslandAccentValue != 0
        ? Color(s.dynamicIslandAccentValue)
        : (dynamicColor ?? AppColors.iosBlue);
    final eqColor = s.diEqColorValue != 0 ? Color(s.diEqColorValue) : accent;
    final glowColor = s.diGlowColorValue != 0 ? Color(s.diGlowColorValue) : accent;

    final cornerFactor = (s.diCornerRadiusPct / 100.0).clamp(0.0, 1.0);
    final coverUrl = track?.bestThumbUrl(size: 160);
    final titleText = track?.title ?? 'Lagu sedang diputar';
    final artistText = track?.artistDisplay ?? AppConfig.appName;

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.cardOf(context),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: AppColors.borderOf(context), width: 0.7),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Align(
            alignment: Alignment.centerLeft,
            child: Text(
              'Pratinjau langsung',
              style: TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w700,
                color: AppColors.inkOf(context),
              ),
            ),
          ),
          const SizedBox(height: 12),
          Text(
            'Di layar',
            style: TextStyle(fontSize: 11.5, color: AppColors.mutedOf(context)),
          ),
          const SizedBox(height: 6),
          Container(
            width: (s.diCompactWidthDp * 0.92).clamp(150.0, 250.0),
            height: s.diCompactHeightDp.toDouble(),
            padding: const EdgeInsets.symmetric(horizontal: 9),
            decoration: BoxDecoration(
              color: bgColor.withAlpha((255 * s.diOpacityPct / 100).round()),
              borderRadius: BorderRadius.circular(
                (s.diStyleMode == 'datar' ? 12 : 999) * cornerFactor,
              ),
              border: s.diBorderWidth > 0.05
                  ? Border.all(
                      color: s.diBorderColorValue != 0
                          ? Color(s.diBorderColorValue)
                          : Colors.white.withAlpha(32),
                      width: s.diBorderWidth,
                    )
                  : null,
              boxShadow: s.diGlowEnabled
                  ? [
                      BoxShadow(
                        color: glowColor.withAlpha(
                          ((s.diGlowIntensityPct / 100) * 90).round(),
                        ),
                        blurRadius: 14,
                        spreadRadius: -2,
                      ),
                    ]
                  : null,
            ),
            child: Row(
              children: [
                if (coverUrl != null)
                  ArtworkImage(
                    url: coverUrl,
                    size: 24,
                    radius: _coverRadiusForShape(s.diCoverShape, 24),
                  )
                else
                  Container(
                    width: 24,
                    height: 24,
                    decoration: BoxDecoration(
                      color: Colors.white.withAlpha(24),
                      borderRadius: BorderRadius.circular(
                        _coverRadiusForShape(s.diCoverShape, 24),
                      ),
                    ),
                    child: ArchysHorizonLogo(size: 16, color: fg),
                  ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    titleText,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: fg,
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                AnimatedEqualizer(color: eqColor, isPlaying: isPlaying, size: 13),
              ],
            ),
          ),
          const SizedBox(height: 14),
          Text(
            'Kartu diperluas',
            style: TextStyle(fontSize: 11.5, color: AppColors.mutedOf(context)),
          ),
          const SizedBox(height: 6),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
            decoration: BoxDecoration(
              color: bgColor.withAlpha((255 * s.diOpacityPct / 100).round()),
              borderRadius: BorderRadius.circular(
                s.diExpandedMatchCorner ? (28 * cornerFactor).clamp(10.0, 32.0) : 26,
              ),
              border: s.diBorderWidth > 0.05
                  ? Border.all(
                      color: s.diBorderColorValue != 0
                          ? Color(s.diBorderColorValue)
                          : Colors.white.withAlpha(28),
                      width: s.diBorderWidth,
                    )
                  : null,
              boxShadow: s.diGlowEnabled
                  ? [
                      BoxShadow(
                        color: glowColor.withAlpha(
                          ((s.diGlowIntensityPct / 100) * 100).round(),
                        ),
                        blurRadius: 18,
                        spreadRadius: -3,
                      ),
                    ]
                  : null,
            ),
            child: Column(
              children: [
                Row(
                  children: [
                    if (coverUrl != null)
                      ArtworkImage(
                        url: coverUrl,
                        size: 40,
                        radius: _coverRadiusForShape(s.diCoverShape, 40),
                      )
                    else
                      Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          color: Colors.white.withAlpha(20),
                          borderRadius: BorderRadius.circular(
                            _coverRadiusForShape(s.diCoverShape, 40),
                          ),
                        ),
                        child: ArchysHorizonLogo(size: 24, color: fg),
                      ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            titleText,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: fg,
                              fontSize: 13.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          Text(
                            artistText,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: fg.withAlpha(170),
                              fontSize: 11.5,
                            ),
                          ),
                        ],
                      ),
                    ),
                    AnimatedEqualizer(color: eqColor, isPlaying: isPlaying, size: 16),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Text('1:12', style: TextStyle(color: fg.withAlpha(140), fontSize: 10)),
                    const SizedBox(width: 8),
                    Expanded(
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(4),
                        child: LinearProgressIndicator(
                          value: 0.42,
                          minHeight: 3,
                          backgroundColor: fg.withAlpha(42),
                          valueColor: AlwaysStoppedAnimation<Color>(fg),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text('-2:04', style: TextStyle(color: fg.withAlpha(140), fontSize: 10)),
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: [
                    Icon(CupertinoIcons.heart, color: fg.withAlpha(170), size: 17),
                    Icon(CupertinoIcons.backward_end_fill, color: fg, size: 19),
                    Icon(
                      isPlaying ? CupertinoIcons.pause_fill : CupertinoIcons.play_fill,
                      color: fg,
                      size: 23,
                    ),
                    Icon(CupertinoIcons.forward_end_fill, color: fg, size: 19),
                    Icon(CupertinoIcons.quote_bubble, color: fg.withAlpha(170), size: 17),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Interactive drag-to-reposition overlay launched from "Atur di layar".
Future<void> showDynamicIslandCalibratorModal(BuildContext context, WidgetRef ref) async {
  await showGeneralDialog<void>(
    context: context,
    barrierDismissible: true,
    barrierLabel: 'Tutup',
    barrierColor: Colors.black.withAlpha(140),
    transitionDuration: const Duration(milliseconds: 220),
    pageBuilder: (ctx, _, __) {
      return Consumer(
        builder: (context, ref, _) {
          final s = ref.watch(settingsProvider);
          final notifier = ref.read(settingsProvider.notifier);
          final media = MediaQuery.of(context);
          final topInset = math.max(media.padding.top, media.viewPadding.top);

          return Material(
            type: MaterialType.transparency,
            child: Stack(
              children: [
                Positioned(
                  top: (topInset + s.diTopGapDp + s.dynamicIslandYOffset).clamp(4.0, 220.0),
                  left: 0,
                  right: 0,
                  child: Center(
                    child: Transform.translate(
                      offset: Offset(s.diHorizontalShiftDp, 0),
                      child: GestureDetector(
                        onPanUpdate: (details) {
                          notifier.setDiHorizontalShiftDp(
                            (s.diHorizontalShiftDp + details.delta.dx).clamp(-60.0, 60.0),
                          );
                          notifier.setDiTopGapDp(
                            (s.diTopGapDp + details.delta.dy).clamp(0.0, 48.0),
                          );
                        },
                        child: Container(
                          width: (s.diCompactWidthDp * s.dynamicIslandScale).clamp(110.0, 310.0),
                          height: s.diCompactHeightDp.toDouble(),
                          padding: const EdgeInsets.symmetric(horizontal: 12),
                          decoration: BoxDecoration(
                            color: Colors.black,
                            borderRadius: BorderRadius.circular(999),
                            border: Border.all(color: Colors.white.withAlpha(140), width: 1.4),
                            boxShadow: [
                              BoxShadow(
                                color: AppColors.iosBlue.withAlpha(110),
                                blurRadius: 18,
                              ),
                            ],
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              const Icon(CupertinoIcons.move, color: Colors.white, size: 15),
                              const SizedBox(width: 8),
                              Text(
                                'Geser kapsul di layar',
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
                    ),
                  ),
                ),
                Align(
                  alignment: Alignment.bottomCenter,
                  child: Padding(
                    padding: EdgeInsets.fromLTRB(20, 0, 20, media.padding.bottom + 24),
                    child: Container(
                      padding: const EdgeInsets.all(18),
                      decoration: BoxDecoration(
                        color: AppColors.cardOf(context),
                        borderRadius: BorderRadius.circular(24),
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            'Atur posisi Dynamic Island',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w800,
                              color: AppColors.inkOf(context),
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Seret kapsul di atas atau gunakan penggeser di bawah. Geser X: ${s.diHorizontalShiftDp.round()} dp · Jarak atas: ${s.diTopGapDp.round()} dp',
                            textAlign: TextAlign.center,
                            style: TextStyle(fontSize: 12.5, color: AppColors.subOf(context)),
                          ),
                          const SizedBox(height: 10),
                          Row(
                            children: [
                              const Text('Ukuran', style: TextStyle(fontSize: 12.5)),
                              Expanded(
                                child: Slider(
                                  value: s.dynamicIslandScale,
                                  min: 0.8,
                                  max: 1.25,
                                  onChanged: notifier.setDynamicIslandScale,
                                ),
                              ),
                              Text('${(s.dynamicIslandScale * 100).round()}%', style: const TextStyle(fontSize: 12)),
                            ],
                          ),
                          Row(
                            children: [
                              Expanded(
                                child: OutlinedButton(
                                  onPressed: () => notifier.resetDynamicIslandLayout(),
                                  child: const Text('Atur ulang'),
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: FilledButton(
                                  onPressed: () => Navigator.of(ctx).pop(),
                                  child: const Text('Selesai'),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      );
    },
  );
}
