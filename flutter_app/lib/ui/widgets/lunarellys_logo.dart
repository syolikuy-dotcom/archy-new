import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../../core/theme/app_theme.dart';

/// Modern Archys acoustic emblem:
/// Clean rounded headphone/acoustic arch framing 3 rounded equalizer bars.
class ArchysHorizonLogo extends StatelessWidget {
  final double size;
  final Color? color;
  final Color? accentColor;
  final double animationProgress;

  const ArchysHorizonLogo({
    super.key,
    this.size = 76,
    this.color,
    this.accentColor,
    this.animationProgress = 1.0,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = AppColors.isDark(context);
    final activeColor = color ??
        (isDark ? const Color(0xFFFFFFFF) : const Color(0xFF111315));
    final secondaryAccent = accentColor ?? activeColor;

    return CustomPaint(
      size: Size.square(size),
      painter: _ArchysEmblemPainter(
        primaryColor: activeColor,
        accentColor: secondaryAccent,
        isDark: isDark,
        progress: animationProgress.clamp(0.0, 1.0),
      ),
    );
  }
}

/// Selectable 20-style rounded square launcher icon preview matching "Ikon aplikasi".
class ArchysAppIconTile extends StatelessWidget {
  final dynamic style; // AppIconStyle
  final double size;
  final bool selected;

  const ArchysAppIconTile({
    super.key,
    required this.style,
    this.size = 64,
    this.selected = false,
  });

  @override
  Widget build(BuildContext context) {
    final Color bgTop = style.bgTop as Color;
    final Color bgBottom = style.bgBottom as Color;
    final Color primary = style.primary as Color;
    final Color accent = style.accent as Color;
    final bool hasInnerBox = style.hasInnerBox as bool;

    return AnimatedContainer(
      duration: const Duration(milliseconds: 200),
      width: size,
      height: size,
      padding: EdgeInsets.all(selected ? 2.5 : 0),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(size * 0.27),
        border: selected
            ? Border.all(
                color: AppColors.isDark(context)
                    ? Colors.white
                    : const Color(0xFF111315),
                width: 2.2,
              )
            : null,
        boxShadow: selected
            ? [
                BoxShadow(
                  color: accent.withAlpha(80),
                  blurRadius: 12,
                  spreadRadius: -2,
                ),
              ]
            : null,
      ),
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(size * 0.23),
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [bgTop, bgBottom],
          ),
          border: Border.all(
            color: Colors.white.withAlpha(36),
            width: 0.7,
          ),
        ),
        child: Stack(
          alignment: Alignment.center,
          children: [
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              height: size * 0.44,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.vertical(
                    top: Radius.circular(size * 0.22),
                  ),
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Colors.white.withAlpha(40),
                      Colors.transparent,
                    ],
                  ),
                ),
              ),
            ),
            if (hasInnerBox)
              Container(
                width: size * 0.68,
                height: size * 0.68,
                decoration: BoxDecoration(
                  color: Colors.white.withAlpha(34),
                  borderRadius: BorderRadius.circular(size * 0.16),
                  border: Border.all(
                    color: Colors.white.withAlpha(95),
                    width: 0.8,
                  ),
                ),
              ),
            ArchysHorizonLogo(
              size: size * 0.62,
              color: primary,
              accentColor: accent,
            ),
          ],
        ),
      ),
    );
  }
}

class AnimatedArchysLogo extends StatefulWidget {
  final double size;
  final Color? color;
  final bool loopPulse;

  const AnimatedArchysLogo({
    super.key,
    this.size = 86,
    this.color,
    this.loopPulse = true,
  });

  @override
  State<AnimatedArchysLogo> createState() => _AnimatedArchysLogoState();
}

class _AnimatedArchysLogoState extends State<AnimatedArchysLogo>
    with TickerProviderStateMixin {
  late final AnimationController _revealCtrl;
  late final AnimationController _pulseCtrl;

  @override
  void initState() {
    super.initState();
    _revealCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    )..forward();

    _pulseCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2400),
    );
    if (widget.loopPulse) {
      _pulseCtrl.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _revealCtrl.dispose();
    _pulseCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: AnimatedBuilder(
        animation: Listenable.merge([_revealCtrl, _pulseCtrl]),
        builder: (context, _) {
          final reveal = Curves.easeOutCubic.transform(_revealCtrl.value);
          final breathe = widget.loopPulse
              ? 1.0 + (math.sin(_pulseCtrl.value * math.pi) * 0.03)
              : 1.0;

          return Transform.scale(
            scale: (0.86 + 0.14 * reveal) * breathe,
            child: Opacity(
              opacity: reveal.clamp(0.0, 1.0),
              child: ArchysHorizonLogo(
                size: widget.size,
                color: widget.color,
                animationProgress: reveal,
              ),
            ),
          );
        },
      ),
    );
  }
}

class _ArchysEmblemPainter extends CustomPainter {
  final Color primaryColor;
  final Color accentColor;
  final bool isDark;
  final double progress;

  const _ArchysEmblemPainter({
    required this.primaryColor,
    required this.accentColor,
    required this.isDark,
    required this.progress,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final cx = w * 0.5;
    final cy = h * 0.54;
    final t = Curves.easeOutCubic.transform(progress.clamp(0.0, 1.0));

    // 1. Clean upper acoustic/headphone arch matching Auvalys mark
    final archStroke = (w * 0.105).clamp(1.6, 12.0);
    final arcRadius = w * 0.36 * (0.76 + 0.24 * t);
    final arcRect = Rect.fromCircle(
      center: Offset(cx, cy),
      radius: arcRadius,
    );
    final arcPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = archStroke
      ..color = primaryColor.withAlpha((255 * progress).round().clamp(0, 255));
    // Rounded arch spanning cleanly around the 3 equalizer bars
    canvas.drawArc(
      arcRect,
      math.pi * 0.88,
      math.pi * 1.24 * t,
      false,
      arcPaint,
    );

    // 2. Three rounded vertical equalizer bars inside the arch (no orb dot)
    const barRatios = [0.27, 0.44, 0.33];
    final barW = (w * 0.108).clamp(1.6, 12.5);
    final gap = w * 0.068;
    final totalBarsW = (barW * 3) + (gap * 2);
    final startX = cx - totalBarsW * 0.5;
    final bottomY = cy + h * 0.23;

    for (var i = 0; i < 3; i++) {
      final localT = ((progress - i * 0.07) / 0.82).clamp(0.0, 1.0);
      final eased = Curves.easeOutBack.transform(localT);
      final barH = (h * barRatios[i] * eased).clamp(barW, h * 0.48);
      final x = startX + i * (barW + gap);
      final rect = RRect.fromRectAndRadius(
        Rect.fromLTWH(x, bottomY - barH, barW, barH),
        Radius.circular(barW * 0.5),
      );
      canvas.drawRRect(
        rect,
        Paint()
          ..color = (i == 1 ? accentColor : primaryColor)
              .withAlpha((255 * progress).round().clamp(0, 255)),
      );
    }
  }

  @override
  bool shouldRepaint(covariant _ArchysEmblemPainter oldDelegate) =>
      oldDelegate.primaryColor != primaryColor ||
      oldDelegate.accentColor != accentColor ||
      oldDelegate.isDark != isDark ||
      oldDelegate.progress != progress;
}

class ArchysLogo extends StatelessWidget {
  final double size;
  final bool animate;
  final Color? color;
  final Color? accentColor;

  const ArchysLogo({
    super.key,
    this.size = 48,
    this.animate = false,
    this.color,
    this.accentColor,
  });

  @override
  Widget build(BuildContext context) {
    if (animate) {
      return AnimatedArchysLogo(size: size, color: color);
    }
    return ArchysHorizonLogo(size: size, color: color, accentColor: accentColor);
  }
}

class AuvalysLogo extends ArchysLogo {
  const AuvalysLogo({
    super.key,
    super.size = 48,
    super.animate = false,
    super.color,
    super.accentColor,
  });
}

class AuvalysHorizonLogo extends ArchysHorizonLogo {
  const AuvalysHorizonLogo({
    super.key,
    super.size = 76,
    super.color,
    super.accentColor,
    super.animationProgress = 1.0,
  });
}

class AnimatedAuvalysLogo extends AnimatedArchysLogo {
  const AnimatedAuvalysLogo({
    super.key,
    super.size = 86,
    super.color,
    super.loopPulse = true,
  });
}

// Backward-compatible aliases so existing imports continue working cleanly
class LunarellysHorizonLogo extends ArchysHorizonLogo {
  const LunarellysHorizonLogo({
    super.key,
    super.size = 76,
    super.color,
    super.animationProgress = 1.0,
  });
}

class AnimatedLunarellysLogo extends AnimatedArchysLogo {
  const AnimatedLunarellysLogo({
    super.key,
    super.size = 86,
    super.color,
    super.loopPulse = true,
  });
}

class LunarellysLogo extends ArchysLogo {
  const LunarellysLogo({
    super.key,
    super.size = 48,
    super.animate = false,
    super.color,
    super.accentColor,
  });
}

/// Custom slanted-book-shelf icon matching the Pustaka tab icon
class LibraryBooksIcon extends StatelessWidget {
  final double size;
  final Color color;
  final bool filled;

  const LibraryBooksIcon({
    super.key,
    this.size = 22,
    required this.color,
    this.filled = false,
  });

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      size: Size.square(size),
      painter: _LibraryBooksPainter(color: color, filled: filled),
    );
  }
}

class _LibraryBooksPainter extends CustomPainter {
  final Color color;
  final bool filled;
  const _LibraryBooksPainter({required this.color, required this.filled});

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final stroke = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = (w * (filled ? 0.095 : 0.075)).clamp(1.6, 2.8)
      ..strokeCap = StrokeCap.round;

    final x1 = w * 0.20;
    final x2 = w * 0.38;
    final x3 = w * 0.56;
    final yTop = h * 0.16;
    final yBot = h * 0.84;

    canvas.drawLine(Offset(x1, yTop), Offset(x1, yBot), stroke);
    canvas.drawLine(Offset(x2, yTop), Offset(x2, yBot), stroke);
    canvas.drawLine(Offset(x3, yTop), Offset(x3, yBot), stroke);
    canvas.drawLine(Offset(w * 0.72, yTop + h * 0.02), Offset(w * 0.87, yBot), stroke);
  }

  @override
  bool shouldRepaint(covariant _LibraryBooksPainter oldDelegate) =>
      oldDelegate.color != color || oldDelegate.filled != filled;
}

class YouTubeMusicLogoIcon extends StatelessWidget {
  final double size;
  const YouTubeMusicLogoIcon({super.key, this.size = 44});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: const BoxDecoration(
        color: AppColors.ytRed,
        shape: BoxShape.circle,
      ),
      child: Center(
        child: Container(
          width: size * 0.72,
          height: size * 0.72,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(color: Colors.white, width: (size * 0.05).clamp(1.5, 2.8)),
          ),
          child: Center(
            child: Icon(
              Icons.play_arrow_rounded,
              color: Colors.white,
              size: size * 0.44,
            ),
          ),
        ),
      ),
    );
  }
}

class SpotifyLogoIcon extends StatelessWidget {
  final double size;
  const SpotifyLogoIcon({super.key, this.size = 44});

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      size: Size.square(size),
      painter: _SpotifyPainter(),
    );
  }
}

class _SpotifyPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final c = Offset(size.width / 2, size.height / 2);
    final r = size.width / 2;
    canvas.drawCircle(c, r, Paint()..color = AppColors.spotifyGreen);

    final wavePaint = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;

    for (var i = 0; i < 3; i++) {
      wavePaint.strokeWidth = (size.width * (0.092 - i * 0.014)).clamp(1.8, 5.0);
      final yOffset = size.height * (0.37 + i * 0.145);
      final halfSpan = size.width * (0.28 - i * 0.045);
      final arch = size.height * (0.065 - i * 0.01);
      final path = Path()
        ..moveTo(c.dx - halfSpan, yOffset + arch * 0.4)
        ..quadraticBezierTo(
          c.dx + size.width * 0.02,
          yOffset - arch,
          c.dx + halfSpan,
          yOffset + arch * 0.75,
        );
      canvas.drawPath(path, wavePaint);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class InstagramLogoIcon extends StatelessWidget {
  final double size;
  final Color? color;

  const InstagramLogoIcon({super.key, this.size = 22, this.color});

  @override
  Widget build(BuildContext context) {
    final c = color ?? Theme.of(context).iconTheme.color ?? Colors.black;
    return CustomPaint(
      size: Size.square(size),
      painter: _InstagramPainter(color: c),
    );
  }
}

class _InstagramPainter extends CustomPainter {
  final Color color;
  const _InstagramPainter({required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final strokeWidth = (w * 0.085).clamp(1.5, 2.5);
    final stroke = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth;

    final inset = w * 0.11;
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(inset, inset, w - inset * 2, h - inset * 2),
        Radius.circular(w * 0.24),
      ),
      stroke,
    );

    canvas.drawCircle(Offset(w * 0.5, h * 0.5), w * 0.19, stroke);
    canvas.drawCircle(
      Offset(w * 0.72, h * 0.28),
      (w * 0.055).clamp(1.2, 2.2),
      Paint()..color = color,
    );
  }

  @override
  bool shouldRepaint(covariant _InstagramPainter oldDelegate) =>
      oldDelegate.color != color;
}

class TikTokLogoIcon extends StatelessWidget {
  final double size;
  final Color? color;

  const TikTokLogoIcon({super.key, this.size = 22, this.color});

  @override
  Widget build(BuildContext context) {
    final c = color ?? Theme.of(context).iconTheme.color ?? Colors.black;
    return CustomPaint(
      size: Size.square(size),
      painter: _TikTokPainter(color: c),
    );
  }
}

class _TikTokPainter extends CustomPainter {
  final Color color;
  const _TikTokPainter({required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final strokeWidth = (w * 0.105).clamp(1.8, 3.0);
    final stroke = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final path = Path()
      ..moveTo(w * 0.56, h * 0.16)
      ..lineTo(w * 0.56, h * 0.67)
      ..arcToPoint(
        Offset(w * 0.26, h * 0.68),
        radius: Radius.circular(w * 0.16),
        clockwise: true,
      )
      ..arcToPoint(
        Offset(w * 0.43, h * 0.50),
        radius: Radius.circular(w * 0.15),
        clockwise: true,
      );
    canvas.drawPath(path, stroke);

    final hook = Path()
      ..moveTo(w * 0.56, h * 0.16)
      ..quadraticBezierTo(w * 0.60, h * 0.34, w * 0.78, h * 0.35);
    canvas.drawPath(hook, stroke);
  }

  @override
  bool shouldRepaint(covariant _TikTokPainter oldDelegate) =>
      oldDelegate.color != color;
}

class TelegramLogoIcon extends StatelessWidget {
  final double size;
  final Color? color;

  const TelegramLogoIcon({super.key, this.size = 22, this.color});

  @override
  Widget build(BuildContext context) {
    final c = color ?? Theme.of(context).iconTheme.color ?? Colors.black;
    return CustomPaint(
      size: Size.square(size),
      painter: _TelegramPainter(color: c),
    );
  }
}

class _TelegramPainter extends CustomPainter {
  final Color color;
  const _TelegramPainter({required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final stroke = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = (w * 0.085).clamp(1.5, 2.4)
      ..strokeJoin = StrokeJoin.round
      ..strokeCap = StrokeCap.round;

    final plane = Path()
      ..moveTo(w * 0.88, h * 0.16)
      ..lineTo(w * 0.12, h * 0.46)
      ..lineTo(w * 0.40, h * 0.58)
      ..lineTo(w * 0.72, h * 0.84)
      ..close();
    canvas.drawPath(plane, stroke);
    canvas.drawLine(Offset(w * 0.40, h * 0.58), Offset(w * 0.84, h * 0.20), stroke);
    canvas.drawLine(Offset(w * 0.40, h * 0.58), Offset(w * 0.42, h * 0.82), stroke);
  }

  @override
  bool shouldRepaint(covariant _TelegramPainter oldDelegate) =>
      oldDelegate.color != color;
}

