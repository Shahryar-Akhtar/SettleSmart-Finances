import 'dart:math';
import 'package:flutter/material.dart';
import '../../domain/models/mascot_enums.dart';
import '../../domain/models/mascot_outfit.dart';

class NoteyVectorPainter extends CustomPainter {
  final MascotMood mood;
  final EyeVariant eyeVariant;
  final MouthVariant mouthVariant;
  final MascotOutfit outfit;
  final double blinkProgress; // 0.0 (open) to 1.0 (closed)
  final double bobOffset; // -6 to 0
  final double shadowScale; // 0.6 to 1.0
  final double leftArmAngle; // in radians
  final double rightArmAngle; // in radians
  final double leftFootY;
  final double rightFootY;
  final double leftFootAngle;
  final double rightFootAngle;
  final double blushScale; // 1.0 to 1.7
  final double sweatOffset; // 0 to 14
  final double eyeLookOffset; // -6 to +6 (for looking around)
  final double headStarTwinkle; // scale/rotation
  final double dizzySpinAngle; // for spinning dizzy eyes
  final double hugArmProgress; // 0.0 to 1.0 (Design 1 hug arms)

  NoteyVectorPainter({
    required this.mood,
    required this.eyeVariant,
    required this.mouthVariant,
    required this.outfit,
    this.blinkProgress = 0.0,
    this.bobOffset = 0.0,
    this.shadowScale = 1.0,
    this.leftArmAngle = 0.0,
    this.rightArmAngle = 0.0,
    this.leftFootY = 0.0,
    this.rightFootY = 0.0,
    this.leftFootAngle = 0.0,
    this.rightFootAngle = 0.0,
    this.blushScale = 1.0,
    this.sweatOffset = 0.0,
    this.eyeLookOffset = 0.0,
    this.headStarTwinkle = 1.0,
    this.dizzySpinAngle = 0.0,
    this.hugArmProgress = 0.0,
  });

  static const Color inkDark = Color(0xFF0B2A24);
  static const Color creamNote = Color(0xFFF5EFE0);
  static const Color darkTeal = Color(0xFF0F3B33);
  static const Color pinkCheek = Color(0xFFF29C94);
  static const Color leftArmColor = Color(0xFFE9E1CD);
  static const Color rightArmColor = Color(0xFFB98A35);

  static const LinearGradient gGold = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFFFFF1BD), Color(0xFFE9BE5B), Color(0xFF9C7430)],
    stops: [0.0, 0.45, 1.0],
  );

  static const LinearGradient gGoldD = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [Color(0xFFE9BE5B), Color(0xFFA57C2C)],
  );

  static const LinearGradient gRed = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFFF0566B), Color(0xFFB02A42)],
  );

  LinearGradient get goldGradient => const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [Color(0xFFF6DFA4), Color(0xFFCFA44E), Color(0xFF9C7430)],
      );

  Path _starPath(double cx, double cy, double R, double r) {
    final path = Path();
    for (int i = 0; i < 10; i++) {
      final a = -pi / 2 + i * pi / 5;
      final rad = i.isOdd ? r : R;
      final x = cx + cos(a) * rad;
      final y = cy + sin(a) * rad;
      if (i == 0) {
        path.moveTo(x, y);
      } else {
        path.lineTo(x, y);
      }
    }
    path.close();
    return path;
  }

  void _drawFlower(Canvas canvas, double x, double y, Color petalColor) {
    final petalPaint = Paint()..color = petalColor..style = PaintingStyle.fill;
    for (int i = 0; i < 5; i++) {
      final a = i * 72.0 * pi / 180.0;
      final px = x + cos(a) * 6.0;
      final py = y + sin(a) * 6.0;
      canvas.drawCircle(Offset(px, py), 4.6, petalPaint);
    }
    canvas.drawCircle(Offset(x, y), 3.4, Paint()..color = const Color(0xFFF6C84E)..style = PaintingStyle.fill);
  }

  void _drawDashedPath(Canvas canvas, Path path, Paint paint, double dashLength, double spaceLength) {
    for (final metric in path.computeMetrics()) {
      double distance = 0.0;
      while (distance < metric.length) {
        final nextDistance = min(distance + dashLength, metric.length);
        final extract = metric.extractPath(distance, nextDistance);
        canvas.drawPath(extract, paint);
        distance += dashLength + spaceLength;
      }
    }
  }

  @override
  void paint(Canvas canvas, Size size) {
    // Canvas coordinate system based on 240x270 viewBox from Notey Playground.html
    final scale = min(size.width / 240.0, size.height / 270.0);
    canvas.save();
    canvas.translate((size.width - 240.0 * scale) / 2, (size.height - 270.0 * scale) / 2);
    canvas.scale(scale, scale);

    // Global offset Y of 30 as in the SVG
    canvas.translate(0, 30);

    // 1. Draw Drop Shadow under Notey
    _drawShadow(canvas);

    // Apply bobbing to the whole character rig
    canvas.save();
    canvas.translate(0, bobOffset);

    // Daytime energetic glowing aura
    if (mood != MascotMood.sleepy) {
      _drawDaytimeGlow(canvas);
    }

    // Back Outfit Layer (Hero Cape, Angel Wings, Explorer Backpack, Hoodie)
    _drawOutfitBack(canvas, outfit.outfit);

    // 2. Draw Feet
    _drawFeet(canvas);

    // 3. Draw Banknote Body (Half cream ivory, Half luxury gold)
    _drawBody(canvas);

    // 4. Draw Arms
    _drawArms(canvas);

    // 5. Draw Front Outfit Layer (Tuxedo, Vest, Scarf, Apron, Bow Tie, Silk Tie, Chain, Life Jacket, etc.)
    _drawOutfitFront(canvas, outfit.outfit);

    // Legacy extra accessories if equipped
    if (outfit.extra == ExtraAccessory.national) {
      _drawScarf(canvas);
    } else if (outfit.extra == ExtraAccessory.winterScarf && outfit.outfit == BodyOutfit.none) {
      _drawWinterScarf(canvas);
    }

    // 6. Draw Eyes (with look around translation)
    canvas.save();
    canvas.translate(eyeLookOffset, 0);
    _drawEyes(canvas);
    canvas.restore();

    // 7. Draw Brows (if worried)
    if (mood == MascotMood.worried) {
      _drawBrows(canvas);
    }

    // 8. Draw Cheeks
    _drawCheeks(canvas);

    // 9. Draw Mouth
    _drawMouth(canvas);

    // 10. Draw Sweat Drop (if worried)
    if (mood == MascotMood.worried) {
      _drawSweat(canvas);
    }

    // 11. Draw Face Accessories (All 13 face accessories)
    _drawFaceAccessories(canvas, outfit.face);

    // 12. Draw Headwear (All 13 hats)
    final effectiveHead = outfit.head;
    _drawHeadwear(canvas, effectiveHead);

    // 13. Draw Head Sparkle Star (Twinkling)
    if (effectiveHead == HeadAccessory.none) {
      _drawHeadStar(canvas, 48.0);
    }

    // 14. If sleepy demeanor at night, draw floating Zzz's
    if (mood == MascotMood.sleepy) {
      _drawZzz(canvas);
    }

    canvas.restore(); // end bob
    canvas.restore(); // end root transform
  }

  void _drawDaytimeGlow(Canvas canvas) {
    final glowPaint = Paint()
      ..color = const Color(0xFFF6DFA4).withValues(alpha: 0.28)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 16);
    final glowRect = RRect.fromRectAndRadius(
      const Rect.fromLTWH(46, 70, 148, 112),
      const Radius.circular(24),
    );
    canvas.drawRRect(glowRect, glowPaint);

    final innerGlowPaint = Paint()
      ..color = const Color(0xFFFBEBC7).withValues(alpha: 0.18)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8);
    canvas.drawRRect(glowRect, innerGlowPaint);
  }

  void _drawShadow(Canvas canvas) {
    final paint = Paint()
      ..color = Colors.black.withValues(alpha: 0.28 * shadowScale)
      ..style = PaintingStyle.fill;
    canvas.drawOval(
      Rect.fromCenter(center: const Offset(120, 204), width: 100 * shadowScale, height: 14 * shadowScale),
      paint,
    );
  }

  void _drawBody(Canvas canvas) {
    // Left half: Cream Banknote
    final leftPath = Path()
      ..moveTo(69, 76)
      ..lineTo(119, 76)
      ..lineTo(119, 176)
      ..lineTo(69, 176)
      ..arcToPoint(const Offset(52, 159), radius: const Radius.circular(17), clockwise: true)
      ..lineTo(52, 93)
      ..arcToPoint(const Offset(69, 76), radius: const Radius.circular(17), clockwise: true)
      ..close();

    final leftPaint = Paint()
      ..color = creamNote
      ..style = PaintingStyle.fill;
    canvas.drawPath(leftPath, leftPaint);

    // Right half: Gold Gradient Banknote
    final rightPath = Path()
      ..moveTo(121, 76)
      ..lineTo(171, 76)
      ..arcToPoint(const Offset(188, 93), radius: const Radius.circular(17), clockwise: true)
      ..lineTo(188, 159)
      ..arcToPoint(const Offset(171, 176), radius: const Radius.circular(17), clockwise: true)
      ..lineTo(121, 176)
      ..close();

    final rightPaint = Paint()
      ..shader = goldGradient.createShader(const Rect.fromLTWH(121, 76, 67, 100))
      ..style = PaintingStyle.fill;
    canvas.drawPath(rightPath, rightPaint);

    // Inner banknote decorative border
    final innerRect = RRect.fromRectAndRadius(
      const Rect.fromLTWH(60, 84, 120, 84),
      const Radius.circular(9),
    );
    final borderPaint = Paint()
      ..color = inkDark.withValues(alpha: 0.18)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.5;
    canvas.drawRRect(innerRect, borderPaint);
  }

  void _drawFeet(Canvas canvas) {
    final footPaint = Paint()
      ..color = darkTeal
      ..style = PaintingStyle.fill;

    // Left Foot
    canvas.save();
    canvas.translate(100, 182 + leftFootY);
    if (leftFootAngle != 0) canvas.rotate(leftFootAngle);
    canvas.drawOval(Rect.fromCenter(center: Offset.zero, width: 28, height: 16), footPaint);
    canvas.restore();

    // Right Foot
    canvas.save();
    canvas.translate(140, 182 + rightFootY);
    if (rightFootAngle != 0) canvas.rotate(rightFootAngle);
    canvas.drawOval(Rect.fromCenter(center: Offset.zero, width: 28, height: 16), footPaint);
    canvas.restore();
  }

  void _drawArms(Canvas canvas) {
    if (hugArmProgress < 0.6) {
      final armOpacity = (1.0 - (hugArmProgress / 0.6)).clamp(0.0, 1.0);
      // Left Arm (pivot at 56, 118)
      canvas.save();
      canvas.translate(56, 118);
      canvas.rotate((14.0 * pi / 180.0) + leftArmAngle);
      final armLPaint = Paint()
        ..color = leftArmColor.withValues(alpha: armOpacity)
        ..style = PaintingStyle.fill;
      canvas.drawOval(const Rect.fromLTWH(-17, 0, 18, 26), armLPaint);
      canvas.restore();

      // Right Arm (pivot at 184, 118)
      canvas.save();
      canvas.translate(184, 118);
      canvas.rotate((-14.0 * pi / 180.0) + rightArmAngle);
      final armRPaint = Paint()
        ..color = rightArmColor.withValues(alpha: armOpacity)
        ..style = PaintingStyle.fill;
      canvas.drawOval(const Rect.fromLTWH(-1, 0, 18, 26), armRPaint);

      // If Ramadan lantern or Halloween pumpkin equipped, draw attached to right arm hand
      if (outfit.extra == ExtraAccessory.ramadan) {
        _drawLantern(canvas);
      } else if (outfit.extra == ExtraAccessory.pumpkin) {
        _drawPumpkin(canvas);
      }

      canvas.restore();
    }

    // Wrap-around hug arms (Design 1: Leap & Squeeze)
    if (hugArmProgress > 0.0) {
      final p = hugArmProgress.clamp(0.0, 1.0);

      // Left Hug Arm path: M 64, 139 C 30, 161, 36, 215, 102, 217
      final leftPath = Path()
        ..moveTo(64, 139)
        ..cubicTo(30, 161, 36, 215, 102, 217);

      // Right Hug Arm path: M 176, 139 C 210, 161, 204, 215, 138, 217
      final rightPath = Path()
        ..moveTo(176, 139)
        ..cubicTo(210, 161, 204, 215, 138, 217);

      final outlinePaint = Paint()
        ..color = const Color(0xFF0B2A24).withValues(alpha: 0.35)
        ..strokeWidth = 22.0
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round;

      final leftFillPaint = Paint()
        ..color = const Color(0xFFF1E9D4)
        ..strokeWidth = 17.0
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round;

      final rightFillPaint = Paint()
        ..color = const Color(0xFFB88A2C)
        ..strokeWidth = 17.0
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round;

      for (final metric in leftPath.computeMetrics()) {
        final extracted = metric.extractPath(0, metric.length * p);
        canvas.drawPath(extracted, outlinePaint);
        canvas.drawPath(extracted, leftFillPaint);
      }

      for (final metric in rightPath.computeMetrics()) {
        final extracted = metric.extractPath(0, metric.length * p);
        canvas.drawPath(extracted, outlinePaint);
        canvas.drawPath(extracted, rightFillPaint);
      }
    }
  }

  void _drawLantern(Canvas canvas) {
    // Hanging cord
    final cordPaint = Paint()
      ..color = const Color(0xFF9C7430)
      ..strokeWidth = 2.0
      ..style = PaintingStyle.stroke;
    canvas.drawLine(const Offset(8, 20), const Offset(8, 28), cordPaint);

    // Lantern Cap
    final capPath = Path()
      ..moveTo(1, 32)
      ..lineTo(8, 25)
      ..lineTo(15, 32)
      ..close();
    final capPaint = Paint()
      ..color = const Color(0xFF9C7430)
      ..style = PaintingStyle.fill;
    canvas.drawPath(capPath, capPaint);

    // Lantern Body
    final bodyPaint = Paint()
      ..color = const Color(0xFFCFA44E)
      ..style = PaintingStyle.fill;
    final lBody = Path()
      ..moveTo(-1, 32)
      ..lineTo(17, 32)
      ..lineTo(20, 58)
      ..quadraticBezierTo(8, 64, -4, 58)
      ..close();
    canvas.drawPath(lBody, bodyPaint);

    // Glowing interior window
    final glowPaint = Paint()
      ..color = const Color(0xFFFFE9A8)
      ..style = PaintingStyle.fill;
    canvas.drawRRect(
      RRect.fromRectAndRadius(const Rect.fromLTWH(1, 36, 14, 18), const Radius.circular(4)),
      glowPaint,
    );

    // Center brass divider
    final divPaint = Paint()
      ..color = const Color(0xFFCFA44E)
      ..strokeWidth = 1.5;
    canvas.drawLine(const Offset(8, 36), const Offset(8, 54), divPaint);
  }

  void _drawPumpkin(Canvas canvas) {
    // Hanging cord
    final cordPaint = Paint()
      ..color = const Color(0xFF78350F)
      ..strokeWidth = 2.0;
    canvas.drawLine(const Offset(8, 20), const Offset(8, 27), cordPaint);

    // Pumpkin body
    canvas.drawOval(
      const Rect.fromLTWH(-3, 27, 22, 18),
      Paint()..color = const Color(0xFFEA580C), // Orange
    );
    // Green stem
    canvas.drawRect(
      const Rect.fromLTWH(6.5, 24, 3, 4),
      Paint()..color = const Color(0xFF15803D),
    );
    // Jack-o'-lantern face
    final facePaint = Paint()..color = const Color(0xFF431407);
    canvas.drawCircle(const Offset(3, 34), 1.5, facePaint);
    canvas.drawCircle(const Offset(13, 34), 1.5, facePaint);
    canvas.drawLine(const Offset(4, 39), const Offset(12, 39), facePaint..strokeWidth = 1.5);
  }

  void _drawScarf(Canvas canvas) {
    final palette = outfit.scarfPalette;
    final pPaint = Paint()
      ..color = palette.primary
      ..style = PaintingStyle.fill;
    final sPaint = Paint()
      ..color = palette.stripe
      ..style = PaintingStyle.fill;

    // Main horizontal wrap
    canvas.drawRRect(
      RRect.fromRectAndRadius(const Rect.fromLTWH(54, 161, 132, 13), const Radius.circular(6.5)),
      pPaint,
    );
    canvas.drawRect(const Rect.fromLTWH(54, 166, 132, 3), sPaint);

    // Dangling scarf ends
    final dropPath = Path()
      ..moveTo(150, 171)
      ..lineTo(168, 171)
      ..lineTo(172, 197)
      ..lineTo(152, 193)
      ..close();
    canvas.drawPath(dropPath, pPaint);

    final dropStripe = Path()
      ..moveTo(151, 185)
      ..lineTo(171, 189)
      ..lineTo(172, 193)
      ..lineTo(152, 189)
      ..close();
    canvas.drawPath(dropStripe, sPaint);
  }

  void _drawWinterScarf(Canvas canvas) {
    final scarfPaint = Paint()
      ..color = const Color(0xFFDC2626) // Festive Christmas Red
      ..style = PaintingStyle.fill;
    final stripePaint = Paint()
      ..color = Colors.white
      ..strokeWidth = 3.5;

    // Main neck wrap
    canvas.drawRRect(
      RRect.fromRectAndRadius(const Rect.fromLTWH(54, 160, 132, 15), const Radius.circular(7.5)),
      scarfPaint,
    );
    // White snowy stripes
    canvas.drawLine(const Offset(84, 161), const Offset(84, 174), stripePaint);
    canvas.drawLine(const Offset(110, 161), const Offset(110, 174), stripePaint);
    canvas.drawLine(const Offset(136, 161), const Offset(136, 174), stripePaint);

    // Hanging tail on right side
    final tailPath = Path()
      ..moveTo(148, 171)
      ..lineTo(168, 171)
      ..lineTo(172, 198)
      ..lineTo(152, 198)
      ..close();
    canvas.drawPath(tailPath, scarfPaint);
    // Tail stripe
    canvas.drawLine(const Offset(153, 184), const Offset(171, 184), stripePaint);
    canvas.drawLine(const Offset(153, 190), const Offset(171, 190), stripePaint);
  }

  void _drawEyes(Canvas canvas) {
    _drawSingleEye(canvas, const Offset(94, 117), isRight: false);
    _drawSingleEye(canvas, const Offset(146, 117), isRight: true);
  }

  void _drawSingleEye(Canvas canvas, Offset center, {required bool isRight}) {
    canvas.save();
    canvas.translate(center.dx, center.dy);

    switch (eyeVariant) {
      case EyeVariant.normal:
        // Blinking scaleY
        final blinkScale = (1.0 - blinkProgress).clamp(0.08, 1.0);
        canvas.scale(1.0, blinkScale);

        final eyePaint = Paint()
          ..color = inkDark
          ..style = PaintingStyle.fill;
        canvas.drawOval(Rect.fromCenter(center: Offset.zero, width: 28, height: 30.8), eyePaint);

        // Specular reflections
        final dotPaint = Paint()..color = Colors.white;
        canvas.drawCircle(const Offset(-3.9, -4.9), 4.8, dotPaint);
        canvas.drawCircle(const Offset(4.5, 4.2), 2.2, dotPaint);
        break;

      case EyeVariant.happy:
        final path = Path()
          ..moveTo(-12, 5)
          ..quadraticBezierTo(0, -12, 12, 5);
        final strokePaint = Paint()
          ..color = inkDark
          ..strokeWidth = 4.5
          ..style = PaintingStyle.stroke
          ..strokeCap = StrokeCap.round;
        canvas.drawPath(path, strokePaint);
        break;

      case EyeVariant.closed:
        final path = Path()
          ..moveTo(-12, 1)
          ..quadraticBezierTo(0, 9, 12, 1);
        final strokePaint = Paint()
          ..color = inkDark
          ..strokeWidth = 4.5
          ..style = PaintingStyle.stroke
          ..strokeCap = StrokeCap.round;
        canvas.drawPath(path, strokePaint);
        break;

      case EyeVariant.sleepy:
        final path = Path()
          ..moveTo(-14, -2)
          ..quadraticBezierTo(0, -5, 14, -2)
          ..arcToPoint(const Offset(-14, -2), radius: const Radius.circular(14), clockwise: true)
          ..close();
        final eyePaint = Paint()
          ..color = inkDark
          ..style = PaintingStyle.fill;
        canvas.drawPath(path, eyePaint);
        canvas.drawCircle(const Offset(-4, 3), 2.4, Paint()..color = Colors.white);
        break;

      case EyeVariant.dizzy:
        canvas.save();
        canvas.rotate(dizzySpinAngle);
        final dizzyPath = Path()
          ..addArc(Rect.fromCircle(center: const Offset(2, 0), radius: 2), 0, pi)
          ..addArc(Rect.fromCircle(center: const Offset(-2.5, 0), radius: 5), pi, pi)
          ..addArc(Rect.fromCircle(center: const Offset(3.5, 0), radius: 8), 0, pi)
          ..addArc(Rect.fromCircle(center: const Offset(-4.5, 0), radius: 11), pi, pi);
        final dizzyPaint = Paint()
          ..color = inkDark
          ..strokeWidth = 3.0
          ..style = PaintingStyle.stroke
          ..strokeCap = StrokeCap.round;
        canvas.drawPath(dizzyPath, dizzyPaint);
        canvas.restore();
        break;

      case EyeVariant.heart:
        final heartPath = Path()
          ..moveTo(0, -6)
          ..cubicTo(-5, -13, -15, -7, -10, 0)
          ..lineTo(0, 9)
          ..lineTo(10, 0)
          ..cubicTo(15, -7, 5, -13, 0, -6)
          ..close();
        final heartPaint = Paint()
          ..color = const Color(0xFFE86F7B)
          ..style = PaintingStyle.fill;
        canvas.drawPath(heartPath, heartPaint);
        canvas.drawCircle(const Offset(-5, -2), 2.0, Paint()..color = Colors.white.withValues(alpha: 0.8));
        break;
    }

    canvas.restore();
  }

  void _drawBrows(Canvas canvas) {
    final browPaint = Paint()
      ..color = inkDark
      ..strokeWidth = 3.5
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;

    final leftBrow = Path()
      ..moveTo(78, 103)
      ..quadraticBezierTo(92, 101, 108, 93);
    canvas.drawPath(leftBrow, browPaint);

    final rightBrow = Path()
      ..moveTo(132, 93)
      ..quadraticBezierTo(148, 101, 162, 103);
    canvas.drawPath(rightBrow, browPaint);
  }

  void _drawCheeks(Canvas canvas) {
    final cheekPaint = Paint()
      ..color = pinkCheek.withValues(alpha: 0.7)
      ..style = PaintingStyle.fill;

    // Left cheek
    canvas.save();
    canvas.translate(76, 141);
    canvas.scale(blushScale, blushScale);
    canvas.drawOval(Rect.fromCenter(center: Offset.zero, width: 16, height: 10), cheekPaint);
    canvas.restore();

    // Right cheek
    canvas.save();
    canvas.translate(164, 141);
    canvas.scale(blushScale, blushScale);
    canvas.drawOval(Rect.fromCenter(center: Offset.zero, width: 16, height: 10), cheekPaint);
    canvas.restore();
  }

  void _drawMouth(Canvas canvas) {
    canvas.save();
    canvas.translate(120, 138);

    final mouthPaint = Paint()
      ..color = inkDark
      ..style = PaintingStyle.fill;

    final strokePaint = Paint()
      ..color = inkDark
      ..strokeWidth = 3.0
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;

    final tonguePaint = Paint()
      ..color = pinkCheek
      ..style = PaintingStyle.fill;

    switch (mouthVariant) {
      case MouthVariant.smile:
        final path = Path()
          ..moveTo(-9, 0)
          ..quadraticBezierTo(0, 14, 9, 0)
          ..close();
        canvas.drawPath(path, mouthPaint);
        canvas.drawOval(Rect.fromCenter(center: const Offset(0, 6.4), width: 9, height: 5.6), tonguePaint);
        break;

      case MouthVariant.big:
        final path = Path()
          ..moveTo(-13, -2)
          ..quadraticBezierTo(0, 24, 13, -2)
          ..close();
        canvas.drawPath(path, mouthPaint);
        canvas.drawOval(Rect.fromCenter(center: const Offset(0, 10), width: 13, height: 8), tonguePaint);
        break;

      case MouthVariant.o:
        canvas.drawOval(Rect.fromCenter(center: const Offset(0, 4), width: 13, height: 17), mouthPaint);
        canvas.drawOval(Rect.fromCenter(center: const Offset(0, 8), width: 8, height: 5.2), tonguePaint);
        break;

      case MouthVariant.chomp:
        canvas.drawOval(Rect.fromCenter(center: const Offset(0, 5), width: 30, height: 22), mouthPaint);
        canvas.drawOval(Rect.fromCenter(center: const Offset(0, 11), width: 16, height: 8), tonguePaint);
        break;

      case MouthVariant.worry:
        final path = Path()
          ..moveTo(-8, 8)
          ..quadraticBezierTo(0, -1, 8, 8);
        canvas.drawPath(path, strokePaint);
        break;

      case MouthVariant.flat:
        canvas.drawOval(Rect.fromCenter(center: const Offset(0, 3), width: 7, height: 5.6), mouthPaint);
        break;

      case MouthVariant.soft:
        final path = Path()
          ..moveTo(-8, 1)
          ..quadraticBezierTo(0, 10, 8, 1);
        canvas.drawPath(path, strokePaint..strokeWidth = 3.5);
        break;
    }

    canvas.restore();
  }

  void _drawSweat(Canvas canvas) {
    canvas.save();
    canvas.translate(168, 98 + sweatOffset);
    final path = Path()
      ..moveTo(0, 0)
      ..quadraticBezierTo(-7, 11, 0, 15)
      ..quadraticBezierTo(7, 11, 0, 0)
      ..close();
    final sweatPaint = Paint()
      ..color = const Color(0xFF8FD3F4)
      ..style = PaintingStyle.fill;
    final strokePaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.6)
      ..strokeWidth = 1.2
      ..style = PaintingStyle.stroke;
    canvas.drawPath(path, sweatPaint);
    canvas.drawPath(path, strokePaint);
    canvas.restore();
  }

  void _drawOutfitBack(Canvas canvas, BodyOutfit outfit) {
    if (outfit == BodyOutfit.none) return;

    canvas.save();
    canvas.translate(120, 126);

    switch (outfit) {
      case BodyOutfit.hood:
        // Hoodie back hood: M-76 46 V-18 Q-76 -66 -34 -68 Q0 -74 34 -68 Q76 -66 76 -18 V46Z
        final path = Path()
          ..moveTo(-76, 46)
          ..lineTo(-76, -18)
          ..quadraticBezierTo(-76, -66, -34, -68)
          ..quadraticBezierTo(0, -74, 34, -68)
          ..quadraticBezierTo(76, -66, 76, -18)
          ..lineTo(76, 46)
          ..close();
        canvas.drawPath(path, Paint()..color = const Color(0xFF144233)..style = PaintingStyle.fill);
        break;

      case BodyOutfit.cape:
        // Hero Cape back: M-62 -42 Q-98 -10 -94 66 L-74 56 L-58 72 L-40 58 L-24 74 L0 62 L24 74 L40 58 L58 72 L74 56 L94 66 Q98 -10 62 -42Z
        final capePath = Path()
          ..moveTo(-62, -42)
          ..quadraticBezierTo(-98, -10, -94, 66)
          ..lineTo(-74, 56)
          ..lineTo(-58, 72)
          ..lineTo(-40, 58)
          ..lineTo(-24, 74)
          ..lineTo(0, 62)
          ..lineTo(24, 74)
          ..lineTo(40, 58)
          ..lineTo(58, 72)
          ..lineTo(74, 56)
          ..lineTo(94, 66)
          ..quadraticBezierTo(98, -10, 62, -42)
          ..close();

        final capePaint = Paint()
          ..shader = gRed.createShader(const Rect.fromLTWH(-98, -42, 196, 116))
          ..style = PaintingStyle.fill;
        canvas.drawPath(capePath, capePaint);

        final capeStroke = Paint()
          ..color = const Color(0xFF8E1F33)
          ..strokeWidth = 2.0
          ..strokeJoin = StrokeJoin.round
          ..style = PaintingStyle.stroke;
        canvas.drawPath(capePath, capeStroke);

        // Gold trim at bottom edge
        final trimPath = Path()
          ..moveTo(-94, 66)
          ..lineTo(-74, 56)
          ..lineTo(-58, 72)
          ..lineTo(-40, 58)
          ..lineTo(-24, 74)
          ..lineTo(0, 62)
          ..lineTo(24, 74)
          ..lineTo(40, 58)
          ..lineTo(58, 72)
          ..lineTo(74, 56)
          ..lineTo(94, 66);
        final trimPaint = Paint()
          ..shader = gGold.createShader(const Rect.fromLTWH(-94, 56, 188, 18))
          ..strokeWidth = 3.0
          ..strokeJoin = StrokeJoin.round
          ..style = PaintingStyle.stroke;
        canvas.drawPath(trimPath, trimPaint);
        break;

      case BodyOutfit.pack:
        // Explorer Backpack body: rect x="28" y="-36" width="58" height="78" rx="16"
        final packRect = RRect.fromRectAndRadius(
          const Rect.fromLTWH(28, -36, 58, 78),
          const Radius.circular(16),
        );
        canvas.drawRRect(packRect, Paint()..color = const Color(0xFFC2874B)..style = PaintingStyle.fill);
        canvas.drawRRect(
          packRect,
          Paint()
            ..color = const Color(0xFF8C5A2A)
            ..strokeWidth = 2.0
            ..style = PaintingStyle.stroke,
        );

        // Outer pocket: rect x="40" y="6" width="34" height="26" rx="8"
        final pocketRect = RRect.fromRectAndRadius(
          const Rect.fromLTWH(40, 6, 34, 26),
          const Radius.circular(8),
        );
        canvas.drawRRect(pocketRect, Paint()..color = const Color(0xFFA97339)..style = PaintingStyle.fill);
        canvas.drawRRect(
          pocketRect,
          Paint()
            ..color = const Color(0xFF8C5A2A)
            ..strokeWidth = 2.0
            ..style = PaintingStyle.stroke,
        );

        // Handle loop: M42 -36 Q57 -50 72 -36
        final handlePath = Path()
          ..moveTo(42, -36)
          ..quadraticBezierTo(57, -50, 72, -36);
        canvas.drawPath(
          handlePath,
          Paint()
            ..color = const Color(0xFF8C5A2A)
            ..strokeWidth = 5.0
            ..strokeCap = StrokeCap.round
            ..style = PaintingStyle.stroke,
        );
        break;

      case BodyOutfit.wings:
        // Angel Wings
        void drawOneWing() {
          final topFeather = Path()
            ..moveTo(-62, -8)
            ..cubicTo(-94, -40, -120, -30, -114, -66)
            ..cubicTo(-102, -52, -94, -58, -88, -72)
            ..cubicTo(-84, -54, -76, -50, -68, -52)
            ..cubicTo(-70, -38, -64, -30, -58, -24)
            ..close();
          canvas.drawPath(topFeather, Paint()..color = Colors.white..style = PaintingStyle.fill);
          canvas.drawPath(
            topFeather,
            Paint()
              ..color = const Color(0xFFDDE6EA)
              ..strokeWidth = 2.0
              ..strokeJoin = StrokeJoin.round
              ..style = PaintingStyle.stroke,
          );

          final bottomFeather = Path()
            ..moveTo(-62, 4)
            ..cubicTo(-92, -8, -116, 6, -108, -22)
            ..cubicTo(-96, -12, -86, -16, -80, -26)
            ..cubicTo(-78, -12, -70, -8, -62, -8)
            ..close();
          canvas.drawPath(bottomFeather, Paint()..color = const Color(0xFFF4F8FA)..style = PaintingStyle.fill);
          canvas.drawPath(
            bottomFeather,
            Paint()
              ..color = const Color(0xFFDDE6EA)
              ..strokeWidth = 2.0
              ..strokeJoin = StrokeJoin.round
              ..style = PaintingStyle.stroke,
          );
        }

        drawOneWing();
        canvas.save();
        canvas.scale(-1, 1);
        drawOneWing();
        canvas.restore();
        break;

      default:
        break;
    }

    canvas.restore();
  }

  void _drawOutfitFront(Canvas canvas, BodyOutfit outfit) {
    if (outfit == BodyOutfit.none) return;

    canvas.save();
    canvas.translate(120, 126);

    switch (outfit) {
      case BodyOutfit.bow:
        // Gold Bow Tie: translate(0, 34)
        canvas.save();
        canvas.translate(0, 34);
        final leftWing = Path()..moveTo(0, 0)..lineTo(-26, -13)..lineTo(-26, 13)..close();
        final rightWing = Path()..moveTo(0, 0)..lineTo(26, -13)..lineTo(26, 13)..close();
        final goldShader = gGold.createShader(const Rect.fromLTWH(-26, -13, 52, 26));
        final wingPaint = Paint()..shader = goldShader..style = PaintingStyle.fill;
        final wingStroke = Paint()..color = const Color(0xFF8E6A2A)..strokeWidth = 1.8..strokeJoin = StrokeJoin.round..style = PaintingStyle.stroke;
        canvas.drawPath(leftWing, wingPaint);
        canvas.drawPath(leftWing, wingStroke);
        canvas.drawPath(rightWing, wingPaint);
        canvas.drawPath(rightWing, wingStroke);

        final knot = RRect.fromRectAndRadius(const Rect.fromLTWH(-6.5, -8, 13, 16), const Radius.circular(4));
        canvas.drawRRect(knot, Paint()..color = const Color(0xFFB88A2C)..style = PaintingStyle.fill);
        canvas.drawRRect(knot, Paint()..color = const Color(0xFF8E6A2A)..strokeWidth = 1.5..style = PaintingStyle.stroke);
        canvas.restore();
        break;

      case BodyOutfit.tie:
        // Silk Necktie:
        // Knot: M-7 22 H7 L5 33 H-5Z, fill #B02A42
        final knot = Path()..moveTo(-7, 22)..lineTo(7, 22)..lineTo(5, 33)..lineTo(-5, 33)..close();
        canvas.drawPath(knot, Paint()..color = const Color(0xFFB02A42)..style = PaintingStyle.fill);

        // Blade: M-5 33 H5 L9 46 L0 50 L-9 46Z, fill gRed
        final blade = Path()..moveTo(-5, 33)..lineTo(5, 33)..lineTo(9, 46)..lineTo(0, 50)..lineTo(-9, 46)..close();
        canvas.drawPath(blade, Paint()..shader = gRed.createShader(const Rect.fromLTWH(-9, 33, 18, 17))..style = PaintingStyle.fill);

        // Gold stripes: M-4 38 L4 36, M-6 44 L6 41
        final stripePaint = Paint()..shader = gGold.createShader(const Rect.fromLTWH(-6, 36, 12, 9))..strokeWidth = 2.4..strokeCap = StrokeCap.round..style = PaintingStyle.stroke;
        canvas.drawLine(const Offset(-4, 38), const Offset(4, 36), stripePaint);
        canvas.drawLine(const Offset(-6, 44), const Offset(6, 41), stripePaint);
        break;

      case BodyOutfit.tux:
        // Tuxedo:
        final leftJacket = Path()
          ..moveTo(-68, 26)
          ..lineTo(-16, 26)
          ..lineTo(0, 50)
          ..lineTo(-51, 50)
          ..arcToPoint(const Offset(-68, 33), radius: const Radius.circular(17), clockwise: true)
          ..close();
        canvas.drawPath(leftJacket, Paint()..color = const Color(0xFF14181B)..style = PaintingStyle.fill);

        final rightJacket = Path()
          ..moveTo(68, 26)
          ..lineTo(16, 26)
          ..lineTo(0, 50)
          ..lineTo(51, 50)
          ..arcToPoint(const Offset(68, 33), radius: const Radius.circular(17), clockwise: false)
          ..close();
        canvas.drawPath(rightJacket, Paint()..color = const Color(0xFF14181B)..style = PaintingStyle.fill);

        final shirt = Path()..moveTo(-16, 26)..lineTo(16, 26)..lineTo(0, 50)..close();
        canvas.drawPath(shirt, Paint()..color = const Color(0xFFF7F7F4)..style = PaintingStyle.fill);

        final foldPaint = Paint()..color = const Color(0xFF2B3338)..strokeWidth = 2.0;
        canvas.drawLine(const Offset(-16, 26), const Offset(0, 50), foldPaint);
        canvas.drawLine(const Offset(16, 26), const Offset(0, 50), foldPaint);

        final bowtie = Path()
          ..moveTo(0, 28)..lineTo(-12, 21)..lineTo(-12, 35)..close()
          ..moveTo(0, 28)..lineTo(12, 21)..lineTo(12, 35)..close();
        canvas.drawPath(bowtie, Paint()..color = const Color(0xFF14181B)..style = PaintingStyle.fill);

        final btnPaint = Paint()..shader = gGold.createShader(const Rect.fromLTWH(-37, 39, 74, 6))..style = PaintingStyle.fill;
        canvas.drawCircle(const Offset(-34, 42), 2.6, btnPaint);
        canvas.drawCircle(const Offset(34, 42), 2.6, btnPaint);

        final pocketPaint = Paint()..color = Colors.white.withValues(alpha: 0.12)..strokeWidth = 2.0;
        canvas.drawLine(const Offset(-62, 28), const Offset(-20, 28), pocketPaint);
        canvas.drawLine(const Offset(62, 28), const Offset(20, 28), pocketPaint);
        break;

      case BodyOutfit.scarf:
        // Winter Scarf
        final wrap = RRect.fromRectAndRadius(const Rect.fromLTWH(-70, 22, 140, 17), const Radius.circular(8));
        canvas.drawRRect(wrap, Paint()..color = const Color(0xFFC93A3A)..style = PaintingStyle.fill);

        final whiteStripePaint = Paint()..color = Colors.white.withValues(alpha: 0.85)..style = PaintingStyle.fill;
        for (final sx in [-52.0, -26.0, 0.0, 26.0, 52.0]) {
          canvas.drawRect(Rect.fromLTWH(sx, 22, 8, 17), whiteStripePaint);
        }

        final tail = Path()..moveTo(42, 36)..lineTo(60, 36)..lineTo(66, 74)..lineTo(46, 74)..close();
        canvas.drawPath(tail, Paint()..color = const Color(0xFFC93A3A)..style = PaintingStyle.fill);

        canvas.drawLine(const Offset(44, 54), const Offset(64, 54), Paint()..color = Colors.white.withValues(alpha: 0.85)..strokeWidth = 6.0);

        final fringePaint = Paint()..color = const Color(0xFFC93A3A)..strokeWidth = 3.0..strokeCap = StrokeCap.round;
        canvas.drawLine(const Offset(48, 74), const Offset(48, 82), fringePaint);
        canvas.drawLine(const Offset(54, 74), const Offset(54, 84), fringePaint);
        canvas.drawLine(const Offset(60, 74), const Offset(60, 82), fringePaint);
        break;

      case BodyOutfit.hood:
        // Kangaroo pocket: M-48 28 H48 L58 50 H-58Z
        final pocket = Path()..moveTo(-48, 28)..lineTo(48, 28)..lineTo(58, 50)..lineTo(-58, 50)..close();
        canvas.drawPath(pocket, Paint()..color = const Color(0xFF236B55)..style = PaintingStyle.fill);
        canvas.drawPath(pocket, Paint()..color = const Color(0xFF144233)..strokeWidth = 2.0..strokeJoin = StrokeJoin.round..style = PaintingStyle.stroke);

        final slitPaint = Paint()..color = const Color(0xFF144233)..strokeWidth = 2.0;
        canvas.drawLine(const Offset(-20, 36), const Offset(-26, 50), slitPaint);
        canvas.drawLine(const Offset(20, 36), const Offset(26, 50), slitPaint);

        final stringPaint = Paint()..color = const Color(0xFFF5EFE0)..strokeWidth = 3.0..strokeCap = StrokeCap.round;
        canvas.drawLine(const Offset(-12, 22), const Offset(-12, 40), stringPaint);
        canvas.drawLine(const Offset(12, 22), const Offset(12, 38), stringPaint);

        final tipPaint = Paint()..color = const Color(0xFFF6DFA4)..style = PaintingStyle.fill;
        canvas.drawCircle(const Offset(-12, 42), 2.6, tipPaint);
        canvas.drawCircle(const Offset(12, 40), 2.6, tipPaint);
        break;

      case BodyOutfit.cape:
        final claspShader = gGold.createShader(const Rect.fromLTWH(-69, -47, 138, 14));
        final claspFill = Paint()..shader = claspShader..style = PaintingStyle.fill;
        final claspStroke = Paint()..color = const Color(0xFF8E6A2A)..strokeWidth = 1.5..style = PaintingStyle.stroke;
        canvas.drawCircle(const Offset(-62, -40), 6.5, claspFill);
        canvas.drawCircle(const Offset(-62, -40), 6.5, claspStroke);
        canvas.drawCircle(const Offset(62, -40), 6.5, claspFill);
        canvas.drawCircle(const Offset(62, -40), 6.5, claspStroke);

        final chainPath = Path()..moveTo(-56, -40)..quadraticBezierTo(0, -28, 56, -40);
        canvas.drawPath(chainPath, Paint()..shader = claspShader..strokeWidth = 3.0..style = PaintingStyle.stroke);
        break;

      case BodyOutfit.vest:
        final leftVest = Path()
          ..moveTo(-68, 24)
          ..lineTo(-8, 24)
          ..lineTo(-2, 50)
          ..lineTo(-51, 50)
          ..arcToPoint(const Offset(-68, 33), radius: const Radius.circular(17), clockwise: true)
          ..close();
        canvas.drawPath(leftVest, Paint()..color = const Color(0xFF0F4D3E)..style = PaintingStyle.fill);

        final rightVest = Path()
          ..moveTo(68, 24)
          ..lineTo(8, 24)
          ..lineTo(2, 50)
          ..lineTo(51, 50)
          ..arcToPoint(const Offset(68, 33), radius: const Radius.circular(17), clockwise: false)
          ..close();
        canvas.drawPath(rightVest, Paint()..color = const Color(0xFF0F4D3E)..style = PaintingStyle.fill);

        final goldShader = gGold.createShader(const Rect.fromLTWH(-68, 24, 136, 26));
        final pipingPaint = Paint()..shader = goldShader..strokeWidth = 2.6..strokeJoin = StrokeJoin.round..style = PaintingStyle.stroke;
        final piping = Path()
          ..moveTo(-68, 24)..lineTo(-8, 24)..lineTo(-2, 50)
          ..moveTo(68, 24)..lineTo(8, 24)..lineTo(2, 50);
        canvas.drawPath(piping, pipingPaint);

        final btnPaint = Paint()..shader = goldShader..style = PaintingStyle.fill;
        canvas.drawCircle(const Offset(-9, 30), 2.4, btnPaint);
        canvas.drawCircle(const Offset(-7, 38), 2.4, btnPaint);
        canvas.drawCircle(const Offset(-5, 46), 2.4, btnPaint);

        final diamond = Path()
          ..moveTo(-38, 36)..lineTo(-33, 42)..lineTo(-38, 48)..lineTo(-43, 42)..close()
          ..moveTo(38, 36)..lineTo(43, 42)..lineTo(38, 48)..lineTo(33, 42)..close();
        canvas.drawPath(diamond, Paint()..shader = goldShader..style = PaintingStyle.fill);
        break;

      case BodyOutfit.apron:
        final strapPaint = Paint()..color = const Color(0xFFE7E1D1)..strokeWidth = 5.0..strokeCap = StrokeCap.round;
        canvas.drawLine(const Offset(-40, 22), const Offset(-64, -8), strapPaint);
        canvas.drawLine(const Offset(40, 22), const Offset(64, -8), strapPaint);

        final apronBody = Path()..moveTo(-50, 22)..lineTo(50, 22)..lineTo(56, 50)..lineTo(-56, 50)..close();
        canvas.drawPath(apronBody, Paint()..color = const Color(0xFFF6F2E8)..style = PaintingStyle.fill);
        canvas.drawPath(apronBody, Paint()..color = const Color(0xFFD6CFBF)..strokeWidth = 2.0..strokeJoin = StrokeJoin.round..style = PaintingStyle.stroke);

        final pocket = RRect.fromRectAndRadius(const Rect.fromLTWH(-22, 35, 44, 13), const Radius.circular(4));
        canvas.drawRRect(pocket, Paint()..color = const Color(0xFFD6CFBF)..strokeWidth = 2.0..style = PaintingStyle.stroke);

        canvas.save();
        canvas.translate(0, -2);
        canvas.scale(0.9, 0.9);
        final heart = Path()
          ..moveTo(0, 34)
          ..cubicTo(-6, 29, -9, 25, -5, 22)
          ..cubicTo(-2, 20, 0, 22, 0, 24)
          ..cubicTo(0, 22, 2, 20, 5, 22)
          ..cubicTo(9, 25, 6, 29, 0, 34)
          ..close();
        canvas.drawPath(heart, Paint()..shader = gGold.createShader(const Rect.fromLTWH(-6, 20, 12, 14))..style = PaintingStyle.fill);
        canvas.restore();
        break;

      case BodyOutfit.chain:
        final chainPath = Path()..moveTo(-44, 22)..quadraticBezierTo(0, 58, 44, 22);
        final goldShader = gGold.createShader(const Rect.fromLTWH(-44, 22, 88, 36));
        final chainPaint = Paint()..shader = goldShader..strokeWidth = 4.5..strokeCap = StrokeCap.round..style = PaintingStyle.stroke;
        _drawDashedPath(canvas, chainPath, chainPaint, 6.0, 2.5);

        final medShader = gGold.createShader(const Rect.fromLTWH(-11, 29, 22, 22));
        canvas.drawCircle(const Offset(0, 40), 10.5, Paint()..shader = medShader..style = PaintingStyle.fill);
        canvas.drawCircle(const Offset(0, 40), 10.5, Paint()..color = const Color(0xFF8E6A2A)..strokeWidth = 1.8..style = PaintingStyle.stroke);
        canvas.drawCircle(const Offset(0, 40), 6.5, Paint()..color = const Color(0xFFFFF6D0)..strokeWidth = 1.6..style = PaintingStyle.stroke);
        canvas.drawPath(_starPath(0, 40, 4.2, 1.8), Paint()..color = const Color(0xFF8E6A2A)..style = PaintingStyle.fill);
        break;

      case BodyOutfit.pack:
        final strapPaint = Paint()..color = const Color(0xFF9B6A38).withValues(alpha: 0.95)..style = PaintingStyle.fill;
        canvas.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(-58, -50, 11, 100), const Radius.circular(3)), strapPaint);
        canvas.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(47, -50, 11, 100), const Radius.circular(3)), strapPaint);

        final b1 = RRect.fromRectAndRadius(const Rect.fromLTWH(-61, 14, 17, 9), const Radius.circular(3));
        final b2 = RRect.fromRectAndRadius(const Rect.fromLTWH(44, 14, 17, 9), const Radius.circular(3));
        final goldShaderPack = gGold.createShader(const Rect.fromLTWH(-61, 14, 122, 9));
        final bucklePaint = Paint()..shader = goldShaderPack..style = PaintingStyle.fill;
        canvas.drawRRect(b1, bucklePaint);
        canvas.drawRRect(b2, bucklePaint);
        break;

      case BodyOutfit.life:
        final leftLife = Path()
          ..moveTo(-68, 24)
          ..lineTo(-10, 24)
          ..lineTo(-4, 50)
          ..lineTo(-51, 50)
          ..arcToPoint(const Offset(-68, 33), radius: const Radius.circular(17), clockwise: true)
          ..close();
        canvas.drawPath(leftLife, Paint()..color = const Color(0xFFFF7A1A)..style = PaintingStyle.fill);

        final rightLife = Path()
          ..moveTo(68, 24)
          ..lineTo(10, 24)
          ..lineTo(4, 50)
          ..lineTo(51, 50)
          ..arcToPoint(const Offset(68, 33), radius: const Radius.circular(17), clockwise: false)
          ..close();
        canvas.drawPath(rightLife, Paint()..color = const Color(0xFFFF7A1A)..style = PaintingStyle.fill);

        final reflectPaint = Paint()..color = Colors.white.withValues(alpha: 0.9)..strokeWidth = 5.0;
        canvas.drawLine(const Offset(-62, 34), const Offset(-8, 34), reflectPaint);
        canvas.drawLine(const Offset(62, 34), const Offset(8, 34), reflectPaint);

        final seamPaint = Paint()..color = const Color(0xFFC85A0C)..strokeWidth = 2.4;
        canvas.drawLine(const Offset(-10, 24), const Offset(-4, 50), seamPaint);
        canvas.drawLine(const Offset(10, 24), const Offset(4, 50), seamPaint);

        final buckle = RRect.fromRectAndRadius(const Rect.fromLTWH(-5, 34, 10, 7), const Radius.circular(2));
        canvas.drawRRect(buckle, Paint()..color = const Color(0xFF2B2B2B)..style = PaintingStyle.fill);
        break;

      default:
        break;
    }

    canvas.restore();
  }

  void _drawFaceAccessories(Canvas canvas, FaceAccessory face) {
    if (face == FaceAccessory.none) return;

    canvas.save();
    canvas.translate(120, 126);

    switch (face.canonical) {
      case FaceAccessory.round:
        final lensPaint = Paint()..color = const Color(0xFFBEE1FF).withValues(alpha: 0.22)..style = PaintingStyle.fill;
        final rimPaint = Paint()..color = inkDark..strokeWidth = 3.5..style = PaintingStyle.stroke;
        canvas.drawCircle(const Offset(-26, -9), 20, lensPaint);
        canvas.drawCircle(const Offset(-26, -9), 20, rimPaint);
        canvas.drawCircle(const Offset(26, -9), 20, lensPaint);
        canvas.drawCircle(const Offset(26, -9), 20, rimPaint);

        canvas.drawLine(const Offset(-6, -11), const Offset(6, -11), rimPaint);

        final templePaint = Paint()..color = inkDark..strokeWidth = 3.0..strokeCap = StrokeCap.round;
        canvas.drawLine(const Offset(-46, -10), const Offset(-64, -15), templePaint);
        canvas.drawLine(const Offset(46, -10), const Offset(64, -15), templePaint);

        final shine = Path()..moveTo(-38, -20)..quadraticBezierTo(-32, -24, -26, -22);
        canvas.drawPath(shine, Paint()..color = Colors.white.withValues(alpha: 0.75)..strokeWidth = 3.0..strokeCap = StrokeCap.round..style = PaintingStyle.stroke);
        break;

      case FaceAccessory.sun:
      case FaceAccessory.shades:
        final shadePaint = Paint()..color = const Color(0xFF0E151A)..style = PaintingStyle.fill;
        canvas.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(-50, -25, 46, 30), const Radius.circular(12)), shadePaint);
        canvas.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(4, -25, 46, 30), const Radius.circular(12)), shadePaint);

        canvas.drawLine(const Offset(-4, -14), const Offset(4, -14), Paint()..color = const Color(0xFF0E151A)..strokeWidth = 5.0);

        final templePaint = Paint()..color = const Color(0xFF0E151A)..strokeWidth = 4.0..strokeCap = StrokeCap.round;
        canvas.drawLine(const Offset(-50, -16), const Offset(-64, -18), templePaint);
        canvas.drawLine(const Offset(50, -16), const Offset(64, -18), templePaint);

        final specPaint = Paint()..color = Colors.white.withValues(alpha: 0.5)..strokeWidth = 3.0..strokeCap = StrokeCap.round;
        canvas.drawLine(const Offset(-42, -19), const Offset(-30, -22), specPaint);
        canvas.drawLine(const Offset(12, -19), const Offset(24, -22), specPaint);
        break;

      case FaceAccessory.avi:
        final leftLens = Path()
          ..moveTo(-52, -24)
          ..quadraticBezierTo(-28, -30, -6, -22)
          ..quadraticBezierTo(-4, 8, -26, 10)
          ..quadraticBezierTo(-50, 8, -52, -24)
          ..close();
        final rightLens = Path()
          ..moveTo(52, -24)
          ..quadraticBezierTo(28, -30, 6, -22)
          ..quadraticBezierTo(4, 8, 26, 10)
          ..quadraticBezierTo(50, 8, 52, -24)
          ..close();

        final aviFill = Paint()..color = const Color(0xFF281C10).withValues(alpha: 0.78)..style = PaintingStyle.fill;
        final goldShader = gGold.createShader(const Rect.fromLTWH(-66, -30, 132, 40));
        final aviStroke = Paint()..shader = goldShader..strokeWidth = 3.2..strokeJoin = StrokeJoin.round..style = PaintingStyle.stroke;
        canvas.drawPath(leftLens, aviFill);
        canvas.drawPath(leftLens, aviStroke);
        canvas.drawPath(rightLens, aviFill);
        canvas.drawPath(rightLens, aviStroke);

        final bridge1 = Path()..moveTo(-6, -22)..quadraticBezierTo(0, -26, 6, -22);
        final bridge2 = Path()..moveTo(-5, -15)..quadraticBezierTo(0, -18, 5, -15);
        final bridgePaint = Paint()..shader = goldShader..strokeWidth = 2.6..strokeCap = StrokeCap.round..style = PaintingStyle.stroke;
        canvas.drawPath(bridge1, bridgePaint);
        canvas.drawPath(bridge2, bridgePaint);

        final templePaint = Paint()..shader = goldShader..strokeWidth = 3.0..strokeCap = StrokeCap.round;
        canvas.drawLine(const Offset(-52, -22), const Offset(-66, -24), templePaint);
        canvas.drawLine(const Offset(52, -22), const Offset(66, -24), templePaint);

        final shine = Path()..moveTo(-44, -18)..quadraticBezierTo(-36, -22, -28, -20);
        canvas.drawPath(shine, Paint()..color = Colors.white.withValues(alpha: 0.5)..strokeWidth = 3.0..strokeCap = StrokeCap.round..style = PaintingStyle.stroke);
        break;

      case FaceAccessory.heart:
        Path createHeart(double cx) {
          final p = Path()
            ..moveTo(-26, 8)
            ..cubicTo(-54, -8, -52, -32, -36, -30)
            ..cubicTo(-30, -29, -26, -24, -26, -21)
            ..cubicTo(-26, -24, -22, -29, -16, -30)
            ..cubicTo(0, -32, 2, -8, -26, 8)
            ..close();
          return p.transform(Matrix4.translationValues(cx + 26, 0, 0).storage);
        }

        final leftHeart = createHeart(-26);
        final rightHeart = createHeart(26);
        final heartFill = Paint()..color = const Color(0xFFFF6996).withValues(alpha: 0.55)..style = PaintingStyle.fill;
        final heartStroke = Paint()..color = const Color(0xFFE0457B)..strokeWidth = 3.0..strokeJoin = StrokeJoin.round..style = PaintingStyle.stroke;
        canvas.drawPath(leftHeart, heartFill);
        canvas.drawPath(leftHeart, heartStroke);
        canvas.drawPath(rightHeart, heartFill);
        canvas.drawPath(rightHeart, heartStroke);

        canvas.drawLine(const Offset(-4, -18), const Offset(4, -18), Paint()..color = const Color(0xFFE0457B)..strokeWidth = 3.0);

        final templePaint = Paint()..color = const Color(0xFFE0457B)..strokeWidth = 3.0..strokeCap = StrokeCap.round;
        canvas.drawLine(const Offset(-50, -20), const Offset(-64, -22), templePaint);
        canvas.drawLine(const Offset(50, -20), const Offset(64, -22), templePaint);
        break;

      case FaceAccessory.star:
        final leftStar = _starPath(-26, -9, 26, 12);
        final rightStar = _starPath(26, -9, 26, 12);
        final starShader = gGold.createShader(const Rect.fromLTWH(-52, -35, 104, 52));
        final starFill = Paint()..color = const Color(0xFFF6DFA4).withValues(alpha: 0.55)..style = PaintingStyle.fill;
        final starStroke = Paint()..shader = starShader..strokeWidth = 3.5..strokeJoin = StrokeJoin.round..style = PaintingStyle.stroke;
        canvas.drawPath(leftStar, starFill);
        canvas.drawPath(leftStar, starStroke);
        canvas.drawPath(rightStar, starFill);
        canvas.drawPath(rightStar, starStroke);

        canvas.drawLine(const Offset(-2, -12), const Offset(2, -12), Paint()..color = const Color(0xFFCFA44E)..strokeWidth = 4.0);
        break;

      case FaceAccessory.mono:
        final monoShader = gGold.createShader(const Rect.fromLTWH(5, -30, 42, 42));
        canvas.drawCircle(const Offset(26, -9), 21, Paint()..color = Colors.white.withValues(alpha: 0.12)..style = PaintingStyle.fill);
        canvas.drawCircle(const Offset(26, -9), 21, Paint()..shader = monoShader..strokeWidth = 4.5..style = PaintingStyle.stroke);

        final chainPath = Path()..moveTo(44, 3)..quadraticBezierTo(64, 22, 56, 54);
        final chainPaint = Paint()..shader = monoShader..strokeWidth = 3.0..strokeCap = StrokeCap.round..style = PaintingStyle.stroke;
        _drawDashedPath(canvas, chainPath, chainPaint, 0.5, 5.5);

        final spec = Path()..moveTo(14, -20)..quadraticBezierTo(20, -25, 28, -23);
        canvas.drawPath(spec, Paint()..color = Colors.white.withValues(alpha: 0.7)..strokeWidth = 3.0..strokeCap = StrokeCap.round..style = PaintingStyle.stroke);
        break;

      case FaceAccessory.d3:
        final frame = RRect.fromRectAndRadius(const Rect.fromLTWH(-54, -24, 108, 30), const Radius.circular(5));
        canvas.drawRRect(frame, Paint()..color = const Color(0xFFF5F2EA)..style = PaintingStyle.fill);
        canvas.drawRRect(frame, Paint()..color = const Color(0xFFD6D0C0)..strokeWidth = 2.0..style = PaintingStyle.stroke);

        final redLens = RRect.fromRectAndRadius(const Rect.fromLTWH(-46, -19, 40, 20), const Radius.circular(3));
        canvas.drawRRect(redLens, Paint()..color = const Color(0xFFFF3C50).withValues(alpha: 0.65)..style = PaintingStyle.fill);

        final cyanLens = RRect.fromRectAndRadius(const Rect.fromLTWH(6, -19, 40, 20), const Radius.circular(3));
        canvas.drawRRect(cyanLens, Paint()..color = const Color(0xFF3CC8FF).withValues(alpha: 0.65)..style = PaintingStyle.fill);

        final templePaint = Paint()..color = const Color(0xFFD6D0C0)..strokeWidth = 4.0..strokeCap = StrokeCap.round;
        canvas.drawLine(const Offset(-54, -16), const Offset(-66, -16), templePaint);
        canvas.drawLine(const Offset(54, -16), const Offset(66, -16), templePaint);
        break;

      case FaceAccessory.mask:
        final maskOuter = Path()
          ..moveTo(-64, -16)
          ..quadraticBezierTo(-48, -40, -12, -28)
          ..quadraticBezierTo(0, -22, 12, -28)
          ..quadraticBezierTo(48, -40, 64, -16)
          ..quadraticBezierTo(58, 12, 30, 10)
          ..quadraticBezierTo(16, 8, 0, -4)
          ..quadraticBezierTo(-16, 8, -30, 10)
          ..quadraticBezierTo(-58, 12, -64, -16)
          ..close();

        final leftEyeCutout = Path()..addOval(Rect.fromCenter(center: const Offset(-26, -9), width: 34, height: 28));
        final rightEyeCutout = Path()..addOval(Rect.fromCenter(center: const Offset(26, -9), width: 34, height: 28));

        final maskCombined = Path()
          ..fillType = PathFillType.evenOdd
          ..addPath(maskOuter, Offset.zero)
          ..addPath(leftEyeCutout, Offset.zero)
          ..addPath(rightEyeCutout, Offset.zero);

        final maskShader = gGold.createShader(const Rect.fromLTWH(-64, -40, 128, 52));
        canvas.drawPath(maskCombined, Paint()..shader = maskShader..style = PaintingStyle.fill);
        canvas.drawPath(maskCombined, Paint()..color = const Color(0xFF8E6A2A)..strokeWidth = 2.0..strokeJoin = StrokeJoin.round..style = PaintingStyle.stroke);

        canvas.drawCircle(const Offset(-56, -14), 2.6, Paint()..color = Colors.white..style = PaintingStyle.fill);
        canvas.drawCircle(const Offset(56, -14), 2.6, Paint()..color = Colors.white..style = PaintingStyle.fill);
        canvas.drawCircle(const Offset(0, -20), 3.2, Paint()..color = const Color(0xFFE84A6A)..style = PaintingStyle.fill);

        final r1 = Path()..moveTo(-60, -22)..quadraticBezierTo(-70, -36, -62, -48);
        final r2 = Path()..moveTo(60, -22)..quadraticBezierTo(70, -36, 62, -48);
        final ribbonPaint = Paint()..color = const Color(0xFFE84A6A)..strokeWidth = 3.0..strokeCap = StrokeCap.round..style = PaintingStyle.stroke;
        canvas.drawPath(r1, ribbonPaint);
        canvas.drawPath(r2, ribbonPaint);
        break;

      case FaceAccessory.must:
        final must = Path()
          ..moveTo(0, 3)
          ..quadraticBezierTo(-10, -3, -22, 3)
          ..quadraticBezierTo(-34, 8, -40, -4)
          ..quadraticBezierTo(-32, 16, -12, 11)
          ..quadraticBezierTo(-4, 9, 0, 9)
          ..quadraticBezierTo(4, 9, 12, 11)
          ..quadraticBezierTo(32, 16, 40, -4)
          ..quadraticBezierTo(34, 8, 22, 3)
          ..quadraticBezierTo(10, -3, 0, 3)
          ..close();
        canvas.drawPath(must, Paint()..color = const Color(0xFF3A2418)..style = PaintingStyle.fill);
        break;

      case FaceAccessory.grou:
        final browPaint = Paint()..color = const Color(0xFF2A1A12)..strokeWidth = 6.0..strokeCap = StrokeCap.round..style = PaintingStyle.stroke;
        final b1 = Path()..moveTo(-44, -26)..quadraticBezierTo(-26, -34, -10, -26);
        final b2 = Path()..moveTo(10, -26)..quadraticBezierTo(26, -34, 44, -26);
        canvas.drawPath(b1, browPaint);
        canvas.drawPath(b2, browPaint);

        final rimPaint = Paint()..color = const Color(0xFF2A1A12)..strokeWidth = 3.0..style = PaintingStyle.stroke;
        canvas.drawCircle(const Offset(-26, -9), 17, rimPaint);
        canvas.drawCircle(const Offset(26, -9), 17, rimPaint);
        canvas.drawLine(const Offset(-9, -9), const Offset(9, -9), rimPaint);

        canvas.drawOval(Rect.fromCenter(center: const Offset(0, 3), width: 18, height: 16), Paint()..color = const Color(0xFFF2C9A0)..style = PaintingStyle.fill);
        canvas.drawOval(Rect.fromCenter(center: const Offset(0, 3), width: 18, height: 16), Paint()..color = const Color(0xFFD9A878)..strokeWidth = 1.5..style = PaintingStyle.stroke);

        final dmust = Path()
          ..moveTo(0, 8)
          ..quadraticBezierTo(-10, 4, -22, 8)
          ..quadraticBezierTo(-34, 13, -38, 3)
          ..quadraticBezierTo(-30, 20, -12, 15)
          ..quadraticBezierTo(-4, 13, 0, 13)
          ..quadraticBezierTo(4, 13, 12, 15)
          ..quadraticBezierTo(30, 20, 38, 3)
          ..quadraticBezierTo(34, 13, 22, 8)
          ..quadraticBezierTo(10, 4, 0, 8)
          ..close();
        canvas.drawPath(dmust, Paint()..color = const Color(0xFF2A1A12)..style = PaintingStyle.fill);
        break;

      case FaceAccessory.cat:
        final whiskerPaint = Paint()..color = inkDark.withValues(alpha: 0.85)..strokeWidth = 2.4..strokeCap = StrokeCap.round;
        canvas.drawLine(const Offset(-50, 12), const Offset(-78, 5), whiskerPaint);
        canvas.drawLine(const Offset(-50, 18), const Offset(-80, 20), whiskerPaint);
        canvas.drawLine(const Offset(-48, 24), const Offset(-74, 34), whiskerPaint);
        canvas.drawLine(const Offset(50, 12), const Offset(78, 5), whiskerPaint);
        canvas.drawLine(const Offset(50, 18), const Offset(80, 20), whiskerPaint);
        canvas.drawLine(const Offset(48, 24), const Offset(74, 34), whiskerPaint);

        final catNose = Path()..moveTo(-6, 0)..lineTo(6, 0)..lineTo(0, 8)..close();
        canvas.drawPath(catNose, Paint()..color = const Color(0xFFF58AA0)..style = PaintingStyle.fill);
        canvas.drawPath(catNose, Paint()..color = const Color(0xFFF58AA0)..strokeWidth = 2.5..strokeJoin = StrokeJoin.round..style = PaintingStyle.stroke);
        break;

      case FaceAccessory.patch:
        final strapPaint = Paint()..color = const Color(0xFF12171A)..strokeWidth = 4.5..strokeCap = StrokeCap.round;
        canvas.drawLine(const Offset(-26, -9), const Offset(-68, -26), strapPaint);
        canvas.drawLine(const Offset(-26, -9), const Offset(62, -42), strapPaint);

        final patchRect = Rect.fromCenter(center: const Offset(-26, -9), width: 40, height: 36);
        canvas.drawOval(patchRect, Paint()..color = const Color(0xFF12171A)..style = PaintingStyle.fill);
        canvas.drawOval(patchRect, Paint()..color = const Color(0xFF2A3238)..strokeWidth = 2.0..style = PaintingStyle.stroke);

        final pshine = Path()..moveTo(-38, -16)..quadraticBezierTo(-32, -21, -24, -19);
        canvas.drawPath(pshine, Paint()..color = Colors.white.withValues(alpha: 0.18)..strokeWidth = 3.0..strokeCap = StrokeCap.round..style = PaintingStyle.stroke);
        break;

      case FaceAccessory.vr:
        final strapPaint = Paint()..color = const Color(0xFF232B31)..strokeWidth = 5.0..strokeCap = StrokeCap.round;
        canvas.drawLine(const Offset(-30, -26), const Offset(-70, -16), strapPaint);
        canvas.drawLine(const Offset(30, -26), const Offset(70, -16), strapPaint);

        final visor = RRect.fromRectAndRadius(const Rect.fromLTWH(-60, -28, 120, 38), const Radius.circular(14));
        canvas.drawRRect(visor, Paint()..color = const Color(0xFF151A1F)..style = PaintingStyle.fill);
        canvas.drawRRect(visor, Paint()..color = const Color(0xFF323C44)..strokeWidth = 2.0..style = PaintingStyle.stroke);

        final cyanPaint = Paint()..color = const Color(0xFF6EE7F9).withValues(alpha: 0.7)..style = PaintingStyle.fill;
        canvas.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(-52, -21, 46, 24), const Radius.circular(9)), cyanPaint);
        canvas.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(6, -21, 46, 24), const Radius.circular(9)), cyanPaint);

        final glossPaint = Paint()..color = Colors.white.withValues(alpha: 0.7)..strokeWidth = 3.0..strokeCap = StrokeCap.round..style = PaintingStyle.stroke;
        final g1 = Path()..moveTo(-46, -14)..quadraticBezierTo(-38, -19, -28, -17);
        final g2 = Path()..moveTo(12, -14)..quadraticBezierTo(20, -19, 30, -17);
        canvas.drawPath(g1, glossPaint);
        canvas.drawPath(g2, glossPaint);
        break;

      default:
        break;
    }

    canvas.restore();
  }

  void _drawHeadwear(Canvas canvas, HeadAccessory head) {
    if (head == HeadAccessory.none) return;

    canvas.save();
    canvas.translate(120, 126);

    switch (head.canonical) {
      case HeadAccessory.crown:
        // Gold Crown:
        final crownPath = Path()
          ..moveTo(-36, -48)
          ..lineTo(-42, -88)
          ..lineTo(-20, -68)
          ..lineTo(0, -96)
          ..lineTo(20, -68)
          ..lineTo(42, -88)
          ..lineTo(36, -48)
          ..close();
        final goldShader = gGold.createShader(const Rect.fromLTWH(-42, -96, 84, 48));
        canvas.drawPath(crownPath, Paint()..shader = goldShader..style = PaintingStyle.fill);
        canvas.drawPath(crownPath, Paint()..color = const Color(0xFF8E6A2A)..strokeWidth = 2.5..strokeJoin = StrokeJoin.round..style = PaintingStyle.stroke);

        final band = RRect.fromRectAndRadius(const Rect.fromLTWH(-37, -58, 74, 10), const Radius.circular(3));
        final goldDShader = gGoldD.createShader(const Rect.fromLTWH(-37, -58, 74, 10));
        canvas.drawRRect(band, Paint()..shader = goldDShader..style = PaintingStyle.fill);
        canvas.drawRRect(band, Paint()..color = const Color(0xFF8E6A2A)..strokeWidth = 1.5..style = PaintingStyle.stroke);

        canvas.drawCircle(const Offset(-42, -90), 5.0, Paint()..color = const Color(0xFFE84A6A)..style = PaintingStyle.fill);
        canvas.drawCircle(const Offset(0, -98), 5.5, Paint()..color = const Color(0xFF4AA8F0)..style = PaintingStyle.fill);
        canvas.drawCircle(const Offset(42, -90), 5.0, Paint()..color = const Color(0xFF43C98A)..style = PaintingStyle.fill);

        final shine = Path()..moveTo(-24, -66)..quadraticBezierTo(0, -74, 24, -66);
        canvas.drawPath(shine, Paint()..color = Colors.white.withValues(alpha: 0.55)..strokeWidth = 3.0..strokeCap = StrokeCap.round..style = PaintingStyle.stroke);
        break;

      case HeadAccessory.top:
      case HeadAccessory.topHat:
        canvas.drawOval(Rect.fromCenter(center: const Offset(0, -49), width: 108, height: 18), Paint()..color = const Color(0xFF12171A)..style = PaintingStyle.fill);

        final topBody = Path()
          ..moveTo(-30, -49)
          ..lineTo(-30, -100)
          ..quadraticBezierTo(0, -108, 30, -100)
          ..lineTo(30, -49)
          ..close();
        canvas.drawPath(topBody, Paint()..color = const Color(0xFF1B2125)..style = PaintingStyle.fill);

        canvas.drawOval(Rect.fromCenter(center: const Offset(0, -100), width: 60, height: 14), Paint()..color = const Color(0xFF262E33)..style = PaintingStyle.fill);

        final goldShader = gGold.createShader(const Rect.fromLTWH(-30, -70, 60, 13));
        canvas.drawRect(const Rect.fromLTWH(-30, -70, 60, 13), Paint()..shader = goldShader..style = PaintingStyle.fill);

        canvas.drawLine(const Offset(-22, -96), const Offset(-22, -60), Paint()..color = Colors.white.withValues(alpha: 0.14)..strokeWidth = 5.0..strokeCap = StrokeCap.round);
        break;

      case HeadAccessory.grad:
        final base = Path()
          ..moveTo(-30, -50)
          ..lineTo(-30, -62)
          ..quadraticBezierTo(0, -50, 30, -62)
          ..lineTo(30, -50)
          ..quadraticBezierTo(0, -40, -30, -50)
          ..close();
        canvas.drawPath(base, Paint()..color = const Color(0xFF232A30)..style = PaintingStyle.fill);

        final board = Path()..moveTo(-64, -66)..lineTo(0, -90)..lineTo(64, -66)..lineTo(0, -44)..close();
        canvas.drawPath(board, Paint()..color = const Color(0xFF14191C)..style = PaintingStyle.fill);
        canvas.drawPath(board, Paint()..color = const Color(0xFF2F3A41)..strokeWidth = 2.0..strokeJoin = StrokeJoin.round..style = PaintingStyle.stroke);

        final goldShader = gGold.createShader(const Rect.fromLTWH(-4, -71, 8, 8));
        canvas.drawCircle(const Offset(0, -67), 4.0, Paint()..shader = goldShader..style = PaintingStyle.fill);

        final cord = Path()..moveTo(0, -67)..lineTo(50, -62)..lineTo(52, -38);
        canvas.drawPath(cord, Paint()..color = const Color(0xFFCFA44E)..strokeWidth = 3.0..strokeCap = StrokeCap.round..style = PaintingStyle.stroke);

        final tip = RRect.fromRectAndRadius(const Rect.fromLTWH(48, -40, 8, 14), const Radius.circular(3));
        canvas.drawRRect(tip, Paint()..shader = gGold.createShader(const Rect.fromLTWH(48, -40, 8, 14))..style = PaintingStyle.fill);
        break;

      case HeadAccessory.party:
      case HeadAccessory.hat:
        canvas.save();
        canvas.translate(0, -50);
        canvas.rotate(-8 * pi / 180.0);
        canvas.translate(0, 50);

        final cone = Path()..moveTo(-28, -49)..lineTo(0, -112)..lineTo(28, -49)..close();
        canvas.drawPath(cone, Paint()..color = const Color(0xFFE8499A)..style = PaintingStyle.fill);

        canvas.save();
        canvas.clipPath(cone);
        final stripe1 = Path()..moveTo(-40, -78)..lineTo(40, -96)..lineTo(40, -86)..lineTo(-40, -68)..close();
        final stripe2 = Path()..moveTo(-40, -58)..lineTo(40, -76)..lineTo(40, -66)..lineTo(-40, -48)..close();
        canvas.drawPath(stripe1, Paint()..color = const Color(0xFFFFD966)..style = PaintingStyle.fill);
        canvas.drawPath(stripe2, Paint()..color = const Color(0xFF7C5CE0)..style = PaintingStyle.fill);
        canvas.restore();

        final pomShader = gGold.createShader(const Rect.fromLTWH(-8, -122, 16, 16));
        canvas.drawCircle(const Offset(0, -114), 8.0, Paint()..shader = pomShader..style = PaintingStyle.fill);

        final dotPaint = Paint()..color = Colors.white..style = PaintingStyle.fill;
        canvas.drawCircle(const Offset(-12, -62), 2.5, dotPaint);
        canvas.drawCircle(const Offset(10, -84), 2.5, dotPaint);
        canvas.restore();
        break;

      case HeadAccessory.wiz:
      case HeadAccessory.witch:
        canvas.drawOval(Rect.fromCenter(center: const Offset(0, -49), width: 116, height: 20), Paint()..color = const Color(0xFF242A73)..style = PaintingStyle.fill);

        final wizCone = Path()
          ..moveTo(-34, -50)
          ..quadraticBezierTo(-16, -80, -4, -106)
          ..quadraticBezierTo(14, -112, 26, -90)
          ..quadraticBezierTo(10, -84, 22, -50)
          ..close();
        canvas.drawPath(wizCone, Paint()..color = const Color(0xFF2F3590)..style = PaintingStyle.fill);

        final sash = Path()
          ..moveTo(-34, -56)
          ..quadraticBezierTo(-4, -46, 24, -56)
          ..lineTo(25, -49)
          ..quadraticBezierTo(-4, -40, -34, -49)
          ..close();
        final sashShader = gGold.createShader(const Rect.fromLTWH(-34, -56, 59, 16));
        canvas.drawPath(sash, Paint()..shader = sashShader..style = PaintingStyle.fill);

        canvas.drawPath(_starPath(-8, -80, 6, 2.8), Paint()..color = const Color(0xFFF6DFA4)..style = PaintingStyle.fill);
        canvas.drawPath(_starPath(10, -68, 4.4, 2), Paint()..color = const Color(0xFFF6DFA4)..style = PaintingStyle.fill);
        break;

      case HeadAccessory.cow:
        final cowBrim = Path()
          ..moveTo(-64, -50)
          ..quadraticBezierTo(-50, -40, -34, -50)
          ..lineTo(34, -50)
          ..quadraticBezierTo(50, -40, 64, -50)
          ..quadraticBezierTo(52, -68, 34, -62)
          ..lineTo(-34, -62)
          ..quadraticBezierTo(-52, -68, -64, -50)
          ..close();
        canvas.drawPath(cowBrim, Paint()..color = const Color(0xFF9A6A34)..style = PaintingStyle.fill);
        canvas.drawPath(cowBrim, Paint()..color = const Color(0xFF6B4620)..strokeWidth = 2.0..strokeJoin = StrokeJoin.round..style = PaintingStyle.stroke);

        final cowCrown = Path()
          ..moveTo(-30, -58)
          ..quadraticBezierTo(-34, -92, -8, -90)
          ..quadraticBezierTo(0, -84, 8, -90)
          ..quadraticBezierTo(34, -92, 30, -58)
          ..close();
        canvas.drawPath(cowCrown, Paint()..color = const Color(0xFFB07A3E)..style = PaintingStyle.fill);
        canvas.drawPath(cowCrown, Paint()..color = const Color(0xFF6B4620)..strokeWidth = 2.0..strokeJoin = StrokeJoin.round..style = PaintingStyle.stroke);

        canvas.drawRect(const Rect.fromLTWH(-30, -68, 60, 9), Paint()..color = const Color(0xFF4A2E14)..style = PaintingStyle.fill);

        final badgeShader = gGold.createShader(const Rect.fromLTWH(-4, -67.5, 8, 8));
        canvas.drawCircle(const Offset(0, -63.5), 4.0, Paint()..shader = badgeShader..style = PaintingStyle.fill);
        break;

      case HeadAccessory.bean:
      case HeadAccessory.beanie:
        final dome = Path()
          ..moveTo(-50, -48)
          ..quadraticBezierTo(-52, -98, 0, -98)
          ..quadraticBezierTo(52, -98, 50, -48)
          ..close();
        canvas.drawPath(dome, Paint()..color = const Color(0xFF1F6B54)..style = PaintingStyle.fill);

        final cuff = RRect.fromRectAndRadius(const Rect.fromLTWH(-52, -64, 104, 17), const Radius.circular(7));
        canvas.drawRRect(cuff, Paint()..color = const Color(0xFF2E8B6E)..style = PaintingStyle.fill);

        final stitchPaint = Paint()..color = Colors.black.withValues(alpha: 0.2)..strokeWidth = 2.0;
        for (final sx in [-40.0, -26.0, -13.0, 0.0, 13.0, 26.0, 40.0]) {
          canvas.drawLine(Offset(sx, -62), Offset(sx, -49), stitchPaint);
        }

        canvas.drawCircle(const Offset(0, -101), 11.0, Paint()..color = const Color(0xFFF5EFE0)..style = PaintingStyle.fill);
        canvas.drawCircle(const Offset(-3, -104), 4.0, Paint()..color = Colors.white..style = PaintingStyle.fill);
        break;

      case HeadAccessory.night:
      case HeadAccessory.sleep:
        final tail = Path()
          ..moveTo(-48, -48)
          ..cubicTo(-50, -92, 12, -102, 40, -78)
          ..cubicTo(52, -66, 58, -54, 62, -42)
          ..cubicTo(46, -56, 30, -52, 24, -48)
          ..close();
        canvas.drawPath(tail, Paint()..color = const Color(0xFF3E4C9E)..style = PaintingStyle.fill);

        final cuff = RRect.fromRectAndRadius(const Rect.fromLTWH(-50, -62, 100, 14), const Radius.circular(7));
        canvas.drawRRect(cuff, Paint()..color = const Color(0xFFF5EFE0)..style = PaintingStyle.fill);

        canvas.drawCircle(const Offset(63, -40), 10.0, Paint()..color = const Color(0xFFF5EFE0)..style = PaintingStyle.fill);

        final star = Path()
          ..moveTo(-20, -78)..relativeLineTo(2, 4)..relativeLineTo(4, 1)..relativeLineTo(-3, 3)..relativeLineTo(1, 4)
          ..relativeLineTo(-4, -2)..relativeLineTo(-4, 2)..relativeLineTo(1, -4)..relativeLineTo(-3, -3)..relativeLineTo(4, -1)
          ..close();
        canvas.drawPath(star, Paint()..color = const Color(0xFFF6DFA4).withValues(alpha: 0.9)..style = PaintingStyle.fill);
        break;

      case HeadAccessory.herit:
      case HeadAccessory.eid:
        final cap = Path()
          ..moveTo(-42, -49)
          ..quadraticBezierTo(-38, -90, -14, -88)
          ..lineTo(14, -88)
          ..quadraticBezierTo(38, -90, 42, -49)
          ..close();
        canvas.drawPath(cap, Paint()..color = const Color(0xFF6E6A60)..style = PaintingStyle.fill);

        final seam = Path()..moveTo(-14, -88)..quadraticBezierTo(0, -80, 14, -88);
        canvas.drawPath(seam, Paint()..color = const Color(0xFF47443C)..strokeWidth = 3.0..strokeCap = StrokeCap.round..style = PaintingStyle.stroke);

        final tweedPaint = Paint()..color = const Color(0xFF47443C).withValues(alpha: 0.55)..strokeWidth = 2.0..strokeCap = StrokeCap.round..style = PaintingStyle.stroke;
        final t1 = Path()..moveTo(-30, -62)..quadraticBezierTo(-28, -66, -25, -62);
        final t2 = Path()..moveTo(-16, -70)..quadraticBezierTo(-14, -74, -11, -70);
        final t3 = Path()..moveTo(2, -66)..quadraticBezierTo(4, -70, 7, -66);
        final t4 = Path()..moveTo(18, -72)..quadraticBezierTo(20, -76, 23, -72);
        final t5 = Path()..moveTo(26, -60)..quadraticBezierTo(28, -64, 31, -60);
        final t6 = Path()..moveTo(-8, -56)..quadraticBezierTo(-6, -60, -3, -56);
        canvas.drawPath(t1, tweedPaint);
        canvas.drawPath(t2, tweedPaint);
        canvas.drawPath(t3, tweedPaint);
        canvas.drawPath(t4, tweedPaint);
        canvas.drawPath(t5, tweedPaint);
        canvas.drawPath(t6, tweedPaint);

        canvas.drawLine(const Offset(-42, -49), const Offset(42, -49), Paint()..color = const Color(0xFF3A372F)..strokeWidth = 3.0..strokeCap = StrokeCap.round);
        break;

      case HeadAccessory.chef:
        final white = Paint()..color = Colors.white..style = PaintingStyle.fill;
        canvas.drawCircle(const Offset(-22, -86), 20.0, white);
        canvas.drawCircle(const Offset(0, -94), 24.0, white);
        canvas.drawCircle(const Offset(22, -86), 20.0, white);
        canvas.drawCircle(const Offset(-6, -100), 14.0, Paint()..color = const Color(0xFFF0F0EC).withValues(alpha: 0.7)..style = PaintingStyle.fill);

        final band = RRect.fromRectAndRadius(const Rect.fromLTWH(-34, -72, 68, 24), const Radius.circular(5));
        canvas.drawRRect(band, Paint()..color = const Color(0xFFF7F7F4)..style = PaintingStyle.fill);

        canvas.drawLine(const Offset(-34, -58), const Offset(34, -58), Paint()..color = const Color(0xFFD6D6CF)..strokeWidth = 2.0);
        break;

      case HeadAccessory.flow:
        final vine = Path()..moveTo(-58, -42)..quadraticBezierTo(0, -66, 58, -42);
        canvas.drawPath(vine, Paint()..color = const Color(0xFF3E8E5A)..strokeWidth = 6.0..strokeCap = StrokeCap.round..style = PaintingStyle.stroke);

        canvas.save();
        canvas.translate(-38, -52);
        canvas.rotate(-30 * pi / 180.0);
        canvas.drawOval(Rect.fromCenter(center: Offset.zero, width: 16, height: 8), Paint()..color = const Color(0xFF4CAA6B)..style = PaintingStyle.fill);
        canvas.restore();

        canvas.save();
        canvas.translate(38, -52);
        canvas.rotate(30 * pi / 180.0);
        canvas.drawOval(Rect.fromCenter(center: Offset.zero, width: 16, height: 8), Paint()..color = const Color(0xFF4CAA6B)..style = PaintingStyle.fill);
        canvas.restore();

        _drawFlower(canvas, -46, -46, const Color(0xFFFF8FB1));
        _drawFlower(canvas, -28, -51, Colors.white);
        _drawFlower(canvas, 0, -54, const Color(0xFFC9A7FF));
        _drawFlower(canvas, 28, -51, Colors.white);
        _drawFlower(canvas, 46, -46, const Color(0xFFFF8FB1));
        break;

      case HeadAccessory.halo:
        final haloY = -74.0 + (sin(bobOffset * 0.5) * 2.0);
        final haloRect = Rect.fromCenter(center: Offset(0, haloY), width: 68, height: 18);

        canvas.drawOval(
          haloRect,
          Paint()
            ..color = const Color(0xFFF6DFA4).withValues(alpha: 0.4)
            ..strokeWidth = 14.0
            ..style = PaintingStyle.stroke,
        );

        final goldShader = gGold.createShader(haloRect);
        canvas.drawOval(
          haloRect,
          Paint()
            ..shader = goldShader
            ..strokeWidth = 6.0
            ..style = PaintingStyle.stroke,
        );

        canvas.drawOval(
          Rect.fromCenter(center: Offset(0, haloY - 1), width: 68, height: 18),
          Paint()
            ..color = const Color(0xFFFFF6D0).withValues(alpha: 0.7)
            ..strokeWidth = 1.8
            ..style = PaintingStyle.stroke,
        );
        break;

      case HeadAccessory.phones:
        final arch = Path()..moveTo(-62, -26)..quadraticBezierTo(-62, -90, 0, -90)..quadraticBezierTo(62, -90, 62, -26);
        canvas.drawPath(arch, Paint()..color = const Color(0xFF1D2428)..strokeWidth = 9.0..strokeCap = StrokeCap.round..style = PaintingStyle.stroke);

        final archShader = gGold.createShader(const Rect.fromLTWH(-62, -90, 124, 64));
        canvas.drawPath(arch, Paint()..shader = archShader..strokeWidth = 2.5..strokeCap = StrokeCap.round..style = PaintingStyle.stroke);

        final leftCup = RRect.fromRectAndRadius(const Rect.fromLTWH(-78, -34, 20, 48), const Radius.circular(10));
        canvas.drawRRect(leftCup, Paint()..color = const Color(0xFF1D2428)..style = PaintingStyle.fill);
        final leftGold = RRect.fromRectAndRadius(const Rect.fromLTWH(-74, -27, 12, 34), const Radius.circular(6));
        canvas.drawRRect(leftGold, Paint()..shader = gGold.createShader(const Rect.fromLTWH(-74, -27, 12, 34))..style = PaintingStyle.fill);

        final rightCup = RRect.fromRectAndRadius(const Rect.fromLTWH(58, -34, 20, 48), const Radius.circular(10));
        canvas.drawRRect(rightCup, Paint()..color = const Color(0xFF1D2428)..style = PaintingStyle.fill);
        final rightGold = RRect.fromRectAndRadius(const Rect.fromLTWH(62, -27, 12, 34), const Radius.circular(6));
        canvas.drawRRect(rightGold, Paint()..shader = gGold.createShader(const Rect.fromLTWH(62, -27, 12, 34))..style = PaintingStyle.fill);
        break;

      case HeadAccessory.santa:
        canvas.save();
        canvas.translate(0, -48);
        canvas.rotate(6 * pi / 180.0);
        canvas.translate(0, 48);

        final santaPath = Path()
          ..moveTo(-27, -46)
          ..quadraticBezierTo(-20, -84, 16, -90)
          ..quadraticBezierTo(36, -84, 40, -60)
          ..quadraticBezierTo(25, -74, 27, -46)
          ..close();
        canvas.drawPath(santaPath, Paint()..color = const Color(0xFFDC2626));

        canvas.drawRRect(
          RRect.fromRectAndRadius(const Rect.fromLTWH(-30, -52, 60, 10), const Radius.circular(5)),
          Paint()..color = Colors.white,
        );
        canvas.drawCircle(const Offset(40, -58), 7.5, Paint()..color = Colors.white);
        canvas.restore();
        break;

      default:
        break;
    }

    canvas.restore();
  }

  void _drawZzz(Canvas canvas) {
    const textStyle = TextStyle(
      color: creamNote,
      fontSize: 16,
      fontWeight: FontWeight.bold,
      fontFamily: 'Baloo 2',
    );
    final textPainter = TextPainter(
      text: const TextSpan(text: 'z', style: textStyle),
      textDirection: TextDirection.ltr,
    )..layout();
    textPainter.paint(canvas, const Offset(168, 54));

    final textPainter2 = TextPainter(
      text: const TextSpan(text: 'z', style: TextStyle(color: creamNote, fontSize: 13, fontWeight: FontWeight.bold)),
      textDirection: TextDirection.ltr,
    )..layout();
    textPainter2.paint(canvas, const Offset(176, 42));

    final textPainter3 = TextPainter(
      text: const TextSpan(text: 'z', style: TextStyle(color: creamNote, fontSize: 10, fontWeight: FontWeight.bold)),
      textDirection: TextDirection.ltr,
    )..layout();
    textPainter3.paint(canvas, const Offset(182, 32));
  }

  void _drawHeadStar(Canvas canvas, double y) {
    canvas.save();
    canvas.translate(120, y);
    canvas.scale(headStarTwinkle, headStarTwinkle);
    _drawSparkle(canvas, Offset.zero, scale: 0.8, color: creamNote);
    canvas.restore();
  }

  void _drawSparkle(Canvas canvas, Offset center, {double scale = 1.0, Color color = const Color(0xFFF6DFA4)}) {
    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.scale(scale, scale);

    final path = Path()
      ..moveTo(0, -13)
      ..quadraticBezierTo(1, -1, 13, 0)
      ..quadraticBezierTo(1, 1, 0, 13)
      ..quadraticBezierTo(-1, 1, -13, 0)
      ..quadraticBezierTo(-1, -1, 0, -13)
      ..close();

    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.fill;
    canvas.drawPath(path, paint);
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant NoteyVectorPainter oldDelegate) {
    return oldDelegate.mood != mood ||
        oldDelegate.eyeVariant != eyeVariant ||
        oldDelegate.mouthVariant != mouthVariant ||
        oldDelegate.outfit != outfit ||
        oldDelegate.blinkProgress != blinkProgress ||
        oldDelegate.bobOffset != bobOffset ||
        oldDelegate.shadowScale != shadowScale ||
        oldDelegate.leftArmAngle != leftArmAngle ||
        oldDelegate.rightArmAngle != rightArmAngle ||
        oldDelegate.leftFootY != leftFootY ||
        oldDelegate.rightFootY != rightFootY ||
        oldDelegate.leftFootAngle != leftFootAngle ||
        oldDelegate.rightFootAngle != rightFootAngle ||
        oldDelegate.blushScale != blushScale ||
        oldDelegate.sweatOffset != sweatOffset ||
        oldDelegate.eyeLookOffset != eyeLookOffset ||
        oldDelegate.headStarTwinkle != headStarTwinkle ||
        oldDelegate.dizzySpinAngle != dizzySpinAngle ||
        oldDelegate.hugArmProgress != hugArmProgress;
  }
}
