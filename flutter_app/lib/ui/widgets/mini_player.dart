import 'dart:ui' as ui;
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/config/app_config.dart';
import '../../core/theme/app_theme.dart';
import '../../state/library_provider.dart';
import '../../state/player_provider.dart';
import '../../state/settings_provider.dart';
import 'artwork_image.dart';
import 'liquid_glass.dart';
import 'marquee_text.dart';

class MiniPlayer extends ConsumerStatefulWidget {
  final VoidCallback onTap;
  final bool compact;

  const MiniPlayer({
    super.key,
    required this.onTap,
    this.compact = false,
  });

  @override
  ConsumerState<MiniPlayer> createState() => _MiniPlayerState();
}

class _MiniPlayerState extends ConsumerState<MiniPlayer> {
  double _dragOffsetX = 0.0;
  bool _crossedThreshold = false;

  void _handleHorizontalUpdate(DragUpdateDetails details) {
    final next = (_dragOffsetX + details.delta.dx * 0.55).clamp(-38.0, 38.0);
    if (!_crossedThreshold && next.abs() >= 24.0) {
      _crossedThreshold = true;
      if (ref.read(settingsProvider).hapticsEnabled) {
        HapticFeedback.selectionClick();
      }
    } else if (_crossedThreshold && next.abs() < 16.0) {
      _crossedThreshold = false;
    }
    setState(() => _dragOffsetX = next);
  }

  void _handleHorizontalEnd(DragEndDetails details) {
    final v = details.primaryVelocity ?? 0;
    final offset = _dragOffsetX;
    setState(() {
      _dragOffsetX = 0.0;
      _crossedThreshold = false;
    });
    if (v < -260 || offset <= -24.0) {
      ref.read(playerProvider.notifier).skipNext();
    } else if (v > 260 || offset >= 24.0) {
      ref.read(playerProvider.notifier).skipPrevious();
    }
  }

  void _resetDrag() {
    if (_dragOffsetX != 0.0 || _crossedThreshold) {
      setState(() {
        _dragOffsetX = 0.0;
        _crossedThreshold = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final track = ref.watch(playerProvider.select((s) => s.currentTrack));
    if (track == null) return const SizedBox.shrink();

    final isPlaying = ref.watch(playerProvider.select((s) => s.isPlaying));
    final isBuffering = ref.watch(playerProvider.select((s) => s.isBuffering));
    final errorMessage = ref.watch(playerProvider.select((s) => s.errorMessage));
    final hasError =
        errorMessage != null && errorMessage.isNotEmpty && !isBuffering;
    final dynamicColor = ref.watch(playerProvider.select((s) => s.dynamicColor));
    final miniBgStyle = ref.watch(
      settingsProvider.select((s) => s.miniPlayerBackgroundStyle),
    );
    final isGlass = ref.watch(
      settingsProvider.select((s) => s.appearanceStyle == AppAppearanceStyle.glass),
    );
    final glassBlurEnabled = ref.watch(
      settingsProvider.select((s) => s.glassBlurEnabled),
    );
    final glassOpacity = ref.watch(
      settingsProvider.select((s) => s.liquidGlassOpacity),
    );
    final isLiked = ref.watch(
      libraryProvider.select((s) => s.isLiked(track.id)),
    );

    final isDark = AppColors.isDark(context);
    final ink = AppColors.inkOf(context);
    final sub = AppColors.subOf(context);
    final accent = dynamicColor ?? const Color(0xFF7FA3C7);
    final dynamicMix = switch (miniBgStyle) {
      MiniPlayerBackgroundStyle.blur => 0.0,
      MiniPlayerBackgroundStyle.dynamic => isDark ? 0.28 : 0.14,
      MiniPlayerBackgroundStyle.glowAnimated => isDark ? 0.36 : 0.20,
      MiniPlayerBackgroundStyle.liveMesh => isDark ? 0.42 : 0.24,
    };

    final darkCrystal = const Color(0xFF101521).withAlpha(
      ui.lerpDouble(150, 214, glassOpacity)!.round(),
    );
    final lightCrystal = Colors.white.withAlpha(
      ui.lerpDouble(154, 216, glassOpacity)!.round(),
    );

    final Color? pillTint = (dynamicMix > 0 && dynamicColor != null)
        ? Color.lerp(
            isDark
                ? (isGlass ? darkCrystal : AppColors.darkSurface)
                : (isGlass ? lightCrystal : AppColors.lightSurface),
            accent,
            isGlass ? dynamicMix * 0.42 : dynamicMix,
          )
        : (isGlass
            ? null
            : (isDark ? AppColors.darkSurface : AppColors.lightSurface));

    final chromaticColor = miniBgStyle == MiniPlayerBackgroundStyle.blur
        ? null
        : accent;
    final progressColor = miniBgStyle == MiniPlayerBackgroundStyle.blur
        ? ink.withAlpha(220)
        : AppColors.readableAccent(accent, Theme.of(context).brightness);

    final animatedSwipePill = (Widget child) => AnimatedContainer(
          duration: _dragOffsetX == 0.0
              ? const Duration(milliseconds: 220)
              : Duration.zero,
          curve: Curves.easeOutCubic,
          transform: Matrix4.translationValues(_dragOffsetX, 0, 0),
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onVerticalDragEnd: (details) {
              if ((details.primaryVelocity ?? 0) < -160) {
                widget.onTap();
              }
            },
            onHorizontalDragUpdate: _handleHorizontalUpdate,
            onHorizontalDragEnd: _handleHorizontalEnd,
            onHorizontalDragCancel: _resetDrag,
            child: child,
          ),
        );

    if (widget.compact) {
      return RepaintBoundary(
        child: animatedSwipePill(
          LiquidGlassTap(
            onTap: widget.onTap,
            pressedScale: 0.97,
            child: LiquidGlassSurface(
              borderRadius: BorderRadius.circular(999),
              blurSigma: 12,
              useBackdropBlur: isGlass && glassBlurEnabled,
              enableRgbRim: isGlass,
              tintColor: pillTint,
              chromaticAccent: chromaticColor,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(999),
                child: Stack(
                  children: [
                    Positioned(
                      top: 0,
                      left: 0,
                      right: 0,
                      child: _MiniPlayerProgressBar(
                        color: progressColor,
                        horizontalPadding: 20,
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(8, 8, 6, 8),
                      child: SizedBox(
                        height: 40,
                        child: Row(
                          children: [
                            ArtworkImage(
                              url: track.bestThumbUrl(size: 160),
                              size: 38,
                              isCircle: true,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  MarqueeText(
                                    text: track.title,
                                    style: TextStyle(
                                      fontSize: 13.5,
                                      fontWeight: FontWeight.w700,
                                      color: ink,
                                      letterSpacing: -0.2,
                                    ),
                                  ),
                                  Text(
                                    hasError
                                        ? 'Gagal memutar · Ketuk coba lagi'
                                        : track.artistDisplay,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 11.2,
                                      color: hasError ? AppColors.iosRed : sub,
                                      fontWeight: hasError
                                          ? FontWeight.w600
                                          : FontWeight.w400,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 4),
                            InkWell(
                              borderRadius: BorderRadius.circular(99),
                              onTap: () => ref
                                  .read(playerProvider.notifier)
                                  .togglePlayPause(),
                              child: AnimatedContainer(
                                duration: const Duration(milliseconds: 160),
                                width: 34,
                                height: 34,
                                decoration: BoxDecoration(
                                  color: hasError ? AppColors.iosRed : ink,
                                  shape: BoxShape.circle,
                                ),
                                child: (isBuffering && !isPlaying)
                                    ? CupertinoActivityIndicator(
                                        radius: 8,
                                        color: isDark ? Colors.black : Colors.white,
                                      )
                                    : AnimatedSwitcher(
                                        duration: const Duration(milliseconds: 160),
                                        child: Icon(
                                          hasError
                                              ? CupertinoIcons.arrow_clockwise
                                              : (isPlaying
                                                  ? CupertinoIcons.pause_fill
                                                  : CupertinoIcons.play_fill),
                                          key: ValueKey('cplay_${isPlaying}_$hasError'),
                                          color: hasError
                                              ? Colors.white
                                              : (isDark
                                                  ? Colors.black
                                                  : Colors.white),
                                          size: 17,
                                        ),
                                      ),
                              ),
                            ),
                            IconButton(
                              visualDensity: VisualDensity.compact,
                              padding: const EdgeInsets.symmetric(horizontal: 2),
                              constraints: const BoxConstraints(
                                minWidth: 26,
                                minHeight: 32,
                              ),
                              onPressed: () =>
                                  ref.read(playerProvider.notifier).skipNext(),
                              icon: Icon(
                                CupertinoIcons.forward_fill,
                                color: ink,
                                size: 17,
                              ),
                            ),
                          ],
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

    return RepaintBoundary(
      child: animatedSwipePill(
        LiquidGlassTap(
          onTap: widget.onTap,
          pressedScale: 0.98,
          child: LiquidGlassSurface(
            borderRadius: BorderRadius.circular(999),
            blurSigma: 12,
            useBackdropBlur: isGlass && glassBlurEnabled,
            enableRgbRim: isGlass,
            tintColor: pillTint,
            chromaticAccent: chromaticColor,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(999),
              child: Stack(
                children: [
                  Positioned(
                    top: 0,
                    left: 0,
                    right: 0,
                    child: _MiniPlayerProgressBar(
                      color: progressColor,
                      horizontalPadding: 28,
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(10, 9, 10, 9),
                    child: Row(
                      children: [
                        ArtworkImage(
                          url: track.bestThumbUrl(size: 180),
                          size: 42,
                          isCircle: true,
                        ),
                        const SizedBox(width: 11),
                        Expanded(
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              MarqueeText(
                                text: track.title,
                                style: TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w700,
                                  color: ink,
                                  letterSpacing: -0.25,
                                ),
                              ),
                              const SizedBox(height: 1),
                              Text(
                                hasError
                                    ? 'Gagal memuat · Ketuk coba lagi'
                                    : track.artistDisplay,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 12.5,
                                  color: hasError ? AppColors.iosRed : sub,
                                  fontWeight: hasError
                                      ? FontWeight.w600
                                      : FontWeight.w400,
                                ),
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          visualDensity: VisualDensity.compact,
                          onPressed: () =>
                              ref.read(libraryProvider.notifier).toggleLike(track),
                          icon: AnimatedSwitcher(
                            duration: const Duration(milliseconds: 180),
                            child: Icon(
                              isLiked
                                  ? CupertinoIcons.heart_fill
                                  : CupertinoIcons.heart,
                              key: ValueKey('like_$isLiked'),
                              color: isLiked ? AppColors.iosPink : ink,
                              size: 21,
                            ),
                          ),
                        ),
                        const SizedBox(width: 2),
                        InkWell(
                          borderRadius: BorderRadius.circular(99),
                          onTap: () =>
                              ref.read(playerProvider.notifier).togglePlayPause(),
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 160),
                            width: 38,
                            height: 38,
                            decoration: BoxDecoration(
                              color: hasError ? AppColors.iosRed : ink,
                              shape: BoxShape.circle,
                            ),
                            child: (isBuffering && !isPlaying)
                                ? CupertinoActivityIndicator(
                                    radius: 9,
                                    color: isDark ? Colors.black : Colors.white,
                                  )
                                : AnimatedSwitcher(
                                    duration: const Duration(milliseconds: 160),
                                    child: Icon(
                                      hasError
                                          ? CupertinoIcons.arrow_clockwise
                                          : (isPlaying
                                              ? CupertinoIcons.pause_fill
                                              : CupertinoIcons.play_fill),
                                      key: ValueKey('play_${isPlaying}_$hasError'),
                                      color: hasError
                                          ? Colors.white
                                          : (isDark
                                              ? Colors.black
                                              : Colors.white),
                                      size: 19,
                                    ),
                                  ),
                          ),
                        ),
                        IconButton(
                          visualDensity: VisualDensity.compact,
                          onPressed: () =>
                              ref.read(playerProvider.notifier).skipNext(),
                          icon: Icon(
                            CupertinoIcons.forward_fill,
                            color: ink,
                            size: 20,
                          ),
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
    );
  }
}

/// Isolated 5Hz progress bar leaf so the glass surface and artwork don't
/// repaint or rebuild every 200ms while a track is playing.
class _MiniPlayerProgressBar extends ConsumerWidget {
  final Color color;
  final double horizontalPadding;
  const _MiniPlayerProgressBar({
    required this.color,
    this.horizontalPadding = 24,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final progress = ref.watch(
      playerProvider.select((s) {
        final total = s.duration.inMilliseconds;
        if (total <= 0) return 0.0;
        return (s.position.inMilliseconds / total).clamp(0.0, 1.0);
      }),
    );

    return Padding(
      padding: EdgeInsets.symmetric(horizontal: horizontalPadding),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(2),
        child: SizedBox(
          height: 2.2,
          child: Stack(
            children: [
              const SizedBox.expand(),
              FractionallySizedBox(
                widthFactor: progress,
                child: ColoredBox(color: color),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
