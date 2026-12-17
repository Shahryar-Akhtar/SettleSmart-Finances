import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../../domain/models/mascot_pose.dart';

/// A bespoke, ultra-smooth vector mascot widget representing "The Twins" —
/// SettleSmart's dynamic duo showing "shared & settled" at a glance.
///
/// Features synchronized bobbing with opposition sway, lifelike anime eye blinks,
/// playful winking, happy eye crescents, jelly squish, alternating foot taps,
/// hugging animations, coin juggle loops, gold coin handoffs, and floating hearts.
class TwinsMascot extends StatefulWidget {
  final double size;
  final TwinsPose pose;
  final bool animate;
  final VoidCallback? onTap;

  const TwinsMascot({
    super.key,
    this.size = 175.0,
    this.pose = TwinsPose.idle,
    this.animate = true,
    this.onTap,
  });

  @override
  State<TwinsMascot> createState() => _TwinsMascotState();
}

class _TwinsMascotState extends State<TwinsMascot>
    with TickerProviderStateMixin {
  late final AnimationController _bobController;
  late final AnimationController _blinkController;
  late final AnimationController _gestureController;
  late final AnimationController _heartController;
  late final AnimationController _swayController;
  late final AnimationController _winkController;

  @override
  void initState() {
    super.initState();

    // 1. Synchronized bobbing (2.6s cycle)
    _bobController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2600),
    )..repeat(reverse: true);

    // 2. Natural blinking (every ~4s, right twin offset by 80ms for lifelike realism)
    _blinkController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 4000),
    )..repeat();

    // 3. Gesture controller for pose actions (hugging, jumping, coin tossing)
    _gestureController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1600),
    )..repeat(reverse: true);

    // 4. Floating heart cycle
    _heartController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2000),
    )..repeat();

    // 5. Opposition sway for synchronized twin waddle (3.4s cycle)
    _swayController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 3400),
    )..repeat(reverse: true);

    // 6. Periodic cute wink on left twin's right eye (7.0s cycle)
    _winkController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 7000),
    )..repeat();
  }

  @override
  void dispose() {
    _bobController.dispose();
    _blinkController.dispose();
    _gestureController.dispose();
    _heartController.dispose();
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
          _heartController,
          _swayController,
          _winkController,
        ]),
        builder: (context, child) {
          final double bobT = _bobController.value;
          final double bobOffset = widget.animate ? math.sin(bobT * math.pi) * -6.0 : 0.0;

          // Blinking calculation (left twin)
          final double blinkT = _blinkController.value;
          double leftEyeScale = 1.0;
          if (blinkT > 0.90 && blinkT < 0.96) {
            final double p = (blinkT - 0.90) / 0.06;
            leftEyeScale = p < 0.5 ? 1.0 - (p * 2 * 0.9) : 0.1 + ((p - 0.5) * 2 * 0.9);
          }

          // Right twin blinks slightly offset (+0.02)
          double rightEyeScale = 1.0;
          final double rightBlinkT = (blinkT + 0.02) % 1.0;
          if (rightBlinkT > 0.90 && rightBlinkT < 0.96) {
            final double p = (rightBlinkT - 0.90) / 0.06;
            rightEyeScale = p < 0.5 ? 1.0 - (p * 2 * 0.9) : 0.1 + ((p - 0.5) * 2 * 0.9);
          }

          // Winking: left twin's right eye winks independently
          final double winkT = _winkController.value;
          double leftWinkScale = 1.0;
          if (winkT > 0.82 && winkT < 0.90) {
            final double p = (winkT - 0.82) / 0.08;
            leftWinkScale = p < 0.5 ? 1.0 - (p * 2 * 0.95) : 0.05 + ((p - 0.5) * 2 * 0.95);
          }

          final double gestureT = _gestureController.value;
          final double heartT = _heartController.value;
          final double swayT = _swayController.value;

          // Pulsing blush for party/coinJuggle
          final bool isCelebrating = widget.pose == TwinsPose.party || widget.pose == TwinsPose.coinJuggle;
          final double blushPulse = isCelebrating
              ? 0.55 + 0.15 * math.sin(gestureT * math.pi)
              : 0.7;

          return SizedBox(
            width: widget.size,
            height: widget.size,
            child: CustomPaint(
              painter: _TwinsPainter(
                pose: widget.pose,
                bobOffset: bobOffset,
                bobT: bobT,
                leftEyeScale: leftEyeScale,
                rightEyeScale: rightEyeScale,
                leftWinkScale: leftWinkScale,
                gestureT: gestureT,
                heartT: heartT,
                swayT: swayT,
                blushPulse: blushPulse,
              ),
            ),
          );
        },
      ),
    );
  }
}

class _TwinsPainter extends CustomPainter {
  final TwinsPose pose;
  final double bobOffset;
  final double bobT;
  final double leftEyeScale;
  final double rightEyeScale;
  final double leftWinkScale;
  final double gestureT;
  final double heartT;
  final double swayT;
  final double blushPulse;

  _TwinsPainter({
    required this.pose,
    required this.bobOffset,
    required this.bobT,
    required this.leftEyeScale,
    required this.rightEyeScale,
    required this.leftWinkScale,
    required this.gestureT,
    required this.heartT,
    required this.swayT,
    required this.blushPulse,
  });

  static const Color ink = Color(0xFF0B2A24);
  static const Color ivory = Color(0xFFF5EFE0);
  static const Color armIvory = Color(0xFFE9E1CD);
  static const Color armGold = Color(0xFFB98A35);
  static const Color feetColor = Color(0xFF0F3B33);

  @override
  void paint(Canvas canvas, Size size) {
    final double scale = size.width / 240.0;
    canvas.save();
    canvas.scale(scale, scale);

    // 1. Ground Drop Shadow (cx: 120, cy: 204, rx: 70, ry: 7)
    final shadowScale = 1.0 - (bobOffset.abs() / 25.0);
    final shadowPaint = Paint()
      ..color = Colors.black.withValues(alpha: 0.25 * shadowScale)
      ..style = PaintingStyle.fill;
    canvas.drawOval(
      Rect.fromCenter(center: const Offset(120, 204), width: 140 * shadowScale, height: 14 * shadowScale),
      shadowPaint,
    );

    // Character root with bobbing
    canvas.save();
    canvas.translate(0, bobOffset);

    // Opposition sway offsets
    final double leftSwayX = math.sin(swayT * math.pi) * 3.5;
    final double rightSwayX = -math.sin(swayT * math.pi) * 3.5;
    final double leftTilt = math.sin(swayT * math.pi) * 3.0 * math.pi / 180;
    final double rightTilt = -math.sin(swayT * math.pi) * 3.0 * math.pi / 180;

    // Alternating foot dip
    final double leftFootDip = math.max(0, math.sin(swayT * math.pi) * 2.0);
    final double rightFootDip = math.max(0, -math.sin(swayT * math.pi) * 2.0);

    // 2. Feet (cx: 78 & 164, cy: 186) with alternating tap
    final feetPaint = Paint()..color = feetColor;
    canvas.drawOval(Rect.fromCenter(center: Offset(66, 186 + leftFootDip), width: 22, height: 14), feetPaint);
    canvas.drawOval(Rect.fromCenter(center: Offset(90, 186 + rightFootDip), width: 22, height: 14), feetPaint);
    canvas.drawOval(Rect.fromCenter(center: Offset(152, 186 + rightFootDip), width: 22, height: 14), feetPaint);
    canvas.drawOval(Rect.fromCenter(center: Offset(176, 186 + leftFootDip), width: 22, height: 14), feetPaint);

    // Dynamic lean angles & positions based on pose
    double leftX = 78.0 + leftSwayX;
    double rightX = 162.0 + rightSwayX;
    double leftRot = (7.0 * math.pi / 180) + leftTilt;
    double rightRot = (-7.0 * math.pi / 180) + rightTilt;

    // Per-twin bounce for party
    double leftBounceY = 0.0;
    double rightBounceY = 0.0;

    if (pose == TwinsPose.hug) {
      // Lean in closer for a hug!
      leftX += 14.0 * gestureT;
      rightX -= 14.0 * gestureT;
      leftRot = (7.0 + 8.0 * gestureT) * math.pi / 180 + leftTilt;
      rightRot = (-7.0 - 8.0 * gestureT) * math.pi / 180 + rightTilt;
    } else if (pose == TwinsPose.party) {
      // Alternating celebratory bounce with opposition
      leftRot = (4.0 + 10.0 * math.sin(gestureT * math.pi * 2)) * math.pi / 180 + leftTilt;
      rightRot = (-4.0 - 10.0 * math.sin(gestureT * math.pi * 2)) * math.pi / 180 + rightTilt;
      leftBounceY = math.sin(gestureT * math.pi * 2) * 4.0;
      rightBounceY = -math.sin(gestureT * math.pi * 2) * 4.0;
    } else if (pose == TwinsPose.coinJuggle) {
      // Lean slightly toward each other
      leftX += 8.0 * gestureT;
      rightX -= 8.0 * gestureT;
      leftRot = (7.0 + 5.0 * gestureT) * math.pi / 180 + leftTilt;
      rightRot = (-7.0 - 5.0 * gestureT) * math.pi / 180 + rightTilt;
    }

    // Jelly squish per twin
    final double squishX = 1.0 + math.sin(bobT * math.pi) * 0.025;
    final double squishY = 1.0 - math.sin(bobT * math.pi) * 0.025;

    // Determine if celebrating for face expressions
    final bool isCelebrating = pose == TwinsPose.party || pose == TwinsPose.coinJuggle;

    // 3. Draw Left Twin (Ivory, cx: leftX, cy: 140)
    _drawTwin(
      canvas: canvas,
      center: Offset(leftX, 140 + leftBounceY),
      rotation: leftRot,
      isGold: false,
      leftEyeScale: leftEyeScale,
      rightEyeScale: math.min(leftEyeScale, leftWinkScale), // right eye of left twin can wink
      armColor: armIvory,
      armSide: 1, // arm reaches right
      squishX: squishX,
      squishY: squishY,
      isCelebrating: isCelebrating,
    );

    // 4. Draw Right Twin (Gold Gradient, cx: rightX, cy: 140)
    _drawTwin(
      canvas: canvas,
      center: Offset(rightX, 140 + rightBounceY),
      rotation: rightRot,
      isGold: true,
      leftEyeScale: rightEyeScale,
      rightEyeScale: rightEyeScale,
      armColor: armGold,
      armSide: -1, // arm reaches left
      squishX: squishX,
      squishY: squishY,
      isCelebrating: isCelebrating,
    );

    // 5. Hug arms crossing between them
    if (pose == TwinsPose.hug || pose == TwinsPose.idle) {
      final armCenterPaint = Paint()..color = armIvory;
      canvas.drawOval(Rect.fromCenter(center: const Offset(113, 152), width: 18, height: 12), armCenterPaint);
      final armGoldPaint = Paint()..color = armGold;
      canvas.drawOval(Rect.fromCenter(center: const Offset(127, 152), width: 18, height: 12), armGoldPaint);
    }

    // 6. Coin handoff effect
    if (pose == TwinsPose.handoff) {
      _drawCoinHandoff(canvas);
    }

    // 7. Coin juggle loop
    if (pose == TwinsPose.coinJuggle) {
      _drawCoinJuggle(canvas, leftX, rightX);
    }

    // 8. Floating Heart overhead (cx: 120, cy: 84)
    _drawHeart(canvas);

    canvas.restore(); // Bob root
    canvas.restore(); // Scale root
  }

  void _drawTwin({
    required Canvas canvas,
    required Offset center,
    required double rotation,
    required bool isGold,
    required double leftEyeScale,
    required double rightEyeScale,
    required Color armColor,
    required double armSide,
    required double squishX,
    required double squishY,
    required bool isCelebrating,
  }) {
    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.rotate(rotation);
    canvas.scale(squishX, squishY);

    // Main Card Body (w: 84, h: 62, rx: 13)
    final bodyRect = RRect.fromRectAndRadius(
      Rect.fromCenter(center: Offset.zero, width: 84, height: 62),
      const Radius.circular(13),
    );

    if (isGold) {
      final goldShader = const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [Color(0xFFF6DFA4), Color(0xFFCFA44E), Color(0xFF9C7430)],
        stops: [0.0, 0.5, 1.0],
      ).createShader(Rect.fromCenter(center: Offset.zero, width: 84, height: 62));
      canvas.drawRRect(bodyRect, Paint()..shader = goldShader);
    } else {
      canvas.drawRRect(bodyRect, Paint()..color = ivory);
    }

    // Inner decorative ink outline (w: 70, h: 48, rx: 8)
    final innerRect = RRect.fromRectAndRadius(
      Rect.fromCenter(center: Offset.zero, width: 70, height: 48),
      const Radius.circular(8),
    );
    canvas.drawRRect(
      innerRect,
      Paint()
        ..color = ink.withValues(alpha: isGold ? 0.25 : 0.18)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.0,
    );

    // Anime Eyes — use happy crescents when celebrating
    if (isCelebrating) {
      _drawHappyCrescentEye(canvas, const Offset(-16, -4));
      _drawHappyCrescentEye(canvas, const Offset(16, -4));
    } else {
      _drawTwinEye(canvas, const Offset(-16, -4), leftEyeScale);
      _drawTwinEye(canvas, const Offset(16, -4), rightEyeScale);
    }

    // Rosy Blush Cheeks with optional pulse
    final blushColor = Color.fromRGBO(242, 156, 148, blushPulse);
    canvas.drawOval(Rect.fromCenter(center: const Offset(-27, 9), width: 12, height: 8), Paint()..color = blushColor);
    canvas.drawOval(Rect.fromCenter(center: const Offset(27, 9), width: 12, height: 8), Paint()..color = blushColor);

    // Cute Smile — wider and beamier when celebrating
    if (isCelebrating) {
      final mouthPath = Path()
        ..moveTo(-8, 8)
        ..quadraticBezierTo(0, 19, 8, 8)
        ..close();
      canvas.drawPath(mouthPath, Paint()..color = ink);
      canvas.save();
      canvas.clipPath(mouthPath);
      canvas.drawOval(Rect.fromCenter(center: const Offset(0, 14), width: 7, height: 4), Paint()..color = const Color(0xFFF29C94));
      canvas.restore();
    } else {
      final mouthPath = Path()
        ..moveTo(-6, 8)
        ..quadraticBezierTo(0, 16, 6, 8)
        ..close();
      canvas.drawPath(mouthPath, Paint()..color = ink);
      canvas.save();
      canvas.clipPath(mouthPath);
      canvas.drawOval(Rect.fromCenter(center: const Offset(0, 12), width: 6, height: 3.6), Paint()..color = const Color(0xFFF29C94));
      canvas.restore();
    }

    // Side arm — for coinJuggle, inner arms reach toward center
    if (pose == TwinsPose.coinJuggle) {
      final innerArmAngle = armSide > 0
          ? (-15.0 - 10.0 * gestureT) * math.pi / 180
          : (15.0 + 10.0 * gestureT) * math.pi / 180;
      canvas.save();
      canvas.translate(armSide * 44, 12);
      canvas.rotate(innerArmAngle);
      canvas.drawOval(Rect.fromCenter(center: Offset.zero, width: 20, height: 14), Paint()..color = armColor);
      canvas.restore();
    } else if (pose == TwinsPose.party) {
      // Party: arms wave with alternation
      final armAngle = armSide > 0
          ? (-30.0 - 20.0 * math.sin(gestureT * math.pi * 2)) * math.pi / 180
          : (30.0 + 20.0 * math.sin(gestureT * math.pi * 2)) * math.pi / 180;
      canvas.save();
      canvas.translate(armSide * 44, 8);
      canvas.rotate(armAngle);
      canvas.drawOval(Rect.fromCenter(center: Offset.zero, width: 20, height: 14), Paint()..color = armColor);
      canvas.restore();
    } else {
      canvas.drawOval(Rect.fromCenter(center: Offset(armSide * 44, 12), width: 20, height: 14), Paint()..color = armColor);
    }

    canvas.restore();
  }

  void _drawTwinEye(Canvas canvas, Offset center, double scaleY) {
    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.scale(1.0, scaleY);

    // Pupil
    canvas.drawOval(Rect.fromCenter(center: Offset.zero, width: 17, height: 18.8), Paint()..color = ink);

    if (scaleY > 0.3) {
      // Top-left highlight
      canvas.drawCircle(const Offset(-2.4, -3.0), 2.9, Paint()..color = Colors.white);
      // Bottom-right highlight
      canvas.drawCircle(const Offset(2.7, 2.5), 1.4, Paint()..color = Colors.white);
    }
    canvas.restore();
  }

  /// Draw happy squinted crescent eyes (^‿^) for celebrating poses
  void _drawHappyCrescentEye(Canvas canvas, Offset center) {
    canvas.save();
    canvas.translate(center.dx, center.dy);

    // Curved happy arc
    final crescentPath = Path()
      ..moveTo(-7, 0)
      ..quadraticBezierTo(0, -6, 7, 0);
    canvas.drawPath(
      crescentPath,
      Paint()
        ..color = ink
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3.5
        ..strokeCap = StrokeCap.round,
    );

    // Tiny sparkle highlight above the crescent
    canvas.drawCircle(const Offset(0, -5), 1.6, Paint()..color = Colors.white);
    canvas.restore();
  }

  void _drawHeart(Canvas canvas) {
    final double yOffset = -14.0 * math.sin(heartT * math.pi);
    final double heartScale = 0.9 + 0.2 * math.sin(heartT * math.pi);
    // Gentle horizontal sway
    final double xSway = math.sin(heartT * math.pi * 2) * 6.0;

    canvas.save();
    canvas.translate(120 + xSway, 84 + yOffset);
    canvas.scale(heartScale, heartScale);

    final heartPath = Path()
      ..moveTo(0, 12)
      ..cubicTo(-14, -4, -22, -14, -12, -22)
      ..cubicTo(-4, -28, 0, -18, 0, -14)
      ..cubicTo(0, -18, 4, -28, 12, -22)
      ..cubicTo(22, -14, 14, -4, 0, 12)
      ..close();

    // Animated color pulse between gold and warm pink
    final double colorPulse = math.sin(heartT * math.pi * 2) * 0.5 + 0.5;
    final heartColor1 = Color.lerp(const Color(0xFFF6DFA4), const Color(0xFFF29C94), colorPulse)!;
    final heartColor2 = Color.lerp(const Color(0xFFCFA44E), const Color(0xFFE87777), colorPulse)!;

    final heartShader = LinearGradient(
      colors: [heartColor1, heartColor2],
    ).createShader(const Rect.fromLTWH(-15, -25, 30, 40));

    canvas.drawPath(heartPath, Paint()..shader = heartShader);

    // Warm glow
    canvas.drawPath(
      heartPath,
      Paint()
        ..color = const Color(0x66F6DFA4)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6.0),
    );

    canvas.restore();
  }

  void _drawCoinHandoff(Canvas canvas) {
    // Parabolic arc between left twin (x: 88) and right twin (x: 152)
    final double coinX = 88.0 + (gestureT * 64.0);
    final double coinY = 135.0 - (math.sin(gestureT * math.pi) * 28.0);

    canvas.save();
    canvas.translate(coinX, coinY);

    // Shiny gold coin
    final coinPaint = Paint()
      ..shader = const LinearGradient(
        colors: [Color(0xFFF6DFA4), Color(0xFFCFA44E), Color(0xFF9C7430)],
      ).createShader(const Rect.fromLTWH(-11, -11, 22, 22));

    canvas.drawCircle(Offset.zero, 11, coinPaint);
    canvas.drawCircle(
      Offset.zero,
      7,
      Paint()
        ..color = const Color(0xFFF6DFA4)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.0,
    );
    canvas.restore();
  }

  /// Draw a coin juggling between the twins in a continuous parabolic loop
  void _drawCoinJuggle(Canvas canvas, double leftTwinX, double rightTwinX) {
    // Main coin on parabolic arc
    final double handLeftX = leftTwinX + 30;
    final double handRightX = rightTwinX - 30;
    final double coinX = handLeftX + (gestureT * (handRightX - handLeftX));
    final double coinY = 128.0 - (math.sin(gestureT * math.pi) * 35.0);

    // Gold trail: 2-3 smaller fading circles behind the coin
    for (int i = 2; i >= 0; i--) {
      final double trailT = (gestureT - i * 0.06).clamp(0.0, 1.0);
      final double trailX = handLeftX + (trailT * (handRightX - handLeftX));
      final double trailY = 128.0 - (math.sin(trailT * math.pi) * 35.0);
      final double trailOpacity = (0.25 - i * 0.08).clamp(0.0, 1.0);
      final double trailRadius = 9.0 - i * 2.0;
      canvas.drawCircle(
        Offset(trailX, trailY),
        trailRadius,
        Paint()..color = const Color(0xFFF6DFA4).withValues(alpha: trailOpacity),
      );
    }

    // Main coin with rotation
    canvas.save();
    canvas.translate(coinX, coinY);
    canvas.rotate(gestureT * math.pi * 2);

    final coinPaint = Paint()
      ..shader = const RadialGradient(
        colors: [Color(0xFFF6DFA4), Color(0xFFCFA44E), Color(0xFF9C7430)],
        stops: [0.0, 0.6, 1.0],
      ).createShader(const Rect.fromLTWH(-9, -9, 18, 18));

    canvas.drawCircle(Offset.zero, 9, coinPaint);
    canvas.drawCircle(
      Offset.zero,
      5.5,
      Paint()
        ..color = const Color(0xFFF6DFA4)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5,
    );

    // Dollar sign on coin
    final dollarPaint = Paint()
      ..color = const Color(0xFF9C7430)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2
      ..strokeCap = StrokeCap.round;
    final dollarPath = Path()
      ..moveTo(0, -3.5)
      ..lineTo(0, 3.5);
    canvas.drawPath(dollarPath, dollarPaint);
    final sPath = Path()
      ..moveTo(2, -2)
      ..quadraticBezierTo(-3, -2, -2, 0)
      ..quadraticBezierTo(-1, 2, 2, 2);
    canvas.drawPath(sPath, dollarPaint);

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _TwinsPainter oldDelegate) {
    return oldDelegate.pose != pose ||
        oldDelegate.bobOffset != bobOffset ||
        oldDelegate.bobT != bobT ||
        oldDelegate.leftEyeScale != leftEyeScale ||
        oldDelegate.rightEyeScale != rightEyeScale ||
        oldDelegate.leftWinkScale != leftWinkScale ||
        oldDelegate.gestureT != gestureT ||
        oldDelegate.heartT != heartT ||
        oldDelegate.swayT != swayT ||
        oldDelegate.blushPulse != blushPulse;
  }
}
