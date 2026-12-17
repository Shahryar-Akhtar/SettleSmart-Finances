import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../../domain/models/mascot_pose.dart';

/// A bespoke, ultra-smooth vector mascot widget representing "Notey" —
/// SettleSmart's signature split-banknote guide (Ivory left, Gold Gradient right).
///
/// Features realistic blinking, gentle floating physics, squish-and-stretch landing,
/// and parametric pose gestures (wave, point, scan, reading glasses, party, etc.).
///
/// Premium upgrades: horizontal waddle & pendulum tilt, alternating foot tap,
/// playful right-eye wink, happy eye crescents for celebratory poses,
/// pulsing blush, and throwMoney pose with floating gold coins.
class NoteyMascot extends StatefulWidget {
  final double size;
  final NoteyPose pose;
  final bool animate;
  final VoidCallback? onTap;

  const NoteyMascot({
    super.key,
    this.size = 150.0,
    this.pose = NoteyPose.idle,
    this.animate = true,
    this.onTap,
  });

  @override
  State<NoteyMascot> createState() => _NoteyMascotState();
}

class _NoteyMascotState extends State<NoteyMascot>
    with TickerProviderStateMixin {
  late final AnimationController _bobController;
  late final AnimationController _blinkController;
  late final AnimationController _gestureController;
  late final AnimationController _sparkleController;
  late final AnimationController _swayController;
  late final AnimationController _winkController;

  @override
  void initState() {
    super.initState();

    // 1. Gentle floating bob (2.4s smooth sine cycle)
    _bobController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2400),
    )..repeat(reverse: true);

    // 2. Lifelike blinking (occurs every ~4 seconds)
    _blinkController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 4000),
    )..repeat();

    // 3. Gesture controller for pose micro-movements (waving, hopping, cheering)
    _gestureController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    )..repeat(reverse: true);

    // 4. Overhead sparkle twinkle
    _sparkleController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2200),
    )..repeat();

    // 5. Horizontal waddle & pendulum tilt (3.2s smooth cycle)
    _swayController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 3200),
    )..repeat(reverse: true);

    // 6. Periodic playful right-eye wink (6.0s cycle)
    _winkController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 6000),
    )..repeat();
  }

  @override
  void dispose() {
    _bobController.dispose();
    _blinkController.dispose();
    _gestureController.dispose();
    _sparkleController.dispose();
    _swayController.dispose();
    _winkController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: widget.onTap,
      child: AnimatedBuilder(
        animation: Listenable.merge([
          _bobController,
          _blinkController,
          _gestureController,
          _sparkleController,
          _swayController,
          _winkController,
        ]),
        builder: (context, child) {
          // Calculate floating offset: gentle sine bobbing
          final double bobT = _bobController.value;
          final double bobOffset =
              widget.animate ? math.sin(bobT * math.pi) * -7.0 : 0.0;

          // Enhanced jelly squish: increased amplitude (0.035)
          final double squishX = widget.animate
              ? 1.0 + math.sin(bobT * math.pi) * 0.035
              : 1.0;
          final double squishY = widget.animate
              ? 1.0 - math.sin(bobT * math.pi) * 0.035
              : 1.0;

          // Blink calculation: eye closes for ~120ms every 4s
          final double blinkT = _blinkController.value;
          double eyeScaleY = 1.0;
          if (blinkT > 0.90 && blinkT < 0.96) {
            final double p = (blinkT - 0.90) / 0.06;
            eyeScaleY =
                p < 0.5 ? 1.0 - (p * 2 * 0.9) : 0.1 + ((p - 0.5) * 2 * 0.9);
          }

          // Gesture progression (0.0 to 1.0)
          final double gestureT = _gestureController.value;

          // Sparkle rotation and scale
          final double sparkleAngle =
              _sparkleController.value * 2 * math.pi;
          final double sparkleScale =
              0.85 + 0.25 * math.sin(_sparkleController.value * math.pi * 2);

          // Horizontal waddle & pendulum tilt (using _swayController)
          final double swayT = _swayController.value;
          final double swayX =
              widget.animate ? math.sin(swayT * math.pi) * 5.0 : 0.0;
          final double tiltAngle = widget.animate
              ? math.sin(swayT * math.pi) * 4.5 * math.pi / 180
              : 0.0;

          // Alternating foot tap animation
          final double leftFootDip = widget.animate
              ? math.max(0, math.sin(swayT * math.pi) * 3.0)
              : 0.0;
          final double rightFootDip = widget.animate
              ? math.max(0, -math.sin(swayT * math.pi) * 3.0)
              : 0.0;

          // Wink calculation: right eye closes between winkT 0.85-0.92
          final double winkT = _winkController.value;
          double rightWinkScaleY = 1.0;
          if (winkT > 0.85 && winkT < 0.92) {
            final double wp = (winkT - 0.85) / 0.07;
            rightWinkScaleY =
                wp < 0.5 ? 1.0 - (wp * 2 * 1.0) : 0.0 + ((wp - 0.5) * 2 * 1.0);
          }

          // Pulsing blush opacity for party/throwMoney
          final double blushPulse = 0.55 + 0.15 * math.sin(gestureT * math.pi);

          return SizedBox(
            width: widget.size,
            height: widget.size,
            child: CustomPaint(
              painter: _NoteyPainter(
                pose: widget.pose,
                bobOffset: bobOffset,
                squishX: squishX,
                squishY: squishY,
                eyeScaleY: eyeScaleY,
                gestureT: gestureT,
                sparkleAngle: sparkleAngle,
                sparkleScale: sparkleScale,
                swayX: swayX,
                tiltAngle: tiltAngle,
                leftFootDip: leftFootDip,
                rightFootDip: rightFootDip,
                rightWinkScaleY: rightWinkScaleY,
                blushPulse: blushPulse,
              ),
            ),
          );
        },
      ),
    );
  }
}

class _NoteyPainter extends CustomPainter {
  final NoteyPose pose;
  final double bobOffset;
  final double squishX;
  final double squishY;
  final double eyeScaleY;
  final double gestureT;
  final double sparkleAngle;
  final double sparkleScale;
  final double swayX;
  final double tiltAngle;
  final double leftFootDip;
  final double rightFootDip;
  final double rightWinkScaleY;
  final double blushPulse;

  _NoteyPainter({
    required this.pose,
    required this.bobOffset,
    required this.squishX,
    required this.squishY,
    required this.eyeScaleY,
    required this.gestureT,
    required this.sparkleAngle,
    required this.sparkleScale,
    required this.swayX,
    required this.tiltAngle,
    required this.leftFootDip,
    required this.rightFootDip,
    required this.rightWinkScaleY,
    required this.blushPulse,
  });

  static const Color ink = Color(0xFF0B2A24);
  static const Color ivory = Color(0xFFF5EFE0);
  static const Color armIvory = Color(0xFFE9E1CD);
  static const Color armGold = Color(0xFFB98A35);
  static const Color feetColor = Color(0xFF0F3B33);

  /// Whether the current pose uses happy crescent eyes and wider smile.
  bool get _isCelebrating =>
      pose == NoteyPose.party || pose == NoteyPose.throwMoney;

  @override
  void paint(Canvas canvas, Size size) {
    // Map coordinate system from 240x240 reference viewBox to current canvas size
    final double scale = size.width / 240.0;
    canvas.save();
    canvas.scale(scale, scale);

    // 1. Draw Drop Shadow at base (cx: 120, cy: 204)
    final shadowScale = 1.0 - (bobOffset.abs() / 25.0);
    final shadowPaint = Paint()
      ..color = Colors.black.withValues(alpha: 0.22 * shadowScale)
      ..style = PaintingStyle.fill;
    canvas.drawOval(
      Rect.fromCenter(
        center: const Offset(120, 204),
        width: 100 * shadowScale,
        height: 14 * shadowScale,
      ),
      shadowPaint,
    );

    // Apply bobbing, sway, tilt & squish to the character root
    canvas.save();
    canvas.translate(120 + swayX, 150 + bobOffset);
    canvas.rotate(tiltAngle);
    canvas.scale(squishX, squishY);
    canvas.translate(-120, -150);

    // 2. Draw Feet (underneath body) with alternating tap
    _drawFeet(canvas);

    // 3. Draw Arms (Background / idle / gestured)
    _drawArms(canvas);

    // 4. Draw Main Split Banknote Body (cx: 120, cy: 126, w: 120, h: 100, rx: 17)
    _drawBody(canvas);

    // 5. Draw Facial Features (Anime Eyes, Blush, Mouth, Expressions)
    _drawFace(canvas);

    // 6. Draw Pose Accessories (Glasses, Bell, Scanline, Sweat Drop)
    _drawPoseOverlays(canvas);

    // 7. Draw floating coins for throwMoney pose
    if (pose == NoteyPose.throwMoney) {
      _drawFloatingCoins(canvas);
    }

    // 8. Overhead Sparkle Twinkle
    _drawSparkle(canvas);

    canvas.restore(); // Character root
    canvas.restore(); // Scale root
  }

  void _drawFeet(Canvas canvas) {
    final feetPaint = Paint()..color = feetColor;
    // Left foot with dip offset
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(100, 182 + leftFootDip),
        width: 28,
        height: 16,
      ),
      feetPaint,
    );
    // Right foot with dip offset
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(140, 182 + rightFootDip),
        width: 28,
        height: 16,
      ),
      feetPaint,
    );
  }

  void _drawBody(Canvas canvas) {
    // Left Half: Ivory (#F5EFE0)
    final leftPath = Path()
      ..moveTo(69, 76)
      ..lineTo(119.5, 76)
      ..lineTo(119.5, 176)
      ..lineTo(69, 176)
      ..arcToPoint(const Offset(52, 159), radius: const Radius.circular(17))
      ..lineTo(52, 93)
      ..arcToPoint(const Offset(69, 76), radius: const Radius.circular(17))
      ..close();

    final leftPaint = Paint()
      ..color = ivory
      ..style = PaintingStyle.fill;
    canvas.drawPath(leftPath, leftPaint);

    // Right Half: Luxury Gold Gradient (#F6DFA4 -> #CFA44E -> #9C7430)
    final rightPath = Path()
      ..moveTo(120.5, 76)
      ..lineTo(171, 76)
      ..arcToPoint(const Offset(188, 93), radius: const Radius.circular(17))
      ..lineTo(188, 159)
      ..arcToPoint(const Offset(171, 176), radius: const Radius.circular(17))
      ..lineTo(120.5, 176)
      ..close();

    final rightGradient = const LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: [
        Color(0xFFF6DFA4),
        Color(0xFFCFA44E),
        Color(0xFF9C7430),
      ],
      stops: [0.0, 0.5, 1.0],
    ).createShader(const Rect.fromLTWH(120, 76, 68, 100));

    final rightPaint = Paint()
      ..shader = rightGradient
      ..style = PaintingStyle.fill;
    canvas.drawPath(rightPath, rightPaint);

    // Inner decorative ink outline (rect with rx: 9)
    final innerRect = RRect.fromRectAndRadius(
      const Rect.fromLTWH(60, 84, 120, 84),
      const Radius.circular(9),
    );
    final innerOutlinePaint = Paint()
      ..color = ink.withValues(alpha: 0.18)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.5;
    canvas.drawRRect(innerRect, innerOutlinePaint);

    // Outer subtle border line
    final bodyOutline = Path()
      ..addRRect(RRect.fromRectAndRadius(
          const Rect.fromLTWH(52, 76, 136, 100), const Radius.circular(17)));
    final bodyOutlinePaint = Paint()
      ..color = ink.withValues(alpha: 0.12)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;
    canvas.drawPath(bodyOutline, bodyOutlinePaint);
  }

  void _drawArms(Canvas canvas) {
    // Default left arm (Ivory)
    double leftAngle = 14 * math.pi / 180;
    Offset leftArmPos = const Offset(48, 130);

    // Default right arm (Gold)
    double rightAngle = -14 * math.pi / 180;
    Offset rightArmPos = const Offset(192, 130);

    // Pose adjustments
    if (pose == NoteyPose.wave) {
      // Cheerful waving arc (-95 deg to -135 deg)
      final waveSweep = -95.0 - (40.0 * gestureT);
      rightAngle = waveSweep * math.pi / 180;
      rightArmPos = const Offset(186, 124);
    } else if (pose == NoteyPose.point) {
      // Pointing upward-right (-100 deg to -88 deg)
      final pointSweep = -100.0 + (12.0 * gestureT);
      rightAngle = pointSweep * math.pi / 180;
      rightArmPos = const Offset(186, 124);
    } else if (pose == NoteyPose.party || pose == NoteyPose.throwMoney) {
      // Both arms up cheering!
      leftAngle = (120.0 + 25.0 * gestureT) * math.pi / 180;
      rightAngle = (-120.0 - 25.0 * gestureT) * math.pi / 180;
      leftArmPos = const Offset(54, 118);
      rightArmPos = const Offset(186, 118);
    } else if (pose == NoteyPose.worry) {
      // Arms trembling inward
      leftAngle =
          (45.0 + 10.0 * math.sin(gestureT * math.pi * 4)) * math.pi / 180;
      rightAngle =
          (-45.0 - 10.0 * math.sin(gestureT * math.pi * 4)) * math.pi / 180;
    }

    // Draw Left Arm
    canvas.save();
    canvas.translate(leftArmPos.dx, leftArmPos.dy);
    canvas.rotate(leftAngle);
    final leftArmPaint = Paint()..color = armIvory;
    canvas.drawOval(
        Rect.fromCenter(center: Offset.zero, width: 18, height: 26),
        leftArmPaint);
    canvas.restore();

    // Draw Right Arm
    canvas.save();
    canvas.translate(rightArmPos.dx, rightArmPos.dy);
    canvas.rotate(rightAngle);
    final rightArmPaint = Paint()..color = armGold;
    canvas.drawOval(
        Rect.fromCenter(center: Offset.zero, width: 18, height: 26),
        rightArmPaint);

    // If pointing, draw a cute golden sparkle at the tip
    if (pose == NoteyPose.point) {
      final tipPaint = Paint()
        ..color = const Color(0xFFF6DFA4)
        ..style = PaintingStyle.fill;
      canvas.drawCircle(const Offset(0, -18), 4.0, tipPaint);
    }

    canvas.restore();
  }

  void _drawFace(Canvas canvas) {
    // 1. Anime Eyes with specular highlights (cx: 94 & 146, cy: 117)
    _drawEye(canvas, const Offset(94, 117), isRightEye: false);
    _drawEye(canvas, const Offset(146, 117), isRightEye: true);

    // 2. Rosy Blush Cheeks (cx: 76 & 164, cy: 141, rx: 8, ry: 5)
    // For party/throwMoney poses: pulsing blush opacity
    final double blushAlpha = _isCelebrating ? blushPulse : 0.70;
    final blushPaint = Paint()
      ..color = const Color(0xFFF29C94).withValues(alpha: blushAlpha);
    canvas.drawOval(
        Rect.fromCenter(
            center: const Offset(76, 141), width: 16, height: 10),
        blushPaint);
    canvas.drawOval(
        Rect.fromCenter(
            center: const Offset(164, 141), width: 16, height: 10),
        blushPaint);

    // 3. Cute Mouth with pink tongue
    canvas.save();
    canvas.translate(120, 138);

    if (pose == NoteyPose.worry) {
      // Wavy worry mouth
      final worryPath = Path()
        ..moveTo(-9, 8)
        ..quadraticBezierTo(0, -2, 9, 8);
      final worryPaint = Paint()
        ..color = ink
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3.0
        ..strokeCap = StrokeCap.round;
      canvas.drawPath(worryPath, worryPaint);
    } else if (pose == NoteyPose.scan) {
      // Wondering 'O' mouth
      final oPaint = Paint()..color = ink;
      canvas.drawOval(
          Rect.fromCenter(
              center: const Offset(0, 6), width: 11, height: 15),
          oPaint);
    } else {
      // Beaming smile: wider for celebrating poses
      final double smileHalf = _isCelebrating ? 12.0 : 9.0;
      final double smileCurve = _isCelebrating ? 18.0 : 14.0;

      // Happy open smile
      final mouthPath = Path()
        ..moveTo(-smileHalf, 0)
        ..quadraticBezierTo(0, smileCurve, smileHalf, 0)
        ..close();
      final mouthPaint = Paint()
        ..color = ink
        ..style = PaintingStyle.fill;
      canvas.drawPath(mouthPath, mouthPaint);

      // Pink Tongue inside mouth
      canvas.save();
      canvas.clipPath(mouthPath);
      final tonguePaint = Paint()..color = const Color(0xFFF29C94);
      canvas.drawOval(
          Rect.fromCenter(
              center: const Offset(0, 6.4), width: 9, height: 5.6),
          tonguePaint);
      canvas.restore();
    }
    canvas.restore();
  }

  void _drawEye(Canvas canvas, Offset center, {required bool isRightEye}) {
    canvas.save();
    canvas.translate(center.dx, center.dy);

    // Combine blink (both eyes) and wink (right eye only)
    double combinedScaleY = eyeScaleY;
    if (isRightEye) {
      combinedScaleY = math.min(combinedScaleY, rightWinkScaleY);
    }
    canvas.scale(1.0, combinedScaleY);

    if (_isCelebrating && combinedScaleY > 0.3) {
      // Happy eye crescents for party/throwMoney (^‿^)
      final crescentPath = Path()
        ..moveTo(-10, 0)
        ..quadraticBezierTo(0, -8, 10, 0);
      final crescentPaint = Paint()
        ..color = ink
        ..style = PaintingStyle.stroke
        ..strokeWidth = 4.0
        ..strokeCap = StrokeCap.round;
      canvas.drawPath(crescentPath, crescentPaint);

      // Specular highlights as tiny stars above the crescents
      if (combinedScaleY > 0.5) {
        final starPaint = Paint()..color = Colors.white;
        canvas.drawCircle(const Offset(-3, -6), 2.5, starPaint);
        canvas.drawCircle(const Offset(5, -4), 1.5, starPaint);
      }
    } else {
      // Standard round pupils
      final pupilPaint = Paint()..color = ink;
      canvas.drawOval(
          Rect.fromCenter(center: Offset.zero, width: 28, height: 30.8),
          pupilPaint);

      if (combinedScaleY > 0.3) {
        // Large specular highlight (top-left)
        final highPaint = Paint()..color = Colors.white;
        canvas.drawCircle(const Offset(-3.9, -4.9), 4.8, highPaint);

        // Small secondary specular highlight (bottom-right)
        canvas.drawCircle(const Offset(4.5, 4.2), 2.2, highPaint);
      }
    }

    canvas.restore();
  }

  void _drawPoseOverlays(Canvas canvas) {
    // Reading Glasses for Insights & Budget Breakdown
    if (pose == NoteyPose.readingGlasses) {
      final framePaint = Paint()
        ..color = ink
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3.5;
      final lensPaint = Paint()
        ..color = const Color(0x33B4DCFF)
        ..style = PaintingStyle.fill;

      // Left Lens
      canvas.drawCircle(const Offset(94, 117), 21, lensPaint);
      canvas.drawCircle(const Offset(94, 117), 21, framePaint);

      // Right Lens
      canvas.drawCircle(const Offset(146, 117), 21, lensPaint);
      canvas.drawCircle(const Offset(146, 117), 21, framePaint);

      // Bridge
      canvas.drawLine(
          const Offset(115, 115), const Offset(125, 115), framePaint);
    }

    // Receipt Scan Beam
    if (pose == NoteyPose.scan) {
      final double scanY = 82 + (gestureT * 76.0);
      final beamPaint = Paint()
        ..shader = const LinearGradient(
          colors: [Colors.transparent, Color(0xFF5CF28C), Colors.transparent],
        ).createShader(Rect.fromLTWH(56, scanY, 128, 4))
        ..style = PaintingStyle.fill;
      canvas.drawRRect(
        RRect.fromRectAndRadius(
            Rect.fromLTWH(56, scanY, 128, 4), const Radius.circular(2)),
        beamPaint,
      );
    }

    // Worry Exclamation & Sweat Drop
    if (pose == NoteyPose.worry) {
      final sweatPaint = Paint()..color = const Color(0xFF7CC8FF);
      final sweatPath = Path()
        ..moveTo(170, 92)
        ..quadraticBezierTo(163, 104, 170, 108)
        ..quadraticBezierTo(177, 104, 170, 92)
        ..close();
      canvas.drawPath(sweatPath, sweatPaint);
    }
  }

  /// Draws 5 floating gold coins that arc upward from the arm tips
  /// with staggered timing, parabolic arcs, and fading opacity.
  void _drawFloatingCoins(Canvas canvas) {
    const int coinCount = 5;
    const double coinRadius = 7.0;
    const double innerRadius = 4.5;

    for (int i = 0; i < coinCount; i++) {
      // Staggered phase offset per coin
      final double phase = (sparkleAngle + i * math.pi / 2.5) % (2 * math.pi);
      // Normalize to 0..1 for arc position
      final double t = phase / (2 * math.pi);

      // Parabolic arc: coins spread outward and rise from arm tips
      // Alternating left/right origin based on coin index
      final bool fromLeft = i % 2 == 0;
      final double originX = fromLeft ? 54.0 : 186.0;
      const double originY = 100.0;

      // Spread outward from origin and arc upward
      final double spreadX = (fromLeft ? -1.0 : 1.0) * (20.0 + 30.0 * t);
      final double arcY = -60.0 * t + 15.0 * t * t; // parabolic rise

      final double cx = originX + spreadX;
      final double cy = originY + arcY;

      // Opacity fades as coin rises higher
      final double opacity = (1.0 - t).clamp(0.0, 1.0);
      if (opacity <= 0.0) continue;

      canvas.save();
      canvas.translate(cx, cy);
      // Slight rotation per coin for tumble effect
      canvas.rotate(sparkleAngle * 0.5 + i * 0.8);

      // Gold gradient coin body
      final coinGradient = RadialGradient(
        colors: [
          Color.fromRGBO(246, 223, 164, opacity), // #F6DFA4
          Color.fromRGBO(207, 164, 78, opacity), // #CFA44E
          Color.fromRGBO(156, 116, 48, opacity), // #9C7430
        ],
        stops: const [0.0, 0.6, 1.0],
      ).createShader(
          Rect.fromCircle(center: Offset.zero, radius: coinRadius));

      final coinPaint = Paint()
        ..shader = coinGradient
        ..style = PaintingStyle.fill;
      canvas.drawCircle(Offset.zero, coinRadius, coinPaint);

      // Inner circle stroke for coin detail
      final innerPaint = Paint()
        ..color = Color.fromRGBO(11, 42, 36, opacity * 0.35) // ink tinted
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5;
      canvas.drawCircle(Offset.zero, innerRadius, innerPaint);

      canvas.restore();
    }
  }

  void _drawSparkle(Canvas canvas) {
    canvas.save();
    canvas.translate(120, 48);
    canvas.rotate(sparkleAngle * 0.2);
    canvas.scale(sparkleScale, sparkleScale);

    final sparklePath = Path()
      ..moveTo(0, -13)
      ..quadraticBezierTo(1, -1, 13, 0)
      ..quadraticBezierTo(1, 1, 0, 13)
      ..quadraticBezierTo(-1, 1, -13, 0)
      ..quadraticBezierTo(-1, -1, 0, -13)
      ..close();

    final sparklePaint = Paint()
      ..color = ivory
      ..style = PaintingStyle.fill;
    canvas.drawPath(sparklePath, sparklePaint);

    // Subtle golden glow
    final glowPaint = Paint()
      ..color = const Color(0x66F6DFA4)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4.0);
    canvas.drawPath(sparklePath, glowPaint);

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _NoteyPainter oldDelegate) {
    return oldDelegate.pose != pose ||
        oldDelegate.bobOffset != bobOffset ||
        oldDelegate.eyeScaleY != eyeScaleY ||
        oldDelegate.gestureT != gestureT ||
        oldDelegate.sparkleAngle != sparkleAngle ||
        oldDelegate.sparkleScale != sparkleScale ||
        oldDelegate.squishX != squishX ||
        oldDelegate.squishY != squishY ||
        oldDelegate.swayX != swayX ||
        oldDelegate.tiltAngle != tiltAngle ||
        oldDelegate.leftFootDip != leftFootDip ||
        oldDelegate.rightFootDip != rightFootDip ||
        oldDelegate.rightWinkScaleY != rightWinkScaleY ||
        oldDelegate.blushPulse != blushPulse;
  }
}
