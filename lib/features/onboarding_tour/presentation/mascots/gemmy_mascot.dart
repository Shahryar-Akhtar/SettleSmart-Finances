import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../../domain/models/mascot_pose.dart';

/// A bespoke, ultra-smooth vector mascot widget representing "Gemmy" —
/// SettleSmart's floating gold gem mascot for the Vault, AI Insights, and Savings Goals.
///
/// Features enhanced floating physics with figure-8 drift, rotational sway,
/// jelly squish, playful winking, happy eye crescents, pulsing blush,
/// waving gem arms with tiny hands, specular light sweep, and a gemShower pose
/// that radiates gold coins and sparkles outward from the faceted body.
class GemmyMascot extends StatefulWidget {
  final double size;
  final GemmyPose pose;
  final bool animate;
  final VoidCallback? onTap;

  const GemmyMascot({
    super.key,
    this.size = 140.0,
    this.pose = GemmyPose.idle,
    this.animate = true,
    this.onTap,
  });

  @override
  State<GemmyMascot> createState() => _GemmyMascotState();
}

class _GemmyMascotState extends State<GemmyMascot>
    with TickerProviderStateMixin {
  late final AnimationController _floatController;
  late final AnimationController _blinkController;
  late final AnimationController _twinkleController;
  late final AnimationController _swayController;
  late final AnimationController _winkController;
  late final AnimationController _partyController;

  @override
  void initState() {
    super.initState();

    // 1. High-frequency floating levitation (2.2s cycle)
    _floatController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2200),
    )..repeat(reverse: true);

    // 2. Lifelike blinking (4s cycle)
    _blinkController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 4000),
    )..repeat();

    // 3. Sparkle twinkle rotation (3s cycle)
    _twinkleController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 3000),
    )..repeat();

    // 4. Gentle rotational sway (2.8s cycle)
    _swayController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2800),
    )..repeat(reverse: true);

    // 5. Periodic cute wink on right eye (5.5s cycle)
    _winkController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 5500),
    )..repeat();

    // 6. Fast oscillations for party/gemShower poses (1.2s cycle)
    _partyController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _floatController.dispose();
    _blinkController.dispose();
    _twinkleController.dispose();
    _swayController.dispose();
    _winkController.dispose();
    _partyController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: widget.onTap,
      child: AnimatedBuilder(
        animation: Listenable.merge([
          _floatController,
          _blinkController,
          _twinkleController,
          _swayController,
          _winkController,
          _partyController,
        ]),
        builder: (context, child) {
          final double floatT = _floatController.value;
          final double floatOffset = widget.animate ? math.sin(floatT * math.pi) * -9.0 : 0.0;
          // Subtle horizontal figure-8
          final double floatX = widget.animate ? math.sin(floatT * math.pi * 2) * 2.5 : 0.0;

          // Jelly squish
          final double squishX = widget.animate ? 1.0 + math.sin(floatT * math.pi) * 0.02 : 1.0;
          final double squishY = widget.animate ? 1.0 - math.sin(floatT * math.pi) * 0.02 : 1.0;

          // Blinking calculation
          final double blinkT = _blinkController.value;
          double eyeScale = 1.0;
          if (blinkT > 0.90 && blinkT < 0.96) {
            final double p = (blinkT - 0.90) / 0.06;
            eyeScale = p < 0.5 ? 1.0 - (p * 2 * 0.9) : 0.1 + ((p - 0.5) * 2 * 0.9);
          }

          // Winking: right eye winks independently
          final double winkT = _winkController.value;
          double rightWinkScale = 1.0;
          if (winkT > 0.80 && winkT < 0.88) {
            final double p = (winkT - 0.80) / 0.08;
            rightWinkScale = p < 0.5 ? 1.0 - (p * 2 * 0.95) : 0.05 + ((p - 0.5) * 2 * 0.95);
          }

          final double twinkleAngle = _twinkleController.value * 2 * math.pi;
          final double swayT = _swayController.value;
          final double swayAngle = math.sin(swayT * math.pi) * 5.0 * math.pi / 180;
          final double swayX = math.sin(swayT * math.pi) * 4.0;
          final double partyT = _partyController.value;

          // Pulsing blush for party/gemShower
          final bool isCelebrating = widget.pose == GemmyPose.party || widget.pose == GemmyPose.gemShower;
          final double blushPulse = isCelebrating
              ? 0.55 + 0.15 * math.sin(partyT * math.pi)
              : 0.7;

          return SizedBox(
            width: widget.size,
            height: widget.size,
            child: CustomPaint(
              painter: _GemmyPainter(
                pose: widget.pose,
                floatOffset: floatOffset,
                floatX: floatX,
                squishX: squishX,
                squishY: squishY,
                eyeScale: eyeScale,
                rightWinkScale: rightWinkScale,
                twinkleAngle: twinkleAngle,
                swayAngle: swayAngle,
                swayX: swayX,
                partyT: partyT,
                blushPulse: blushPulse,
                swayT: swayT,
              ),
            ),
          );
        },
      ),
    );
  }
}

class _GemmyPainter extends CustomPainter {
  final GemmyPose pose;
  final double floatOffset;
  final double floatX;
  final double squishX;
  final double squishY;
  final double eyeScale;
  final double rightWinkScale;
  final double twinkleAngle;
  final double swayAngle;
  final double swayX;
  final double partyT;
  final double blushPulse;
  final double swayT;

  _GemmyPainter({
    required this.pose,
    required this.floatOffset,
    required this.floatX,
    required this.squishX,
    required this.squishY,
    required this.eyeScale,
    required this.rightWinkScale,
    required this.twinkleAngle,
    required this.swayAngle,
    required this.swayX,
    required this.partyT,
    required this.blushPulse,
    required this.swayT,
  });

  static const Color ink = Color(0xFF0B2A24);
  static const Color goldStroke = Color(0xFFCFA44E);
  static const Color goldLight = Color(0xFFF6DFA4);
  static const Color goldDark = Color(0xFF9C7430);

  @override
  void paint(Canvas canvas, Size size) {
    final double scale = size.width / 240.0;
    canvas.save();
    canvas.scale(scale, scale);

    // 1. Ground Drop Shadow (cx: 120, cy: 204)
    final shadowScale = 1.0 - (floatOffset.abs() / 25.0);
    canvas.drawOval(
      Rect.fromCenter(center: const Offset(120, 204), width: 100 * shadowScale, height: 14 * shadowScale),
      Paint()..color = Colors.black.withValues(alpha: 0.24 * shadowScale),
    );

    // Character root with floating + figure-8 drift
    canvas.save();
    canvas.translate(floatX, floatOffset);

    // Apply rotational sway around character center
    canvas.save();
    canvas.translate(120 + swayX, 140);
    canvas.rotate(swayAngle);
    canvas.scale(squishX, squishY);
    canvas.translate(-120, -140);

    // 2. Side arms with sway animation
    _drawArms(canvas);

    // 3. Faceted Gem Polygon Body
    _drawGemBody(canvas);

    // 4. Specular light sweep across gem
    _drawSpecularSweep(canvas);

    // 5. Anime Eyes, Blush, Smile
    _drawFace(canvas);

    // 6. GemShower: radiating coins & sparkles
    if (pose == GemmyPose.gemShower) {
      _drawGemShowerCoins(canvas);
    }

    canvas.restore(); // Sway/squish root

    // 7. Floating Sparkle Stars (outside sway transform for independent float)
    _drawSparkles(canvas);

    canvas.restore(); // Float root
    canvas.restore(); // Scale root
  }

  void _drawArms(Canvas canvas) {
    final bool isCelebrating = pose == GemmyPose.party || pose == GemmyPose.gemShower;

    // Left arm
    double leftAngle;
    double leftArmY;
    if (isCelebrating) {
      leftAngle = (45.0 + math.sin(partyT * math.pi) * 25.0) * math.pi / 180;
      leftArmY = 116.0;
    } else {
      leftAngle = (20.0 + math.sin(swayT * math.pi) * 8.0) * math.pi / 180;
      leftArmY = 124.0;
    }

    canvas.save();
    canvas.translate(38, leftArmY);
    canvas.rotate(leftAngle);
    canvas.drawOval(Rect.fromCenter(center: Offset.zero, width: 18, height: 24), Paint()..color = goldStroke);
    // Tiny hand at arm tip
    canvas.drawCircle(const Offset(0, -14), 5, Paint()..color = goldLight);
    canvas.restore();

    // Right arm
    double rightAngle;
    double rightArmY;
    if (isCelebrating) {
      rightAngle = (-45.0 - math.sin(partyT * math.pi) * 25.0) * math.pi / 180;
      rightArmY = 116.0;
    } else {
      rightAngle = (-20.0 - math.sin(swayT * math.pi) * 8.0) * math.pi / 180;
      rightArmY = 124.0;
    }

    canvas.save();
    canvas.translate(202, rightArmY);
    canvas.rotate(rightAngle);
    canvas.drawOval(Rect.fromCenter(center: Offset.zero, width: 18, height: 24), Paint()..color = goldStroke);
    // Tiny hand at arm tip
    canvas.drawCircle(const Offset(0, -14), 5, Paint()..color = goldLight);
    canvas.restore();
  }

  void _drawGemBody(Canvas canvas) {
    // Outer polygon: 86,76 154,76 190,118 120,198 50,118
    final gemPath = Path()
      ..moveTo(86, 76)
      ..lineTo(154, 76)
      ..lineTo(190, 118)
      ..lineTo(120, 198)
      ..lineTo(50, 118)
      ..close();

    final goldShader = const LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: [Color(0xFFF6DFA4), Color(0xFFCFA44E), Color(0xFF9C7430)],
      stops: [0.0, 0.5, 1.0],
    ).createShader(const Rect.fromLTWH(50, 76, 140, 122));

    // Thick rounded stroke
    canvas.drawPath(
      gemPath,
      Paint()
        ..color = goldStroke
        ..style = PaintingStyle.stroke
        ..strokeWidth = 10
        ..strokeJoin = StrokeJoin.round,
    );

    // Fill
    canvas.drawPath(gemPath, Paint()..shader = goldShader);

    // Top table facet: 86,76 154,76 190,118 50,118
    final topFacet = Path()
      ..moveTo(86, 76)
      ..lineTo(154, 76)
      ..lineTo(190, 118)
      ..lineTo(50, 118)
      ..close();
    canvas.drawPath(topFacet, Paint()..color = const Color(0x73F6DFA4));

    // Facet lines: 86 76 -> 104 118 -> 120 198; 154 76 -> 136 118 -> 120 198
    final facetLines = Path()
      ..moveTo(86, 76)
      ..lineTo(104, 118)
      ..lineTo(120, 198)
      ..moveTo(154, 76)
      ..lineTo(136, 118)
      ..lineTo(120, 198);
    canvas.drawPath(
      facetLines,
      Paint()
        ..color = Colors.white.withValues(alpha: 0.35)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3
        ..strokeJoin = StrokeJoin.round,
    );
  }

  void _drawSpecularSweep(Canvas canvas) {
    // Sweeping highlight across the gem face
    final double highlightX = 120 + math.cos(twinkleAngle * 0.5) * 30;
    final double highlightY = 130 + math.sin(twinkleAngle * 0.5) * 20;

    // Clip to gem body
    final gemPath = Path()
      ..moveTo(86, 76)
      ..lineTo(154, 76)
      ..lineTo(190, 118)
      ..lineTo(120, 198)
      ..lineTo(50, 118)
      ..close();

    canvas.save();
    canvas.clipPath(gemPath);
    canvas.drawOval(
      Rect.fromCenter(center: Offset(highlightX, highlightY), width: 30, height: 60),
      Paint()..color = Colors.white.withValues(alpha: 0.12),
    );
    canvas.restore();
  }

  void _drawFace(Canvas canvas) {
    final bool isCelebrating = pose == GemmyPose.party || pose == GemmyPose.gemShower;

    // Eyes at (100, 128) and (140, 128)
    if (isCelebrating) {
      _drawHappyCrescentEye(canvas, const Offset(100, 128));
      _drawHappyCrescentEye(canvas, const Offset(140, 128));
    } else {
      _drawGemEye(canvas, const Offset(100, 128), eyeScale);
      _drawGemEye(canvas, const Offset(140, 128), math.min(eyeScale, rightWinkScale));
    }

    // Blush at (82, 148) and (158, 148) with optional pulse
    final blushColor = Color.fromRGBO(242, 156, 148, blushPulse);
    canvas.drawOval(Rect.fromCenter(center: const Offset(82, 148), width: 16, height: 10), Paint()..color = blushColor);
    canvas.drawOval(Rect.fromCenter(center: const Offset(158, 148), width: 16, height: 10), Paint()..color = blushColor);

    // Happy open mouth at (120, 146) — wider when celebrating
    if (isCelebrating) {
      final mouthPath = Path()
        ..moveTo(108, 146)
        ..quadraticBezierTo(120, 162, 132, 146)
        ..close();
      canvas.drawPath(mouthPath, Paint()..color = ink);
      canvas.save();
      canvas.clipPath(mouthPath);
      canvas.drawOval(Rect.fromCenter(center: const Offset(120, 155), width: 10, height: 5.5), Paint()..color = const Color(0xFFF29C94));
      canvas.restore();
    } else {
      final mouthPath = Path()
        ..moveTo(112, 146)
        ..quadraticBezierTo(120, 158, 128, 146)
        ..close();
      canvas.drawPath(mouthPath, Paint()..color = ink);
      canvas.save();
      canvas.clipPath(mouthPath);
      canvas.drawOval(Rect.fromCenter(center: const Offset(120, 152), width: 8, height: 4.8), Paint()..color = const Color(0xFFF29C94));
      canvas.restore();
    }
  }

  void _drawGemEye(Canvas canvas, Offset center, double scaleY) {
    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.scale(1.0, scaleY);

    canvas.drawOval(Rect.fromCenter(center: Offset.zero, width: 26, height: 28.6), Paint()..color = ink);
    if (scaleY > 0.3) {
      canvas.drawCircle(const Offset(-3.6, -4.5), 4.4, Paint()..color = Colors.white);
      canvas.drawCircle(const Offset(4.2, 3.9), 2.1, Paint()..color = Colors.white);
    }
    canvas.restore();
  }

  /// Draw happy squinted crescent eyes (^‿^) for celebrating poses
  void _drawHappyCrescentEye(Canvas canvas, Offset center) {
    canvas.save();
    canvas.translate(center.dx, center.dy);

    final crescentPath = Path()
      ..moveTo(-9, 0)
      ..quadraticBezierTo(0, -7, 9, 0);
    canvas.drawPath(
      crescentPath,
      Paint()
        ..color = ink
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3.5
        ..strokeCap = StrokeCap.round,
    );

    // Tiny sparkle dot above the crescent
    canvas.drawCircle(const Offset(0, -6), 1.8, Paint()..color = Colors.white);
    canvas.restore();
  }

  /// Draw radiating gold coins and sparkles for gemShower pose
  void _drawGemShowerCoins(Canvas canvas) {
    for (int i = 0; i < 6; i++) {
      final double angle = twinkleAngle + i * math.pi / 3;
      final double radius = 65.0 + math.sin(twinkleAngle * 2 + i) * 12.0;
      final double coinX = 120.0 + math.cos(angle) * radius;
      final double coinY = 140.0 + math.sin(angle) * radius;
      final double opacity = (0.7 - (radius - 55) * 0.008).clamp(0.0, 1.0);

      canvas.save();
      canvas.translate(coinX, coinY);
      canvas.rotate(angle * 0.5);

      // Gold coin
      final coinPaint = Paint()
        ..shader = RadialGradient(
          colors: [
            goldLight.withValues(alpha: opacity),
            goldStroke.withValues(alpha: opacity),
            goldDark.withValues(alpha: opacity),
          ],
          stops: const [0.0, 0.6, 1.0],
        ).createShader(const Rect.fromLTWH(-6, -6, 12, 12));
      canvas.drawCircle(Offset.zero, 6, coinPaint);

      // Inner ring
      canvas.drawCircle(
        Offset.zero,
        3.8,
        Paint()
          ..color = goldLight.withValues(alpha: opacity)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.0,
      );
      canvas.restore();
    }

    // Extra sparkle stars between coins
    for (int i = 0; i < 4; i++) {
      final double angle = -twinkleAngle * 0.7 + i * math.pi / 2 + math.pi / 6;
      final double radius = 55.0 + math.sin(twinkleAngle * 1.5 + i * 2) * 15.0;
      final double starX = 120.0 + math.cos(angle) * radius;
      final double starY = 140.0 + math.sin(angle) * radius;
      final double starScale = 0.35 + 0.15 * math.sin(twinkleAngle * 2 + i);

      canvas.save();
      canvas.translate(starX, starY);
      canvas.rotate(twinkleAngle * 0.4 + i);
      canvas.scale(starScale, starScale);
      _drawStarShape(canvas);
      canvas.restore();
    }
  }

  void _drawSparkles(Canvas canvas) {
    // Primary floating star at (176, 64)
    canvas.save();
    canvas.translate(176, 64);
    canvas.rotate(twinkleAngle * 0.3);
    canvas.scale(0.9, 0.9);
    _drawStarShape(canvas);
    canvas.restore();

    // Secondary star at (70, 58)
    canvas.save();
    canvas.translate(70, 58);
    canvas.rotate(-twinkleAngle * 0.3);
    canvas.scale(0.6, 0.6);
    _drawStarShape(canvas);
    canvas.restore();

    // Tertiary tiny star at (190, 95)
    canvas.save();
    canvas.translate(190, 95);
    canvas.rotate(twinkleAngle * 0.5);
    canvas.scale(0.4, 0.4);
    _drawStarShape(canvas);
    canvas.restore();
  }

  void _drawStarShape(Canvas canvas) {
    final path = Path()
      ..moveTo(0, -13)
      ..quadraticBezierTo(1, -1, 13, 0)
      ..quadraticBezierTo(1, 1, 0, 13)
      ..quadraticBezierTo(-1, 1, -13, 0)
      ..quadraticBezierTo(-1, -1, 0, -13)
      ..close();
    canvas.drawPath(path, Paint()..color = const Color(0xFFF5EFE0));
    canvas.drawPath(
      path,
      Paint()
        ..color = const Color(0x66F6DFA4)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5.0),
    );
  }

  @override
  bool shouldRepaint(covariant _GemmyPainter oldDelegate) {
    return oldDelegate.pose != pose ||
        oldDelegate.floatOffset != floatOffset ||
        oldDelegate.floatX != floatX ||
        oldDelegate.squishX != squishX ||
        oldDelegate.squishY != squishY ||
        oldDelegate.eyeScale != eyeScale ||
        oldDelegate.rightWinkScale != rightWinkScale ||
        oldDelegate.twinkleAngle != twinkleAngle ||
        oldDelegate.swayAngle != swayAngle ||
        oldDelegate.swayX != swayX ||
        oldDelegate.partyT != partyT ||
        oldDelegate.blushPulse != blushPulse;
  }
}
