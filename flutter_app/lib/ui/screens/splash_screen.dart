import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import '../../core/config/app_config.dart';
import '../widgets/lunarellys_logo.dart';

class LaunchSplashGate extends StatefulWidget {
  final Widget child;
  const LaunchSplashGate({super.key, required this.child});

  @override
  State<LaunchSplashGate> createState() => _LaunchSplashGateState();
}

class _LaunchSplashGateState extends State<LaunchSplashGate>
    with TickerProviderStateMixin {
  bool _childReady = false;
  bool _exiting = false;
  bool _removed = false;

  late final AnimationController _introCtrl;
  late final AnimationController _pulseCtrl;
  late final AnimationController _exitCtrl;

  late final Animation<double> _logoScale;
  late final Animation<double> _logoDraw;
  late final Animation<double> _logoLift;
  late final Animation<double> _ringExpand;
  late final Animation<double> _textOpacity;
  late final Animation<Offset> _textSlide;
  late final Animation<double> _subtitleOpacity;
  late final Animation<double> _loaderOpacity;
  late final Animation<double> _progressAnim;

  late final Animation<double> _splashExitOpacity;
  late final Animation<double> _splashExitScale;
  late final Animation<double> _childEnterOpacity;
  late final Animation<double> _childEnterScale;

  Timer? _startTimer;
  Timer? _exitTimer;

  @override
  void initState() {
    super.initState();

    _introCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1750),
    );

    _pulseCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1500),
    )..repeat();

    _exitCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 520),
    );

    // Phase 1: Emblem rises and draws from 0% -> 100% with crisp spring settle
    _logoScale = TweenSequence<double>([
      TweenSequenceItem(
        tween: Tween(begin: 0.58, end: 1.06)
            .chain(CurveTween(curve: Curves.easeOutCubic)),
        weight: 64,
      ),
      TweenSequenceItem(
        tween: Tween(begin: 1.06, end: 1.0)
            .chain(CurveTween(curve: Curves.easeInOutCubic)),
        weight: 36,
      ),
    ]).animate(
      CurvedAnimation(
        parent: _introCtrl,
        curve: const Interval(0.0, 0.54),
      ),
    );

    _logoDraw = CurvedAnimation(
      parent: _introCtrl,
      curve: const Interval(0.0, 0.58, curve: Curves.easeOutQuart),
    );

    _logoLift = Tween<double>(begin: 22.0, end: 0.0).animate(
      CurvedAnimation(
        parent: _introCtrl,
        curve: const Interval(0.0, 0.50, curve: Curves.easeOutCubic),
      ),
    );

    _ringExpand = CurvedAnimation(
      parent: _introCtrl,
      curve: const Interval(0.06, 0.72, curve: Curves.easeOutCubic),
    );

    // Phase 2: Brand wordmark & Hi-Fi subtitle slide up
    _textOpacity = CurvedAnimation(
      parent: _introCtrl,
      curve: const Interval(0.22, 0.62, curve: Curves.easeOutCubic),
    );
    _textSlide = Tween<Offset>(
      begin: const Offset(0, 0.30),
      end: Offset.zero,
    ).animate(
      CurvedAnimation(
        parent: _introCtrl,
        curve: const Interval(0.22, 0.64, curve: Curves.easeOutCubic),
      ),
    );
    _subtitleOpacity = CurvedAnimation(
      parent: _introCtrl,
      curve: const Interval(0.36, 0.74, curve: Curves.easeOutCubic),
    );

    // Phase 3: Equalizer + loading progress bar
    _loaderOpacity = CurvedAnimation(
      parent: _introCtrl,
      curve: const Interval(0.34, 0.72, curve: Curves.easeOut),
    );
    _progressAnim = CurvedAnimation(
      parent: _introCtrl,
      curve: const Interval(0.18, 0.98, curve: Curves.easeInOutCubic),
    );

    // Phase 4: Cross-zoom reveal into the main app
    _splashExitOpacity = Tween<double>(begin: 1.0, end: 0.0).animate(
      CurvedAnimation(
        parent: _exitCtrl,
        curve: const Interval(0.08, 0.92, curve: Curves.easeOutCubic),
      ),
    );
    _splashExitScale = Tween<double>(begin: 1.0, end: 1.12).animate(
      CurvedAnimation(
        parent: _exitCtrl,
        curve: Curves.easeInOutCubic,
      ),
    );
    _childEnterOpacity = CurvedAnimation(
      parent: _exitCtrl,
      curve: const Interval(0.0, 0.86, curve: Curves.easeOutCubic),
    );
    _childEnterScale = Tween<double>(begin: 0.94, end: 1.0).animate(
      CurvedAnimation(
        parent: _exitCtrl,
        curve: Curves.easeOutCubic,
      ),
    );

    _exitCtrl.addStatusListener((status) {
      if (status == AnimationStatus.completed && mounted) {
        _pulseCtrl.stop();
        setState(() => _removed = true);
      }
    });

    // Defer starting the intro animation until after the first Flutter frame
    // paints cleanly, so Frame-0 shell build jank never skips the entrance.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _startTimer = Timer(const Duration(milliseconds: 60), () {
        if (!mounted) return;
        _introCtrl.forward();
        // Mount app shell slightly after splash entrance starts so it's warm before reveal.
        Timer(const Duration(milliseconds: 220), () {
          if (mounted && !_childReady) {
            setState(() => _childReady = true);
          }
        });
      });

      _exitTimer = Timer(const Duration(milliseconds: 1920), () {
        if (!mounted) return;
        if (!_childReady) setState(() => _childReady = true);
        setState(() => _exiting = true);
        _exitCtrl.forward();
      });
    });
  }

  @override
  void dispose() {
    _startTimer?.cancel();
    _exitTimer?.cancel();
    _pulseCtrl.dispose();
    _introCtrl.dispose();
    _exitCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    const bg = Color(0xFF08090C);
    const ink = Color(0xFFFFFFFF);
    const sub = Color(0xFF94A3B8);
    const emerald = Color(0xFF12D88A);
    const cyan = Color(0xFF38BDF8);
    final trackBg = Colors.white.withAlpha(24);

    if (_removed) {
      return widget.child;
    }

    return Stack(
      children: [
        const Positioned.fill(child: ColoredBox(color: bg)),
        if (_childReady)
          AnimatedBuilder(
            animation: _exitCtrl,
            builder: (context, child) {
              if (!_exiting) {
                return Opacity(opacity: 0.0, child: child);
              }
              return Opacity(
                opacity: _childEnterOpacity.value.clamp(0.0, 1.0),
                child: Transform.scale(
                  scale: _childEnterScale.value,
                  child: child,
                ),
              );
            },
            child: widget.child,
          ),
        Positioned.fill(
          child: IgnorePointer(
            ignoring: _exiting,
            child: AnimatedBuilder(
              animation: Listenable.merge([_introCtrl, _pulseCtrl, _exitCtrl]),
              builder: (context, _) {
                final pulse = _pulseCtrl.value;
                final phase = pulse * math.pi * 2;
                final prog = _progressAnim.value.clamp(0.0, 1.0).toDouble();
                final exitOpacity = _exiting ? _splashExitOpacity.value : 1.0;
                final exitScale = _exiting ? _splashExitScale.value : 1.0;
                final haloScale = 0.90 + 0.14 * (0.5 + 0.5 * math.sin(phase));
                final statusText = prog < 0.36
                    ? 'Menyiapkan ruang audio...'
                    : (prog < 0.78
                        ? 'Kalibrasi mesin Hi-Fi...'
                        : 'Masuk ke Archys');

                return Opacity(
                  opacity: exitOpacity.clamp(0.0, 1.0),
                  child: Transform.scale(
                    scale: exitScale,
                    child: DecoratedBox(
                      decoration: const BoxDecoration(
                        gradient: RadialGradient(
                          center: Alignment(0.0, -0.22),
                          radius: 1.05,
                          colors: [
                            Color(0xFF101822),
                            Color(0xFF0A0D12),
                            bg,
                          ],
                          stops: [0.0, 0.52, 1.0],
                        ),
                      ),
                      child: SafeArea(
                        child: Stack(
                          children: [
                            // Expanding ambient acoustic rings
                            Center(
                              child: SizedBox(
                                width: 250,
                                height: 250,
                                child: CustomPaint(
                                  painter: _SplashRingsPainter(
                                    intro: _ringExpand.value,
                                    pulse: pulse,
                                    accentA: emerald,
                                    accentB: cyan,
                                  ),
                                ),
                              ),
                            ),
                            Center(
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  SizedBox(
                                    width: 158,
                                    height: 158,
                                    child: Stack(
                                      alignment: Alignment.center,
                                      children: [
                                        Transform.scale(
                                          scale: haloScale * (0.5 + 0.5 * _ringExpand.value),
                                          child: Container(
                                            width: 142,
                                            height: 142,
                                            decoration: BoxDecoration(
                                              shape: BoxShape.circle,
                                              gradient: RadialGradient(
                                                colors: [
                                                  emerald.withAlpha(54),
                                                  cyan.withAlpha(22),
                                                  Colors.transparent,
                                                ],
                                                stops: const [0.0, 0.54, 1.0],
                                              ),
                                            ),
                                          ),
                                        ),
                                        Transform.translate(
                                          offset: Offset(0, _logoLift.value),
                                          child: Transform.scale(
                                            scale: _logoScale.value,
                                            child: ArchysHorizonLogo(
                                              size: 98,
                                              color: ink,
                                              accentColor: emerald,
                                              animationProgress:
                                                  _logoDraw.value.clamp(0.0, 1.0),
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(height: 10),
                                  Opacity(
                                    opacity: _textOpacity.value.clamp(0.0, 1.0),
                                    child: FractionalTranslation(
                                      translation: _textSlide.value,
                                      child: Column(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Text(
                                            AppConfig.appName,
                                            style: const TextStyle(
                                              fontSize: 36,
                                              fontWeight: FontWeight.w800,
                                              letterSpacing: -1.1,
                                              color: ink,
                                            ),
                                          ),
                                          const SizedBox(height: 6),
                                          Opacity(
                                            opacity:
                                                _subtitleOpacity.value.clamp(0.0, 1.0),
                                            child: const Text(
                                              'HI-FI · LOSSLESS MUSIC',
                                              style: TextStyle(
                                                fontSize: 11,
                                                fontWeight: FontWeight.w700,
                                                letterSpacing: 3.6,
                                                color: sub,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                  const SizedBox(height: 32),
                                  Opacity(
                                    opacity: _loaderOpacity.value.clamp(0.0, 1.0),
                                    child: Column(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Row(
                                          mainAxisSize: MainAxisSize.min,
                                          crossAxisAlignment:
                                              CrossAxisAlignment.center,
                                          children: List.generate(7, (i) {
                                            final wave = 0.5 +
                                                0.5 * math.sin(phase + i * 0.75);
                                            final barH = 5.5 + wave * 16.0;
                                            final isCenter = i == 3;
                                            final barColor = isCenter
                                                ? emerald
                                                : (i == 2 || i == 4 ? cyan : ink);
                                            return Container(
                                              width: 3.2,
                                              height: barH,
                                              margin: const EdgeInsets.symmetric(
                                                horizontal: 2.3,
                                              ),
                                              decoration: BoxDecoration(
                                                color: barColor.withAlpha(
                                                  (isCenter
                                                          ? 240
                                                          : 110 + wave * 125)
                                                      .round(),
                                                ),
                                                borderRadius:
                                                    BorderRadius.circular(999),
                                              ),
                                            );
                                          }),
                                        ),
                                        const SizedBox(height: 18),
                                        Container(
                                          width: 184,
                                          height: 3.5,
                                          decoration: BoxDecoration(
                                            color: trackBg,
                                            borderRadius:
                                                BorderRadius.circular(999),
                                          ),
                                          alignment: Alignment.centerLeft,
                                          child: FractionallySizedBox(
                                            widthFactor:
                                                prog.clamp(0.05, 1.0).toDouble(),
                                            child: Container(
                                              decoration: BoxDecoration(
                                                borderRadius:
                                                    BorderRadius.circular(999),
                                                gradient: const LinearGradient(
                                                  colors: [
                                                    Color(0xFFFFFFFF),
                                                    emerald,
                                                    cyan,
                                                  ],
                                                ),
                                                boxShadow: [
                                                  BoxShadow(
                                                    color: emerald.withAlpha(110),
                                                    blurRadius: 10,
                                                  ),
                                                ],
                                              ),
                                            ),
                                          ),
                                        ),
                                        const SizedBox(height: 14),
                                        AnimatedSwitcher(
                                          duration:
                                              const Duration(milliseconds: 220),
                                          child: Row(
                                            key: ValueKey<String>(statusText),
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              const CupertinoActivityIndicator(
                                                radius: 7.2,
                                                color: sub,
                                              ),
                                              const SizedBox(width: 8),
                                              Text(
                                                statusText,
                                                style: const TextStyle(
                                                  fontSize: 12.5,
                                                  fontWeight: FontWeight.w500,
                                                  color: sub,
                                                  letterSpacing: -0.1,
                                                ),
                                              ),
                                            ],
                                          ),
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
                              child: Opacity(
                                opacity: _loaderOpacity.value.clamp(0.0, 1.0),
                                child: Text(
                                  '${AppConfig.appName} ${AppConfig.appVersion} · ${AppConfig.developerName}',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w600,
                                    letterSpacing: 0.4,
                                    color: sub.withAlpha(160),
                                  ),
                                ),
                              ),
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
      ],
    );
  }
}

class _SplashRingsPainter extends CustomPainter {
  final double intro;
  final double pulse;
  final Color accentA;
  final Color accentB;

  const _SplashRingsPainter({
    required this.intro,
    required this.pulse,
    required this.accentA,
    required this.accentB,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (intro <= 0.01) return;
    final center = Offset(size.width / 2, size.height / 2);
    final maxR = size.width * 0.48;

    for (var i = 0; i < 2; i++) {
      final t = (pulse + i * 0.5) % 1.0;
      final r = (36.0 + t * (maxR - 36.0)) * intro;
      final alpha = ((1.0 - t) * 56 * intro).round().clamp(0, 255);
      final paint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2
        ..color = (i == 0 ? accentA : accentB).withAlpha(alpha);
      canvas.drawCircle(center, r, paint);
    }
  }

  @override
  bool shouldRepaint(covariant _SplashRingsPainter oldDelegate) =>
      oldDelegate.intro != intro || oldDelegate.pulse != pulse;
}
