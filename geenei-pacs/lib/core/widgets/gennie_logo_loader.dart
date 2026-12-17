import 'dart:async';
import 'dart:math' as math;
import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/material.dart';
import '../config/app_config.dart';
import '../constants/colors.dart';

/// Reusable animated Gennie logo loader used during data fetches and transitions.
class GennieLogoLoader extends StatefulWidget {
  final bool compact;
  final String message;

  const GennieLogoLoader({
    super.key,
    this.compact = false,
    this.message = 'Loading...',
  });

  @override
  State<GennieLogoLoader> createState() => _GennieLogoLoaderState();
}

class _GennieLogoLoaderState extends State<GennieLogoLoader>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2200),
    )..repeat();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final double emblemSize = widget.compact ? 86 : 114;
    final double ringSize = emblemSize + (widget.compact ? 22 : 28);

    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: widget.compact ? 22 : 28,
        vertical: widget.compact ? 18 : 24,
      ),
      decoration: BoxDecoration(
        gradient: const RadialGradient(
          colors: [
            Color(0xFFFAFDFF),
            Color(0xFFE7F2FB),
          ],
          radius: 1.1,
        ),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(
          color: AppColors.brandBlueMid.withAlpha(32),
          width: 1.2,
        ),
        boxShadow: [
          BoxShadow(
            color: AppColors.brandBlue.withAlpha(24),
            blurRadius: 24,
            offset: const Offset(0, 10),
          ),
          BoxShadow(
            color: const Color(0xFFFF5E00).withAlpha(14),
            blurRadius: 16,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          _AnimatedGennieEmblem(
            controller: _controller,
            emblemSize: emblemSize,
            ringSize: ringSize,
          ),
          SizedBox(height: widget.compact ? 12 : 16),
          const _BrandWordmark(fontSize: 19),
          const SizedBox(height: 6),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              SizedBox(
                width: 13,
                height: 13,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: const Color(0xFFFF5E00),
                  backgroundColor: AppColors.brandBlueMid.withAlpha(35),
                ),
              ),
              const SizedBox(width: 8),
              Text(
                widget.message,
                style: TextStyle(
                  fontSize: widget.compact ? 11.5 : 12.5,
                  fontWeight: FontWeight.w600,
                  color: AppColors.textMuted,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Pure 60fps keyframe-animated Splash Screen matching the video choreography:
/// Stage 1 (0.00-0.24): Progressive logo reveal + sparkle dots
/// Stage 2 (0.20-0.44): Crown petals unfurl + 4 service medallions pop along arc
/// Stage 3 (0.40-0.58): 5 service professionals rise smoothly into position
/// Stage 4 (0.55-0.76): Bold italic GEENIE-PACS wipes in with sweeping golden light flare
/// Stage 5 (0.62-1.00): Teal double-arc circular loader spins smoothly at bottom
class GennieSplashScreen extends StatefulWidget {
  final VoidCallback? onSplashComplete;

  const GennieSplashScreen({super.key, this.onSplashComplete});

  @override
  State<GennieSplashScreen> createState() => _GennieSplashScreenState();
}

class _GennieSplashScreenState extends State<GennieSplashScreen>
    with TickerProviderStateMixin {
  late final AnimationController _timeline;
  late final AnimationController _ambientLoop;
  AudioPlayer? _audioPlayer;
  Timer? _finishDelayTimer;
  bool _completed = false;
  bool _precached = false;

  @override
  void initState() {
    super.initState();
    _timeline = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 6600),
    );
    _ambientLoop = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 3000),
    )..repeat();

    _timeline.addStatusListener((status) {
      if (status == AnimationStatus.completed && !_completed) {
        _finishDelayTimer = Timer(const Duration(milliseconds: 1200), _finishSplash);
      }
    });

    _timeline.forward();
    _startSplashAudio();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_precached) {
      _precached = true;
      precacheImage(const AssetImage('assets/splash_logo.png'), context);
      precacheImage(const AssetImage('assets/splash_crown.png'), context);
      precacheImage(const AssetImage('assets/splash_team.png'), context);
    }
  }

  Future<void> _startSplashAudio() async {
    try {
      final player = AudioPlayer();
      _audioPlayer = player;
      await player.setVolume(1.0);
      await player.play(AssetSource('splash_sound.m4a'));
    } catch (_) {
      // Ignore browser autoplay audio block on Web without blocking splash animation
    }
  }

  void _finishSplash() {
    if (_completed || !mounted) return;
    _completed = true;
    _finishDelayTimer?.cancel();
    widget.onSplashComplete?.call();
  }

  @override
  void dispose() {
    _finishDelayTimer?.cancel();
    _timeline.dispose();
    _ambientLoop.dispose();
    _audioPlayer?.stop();
    _audioPlayer?.dispose();
    super.dispose();
  }

  double _seg(double t, double start, double end) {
    return ((t - start) / (end - start)).clamp(0.0, 1.0);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFD2E4F0),
      body: LayoutBuilder(
        builder: (context, constraints) {
          final bool isWide = constraints.maxWidth > 600;
          final double w = isWide ? 560 : constraints.maxWidth;
          final double h = constraints.maxHeight;

          // Responsive stage scaling so portrait phones & tall screens look balanced
          final double stageW = w.clamp(300.0, 440.0);
          final double logoSize = stageW * 0.34;
          final double crownW = stageW * 0.44;
          final double teamW = stageW * 0.88;
          final double badgeSize = stageW * 0.145;

          return Center(
            child: Container(
              width: w,
              height: h,
              clipBehavior: Clip.hardEdge,
              decoration: BoxDecoration(
                gradient: const RadialGradient(
                  center: Alignment(0.0, -0.06),
                  radius: 0.92,
                  colors: [
                    Color(0xFFF6FBFE),
                    Color(0xFFE3F1FA),
                    Color(0xFFCDE1EE),
                  ],
                  stops: [0.0, 0.55, 1.0],
                ),
                boxShadow: isWide
                    ? [
                        BoxShadow(
                          color: Colors.black.withAlpha(24),
                          blurRadius: 30,
                          offset: const Offset(0, 10),
                        ),
                      ]
                    : null,
              ),
              child: SafeArea(
                child: AnimatedBuilder(
                  animation: Listenable.merge([_timeline, _ambientLoop]),
                  builder: (context, _) {
                    final double t = _timeline.value;
                    final double loop = _ambientLoop.value;

                    // Stage 1: Logo progressive draw & rise
                    final double logoFade = _seg(t, 0.0, 0.10);
                    final double logoWipe = Curves.easeOutCubic.transform(_seg(t, 0.02, 0.24));
                    final double logoPop = Curves.easeOutBack.transform(_seg(t, 0.0, 0.20));
                    final double logoLiftT = Curves.easeInOutCubic.transform(_seg(t, 0.22, 0.36));

                    // Stage 2: Crown + orbital arc + 4 service medallions
                    final double crownT = Curves.easeOutBack.transform(_seg(t, 0.24, 0.38));
                    final double arcT = Curves.easeOutCubic.transform(_seg(t, 0.28, 0.44));
                    final double b1 = Curves.easeOutBack.transform(_seg(t, 0.26, 0.36));
                    final double b2 = Curves.easeOutBack.transform(_seg(t, 0.31, 0.41));
                    final double b3 = Curves.easeOutBack.transform(_seg(t, 0.35, 0.45));
                    final double b4 = Curves.easeOutBack.transform(_seg(t, 0.39, 0.49));

                    // Stage 3: 5 Professionals rise cleanly from below
                    final double teamFade = _seg(t, 0.44, 0.56);
                    final double teamSlide = Curves.easeOutCubic.transform(_seg(t, 0.44, 0.62));

                    // Stage 4: GEENIE-PACS left-to-right wipe + sweeping golden flare
                    final double textWipe = Curves.easeInOutCubic.transform(_seg(t, 0.60, 0.78));
                    final double flareT = _seg(t, 0.58, 0.80);

                    // Stage 5: Bottom teal circular loader
                    final double loaderT = Curves.easeOut.transform(_seg(t, 0.62, 0.76));

                    return Stack(
                      fit: StackFit.expand,
                      children: [
                        // Soft ambient floating bokeh dots & twinkling stars
                        CustomPaint(
                          painter: _SparkleFieldPainter(loop: loop, progress: t),
                        ),

                        // Centered responsive vertical choreography
                        Center(
                          child: SingleChildScrollView(
                            physics: const NeverScrollableScrollPhysics(),
                            child: SizedBox(
                              width: stageW,
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  // Top Zone: Crown + Orbit Arc + Gennie Logo + 4 Medallions
                                  SizedBox(
                                    width: stageW,
                                    height: stageW * 0.74,
                                    child: Stack(
                                      clipBehavior: Clip.none,
                                      alignment: Alignment.center,
                                      children: [
                                        // Thin orbital arc connecting the icons
                                        Positioned(
                                          top: stageW * 0.16,
                                          child: CustomPaint(
                                            size: Size(stageW * 0.78, stageW * 0.44),
                                            painter: _OrbitArcPainter(progress: arcT),
                                          ),
                                        ),

                                        // Crown lotus petals unfurling above logo
                                        Positioned(
                                          top: 0,
                                          child: Opacity(
                                            opacity: _seg(t, 0.24, 0.34),
                                            child: Transform.translate(
                                              offset: Offset(0, (1 - crownT) * 20),
                                              child: Transform.scale(
                                                scale: 0.65 + (0.35 * crownT),
                                                alignment: Alignment.bottomCenter,
                                                child: Image.asset(
                                                  'assets/splash_crown.png',
                                                  width: crownW,
                                                  fit: BoxFit.contain,
                                                  gaplessPlayback: true,
                                                ),
                                              ),
                                            ),
                                          ),
                                        ),

                                        // Central Gennie Logo (draws bottom-up + glides up smoothly)
                                        Positioned(
                                          top: (stageW * 0.31) - (logoLiftT * stageW * 0.045),
                                          child: Opacity(
                                            opacity: 0.4 + (0.6 * logoFade),
                                            child: Transform.scale(
                                              scale: 0.78 + (0.22 * logoPop) - (0.06 * logoLiftT),
                                              child: Column(
                                                mainAxisSize: MainAxisSize.min,
                                                children: [
                                                  ClipRect(
                                                    child: Align(
                                                      alignment: Alignment.bottomCenter,
                                                      heightFactor: (0.22 + (0.78 * logoWipe)).clamp(0.22, 1.0),
                                                      child: Image.asset(
                                                        'assets/splash_logo.png',
                                                        width: logoSize,
                                                        fit: BoxFit.contain,
                                                        gaplessPlayback: true,
                                                      ),
                                                    ),
                                                  ),
                                                  // Soft floor shadow before team rises
                                                  Opacity(
                                                    opacity: (1 - teamFade).clamp(0.0, 0.55) * logoWipe,
                                                    child: Container(
                                                      width: logoSize * 0.68,
                                                      height: 7,
                                                      decoration: BoxDecoration(
                                                        borderRadius: BorderRadius.circular(10),
                                                        gradient: const RadialGradient(
                                                          colors: [
                                                            Color(0x45002244),
                                                            Color(0x00002244),
                                                          ],
                                                        ),
                                                      ),
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            ),
                                          ),
                                        ),

                                        // Medallion 1 (Top-Left): Electricity
                                        Positioned(
                                          left: stageW * 0.055,
                                          top: stageW * 0.14,
                                          child: _OrbitMedallion(
                                            scale: b1,
                                            size: badgeSize,
                                            icon: Icons.bolt_rounded,
                                            iconColor: const Color(0xFFF59E0B),
                                            label: 'Electricity',
                                          ),
                                        ),

                                        // Medallion 2 (Top-Right): Services
                                        Positioned(
                                          right: stageW * 0.055,
                                          top: stageW * 0.14,
                                          child: _OrbitMedallion(
                                            scale: b2,
                                            size: badgeSize,
                                            icon: Icons.headset_mic_rounded,
                                            iconColor: const Color(0xFF1D4ED8),
                                            label: 'Services',
                                          ),
                                        ),

                                        // Medallion 3 (Lower-Left): Maintenance
                                        Positioned(
                                          left: stageW * 0.06,
                                          top: stageW * 0.42,
                                          child: _OrbitMedallion(
                                            scale: b3,
                                            size: badgeSize,
                                            icon: Icons.handyman_rounded,
                                            iconColor: const Color(0xFF2B4C7E),
                                            label: 'Maintenance',
                                          ),
                                        ),

                                        // Medallion 4 (Lower-Right): Sanitation
                                        Positioned(
                                          right: stageW * 0.06,
                                          top: stageW * 0.42,
                                          child: _OrbitMedallion(
                                            scale: b4,
                                            size: badgeSize,
                                            icon: Icons.cleaning_services_rounded,
                                            iconColor: const Color(0xFF0F766E),
                                            label: 'Sanitation',
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),

                                  // Middle Zone: 5 Service Professionals rising smoothly
                                  Transform.translate(
                                    offset: Offset(0, -stageW * 0.11 + (1 - teamSlide) * 44),
                                    child: Opacity(
                                      opacity: teamFade,
                                      child: Transform.scale(
                                        scale: 0.92 + (0.08 * teamSlide),
                                        child: Column(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            Image.asset(
                                              'assets/splash_team.png',
                                              width: teamW,
                                              fit: BoxFit.contain,
                                              gaplessPlayback: true,
                                            ),
                                            // Ground shadow underneath shoes
                                            Transform.translate(
                                              offset: const Offset(0, -4),
                                              child: Container(
                                                width: teamW * 0.90,
                                                height: 16,
                                                decoration: BoxDecoration(
                                                  borderRadius: BorderRadius.circular(24),
                                                  gradient: const RadialGradient(
                                                    colors: [
                                                      Color(0x14001830),
                                                      Color(0x00001830),
                                                    ],
                                                    radius: 4.5,
                                                  ),
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ),

                                  // Brand Name Zone: Left-to-right wipe of GEENIE-PACS + golden light flare
                                  Transform.translate(
                                    offset: Offset(0, -stageW * 0.065),
                                    child: SizedBox(
                                      width: stageW * 0.86,
                                      height: 54,
                                      child: Stack(
                                        alignment: Alignment.center,
                                        clipBehavior: Clip.none,
                                        children: [
                                          // Wiping brand text
                                          ClipRect(
                                            child: Align(
                                              alignment: Alignment.centerLeft,
                                              widthFactor: textWipe,
                                              child: Center(
                                                child: _BrandWordmark(
                                                  fontSize: stageW * 0.092,
                                                  italic: true,
                                                ),
                                              ),
                                            ),
                                          ),
                                          // Moving golden radial flare right on leading wipe edge
                                          if (flareT > 0.01 && flareT < 0.99)
                                            Positioned(
                                              left: (flareT * stageW * 0.82) - 48,
                                              child: Opacity(
                                                opacity: math.sin(flareT * math.pi).clamp(0.0, 1.0),
                                                child: Container(
                                                  width: 96,
                                                  height: 96,
                                                  decoration: const BoxDecoration(
                                                    shape: BoxShape.circle,
                                                    gradient: RadialGradient(
                                                      colors: [
                                                        Colors.white,
                                                        Color(0xCCFFE082),
                                                        Color(0x55FFA726),
                                                        Colors.transparent,
                                                      ],
                                                      stops: [0.0, 0.25, 0.55, 1.0],
                                                    ),
                                                  ),
                                                ),
                                              ),
                                            ),
                                        ],
                                      ),
                                    ),
                                  ),

                                  // Bottom Zone: Teal Rotating Double-Arc Loader (•••)
                                  Transform.translate(
                                    offset: Offset(0, -stageW * 0.025),
                                    child: Opacity(
                                      opacity: loaderT,
                                      child: Transform.scale(
                                        scale: 0.75 + (0.25 * loaderT),
                                        child: CustomPaint(
                                          size: const Size(66, 66),
                                          painter: _TealDotsLoaderPainter(loop: loop),
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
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
          );
        },
      ),
    );
  }
}

class _OrbitMedallion extends StatelessWidget {
  final double scale;
  final double size;
  final IconData icon;
  final Color iconColor;
  final String label;

  const _OrbitMedallion({
    required this.scale,
    required this.size,
    required this.icon,
    required this.iconColor,
    required this.label,
  });

  @override
  Widget build(BuildContext context) {
    final double opacity = scale.clamp(0.0, 1.0);
    return Opacity(
      opacity: opacity,
      child: Transform.scale(
        scale: 0.5 + (0.5 * scale),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: size,
              height: size,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: Colors.white,
                border: Border.all(
                  color: const Color(0xFFE2ECF4),
                  width: 1.5,
                ),
                boxShadow: const [
                  BoxShadow(
                    color: Color(0x1E0F3C66),
                    blurRadius: 12,
                    offset: Offset(0, 5),
                  ),
                ],
              ),
              child: Icon(icon, size: size * 0.50, color: iconColor),
            ),
            const SizedBox(height: 4),
            Text(
              label,
              style: const TextStyle(
                fontSize: 10.5,
                fontWeight: FontWeight.w700,
                color: Color(0xFF334155),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _OrbitArcPainter extends CustomPainter {
  final double progress;

  _OrbitArcPainter({required this.progress});

  @override
  void paint(Canvas canvas, Size size) {
    if (progress <= 0.02) return;
    final Paint linePaint = Paint()
      ..color = const Color(0xFFAEC7DA).withAlpha((175 * progress).round())
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4;

    final Rect oval = Rect.fromLTWH(0, 0, size.width, size.height * 1.45);
    canvas.drawArc(
      oval,
      math.pi * 1.08,
      math.pi * 0.84 * progress,
      false,
      linePaint,
    );
  }

  @override
  bool shouldRepaint(covariant _OrbitArcPainter oldDelegate) =>
      oldDelegate.progress != progress;
}

class _SparkleFieldPainter extends CustomPainter {
  final double loop;
  final double progress;

  _SparkleFieldPainter({required this.loop, required this.progress});

  static const List<Offset> _dots = [
    Offset(0.14, 0.12),
    Offset(0.86, 0.15),
    Offset(0.08, 0.36),
    Offset(0.92, 0.34),
    Offset(0.18, 0.56),
    Offset(0.84, 0.60),
    Offset(0.10, 0.82),
    Offset(0.90, 0.85),
    Offset(0.75, 0.08),
    Offset(0.24, 0.90),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    for (int i = 0; i < _dots.length; i++) {
      final p = _dots[i];
      final double phase = (loop * 2 * math.pi) + (i * 0.85);
      final double alpha = (0.35 + 0.45 * ((math.sin(phase) + 1) / 2)).clamp(0.15, 0.85);
      final double r = 2.6 + (i % 3) * 1.5;
      final Offset pos = Offset(
        p.dx * size.width,
        p.dy * size.height + math.sin(phase) * 5,
      );

      final Paint paint = Paint()
        ..color = Colors.white.withAlpha((alpha * 220).round())
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2.5);
      canvas.drawCircle(pos, r, paint);
    }
  }

  @override
  bool shouldRepaint(covariant _SparkleFieldPainter oldDelegate) =>
      oldDelegate.loop != loop;
}

class _TealDotsLoaderPainter extends CustomPainter {
  final double loop;

  _TealDotsLoaderPainter({required this.loop});

  @override
  void paint(Canvas canvas, Size size) {
    final Offset center = Offset(size.width / 2, size.height / 2);
    final double outerR = (size.width / 2) - 4;
    final double innerR = outerR - 5;

    final Paint ringPaint = Paint()
      ..color = const Color(0xFF38A39D)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6
      ..strokeCap = StrokeCap.round;

    final double angle1 = loop * 2 * math.pi;
    final double angle2 = -loop * 2 * math.pi;

    // Outer double arcs
    canvas.drawArc(
      Rect.fromCircle(center: center, radius: outerR),
      angle1,
      math.pi * 0.72,
      false,
      ringPaint,
    );
    canvas.drawArc(
      Rect.fromCircle(center: center, radius: outerR),
      angle1 + math.pi,
      math.pi * 0.72,
      false,
      ringPaint,
    );

    // Inner subtle arc
    canvas.drawArc(
      Rect.fromCircle(center: center, radius: innerR),
      angle2,
      math.pi * 1.15,
      false,
      ringPaint..color = const Color(0xFF7ECAC5),
    );

    // Three orbiting teal nodes on outer ring
    final Paint nodePaint = Paint()..color = const Color(0xFF1E9B94);
    for (int i = 0; i < 3; i++) {
      final double a = angle1 + (i * (2 * math.pi / 3));
      final Offset pt = Offset(
        center.dx + math.cos(a) * outerR,
        center.dy + math.sin(a) * outerR,
      );
      canvas.drawCircle(pt, i == 0 ? 4.2 : 3.2, nodePaint);
    }

    // Center three horizontal pulsing dots (• • •)
    for (int i = -1; i <= 1; i++) {
      final double pulse =
          (math.sin((loop * 2 * math.pi) - (i + 1) * 0.9) + 1) / 2;
      final double dotR = 2.4 + (1.4 * pulse);
      final Paint dotPaint = Paint()
        ..color = Color.lerp(
          const Color(0xFFA7DCD8),
          const Color(0xFF1A968F),
          pulse,
        )!;
      canvas.drawCircle(Offset(center.dx + (i * 10.5), center.dy), dotR, dotPaint);
    }
  }

  @override
  bool shouldRepaint(covariant _TealDotsLoaderPainter oldDelegate) =>
      oldDelegate.loop != loop;
}

class _AnimatedGennieEmblem extends StatelessWidget {
  final AnimationController controller;
  final double emblemSize;
  final double ringSize;

  const _AnimatedGennieEmblem({
    required this.controller,
    required this.emblemSize,
    required this.ringSize,
  });

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: controller,
      builder: (context, child) {
        final double angle = controller.value * 2 * math.pi;
        final double pulse =
            1.0 + (math.sin(controller.value * 2 * math.pi) * 0.03);

        return SizedBox(
          width: ringSize,
          height: ringSize,
          child: Stack(
            alignment: Alignment.center,
            children: [
              Container(
                width: ringSize * pulse,
                height: ringSize * pulse,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(
                    colors: [
                      const Color(0xFF004DB8).withAlpha(24),
                      const Color(0xFFFF5E00).withAlpha(12),
                      Colors.transparent,
                    ],
                  ),
                ),
              ),
              Transform.rotate(
                angle: angle,
                child: CustomPaint(
                  size: Size(ringSize, ringSize),
                  painter: _HaloArcPainter(),
                ),
              ),
              Transform.scale(
                scale: pulse,
                child: Container(
                  width: emblemSize,
                  height: emblemSize,
                  padding: EdgeInsets.all(emblemSize * 0.09),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: Colors.white,
                    border: Border.all(
                      color: AppColors.brandBlueMid.withAlpha(32),
                      width: 1.5,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: AppColors.brandBlue.withAlpha(36),
                        blurRadius: 18,
                        offset: const Offset(0, 6),
                      ),
                      BoxShadow(
                        color: const Color(0xFFFF5E00).withAlpha(24),
                        blurRadius: 14,
                        offset: const Offset(0, -2),
                      ),
                    ],
                  ),
                  child: ClipOval(
                    child: ValueListenableBuilder<int>(
                      valueListenable: AppConfig.settingsVersion,
                      builder: (context, _, __) {
                        final logoUrl = AppConfig.appLogoUrl;
                        if (logoUrl.isEmpty) return const SizedBox.shrink();
                        return Image.network(
                          logoUrl,
                          key: ValueKey(logoUrl),
                          fit: BoxFit.contain,
                          gaplessPlayback: true,
                          errorBuilder: (_, __, ___) => const SizedBox.shrink(),
                        );
                      },
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _BrandWordmark extends StatelessWidget {
  final double fontSize;
  final bool italic;

  const _BrandWordmark({
    required this.fontSize,
    this.italic = false,
  });

  @override
  Widget build(BuildContext context) {
    return RichText(
      text: TextSpan(
        style: TextStyle(
          fontSize: fontSize,
          fontWeight: FontWeight.w900,
          fontStyle: italic ? FontStyle.italic : FontStyle.normal,
          letterSpacing: 1.0,
        ),
        children: const [
          TextSpan(
            text: 'GEENIE-',
            style: TextStyle(color: Color(0xFF22427A)),
          ),
          TextSpan(
            text: 'PACS',
            style: TextStyle(color: Color(0xFFEE7E1E)),
          ),
        ],
      ),
    );
  }
}

class _HaloArcPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final Offset center = Offset(size.width / 2, size.height / 2);
    final double radius = (size.width / 2) - 4;
    final Rect rect = Rect.fromCircle(center: center, radius: radius);

    final Paint arcPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.8
      ..strokeCap = StrokeCap.round
      ..shader = const SweepGradient(
        colors: [
          Color(0x00004DB8),
          Color(0xFF004DB8),
          Color(0xFF0D9488),
          Color(0xFFFF5E00),
          Color(0x00FF5E00),
        ],
        stops: [0.0, 0.25, 0.55, 0.85, 1.0],
      ).createShader(rect);

    canvas.drawArc(rect, 0, math.pi * 1.45, false, arcPaint);

    final Paint orangeArc = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.4
      ..strokeCap = StrokeCap.round
      ..color = const Color(0xFFFF5E00).withAlpha(210);

    canvas.drawArc(
      Rect.fromCircle(center: center, radius: radius - 5),
      math.pi * 1.1,
      math.pi * 0.45,
      false,
      orangeArc,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
