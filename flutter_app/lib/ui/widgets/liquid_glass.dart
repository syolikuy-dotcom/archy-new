import 'dart:math' as math;
import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/config/app_config.dart';
import '../../core/theme/app_theme.dart';
import '../../state/settings_provider.dart';
import 'artwork_image.dart';

/// Lightweight passthrough viewport preserving background-child layering without
/// offscreen shader framebuffer capture overhead.
class LiquidGlassViewPort extends StatelessWidget {
  final Widget backgroundWidget;
  final Widget child;
  final bool realTimeCapture;
  final double pixelRatio;

  const LiquidGlassViewPort({
    super.key,
    required this.backgroundWidget,
    required this.child,
    this.realTimeCapture = false,
    this.pixelRatio = 1.0,
  });

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        backgroundWidget,
        Material(
          type: MaterialType.transparency,
          child: child,
        ),
      ],
    );
  }
}

/// Thin prismatic RGB corner-edge specular rim for Tinted Liquid Glass chrome
/// (exclusively used on TabBar, Collapsed Tab Orb, and MiniPlayer).
class LiquidGlassRgbRim extends StatelessWidget {
  final BorderRadius borderRadius;
  final double strokeWidth;
  final bool isDark;
  final Color? accentColor;
  final Widget child;

  const LiquidGlassRgbRim({
    super.key,
    required this.borderRadius,
    this.strokeWidth = 1.15,
    required this.isDark,
    this.accentColor,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      foregroundPainter: _RgbCornerRimPainter(
        borderRadius: borderRadius,
        strokeWidth: strokeWidth,
        isDark: isDark,
        accentColor: accentColor,
      ),
      child: child,
    );
  }
}

class _RgbCornerRimPainter extends CustomPainter {
  final BorderRadius borderRadius;
  final double strokeWidth;
  final bool isDark;
  final Color? accentColor;

  const _RgbCornerRimPainter({
    required this.borderRadius,
    required this.strokeWidth,
    required this.isDark,
    this.accentColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final inset = strokeWidth * 0.5;
    final rect = Rect.fromLTWH(
      inset,
      inset,
      math.max(0.0, size.width - strokeWidth),
      math.max(0.0, size.height - strokeWidth),
    );
    final rrect = borderRadius.toRRect(rect);

    // 1. Razor-thin neutral crystal hairline on all straight edges
    final baseHairline = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = (strokeWidth * 0.85).clamp(0.7, 1.0)
      ..color = isDark
          ? Colors.white.withAlpha(34)
          : Colors.white.withAlpha(205);
    canvas.drawRRect(rrect, baseHairline);

    // 2. Crisp corner-only prismatic caustics confined strictly to the 4 rounded corners
    final maxR = math.min(rect.width, rect.height) * 0.5;
    final rTL = math.min(rrect.tlRadiusX, maxR);
    final rTR = math.min(rrect.trRadiusX, maxR);
    final rBR = math.min(rrect.brRadiusX, maxR);
    final rBL = math.min(rrect.blRadiusX, maxR);

    final cyan = const Color(0xFF38BDF8).withAlpha(isDark ? 185 : 152);
    final indigo = const Color(0xFF818CF8).withAlpha(isDark ? 168 : 138);
    final warmPeach = const Color(0xFFFB923C).withAlpha(isDark ? 162 : 140);
    final pink = const Color(0xFFF472B6).withAlpha(isDark ? 156 : 132);
    final emerald = (accentColor ?? const Color(0xFF34D399))
        .withAlpha(isDark ? 152 : 126);

    void drawCornerArc({
      required double radius,
      required Offset cornerCenter,
      required double startAngle,
      required List<Color> colors,
      required List<double> stops,
    }) {
      if (radius < 6.0) return;
      final arcBox = Rect.fromCircle(center: cornerCenter, radius: radius);
      final paint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeWidth
        ..strokeCap = StrokeCap.round
        ..shader = SweepGradient(
          startAngle: startAngle,
          endAngle: startAngle + math.pi * 0.5,
          colors: colors,
          stops: stops,
        ).createShader(arcBox);
      canvas.drawArc(arcBox, startAngle, math.pi * 0.5, false, paint);
    }

    // Top-left corner (pi .. 1.5*pi)
    drawCornerArc(
      radius: rTL,
      cornerCenter: Offset(rect.left + rTL, rect.top + rTL),
      startAngle: math.pi,
      colors: [Colors.transparent, cyan, indigo, Colors.transparent],
      stops: const [0.0, 0.28, 0.68, 1.0],
    );

    // Top-right corner (1.5*pi .. 2*pi)
    drawCornerArc(
      radius: rTR,
      cornerCenter: Offset(rect.right - rTR, rect.top + rTR),
      startAngle: math.pi * 1.5,
      colors: [Colors.transparent, warmPeach, pink, Colors.transparent],
      stops: const [0.0, 0.30, 0.70, 1.0],
    );

    // Bottom-right corner (0 .. 0.5*pi)
    drawCornerArc(
      radius: rBR,
      cornerCenter: Offset(rect.right - rBR, rect.bottom - rBR),
      startAngle: 0.0,
      colors: [Colors.transparent, emerald, cyan, Colors.transparent],
      stops: const [0.0, 0.32, 0.72, 1.0],
    );

    // Bottom-left corner (0.5*pi .. pi)
    drawCornerArc(
      radius: rBL,
      cornerCenter: Offset(rect.left + rBL, rect.bottom - rBL),
      startAngle: math.pi * 0.5,
      colors: [Colors.transparent, pink, warmPeach, Colors.transparent],
      stops: const [0.0, 0.28, 0.68, 1.0],
    );
  }

  @override
  bool shouldRepaint(covariant _RgbCornerRimPainter oldDelegate) =>
      oldDelegate.borderRadius != borderRadius ||
      oldDelegate.strokeWidth != strokeWidth ||
      oldDelegate.isDark != isDark ||
      oldDelegate.accentColor != accentColor;
}

/// Primary surface wrapper:
/// - When `useBackdropBlur: true` (reserved for TabBar & MiniPlayer), renders high-contrast
///   Tinted Liquid Glass with a thin RGB corner-edge rim.
/// - Elsewhere (`useBackdropBlur: false` default), renders silky-smooth iOS hairline styling
///   with crisp 0.65px borders and zero shader lag during scrolling.
class LiquidGlassSurface extends ConsumerWidget {
  final Widget child;
  final BorderRadius borderRadius;
  final double blurSigma;
  final Color? tintColor;
  final Color? chromaticAccent;
  final EdgeInsetsGeometry? padding;
  final EdgeInsetsGeometry? margin;
  final bool showBorder;
  final bool useBackdropBlur;
  final bool enableRgbRim;
  final Gradient? gradient;
  final List<BoxShadow>? shadows;
  final double refractionIndex;
  final double refractionWidth;
  final double magnification;
  final double dispersion;
  final bool interactiveFlex;

  const LiquidGlassSurface({
    super.key,
    required this.child,
    this.borderRadius = const BorderRadius.all(Radius.circular(26)),
    this.blurSigma = 12,
    this.tintColor,
    this.chromaticAccent,
    this.padding,
    this.margin,
    this.showBorder = true,
    this.useBackdropBlur = false,
    this.enableRgbRim = false,
    this.gradient,
    this.shadows,
    this.refractionIndex = 1.16,
    this.refractionWidth = 14.0,
    this.magnification = 1.0,
    this.dispersion = 0.0,
    this.interactiveFlex = false,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isDark = AppColors.isDark(context);
    final isGlass = ref.watch(
      settingsProvider.select((s) => s.appearanceStyle == AppAppearanceStyle.glass),
    );
    final glassOpacity = ref.watch(
      settingsProvider.select((s) => s.liquidGlassOpacity),
    );
    final glassBlurEnabled = ref.watch(
      settingsProvider.select((s) => s.glassBlurEnabled),
    );
    // Contrast-balanced translucent fill: clean optical clarity in Light & Light-on-Dark
    // without washout or heavy shader frame stalls.
    final tintedMin = isDark ? 150.0 : 154.0;
    final tintedMax = isDark ? 214.0 : 216.0;
    final dynamicAlpha = lerpDouble(tintedMin, tintedMax, glassOpacity)!.round();

    final baseTint = tintColor != null
        ? (isGlass && useBackdropBlur
            ? tintColor!.withAlpha(
                lerpDouble(
                  tintedMin,
                  tintedMax,
                  glassOpacity,
                )!
                    .round(),
              )
            : tintColor!)
        : (isDark
            ? (isGlass && useBackdropBlur
                ? const Color(0xFF101521).withAlpha(dynamicAlpha)
                : AppColors.darkSurface)
            : (isGlass && useBackdropBlur
                ? Colors.white.withAlpha(dynamicAlpha)
                : AppColors.lightSurface));

    Widget content = padding != null
        ? Padding(padding: padding!, child: child)
        : child;

    final accent = chromaticAccent;
    final secondaryChromatic = accent != null
        ? HSLColor.fromColor(accent)
            .withHue((HSLColor.fromColor(accent).hue + 145) % 360)
            .withSaturation(0.58)
            .toColor()
        : null;

    if (accent != null || gradient != null) {
      content = ClipRRect(
        borderRadius: borderRadius,
        clipBehavior: Clip.antiAlias,
        child: Stack(
          fit: StackFit.passthrough,
          children: [
            if (gradient != null)
              Positioned.fill(
                child: IgnorePointer(
                  child: DecoratedBox(
                    decoration: BoxDecoration(gradient: gradient),
                  ),
                ),
              ),
            if (accent != null && secondaryChromatic != null)
              Positioned.fill(
                child: IgnorePointer(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [
                          accent.withAlpha(isDark ? 18 : 12),
                          accent.withAlpha(isDark ? 5 : 3),
                          secondaryChromatic.withAlpha(isDark ? 10 : 7),
                        ],
                        stops: const [0.0, 0.52, 1.0],
                      ),
                    ),
                  ),
                ),
              ),
            content,
          ],
        ),
      );
    }

    final shouldRenderGlassChrome = isGlass && useBackdropBlur;

    // Fast lightweight iOS hairline card/container everywhere outside TabBar & MiniPlayer
    if (!shouldRenderGlassChrome) {
      final hairline = AppColors.borderOf(context);
      final iosDecoration = BoxDecoration(
        color: baseTint,
        borderRadius: borderRadius,
        border: showBorder ? Border.all(color: hairline, width: 0.68) : null,
        boxShadow: shadows ??
            [
              BoxShadow(
                color: Colors.black.withAlpha(isDark ? 48 : 8),
                blurRadius: 10,
                offset: const Offset(0, 3),
              ),
            ],
      );
      final iosBox = Container(
        margin: margin,
        decoration: iosDecoration,
        clipBehavior: Clip.antiAlias,
        child: content,
      );
      return enableRgbRim
          ? LiquidGlassRgbRim(
              borderRadius: borderRadius,
              isDark: isDark,
              accentColor: chromaticAccent,
              child: iosBox,
            )
          : iosBox;
    }

    // Lightweight GPU Frosted Liquid Glass reserved for floating chrome
    final shouldBlur = glassBlurEnabled && blurSigma > 0;
    final effectiveSigma = shouldBlur ? blurSigma.clamp(6.0, 14.0) : 0.0;
    final sheenHighlight = LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: [
        Colors.white.withAlpha(isDark ? 20 : 88),
        Colors.white.withAlpha(0),
      ],
      stops: const [0.0, 0.55],
    );

    final innerSurface = DecoratedBox(
      decoration: BoxDecoration(
        color: baseTint,
        borderRadius: borderRadius,
        border: (!enableRgbRim && showBorder)
            ? Border.all(
                color: isDark
                    ? Colors.white.withAlpha(32)
                    : Colors.white.withAlpha(215),
                width: 0.75,
              )
            : null,
      ),
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: borderRadius,
          gradient: sheenHighlight,
        ),
        child: Material(
          type: MaterialType.transparency,
          child: content,
        ),
      ),
    );

    Widget result = DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: borderRadius,
        boxShadow: shadows ??
            [
              BoxShadow(
                color: Colors.black.withAlpha(isDark ? 56 : 12),
                blurRadius: 14,
                spreadRadius: -2,
                offset: const Offset(0, 5),
              ),
            ],
      ),
      child: ClipRRect(
        borderRadius: borderRadius,
        clipBehavior: Clip.antiAlias,
        child: effectiveSigma > 0
            ? BackdropFilter(
                filter: ImageFilter.blur(
                  sigmaX: effectiveSigma,
                  sigmaY: effectiveSigma,
                  tileMode: TileMode.clamp,
                ),
                child: innerSurface,
              )
            : innerSurface,
      ),
    );

    if (enableRgbRim) {
      result = LiquidGlassRgbRim(
        borderRadius: borderRadius,
        isDark: isDark,
        accentColor: chromaticAccent,
        child: result,
      );
    }

    if (margin != null) {
      return Padding(padding: margin!, child: result);
    }
    return result;
  }
}

class LiquidGlassCapsule extends ConsumerWidget {
  final Widget child;
  final EdgeInsetsGeometry? padding;
  final double blurSigma;
  final Color? tintColor;
  final Color? chromaticAccent;
  final double radius;
  final bool useBackdropBlur;
  final bool enableRgbRim;
  final bool interactiveFlex;

  const LiquidGlassCapsule({
    super.key,
    required this.child,
    this.padding,
    this.blurSigma = 0,
    this.tintColor,
    this.chromaticAccent,
    this.radius = 999,
    this.useBackdropBlur = false,
    this.enableRgbRim = false,
    this.interactiveFlex = false,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return LiquidGlassSurface(
      borderRadius: BorderRadius.circular(radius),
      blurSigma: blurSigma,
      tintColor: tintColor,
      chromaticAccent: chromaticAccent,
      padding: padding,
      useBackdropBlur: useBackdropBlur,
      enableRgbRim: enableRgbRim,
      interactiveFlex: interactiveFlex,
      child: child,
    );
  }
}

/// Crisp iOS top bar with optional soft mist fade gradient behind sticky titles.
class LiquidGlassTopEdgeBar extends ConsumerWidget {
  final double? height;
  final EdgeInsetsGeometry? padding;
  final Widget child;
  final bool showBorder;
  final bool softFadeMask;

  const LiquidGlassTopEdgeBar({
    super.key,
    this.height,
    this.padding,
    required this.child,
    this.showBorder = true,
    this.softFadeMask = false,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final bg = AppColors.bgOf(context);
    final blurEnabled = ref.watch(settingsProvider.select((s) => s.glassBlurEnabled));
    final content = padding != null ? Padding(padding: padding!, child: child) : child;

    if (softFadeMask) {
      return ClipRect(
        child: BackdropFilter(
          filter: ImageFilter.blur(
            sigmaX: blurEnabled ? 14 : 0,
            sigmaY: blurEnabled ? 14 : 0,
          ),
          child: Container(
            height: height,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  bg.withAlpha(242),
                  bg.withAlpha(206),
                  bg.withAlpha(96),
                  bg.withAlpha(0),
                ],
                stops: const [0.0, 0.56, 0.84, 1.0],
              ),
            ),
            child: content,
          ),
        ),
      );
    }

    return Container(
      height: height,
      decoration: BoxDecoration(
        color: bg.withAlpha(242),
        border: showBorder
            ? Border(
                bottom: BorderSide(
                  color: AppColors.hairlineOf(context),
                  width: 0.6,
                ),
              )
            : null,
      ),
      child: content,
    );
  }
}

/// Sticky header with clean iOS translucent fill & hairline bottom divider as you scroll.
class StickyLiquidGlassHeader extends ConsumerWidget {
  final ValueNotifier<double> scrollOffset;
  final double height;
  final Widget child;

  const StickyLiquidGlassHeader({
    super.key,
    required this.scrollOffset,
    required this.height,
    required this.child,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isDark = AppColors.isDark(context);
    final bg = AppColors.bgOf(context);

    return ValueListenableBuilder<double>(
      valueListenable: scrollOffset,
      builder: (context, offset, headerChild) {
        final t = ((offset - 4) / 28).clamp(0.0, 1.0);
        if (t <= 0.02) {
          return SizedBox(height: height, child: headerChild);
        }

        return Container(
          height: height,
          decoration: BoxDecoration(
            color: bg.withAlpha((t * 244).round()),
            border: t > 0.12
                ? Border(
                    bottom: BorderSide(
                      color: isDark
                          ? Colors.white.withAlpha((t * 32).round())
                          : const Color(0xFF1D2430).withAlpha((t * 24).round()),
                      width: 0.65,
                    ),
                  )
                : null,
          ),
          child: headerChild,
        );
      },
      child: child,
    );
  }
}

/// Tactile spring-physics feedback wrapper using damped SpringSimulation.
class LiquidGlassTap extends ConsumerStatefulWidget {
  final Widget child;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final double pressedScale;
  final bool haptic;

  const LiquidGlassTap({
    super.key,
    required this.child,
    this.onTap,
    this.onLongPress,
    this.pressedScale = 0.955,
    this.haptic = true,
  });

  @override
  ConsumerState<LiquidGlassTap> createState() => _LiquidGlassTapState();
}

class _LiquidGlassTapState extends ConsumerState<LiquidGlassTap>
    with SingleTickerProviderStateMixin {
  late final AnimationController _springCtrl;

  static const _spring = SpringDescription(
    mass: 1.0,
    stiffness: 420.0,
    damping: 26.0,
  );

  @override
  void initState() {
    super.initState();
    _springCtrl = AnimationController(
      vsync: this,
      value: 1.0,
      lowerBound: 0.85,
      upperBound: 1.10,
    );
  }

  @override
  void dispose() {
    _springCtrl.dispose();
    super.dispose();
  }

  void _animateTo(double target) {
    final sim = SpringSimulation(_spring, _springCtrl.value, target, 0.0);
    _springCtrl.animateWith(sim);
  }

  @override
  Widget build(BuildContext context) {
    final hapticsOn = ref.watch(
      settingsProvider.select((s) => s.hapticsEnabled),
    );

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: (_) => _animateTo(widget.pressedScale),
      onTapUp: (_) => _animateTo(1.0),
      onTapCancel: () => _animateTo(1.0),
      onTap: widget.onTap == null
          ? null
          : () {
              if (widget.haptic && hapticsOn) {
                HapticFeedback.selectionClick();
              }
              widget.onTap!();
            },
      onLongPress: widget.onLongPress == null
          ? null
          : () {
              if (widget.haptic && hapticsOn) {
                HapticFeedback.mediumImpact();
              }
              widget.onLongPress!();
            },
      child: ScaleTransition(
        scale: _springCtrl,
        child: widget.child,
      ),
    );
  }
}

/// Lightweight authentic iOS 50x30 capsule toggle switch with zero shader lag.
class LiquidGlassToggleSwitch extends ConsumerWidget {
  final bool value;
  final ValueChanged<bool>? onChanged;
  final Color? activeColor;
  final Color? inactiveColor;
  final bool reserveSwellRoom;

  const LiquidGlassToggleSwitch({
    super.key,
    required this.value,
    required this.onChanged,
    this.activeColor,
    this.inactiveColor,
    this.reserveSwellRoom = true,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isDark = AppColors.isDark(context);
    final accent = activeColor ??
        (isDark ? Colors.white : const Color(0xFF141619));
    final thumb = (value && isDark && activeColor == null)
        ? const Color(0xFF141619)
        : Colors.white;
    final offTrack = inactiveColor ??
        (isDark ? Colors.white.withAlpha(42) : const Color(0xFFD5D9DF));

    return GestureDetector(
      onTap: onChanged == null
          ? null
          : () {
              if (ref.read(settingsProvider).hapticsEnabled) {
                HapticFeedback.selectionClick();
              }
              onChanged!(!value);
            },
      child: Opacity(
        opacity: onChanged == null ? 0.50 : 1.0,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 210),
          curve: Curves.easeOutCubic,
          width: 50,
          height: 30,
          padding: const EdgeInsets.all(2.5),
          decoration: BoxDecoration(
            color: value ? accent : offTrack,
            borderRadius: BorderRadius.circular(999),
            border: Border.all(
              color: value
                  ? Colors.transparent
                  : (isDark
                      ? Colors.white.withAlpha(24)
                      : Colors.black.withAlpha(14)),
              width: 0.65,
            ),
          ),
          child: AnimatedAlign(
            duration: const Duration(milliseconds: 210),
            curve: Curves.easeOutCubic,
            alignment: value ? Alignment.centerRight : Alignment.centerLeft,
            child: Container(
              width: 25,
              height: 25,
              decoration: BoxDecoration(
                color: thumb,
                shape: BoxShape.circle,
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withAlpha(isDark ? 70 : 34),
                    blurRadius: 4,
                    offset: const Offset(0, 1.5),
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

/// Drop-in Liquid Glass Switch tile replacing Material SwitchListTile.
class LiquidGlassSwitchTile extends StatelessWidget {
  final Widget? secondary;
  final Widget title;
  final Widget? subtitle;
  final bool value;
  final ValueChanged<bool>? onChanged;
  final EdgeInsetsGeometry contentPadding;
  final Color? activeColor;

  const LiquidGlassSwitchTile({
    super.key,
    this.secondary,
    required this.title,
    this.subtitle,
    required this.value,
    required this.onChanged,
    this.contentPadding = const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
    this.activeColor,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onChanged == null ? null : () => onChanged!(!value),
      borderRadius: BorderRadius.circular(18),
      child: Padding(
        padding: contentPadding,
        child: Row(
          children: [
            if (secondary != null) ...[
              secondary!,
              const SizedBox(width: 14),
            ],
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  DefaultTextStyle.merge(
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      color: AppColors.inkOf(context),
                    ),
                    child: title,
                  ),
                  if (subtitle != null) ...[
                    const SizedBox(height: 2),
                    DefaultTextStyle.merge(
                      style: TextStyle(
                        fontSize: 12.5,
                        color: AppColors.subOf(context),
                        height: 1.3,
                      ),
                      child: subtitle!,
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(width: 12),
            LiquidGlassToggleSwitch(
              value: value,
              onChanged: onChanged,
              activeColor: activeColor,
              reserveSwellRoom: true,
            ),
          ],
        ),
      ),
    );
  }
}

/// Clean iOS-style slider with elevated white circular thumb & crisp track contrast.
class LiquidGlassRangeSlider extends ConsumerWidget {
  final double value;
  final ValueChanged<double> onChanged;
  final ValueChanged<double>? onChangeStart;
  final ValueChanged<double>? onChangeEnd;
  final double min;
  final double max;
  final Color? activeColor;
  final Color? inactiveColor;
  final Widget? minimumIcon;
  final Widget? maximumIcon;
  final bool compact;

  const LiquidGlassRangeSlider({
    super.key,
    required this.value,
    required this.onChanged,
    this.onChangeStart,
    this.onChangeEnd,
    this.min = 0.0,
    this.max = 1.0,
    this.activeColor,
    this.inactiveColor,
    this.minimumIcon,
    this.maximumIcon,
    this.compact = false,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isDark = AppColors.isDark(context);
    final accent = activeColor ?? (isDark ? Colors.white : const Color(0xFF141619));
    final offTrack = inactiveColor ??
        (isDark ? Colors.white.withAlpha(40) : Colors.black.withAlpha(22));
    final clampedVal = value.clamp(min, max).toDouble();

    final slider = SliderTheme(
      data: SliderTheme.of(context).copyWith(
        trackHeight: compact ? 3.5 : 4.2,
        activeTrackColor: accent,
        inactiveTrackColor: offTrack,
        thumbColor: Colors.white,
        overlayColor: accent.withAlpha(24),
        thumbShape: RoundSliderThumbShape(
          enabledThumbRadius: compact ? 9.5 : 11.5,
          elevation: 3.0,
          pressedElevation: 5.0,
        ),
      ),
      child: Slider(
        value: clampedVal,
        min: min,
        max: max,
        onChanged: onChanged,
        onChangeStart: onChangeStart,
        onChangeEnd: onChangeEnd,
      ),
    );

    if (minimumIcon == null && maximumIcon == null) {
      return slider;
    }

    return Row(
      children: [
        if (minimumIcon != null) ...[
          minimumIcon!,
          const SizedBox(width: 6),
        ],
        Expanded(child: slider),
        if (maximumIcon != null) ...[
          const SizedBox(width: 6),
          maximumIcon!,
        ],
      ],
    );
  }
}

/// Realistic spinning vinyl record ("Piringan Musik Muter") with smooth
/// angular acceleration & deceleration synced to `isPlaying`, concentric
/// groove reflections, and pivoting turntable tonearm.
class SpinningVinylDisc extends StatefulWidget {
  final String? artworkUrl;
  final double size;
  final bool isPlaying;
  final Color accentColor;
  final bool showTonearm;
  final VoidCallback? onTap;

  const SpinningVinylDisc({
    super.key,
    required this.artworkUrl,
    required this.size,
    required this.isPlaying,
    required this.accentColor,
    this.showTonearm = true,
    this.onTap,
  });

  @override
  State<SpinningVinylDisc> createState() => _SpinningVinylDiscState();
}

class _SpinningVinylDiscState extends State<SpinningVinylDisc>
    with SingleTickerProviderStateMixin {
  late final AnimationController _spinCtrl;
  bool _tickerActive = true;

  @override
  void initState() {
    super.initState();
    _spinCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 5600),
    );
  }

  void _syncSpin() {
    final shouldSpin = widget.isPlaying && _tickerActive;
    if (shouldSpin && !_spinCtrl.isAnimating) {
      _spinCtrl.repeat();
    } else if (!shouldSpin && _spinCtrl.isAnimating) {
      _spinCtrl.stop();
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _tickerActive = TickerMode.valuesOf(context).enabled;
    _syncSpin();
  }

  @override
  void didUpdateWidget(covariant SpinningVinylDisc oldWidget) {
    super.didUpdateWidget(oldWidget);
    _syncSpin();
  }

  @override
  void dispose() {
    _spinCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.size;
    final isDark = AppColors.isDark(context);

    final platter = Container(
      width: s,
      height: s,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: const RadialGradient(
          colors: [
            Color(0xFF20242C),
            Color(0xFF0E1015),
            Color(0xFF171B22),
            Color(0xFF090B0E),
          ],
          stops: [0.0, 0.45, 0.78, 1.0],
        ),
        border: Border.all(
          color: Colors.white.withAlpha(36),
          width: 1.4,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withAlpha(140),
            blurRadius: 24,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Stack(
        alignment: Alignment.center,
        children: [
          Positioned.fill(
            child: CustomPaint(
              painter: _VinylGroovesPainter(accent: widget.accentColor),
            ),
          ),
          Container(
            width: s * 0.48,
            height: s * 0.48,
            padding: const EdgeInsets.all(3),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: widget.accentColor.withAlpha(190),
              border: Border.all(
                color: Colors.white.withAlpha(120),
                width: 1.2,
              ),
            ),
            child: ArtworkImage(
              url: widget.artworkUrl,
              size: s * 0.48,
              isCircle: true,
            ),
          ),
          Container(
            width: s * 0.11,
            height: s * 0.11,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: const Color(0xFF151820),
              border: Border.all(
                color: Colors.white.withAlpha(175),
                width: 1.8,
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withAlpha(120),
                  blurRadius: 4,
                ),
              ],
            ),
          ),
        ],
      ),
    );

    return GestureDetector(
      onTap: widget.onTap,
      child: SizedBox(
        width: s,
        height: s,
        child: Stack(
          alignment: Alignment.center,
          clipBehavior: Clip.none,
          children: [
            AnimatedContainer(
              duration: const Duration(milliseconds: 520),
              width: s * (widget.isPlaying ? 0.98 : 0.88),
              height: s * (widget.isPlaying ? 0.98 : 0.88),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                boxShadow: [
                  BoxShadow(
                    color: widget.accentColor.withAlpha(
                      widget.isPlaying ? (isDark ? 98 : 72) : 28,
                    ),
                    blurRadius: widget.isPlaying ? 40 : 20,
                    spreadRadius: widget.isPlaying ? 4 : -4,
                  ),
                ],
              ),
            ),
            RepaintBoundary(
              child: RotationTransition(
                turns: _spinCtrl,
                child: platter,
              ),
            ),
            if (widget.showTonearm)
              Positioned(
                top: -s * 0.04,
                right: s * 0.02,
                child: IgnorePointer(
                  child: TweenAnimationBuilder<double>(
                    tween: Tween<double>(
                      begin: 0.0,
                      end: widget.isPlaying ? 1.0 : 0.0,
                    ),
                    duration: const Duration(milliseconds: 520),
                    curve: Curves.easeOutCubic,
                    builder: (context, engage, _) {
                      final armAngle = lerpDouble(-0.44, 0.06, engage)!;
                      return Transform.rotate(
                        alignment: const Alignment(0.0, -0.78),
                        angle: armAngle,
                        child: CustomPaint(
                          size: Size(s * 0.24, s * 0.46),
                          painter: _TonearmPainter(accent: widget.accentColor),
                        ),
                      );
                    },
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Compact rotating vinyl disc badge for MiniPlayer & active TrackTiles.
class MiniSpinningVinyl extends StatefulWidget {
  final String? artworkUrl;
  final double size;
  final bool isPlaying;
  final Color accentColor;

  const MiniSpinningVinyl({
    super.key,
    required this.artworkUrl,
    required this.size,
    required this.isPlaying,
    this.accentColor = AppColors.horizonBlue,
  });

  @override
  State<MiniSpinningVinyl> createState() => _MiniSpinningVinylState();
}

class _MiniSpinningVinylState extends State<MiniSpinningVinyl>
    with SingleTickerProviderStateMixin {
  late final AnimationController _spinCtrl;
  bool _tickerActive = true;

  @override
  void initState() {
    super.initState();
    _spinCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 4600),
    );
  }

  void _syncSpin() {
    final shouldSpin = widget.isPlaying && _tickerActive;
    if (shouldSpin && !_spinCtrl.isAnimating) {
      _spinCtrl.repeat();
    } else if (!shouldSpin && _spinCtrl.isAnimating) {
      _spinCtrl.stop();
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _tickerActive = TickerMode.valuesOf(context).enabled;
    _syncSpin();
  }

  @override
  void didUpdateWidget(covariant MiniSpinningVinyl oldWidget) {
    super.didUpdateWidget(oldWidget);
    _syncSpin();
  }

  @override
  void dispose() {
    _spinCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.size;
    return RepaintBoundary(
      child: RotationTransition(
        turns: _spinCtrl,
        child: Container(
          width: s,
          height: s,
          padding: EdgeInsets.all((s * 0.12).clamp(3.0, 6.0)),
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: const SweepGradient(
              colors: [
                Color(0xFF141820),
                Color(0xFF2D3340),
                Color(0xFF10131A),
                Color(0xFF272D38),
                Color(0xFF141820),
              ],
            ),
            border: Border.all(
              color: widget.isPlaying
                  ? widget.accentColor.withAlpha(165)
                  : Colors.white.withAlpha(48),
              width: 1.2,
            ),
            boxShadow: [
              if (widget.isPlaying)
                BoxShadow(
                  color: widget.accentColor.withAlpha(88),
                  blurRadius: 10,
                ),
            ],
          ),
          child: Stack(
            alignment: Alignment.center,
            children: [
              ArtworkImage(
                url: widget.artworkUrl,
                size: s * 0.76,
                isCircle: true,
              ),
              Container(
                width: (s * 0.18).clamp(6.0, 10.0),
                height: (s * 0.18).clamp(6.0, 10.0),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: const Color(0xFF11141B),
                  border: Border.all(color: Colors.white.withAlpha(190), width: 1.1),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _VinylGroovesPainter extends CustomPainter {
  final Color accent;
  const _VinylGroovesPainter({required this.accent});

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final maxR = size.shortestSide * 0.48;
    final minR = size.shortestSide * 0.255;

    final groovePaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.75;

    const ringCount = 14;
    for (var i = 0; i < ringCount; i++) {
      final t = i / (ringCount - 1);
      final r = lerpDouble(minR, maxR, t)!;
      groovePaint.color = i.isEven
          ? Colors.white.withAlpha(16)
          : Colors.black.withAlpha(68);
      canvas.drawCircle(center, r, groovePaint);
    }

    // Specular light sheen wedge across the vinyl surface
    final sheenPaint = Paint()
      ..shader = SweepGradient(
        colors: [
          Colors.transparent,
          Colors.white.withAlpha(32),
          accent.withAlpha(24),
          Colors.transparent,
          Colors.white.withAlpha(26),
          Colors.transparent,
        ],
        stops: const [0.0, 0.14, 0.22, 0.48, 0.68, 1.0],
      ).createShader(Offset.zero & size);

    canvas.drawCircle(center, maxR, sheenPaint);
  }

  @override
  bool shouldRepaint(covariant _VinylGroovesPainter oldDelegate) =>
      oldDelegate.accent != accent;
}

class _TonearmPainter extends CustomPainter {
  final Color accent;
  const _TonearmPainter({required this.accent});

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final pivot = Offset(w * 0.62, h * 0.12);

    // Pivot base
    canvas.drawCircle(
      pivot,
      w * 0.22,
      Paint()
        ..color = const Color(0xFF282E3A)
        ..style = PaintingStyle.fill,
    );
    canvas.drawCircle(
      pivot,
      w * 0.22,
      Paint()
        ..color = Colors.white.withAlpha(140)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2,
    );

    // Metallic arm shaft
    final elbow = Offset(w * 0.56, h * 0.62);
    final tip = Offset(w * 0.30, h * 0.88);
    final armPath = Path()
      ..moveTo(pivot.dx, pivot.dy)
      ..lineTo(elbow.dx, elbow.dy)
      ..lineTo(tip.dx, tip.dy);

    canvas.drawPath(
      armPath,
      Paint()
        ..color = Colors.black.withAlpha(105)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 5.5
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
    canvas.drawPath(
      armPath,
      Paint()
        ..color = const Color(0xFFD5DCE6)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3.6
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );

    // Cartridge head at tip
    canvas.save();
    canvas.translate(tip.dx, tip.dy);
    canvas.rotate(0.55);
    final headRect = RRect.fromRectAndRadius(
      Rect.fromCenter(center: Offset.zero, width: 10, height: 18),
      const Radius.circular(3.5),
    );
    canvas.drawRRect(headRect, Paint()..color = const Color(0xFF1B1F27));
    canvas.drawRRect(
      headRect,
      Paint()
        ..color = accent.withAlpha(220)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2,
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _TonearmPainter oldDelegate) =>
      oldDelegate.accent != accent;
}

/// Smooth reactive harmonic audio wave bars for Now Playing / Ambient Mode.
class HarmonicSpectrumBars extends StatefulWidget {
  final bool isPlaying;
  final Color color;
  final int barCount;
  final double height;

  const HarmonicSpectrumBars({
    super.key,
    required this.isPlaying,
    required this.color,
    this.barCount = 24,
    this.height = 34,
  });

  @override
  State<HarmonicSpectrumBars> createState() => _HarmonicSpectrumBarsState();
}

class _HarmonicSpectrumBarsState extends State<HarmonicSpectrumBars>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;
  bool _tickerActive = true;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1400),
    );
  }

  void _syncTicker() {
    final shouldRun = widget.isPlaying && _tickerActive;
    if (shouldRun && !_ctrl.isAnimating) {
      _ctrl.repeat();
    } else if (!shouldRun && _ctrl.isAnimating) {
      _ctrl.stop();
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _tickerActive = TickerMode.valuesOf(context).enabled;
    _syncTicker();
  }

  @override
  void didUpdateWidget(covariant HarmonicSpectrumBars oldWidget) {
    super.didUpdateWidget(oldWidget);
    _syncTicker();
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: SizedBox(
        height: widget.height,
      child: AnimatedBuilder(
        animation: _ctrl,
        builder: (context, _) {
          final phase = _ctrl.value * math.pi * 2;
          return Row(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: List.generate(widget.barCount, (i) {
              final norm = (i / math.max(1, widget.barCount - 1));
              final bell = math.sin(norm * math.pi);
              final wave = widget.isPlaying
                  ? (0.32 +
                      0.68 *
                          (0.5 +
                              0.5 *
                                  math.sin(phase * (1.0 + (i % 3) * 0.5) +
                                      i * 0.72)))
                  : 0.16;
              final h = (widget.height * (0.14 + 0.86 * bell * wave))
                  .clamp(4.0, widget.height);
              return Container(
                width: 3.2,
                height: h,
                margin: const EdgeInsets.symmetric(horizontal: 2),
                decoration: BoxDecoration(
                  color: widget.color.withAlpha(
                    widget.isPlaying ? (130 + (bell * 120).round()) : 90,
                  ),
                  borderRadius: BorderRadius.circular(99),
                ),
              );
            }),
          );
        },
      ),
      ),
    );
  }
}

/// Authentic iOS Settings / Apple Music rounded squircle icon badge
class IosSquircleBadge extends StatelessWidget {
  final IconData icon;
  final Color color;
  final double size;
  final double iconSize;

  const IosSquircleBadge({
    super.key,
    required this.icon,
    required this.color,
    this.size = 30,
    this.iconSize = 17,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: ShapeDecoration(
        shape: ContinuousRectangleBorder(
          borderRadius: BorderRadius.circular(size * 0.56),
        ),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color.lerp(color, Colors.white, 0.16) ?? color,
            color,
          ],
        ),
        shadows: [
          BoxShadow(
            color: color.withAlpha(65),
            blurRadius: 8,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Center(
        child: Icon(icon, color: Colors.white, size: iconSize),
      ),
    );
  }
}

class LiquidGlassAmbientBackground extends StatelessWidget {
  final Color? accentColor;
  final Widget child;

  const LiquidGlassAmbientBackground({
    super.key,
    this.accentColor,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = AppColors.isDark(context);
    final baseBg = AppColors.bgOf(context);
    final accent = accentColor;
    final effectiveAccent = accent ??
        (isDark ? const Color(0xFF283446) : const Color(0xFFD5DAB8));
    final secondary = accent != null
        ? HSLColor.fromColor(accent)
            .withHue((HSLColor.fromColor(accent).hue + 140) % 360)
            .withSaturation(0.55)
            .toColor()
        : null;

    return Stack(
      children: [
        Positioned.fill(
          child: ColoredBox(color: baseBg),
        ),
        Positioned.fill(
          child: IgnorePointer(
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 520),
              decoration: BoxDecoration(
                gradient: RadialGradient(
                  center: const Alignment(-0.25, -0.92),
                  radius: 1.05,
                  colors: [
                    effectiveAccent.withAlpha(
                      accent == null
                          ? (isDark ? 38 : 68)
                          : (isDark ? 52 : 34),
                    ),
                    effectiveAccent.withAlpha(
                      accent == null
                          ? (isDark ? 12 : 24)
                          : (isDark ? 16 : 10),
                    ),
                    Colors.transparent,
                  ],
                  stops: const [0.0, 0.42, 1.0],
                ),
              ),
            ),
          ),
        ),
        if (secondary != null)
          Positioned.fill(
            child: IgnorePointer(
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 620),
                decoration: BoxDecoration(
                  gradient: RadialGradient(
                    center: const Alignment(0.75, 0.85),
                    radius: 1.10,
                    colors: [
                      secondary.withAlpha(isDark ? 28 : 10),
                      Colors.transparent,
                    ],
                    stops: const [0.0, 1.0],
                  ),
                ),
              ),
            ),
          ),
        child,
      ],
    );
  }
}

/// Fast 120fps Liquid Glass card for scrolling lists and grouped sections
/// without stacking BackdropFilters.
class LiquidGlassCard extends StatelessWidget {
  final Widget child;
  final double radius;
  final Color? tintColor;
  final Color? chromaticAccent;
  final EdgeInsetsGeometry? padding;
  final EdgeInsetsGeometry? margin;
  final bool showBorder;
  final Gradient? gradient;
  final List<BoxShadow>? shadows;

  const LiquidGlassCard({
    super.key,
    required this.child,
    this.radius = 22,
    this.tintColor,
    this.chromaticAccent,
    this.padding,
    this.margin,
    this.showBorder = true,
    this.gradient,
    this.shadows,
  });

  @override
  Widget build(BuildContext context) {
    return LiquidGlassSurface(
      borderRadius: BorderRadius.circular(radius),
      blurSigma: 0,
      useBackdropBlur: false,
      tintColor: tintColor,
      chromaticAccent: chromaticAccent,
      padding: padding,
      margin: margin,
      showBorder: showBorder,
      gradient: gradient,
      shadows: shadows,
      child: child,
    );
  }
}

/// Living Percikan flame icon with smooth organic flicker & rising ember sparks.
class PercikanFlameIcon extends StatefulWidget {
  final double size;
  final bool animate;

  const PercikanFlameIcon({
    super.key,
    this.size = 44,
    this.animate = true,
  });

  @override
  State<PercikanFlameIcon> createState() => _PercikanFlameIconState();
}

class _PercikanFlameIconState extends State<PercikanFlameIcon>
    with SingleTickerProviderStateMixin {
  static const int _sparkCount = 7;
  late final AnimationController _ctrl;
  bool _tickerEnabled = true;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2800),
    );
  }

  void _syncAnimation() {
    final shouldRun = widget.animate && _tickerEnabled;
    if (shouldRun && !_ctrl.isAnimating) {
      _ctrl.repeat();
    } else if (!shouldRun && _ctrl.isAnimating) {
      _ctrl.stop();
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _tickerEnabled = TickerMode.valuesOf(context).enabled;
    _syncAnimation();
  }

  @override
  void didUpdateWidget(covariant PercikanFlameIcon oldWidget) {
    super.didUpdateWidget(oldWidget);
    _syncAnimation();
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.size;
    return RepaintBoundary(
      child: SizedBox(
        width: s,
        height: s,
        child: AnimatedBuilder(
          animation: _ctrl,
          builder: (context, _) {
            final t = _ctrl.value;
            final pulse = widget.animate
                ? (0.88 + 0.12 * math.sin(t * math.pi * 4))
                : 1.0;
            return Stack(
              alignment: Alignment.center,
              clipBehavior: Clip.none,
              children: [
                Container(
                  width: s * 1.24 * pulse,
                  height: s * 1.24 * pulse,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: RadialGradient(
                      colors: [
                        const Color(0xFFFF7A18).withAlpha((68 * pulse).round()),
                        const Color(0xFFFFB84D).withAlpha((28 * pulse).round()),
                        Colors.transparent,
                      ],
                    ),
                  ),
                ),
                CustomPaint(
                  size: Size.square(s),
                  painter: _PercikanFlamePainter(
                    phase: t,
                    sparkCount: widget.animate ? _sparkCount : 0,
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _PercikanFlamePainter extends CustomPainter {
  final double phase;
  final int sparkCount;

  const _PercikanFlamePainter({
    this.phase = 0.0,
    this.sparkCount = 8,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final sway = sparkCount > 0 ? math.sin(phase * math.pi * 4) * w * 0.028 : 0.0;
    final tipLift = sparkCount > 0 ? math.cos(phase * math.pi * 6) * h * 0.024 : 0.0;

    final outer = Path()
      ..moveTo(w * 0.52 + sway * 1.15, h * 0.08 + tipLift)
      ..cubicTo(w * 0.62 + sway, h * 0.25, w * 0.84, h * 0.38, w * 0.82, h * 0.63)
      ..cubicTo(w * 0.80, h * 0.83, w * 0.66, h * 0.92, w * 0.50, h * 0.92)
      ..cubicTo(w * 0.30, h * 0.92, w * 0.18, h * 0.78, w * 0.20, h * 0.58)
      ..cubicTo(w * 0.22, h * 0.43, w * 0.34, h * 0.33, w * 0.38 - sway * 0.4, h * 0.22)
      ..cubicTo(w * 0.41, h * 0.32, w * 0.45, h * 0.34, w * 0.47, h * 0.26)
      ..cubicTo(w * 0.49, h * 0.18, w * 0.50 + sway * 0.5, h * 0.13, w * 0.52 + sway * 1.15, h * 0.08 + tipLift)
      ..close();

    final outerPaint = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [Color(0xFFFF6814), Color(0xFFFF9A2E)],
      ).createShader(Rect.fromLTWH(0, 0, w, h));
    canvas.drawPath(outer, outerPaint);

    final mid = Path()
      ..moveTo(w * 0.53 + sway * 0.7, h * 0.35 + tipLift * 0.6)
      ..cubicTo(w * 0.64, h * 0.48, w * 0.72, h * 0.58, w * 0.70, h * 0.71)
      ..cubicTo(w * 0.68, h * 0.84, w * 0.59, h * 0.89, w * 0.50, h * 0.89)
      ..cubicTo(w * 0.37, h * 0.89, w * 0.30, h * 0.79, w * 0.32, h * 0.66)
      ..cubicTo(w * 0.34, h * 0.54, w * 0.45, h * 0.47, w * 0.53 + sway * 0.7, h * 0.35 + tipLift * 0.6)
      ..close();

    canvas.drawPath(mid, Paint()..color = const Color(0xFFFFBA3B));

    final core = Path()
      ..moveTo(w * 0.51 - sway * 0.3, h * 0.58)
      ..cubicTo(w * 0.58, h * 0.66, w * 0.62, h * 0.73, w * 0.60, h * 0.80)
      ..cubicTo(w * 0.58, h * 0.86, w * 0.54, h * 0.88, w * 0.49, h * 0.88)
      ..cubicTo(w * 0.43, h * 0.88, w * 0.40, h * 0.82, w * 0.41, h * 0.75)
      ..cubicTo(w * 0.42, h * 0.68, w * 0.47, h * 0.64, w * 0.51 - sway * 0.3, h * 0.58)
      ..close();

    canvas.drawPath(core, Paint()..color = const Color(0xFFFFF1A6));

    if (sparkCount > 0) {
      final sparkPaint = Paint()..style = PaintingStyle.fill;
      final glowPaint = Paint()..style = PaintingStyle.fill;
      for (var i = 0; i < sparkCount; i++) {
        final seed = (i * 0.6180339887) % 1.0;
        final life = (phase + seed) % 1.0;
        final alpha = math.sin(life * math.pi).clamp(0.0, 1.0);
        if (alpha <= 0.04) continue;

        final lane = ((i % 5) - 2) * 0.14;
        final startX = w * (0.50 + lane * 0.55);
        final driftX = math.sin((life * 5.2) + i * 1.7) * w * 0.11 + lane * w * 0.25 * life;
        final sx = startX + driftX;
        final sy = h * (0.52 - life * 0.62);
        final r = ((i % 3 == 0 ? 1.85 : 1.25) * (size.width / 44.0) * (1.0 - life * 0.45))
            .clamp(0.7, 3.0);

        final color = Color.lerp(
          const Color(0xFFFFF4B8),
          const Color(0xFFFF6A00),
          life,
        )!;

        glowPaint.color = color.withAlpha((alpha * 95).round());
        canvas.drawCircle(Offset(sx, sy), r * 2.2, glowPaint);

        sparkPaint.color = color.withAlpha((alpha * 245).round());
        canvas.drawCircle(Offset(sx, sy), r, sparkPaint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _PercikanFlamePainter oldDelegate) =>
      oldDelegate.phase != phase || oldDelegate.sparkCount != sparkCount;
}

/// Compact Percikan streak banner shared across Beranda and Kamu
class PercikanBannerCard extends StatelessWidget {
  final int streakDays;
  final VoidCallback onTap;

  const PercikanBannerCard({
    super.key,
    required this.streakDays,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final ink = AppColors.inkOf(context);
    final sub = AppColors.subOf(context);
    final isDark = AppColors.isDark(context);

    return LiquidGlassTap(
      onTap: onTap,
      child: LiquidGlassCard(
        radius: 20,
        showBorder: true,
        tintColor: isDark ? const Color(0xFF181B22) : const Color(0xFFFFFFFF),
        gradient: RadialGradient(
          center: const Alignment(-0.78, 0.0),
          radius: 0.82,
          colors: [
            const Color(0xFFFF8C24).withAlpha(isDark ? 34 : 20),
            Colors.transparent,
          ],
        ),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
        child: Row(
          children: [
            const PercikanFlameIcon(size: 46),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.baseline,
                    textBaseline: TextBaseline.alphabetic,
                    children: [
                      Text(
                        '$streakDays',
                        style: TextStyle(
                          fontSize: 19,
                          fontWeight: FontWeight.w800,
                          color: ink,
                        ),
                      ),
                      const SizedBox(width: 6),
                      Flexible(
                        child: Text(
                          'hari berturut-turut',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w500,
                            color: sub,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 1),
                  Text(
                    'Percikan',
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w500,
                      color: sub,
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

/// Crisp iOS inset bottom sheet with hairline top border and smooth 120fps opening.
Future<T?> showLiquidGlassSheet<T>({
  required BuildContext context,
  required WidgetBuilder builder,
  bool isScrollControlled = true,
  double maxHeightFactor = 0.90,
}) {
  final isDark = AppColors.isDark(context);
  final surface = isDark ? const Color(0xFF14161B) : const Color(0xFFFDFDFE);
  final hairline = AppColors.borderOf(context);
  final handleColor = isDark ? Colors.white.withAlpha(88) : const Color(0xFFB4BAC4);

  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: isScrollControlled,
    useSafeArea: true,
    backgroundColor: Colors.transparent,
    barrierColor: Colors.black.withAlpha(isDark ? 150 : 84),
    builder: (ctx) {
      final maxH = MediaQuery.of(ctx).size.height * maxHeightFactor;
      return Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(ctx).bottom),
        child: Container(
          constraints: BoxConstraints(maxHeight: maxH),
          decoration: BoxDecoration(
            color: surface,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
            border: Border(
              top: BorderSide(color: hairline, width: 0.75),
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withAlpha(isDark ? 115 : 28),
                blurRadius: 24,
                offset: const Offset(0, -5),
              ),
            ],
          ),
          child: SafeArea(
            top: false,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const SizedBox(height: 10),
                Container(
                  width: 38,
                  height: 4.5,
                  decoration: BoxDecoration(
                    color: handleColor,
                    borderRadius: BorderRadius.circular(99),
                  ),
                ),
                const SizedBox(height: 8),
                Flexible(child: builder(ctx)),
              ],
            ),
          ),
        ),
      );
    },
  );
}

/// Crisp iOS-style alert dialog with hairline border and high-contrast legibility.
Future<T?> showArchysGlassDialog<T>({
  required BuildContext context,
  Widget? icon,
  Widget? title,
  Widget? content,
  List<Widget>? actions,
  List<Widget> Function(BuildContext dialogContext)? actionsBuilder,
}) {
  final isDark = AppColors.isDark(context);
  final ink = AppColors.inkOf(context);
  final sub = AppColors.subOf(context);
  final surface = isDark ? const Color(0xFF17191F) : const Color(0xFFFCFCFD);
  final hairline = AppColors.borderOf(context);

  return showDialog<T>(
    context: context,
    barrierColor: Colors.black.withAlpha(isDark ? 145 : 78),
    builder: (dialogCtx) => AlertDialog(
      backgroundColor: surface,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(24),
        side: BorderSide(color: hairline, width: 0.75),
      ),
      icon: icon,
      title: title,
      titleTextStyle: TextStyle(
        fontSize: 18.5,
        fontWeight: FontWeight.w800,
        color: ink,
      ),
      content: content,
      contentTextStyle: TextStyle(
        fontSize: 14,
        color: sub,
        height: 1.4,
      ),
      actions: actionsBuilder != null ? actionsBuilder(dialogCtx) : actions,
    ),
  );
}

/// Authentic iOS inset-grouped uppercase section header.
class IosSectionHeader extends StatelessWidget {
  final String title;
  final Widget? trailing;
  final EdgeInsetsGeometry padding;

  const IosSectionHeader({
    super.key,
    required this.title,
    this.trailing,
    this.padding = const EdgeInsets.fromLTRB(16, 4, 16, 7),
  });

  @override
  Widget build(BuildContext context) {
    final sub = AppColors.subOf(context);
    return Padding(
      padding: padding,
      child: Row(
        children: [
          Expanded(
            child: Text(
              title.toUpperCase(),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 12.2,
                fontWeight: FontWeight.w600,
                letterSpacing: 0.45,
                color: sub,
              ),
            ),
          ),
          if (trailing != null) trailing!,
        ],
      ),
    );
  }
}

/// Authentic iOS inset-grouped list card with hairline dividers between rows.
class IosGroupedListCard extends StatelessWidget {
  final List<Widget> children;
  final double radius;
  final Color? chromaticAccent;
  final EdgeInsetsGeometry? margin;
  final double dividerIndent;

  const IosGroupedListCard({
    super.key,
    required this.children,
    this.radius = 20,
    this.chromaticAccent,
    this.margin,
    this.dividerIndent = 58,
  });

  @override
  Widget build(BuildContext context) {
    final dividerColor = AppColors.hairlineOf(context);
    final spaced = <Widget>[];
    for (var i = 0; i < children.length; i++) {
      spaced.add(children[i]);
      if (i < children.length - 1) {
        spaced.add(
          Divider(
            height: 0.6,
            thickness: 0.6,
            indent: dividerIndent,
            color: dividerColor,
          ),
        );
      }
    }
    return LiquidGlassCard(
      radius: radius,
      chromaticAccent: chromaticAccent,
      margin: margin,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: spaced,
      ),
    );
  }
}

/// Authentic iOS multi-segment control with subtle vertical hairline dividers
/// between unselected segments and a raised pill thumb (matching Poster/Export sheets).
class IosSegmentedControl<T> extends StatelessWidget {
  final List<({T value, String label})> segments;
  final T value;
  final ValueChanged<T> onChanged;
  final bool darkSurface;
  final double height;

  const IosSegmentedControl({
    super.key,
    required this.segments,
    required this.value,
    required this.onChanged,
    this.darkSurface = false,
    this.height = 40,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = darkSurface || AppColors.isDark(context);
    final trackColor = isDark
        ? Colors.white.withAlpha(24)
        : const Color(0xFFEBECEE);
    final thumbColor = isDark
        ? Colors.white.withAlpha(46)
        : Colors.white;
    final activeText = isDark ? Colors.white : const Color(0xFF101216);
    final inactiveText = isDark
        ? Colors.white.withAlpha(200)
        : const Color(0xFF374151);
    final dividerColor = isDark
        ? Colors.white.withAlpha(36)
        : const Color(0xFFD1D5DB);
    final borderColor = isDark
        ? Colors.white.withAlpha(28)
        : const Color(0xFFDADDE3);

    final selectedIdx = segments.indexWhere((s) => s.value == value);

    return Container(
      height: height,
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: trackColor,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: borderColor, width: 0.6),
      ),
      child: Row(
        children: List.generate(segments.length, (i) {
          final item = segments[i];
          final isSelected = i == selectedIdx;
          final showRightDivider =
              i < segments.length - 1 && !isSelected && (i + 1) != selectedIdx;

          return Expanded(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () {
                HapticFeedback.selectionClick();
                onChanged(item.value);
              },
              child: Row(
                children: [
                  Expanded(
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 180),
                      curve: Curves.easeOutCubic,
                      decoration: BoxDecoration(
                        color: isSelected ? thumbColor : Colors.transparent,
                        borderRadius: BorderRadius.circular(999),
                        boxShadow: isSelected
                            ? [
                                BoxShadow(
                                  color: Colors.black.withAlpha(isDark ? 45 : 16),
                                  blurRadius: 6,
                                  offset: const Offset(0, 1.5),
                                ),
                              ]
                            : null,
                      ),
                      child: Center(
                        child: Text(
                          item.label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 13.5,
                            fontWeight:
                                isSelected ? FontWeight.w700 : FontWeight.w600,
                            color: isSelected ? activeText : inactiveText,
                          ),
                        ),
                      ),
                    ),
                  ),
                  if (showRightDivider)
                    Container(
                      width: 0.7,
                      height: height * 0.42,
                      color: dividerColor,
                    ),
                ],
              ),
            ),
          );
        }),
      ),
    );
  }
}

/// Centered dark translucent iOS HUD notification (e.g., checkmark + "Archys sudah versi terbaru (5.0.0).")
Future<void> showIosCenterHudToast(
  BuildContext context, {
  required String message,
  IconData icon = Icons.check_rounded,
  Duration duration = const Duration(milliseconds: 2200),
}) async {
  final overlay = Overlay.maybeOf(context);
  if (overlay == null) return;

  late OverlayEntry entry;
  entry = OverlayEntry(
    builder: (_) => Positioned.fill(
      child: IgnorePointer(
        child: Center(
          child: TweenAnimationBuilder<double>(
            tween: Tween(begin: 0.88, end: 1.0),
            duration: const Duration(milliseconds: 220),
            curve: Curves.easeOutBack,
            builder: (_, scale, child) => Transform.scale(
              scale: scale,
              child: child,
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(26),
              child: BackdropFilter(
                filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
                child: Container(
                  constraints: const BoxConstraints(maxWidth: 256, minWidth: 196),
                  padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 22),
                  decoration: BoxDecoration(
                    color: const Color(0xD8202226),
                    borderRadius: BorderRadius.circular(26),
                    border: Border.all(
                      color: Colors.white.withAlpha(36),
                      width: 0.75,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withAlpha(65),
                        blurRadius: 24,
                        offset: const Offset(0, 8),
                      ),
                    ],
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(icon, color: Colors.white, size: 42),
                      const SizedBox(height: 12),
                      Text(
                        message,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                          height: 1.32,
                          decoration: TextDecoration.none,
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
    ),
  );

  overlay.insert(entry);
  await Future<void>.delayed(duration);
  if (entry.mounted) entry.remove();
}

/// Authentic iOS frosted alert dialog with full-width horizontal + vertical hairline split buttons.
Future<bool?> showIosHairlineConfirmDialog(
  BuildContext context, {
  required String title,
  required String message,
  required String cancelLabel,
  required String confirmLabel,
  bool destructive = false,
}) {
  final isDark = AppColors.isDark(context);
  final bg = isDark ? const Color(0xF022252D) : const Color(0xF2EFEFF2);
  final hairline = isDark
      ? Colors.white.withAlpha(36)
      : const Color(0xFFCFD2D8);
  final ink = isDark ? Colors.white : const Color(0xFF101216);
  final sub = isDark ? Colors.white70 : const Color(0xFF4B5563);

  return showDialog<bool>(
    context: context,
    barrierColor: Colors.black.withAlpha(isDark ? 140 : 75),
    builder: (dctx) => Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 42),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(22),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 20, sigmaY: 20),
          child: Container(
            decoration: BoxDecoration(
              color: bg,
              borderRadius: BorderRadius.circular(22),
              border: Border.all(color: hairline, width: 0.7),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 22, 20, 18),
                  child: Column(
                    children: [
                      Text(
                        title,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                          color: ink,
                          letterSpacing: -0.25,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        message,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 14,
                          color: sub,
                          height: 1.35,
                        ),
                      ),
                    ],
                  ),
                ),
                Container(height: 0.7, color: hairline),
                SizedBox(
                  height: 48,
                  child: Row(
                    children: [
                      Expanded(
                        child: InkWell(
                          onTap: () => Navigator.pop(dctx, false),
                          child: Center(
                            child: Text(
                              cancelLabel,
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w500,
                                color: ink,
                              ),
                            ),
                          ),
                        ),
                      ),
                      Container(width: 0.7, height: 48, color: hairline),
                      Expanded(
                        child: InkWell(
                          onTap: () => Navigator.pop(dctx, true),
                          child: Center(
                            child: Text(
                              confirmLabel,
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w700,
                                color: destructive ? AppColors.iosRed : ink,
                              ),
                            ),
                          ),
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


