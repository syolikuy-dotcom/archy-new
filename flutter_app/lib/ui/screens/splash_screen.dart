import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import '../../core/config/app_config.dart';
import '../../core/theme/app_theme.dart';
import '../widgets/lunarellys_logo.dart';

class LaunchSplashGate extends StatefulWidget {
  final Widget child;
  const LaunchSplashGate({super.key, required this.child});

  @override
  State<LaunchSplashGate> createState() => _LaunchSplashGateState();
}

class _LaunchSplashGateState extends State<LaunchSplashGate>
    with TickerProviderStateMixin {
  bool _fadingOut = false;
  bool _removed = false;

  late final AnimationController _introCtrl;
  late final AnimationController _pulseCtrl;
  late final Animation<double> _logoScale;
  late final Animation<double> _logoDraw;
  late final Animation<double> _textOpacity;
  late final Animation<Offset> _textSlide;
  late final Animation<double> _loaderOpacity;
  late final Animation<double> _progressAnim;

  Timer? _fadeTimer;
  Timer? _removeTimer;

  @override
  void initState() {
    super.initState();
    _introCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1580),
    )..forward();

    _pulseCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1300),
    )..repeat(reverse: true);

    _logoScale = Tween<double>(begin: 0.92, end: 1.0).animate(
      CurvedAnimation(
        parent: _introCtrl,
        curve: const Interval(0.0, 0.48, curve: Curves.easeOutCubic),
      ),
    );
    _logoDraw = Tween<double>(begin: 0.42, end: 1.0).animate(
      CurvedAnimation(
        parent: _introCtrl,
        curve: const Interval(0.0, 0.56, curve: Curves.easeOutCubic),
      ),
    );
    _textOpacity = CurvedAnimation(
      parent: _introCtrl,
      curve: const Interval(0.14, 0.56, curve: Curves.easeOutCubic),
    );
    _textSlide = Tween<Offset>(
      begin: const Offset(0, 0.14),
      end: Offset.zero,
    ).animate(
      CurvedAnimation(
        parent: _introCtrl,
        curve: const Interval(0.14, 0.58, curve: Curves.easeOutCubic),
      ),
    );
    _loaderOpacity = CurvedAnimation(
      parent: _introCtrl,
      curve: const Interval(0.22, 0.64, curve: Curves.easeOut),
    );
    _progressAnim = CurvedAnimation(
      parent: _introCtrl,
      curve: const Interval(0.08, 0.98, curve: Curves.easeInOutCubic),
    );

    _fadeTimer = Timer(const Duration(milliseconds: 1680), () {
      if (mounted) setState(() => _fadingOut = true);
    });
    _removeTimer = Timer(const Duration(milliseconds: 2120), () {
      if (mounted) {
        _pulseCtrl.stop();
        setState(() => _removed = true);
      }
    });
  }

  @override
  void dispose() {
    _fadeTimer?.cancel();
    _removeTimer?.cancel();
    _pulseCtrl.dispose();
    _introCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = AppColors.isDark(context);
    final bg = isDark ? const Color(0xFF0D0F12) : const Color(0xFFF6F7F9);
    final ink = isDark ? const Color(0xFFF8FAFC) : const Color(0xFF101216);
    final sub = isDark ? Colors.white60 : const Color(0xFF5A616C);
    final accent = isDark ? const Color(0xFF38BDF8) : const Color(0xFF0A84FF);
    final trackBg = isDark
        ? Colors.white.withAlpha(24)
        : Colors.black.withAlpha(20);

    return Stack(
      children: [
        widget.child,
        if (!_removed)
          Positioned.fill(
            child: IgnorePointer(
              ignoring: _fadingOut,
              child: AnimatedOpacity(
                duration: const Duration(milliseconds: 420),
                curve: Curves.easeOutCubic,
                opacity: _fadingOut ? 0.0 : 1.0,
                child: AnimatedScale(
                  duration: const Duration(milliseconds: 420),
                  curve: Curves.easeOutCubic,
                  scale: _fadingOut ? 1.03 : 1.0,
                  child: ColoredBox(
                    color: bg,
                    child: SafeArea(
                      child: AnimatedBuilder(
                        animation: Listenable.merge([_introCtrl, _pulseCtrl]),
                        builder: (context, _) {
                          final pulse = _pulseCtrl.value;
                          final phase = pulse * math.pi * 2;
                          final prog = _progressAnim.value.clamp(0.0, 1.0).toDouble();
                          final haloScale = 0.92 + 0.14 * math.sin(pulse * math.pi);
                          final statusText = prog < 0.45
                              ? 'Menyiapkan ruang audio...'
                              : (prog < 0.85
                                  ? 'Sinkronisasi mesin Hi-Fi...'
                                  : 'Siap didengarkan');

                          return Stack(
                            children: [
                              Center(
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    SizedBox(
                                      width: 152,
                                      height: 152,
                                      child: Stack(
                                        alignment: Alignment.center,
                                        children: [
                                          Transform.scale(
                                            scale: haloScale,
                                            child: Container(
                                              width: 136,
                                              height: 136,
                                              decoration: BoxDecoration(
                                                shape: BoxShape.circle,
                                                gradient: RadialGradient(
                                                  colors: [
                                                    accent.withAlpha(isDark ? 48 : 34),
                                                    accent.withAlpha(isDark ? 14 : 10),
                                                    Colors.transparent,
                                                  ],
                                                  stops: const [0.0, 0.56, 1.0],
                                                ),
                                              ),
                                            ),
                                          ),
                                          ScaleTransition(
                                            scale: _logoScale,
                                            child: ArchysHorizonLogo(
                                              size: 96,
                                              color: ink,
                                              accentColor: accent,
                                              animationProgress: _logoDraw.value,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    const SizedBox(height: 10),
                                    FadeTransition(
                                      opacity: _textOpacity,
                                      child: SlideTransition(
                                        position: _textSlide,
                                        child: Column(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            Text(
                                              AppConfig.appName,
                                              style: TextStyle(
                                                fontSize: 34,
                                                fontWeight: FontWeight.w800,
                                                letterSpacing: -1.0,
                                                color: ink,
                                              ),
                                            ),
                                            const SizedBox(height: 5),
                                            Text(
                                              'HI-FI · LOSSLESS MUSIC',
                                              style: TextStyle(
                                                fontSize: 11,
                                                fontWeight: FontWeight.w700,
                                                letterSpacing: 3.4,
                                                color: sub,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                    const SizedBox(height: 30),
                                    FadeTransition(
                                      opacity: _loaderOpacity,
                                      child: Column(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Row(
                                            mainAxisSize: MainAxisSize.min,
                                            crossAxisAlignment: CrossAxisAlignment.center,
                                            children: List.generate(5, (i) {
                                              final wave = 0.5 + 0.5 * math.sin(phase + i * 0.85);
                                              final barH = 6.0 + wave * 15.0;
                                              final barColor = i == 2 ? accent : ink;
                                              return Container(
                                                width: 3.2,
                                                height: barH,
                                                margin: const EdgeInsets.symmetric(horizontal: 2.4),
                                                decoration: BoxDecoration(
                                                  color: barColor.withAlpha(
                                                    (i == 2 ? 235 : 120 + wave * 115).round(),
                                                  ),
                                                  borderRadius: BorderRadius.circular(999),
                                                ),
                                              );
                                            }),
                                          ),
                                          const SizedBox(height: 18),
                                          Container(
                                            width: 176,
                                            height: 3.5,
                                            decoration: BoxDecoration(
                                              color: trackBg,
                                              borderRadius: BorderRadius.circular(999),
                                            ),
                                            alignment: Alignment.centerLeft,
                                            child: FractionallySizedBox(
                                              widthFactor: prog.clamp(0.06, 1.0).toDouble(),
                                              child: Container(
                                                decoration: BoxDecoration(
                                                  borderRadius: BorderRadius.circular(999),
                                                  gradient: LinearGradient(
                                                    colors: [
                                                      accent,
                                                      isDark
                                                          ? const Color(0xFF818CF8)
                                                          : const Color(0xFF38BDF8),
                                                    ],
                                                  ),
                                                  boxShadow: [
                                                    BoxShadow(
                                                      color: accent.withAlpha(90),
                                                      blurRadius: 8,
                                                    ),
                                                  ],
                                                ),
                                              ),
                                            ),
                                          ),
                                          const SizedBox(height: 14),
                                          Row(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              CupertinoActivityIndicator(
                                                radius: 7.5,
                                                color: sub,
                                              ),
                                              const SizedBox(width: 8),
                                              Text(
                                                statusText,
                                                style: TextStyle(
                                                  fontSize: 12.5,
                                                  fontWeight: FontWeight.w500,
                                                  color: sub,
                                                  letterSpacing: -0.1,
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
                              Positioned(
                                left: 0,
                                right: 0,
                                bottom: 18,
                                child: FadeTransition(
                                  opacity: _loaderOpacity,
                                  child: Text(
                                    '${AppConfig.appName} ${AppConfig.appVersion} · ${AppConfig.developerName}',
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w600,
                                      letterSpacing: 0.4,
                                      color: sub.withAlpha(155),
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          );
                        },
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}
