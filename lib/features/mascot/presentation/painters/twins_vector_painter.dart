import 'dart:math';
import 'package:flutter/material.dart';
import '../../domain/models/mascot_enums.dart';

class TwinsVectorPainter extends CustomPainter {
  final EyeVariant eyeVariant;
  final MouthVariant mouthVariant;
  final double hugProgress; // 0.0 (standing) to 1.0 (hugging)
  final double bobOffset;
  final double heartScale;

  TwinsVectorPainter({
    this.eyeVariant = EyeVariant.normal,
    this.mouthVariant = MouthVariant.smile,
    this.hugProgress = 0.0,
    this.bobOffset = 0.0,
    this.heartScale = 1.0,
  });

  static const Color inkDark = Color(0xFF0B2A24);
  static const Color creamNote = Color(0xFFF5EFE0);
  static const Color darkTeal = Color(0xFF0F3B33);
  static const Color pinkCheek = Color(0xFFF29C94);

  LinearGradient get goldGradient => const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [Color(0xFFF6DFA4), Color(0xFFCFA44E), Color(0xFF9C7430)],
      );

  @override
  void paint(Canvas canvas, Size size) {
    final scale = min(size.width / 240.0, size.height / 270.0);
    canvas.save();
    canvas.translate((size.width - 240.0 * scale) / 2, (size.height - 270.0 * scale) / 2);
    canvas.scale(scale, scale);

    canvas.translate(0, 30);

    // 1. Drop shadow
    final shadowPaint = Paint()
      ..color = Colors.black.withValues(alpha: 0.28)
      ..style = PaintingStyle.fill;
    canvas.drawOval(Rect.fromCenter(center: const Offset(120, 204), width: 124, height: 14), shadowPaint);

    canvas.save();
    canvas.translate(0, bobOffset);

    // 2. Feet
    final footPaint = Paint()
      ..color = darkTeal
      ..style = PaintingStyle.fill;
    canvas.drawOval(Rect.fromCenter(center: const Offset(78, 186), width: 22, height: 14), footPaint);
    canvas.drawOval(Rect.fromCenter(center: const Offset(164, 186), width: 22, height: 14), footPaint);

    // 3. Left Twin (Ivory Note)
    canvas.save();
    final leftX = 78.0 + (hugProgress * 13.0);
    final leftY = 140.0 + (hugProgress * 2.0);
    final leftRot = (7.0 + (hugProgress * 6.0)) * pi / 180.0;
    canvas.translate(leftX, leftY);
    canvas.rotate(leftRot);
    _drawTwinNote(canvas, isGold: false);
    canvas.restore();

    // 4. Right Twin (Gold Gradient Note)
    canvas.save();
    final rightX = 162.0 - (hugProgress * 13.0);
    final rightY = 140.0 + (hugProgress * 2.0);
    final rightRot = (-7.0 - (hugProgress * 6.0)) * pi / 180.0;
    canvas.translate(rightX, rightY);
    canvas.rotate(rightRot);
    _drawTwinNote(canvas, isGold: true);
    canvas.restore();

    // 5. Clasping hands in center
    canvas.drawOval(Rect.fromCenter(center: const Offset(113, 152), width: 18, height: 12), Paint()..color = const Color(0xFFE9E1CD));
    canvas.drawOval(Rect.fromCenter(center: const Offset(127, 152), width: 18, height: 12), Paint()..color = const Color(0xFFB98A35));

    // 6. Floating Heart above them
    _drawFloatingHeart(canvas);

    canvas.restore(); // end bob
    canvas.restore(); // end root transform
  }

  void _drawTwinNote(Canvas canvas, {required bool isGold}) {
    // Note Body
    final bodyRect = RRect.fromRectAndRadius(
      const Rect.fromLTWH(-42, -31, 84, 62),
      const Radius.circular(13),
    );
    final bodyPaint = Paint()..style = PaintingStyle.fill;
    if (isGold) {
      bodyPaint.shader = goldGradient.createShader(const Rect.fromLTWH(-42, -31, 84, 62));
    } else {
      bodyPaint.color = creamNote;
    }
    canvas.drawRRect(bodyRect, bodyPaint);

    // Inner border
    final innerRect = RRect.fromRectAndRadius(
      const Rect.fromLTWH(-35, -24, 70, 48),
      const Radius.circular(8),
    );
    final borderPaint = Paint()
      ..color = inkDark.withValues(alpha: isGold ? 0.25 : 0.18)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0;
    canvas.drawRRect(innerRect, borderPaint);

    // Cheeks
    final cheekPaint = Paint()
      ..color = pinkCheek.withValues(alpha: 0.7)
      ..style = PaintingStyle.fill;
    canvas.drawOval(Rect.fromCenter(center: const Offset(-27, 9), width: 12, height: 8), cheekPaint);
    canvas.drawOval(Rect.fromCenter(center: const Offset(27, 9), width: 12, height: 8), cheekPaint);

    // Eyes (scale 0.6)
    _drawMiniEye(canvas, const Offset(-16, -4));
    _drawMiniEye(canvas, const Offset(16, -4));

    // Mouth (scale 0.67 at 0, 8)
    _drawMiniMouth(canvas, const Offset(0, 8));
  }

  void _drawMiniEye(Canvas canvas, Offset center) {
    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.scale(0.6, 0.6);

    if (eyeVariant == EyeVariant.happy) {
      final path = Path()
        ..moveTo(-12, 5)
        ..quadraticBezierTo(0, -12, 12, 5);
      canvas.drawPath(
        path,
        Paint()
          ..color = inkDark
          ..strokeWidth = 4.5
          ..style = PaintingStyle.stroke
          ..strokeCap = StrokeCap.round,
      );
    } else {
      canvas.drawOval(
        Rect.fromCenter(center: Offset.zero, width: 28, height: 30.8),
        Paint()..color = inkDark,
      );
      canvas.drawCircle(const Offset(-3.9, -4.9), 4.8, Paint()..color = Colors.white);
      canvas.drawCircle(const Offset(4.5, 4.2), 2.2, Paint()..color = Colors.white);
    }
    canvas.restore();
  }

  void _drawMiniMouth(Canvas canvas, Offset center) {
    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.scale(0.67, 0.67);

    final mouthPaint = Paint()
      ..color = inkDark
      ..style = PaintingStyle.fill;
    final tonguePaint = Paint()
      ..color = pinkCheek
      ..style = PaintingStyle.fill;

    if (mouthVariant == MouthVariant.big) {
      final path = Path()
        ..moveTo(-13, -2)
        ..quadraticBezierTo(0, 24, 13, -2)
        ..close();
      canvas.drawPath(path, mouthPaint);
      canvas.drawOval(Rect.fromCenter(center: const Offset(0, 10), width: 13, height: 8), tonguePaint);
    } else {
      final path = Path()
        ..moveTo(-9, 0)
        ..quadraticBezierTo(0, 14, 9, 0)
        ..close();
      canvas.drawPath(path, mouthPaint);
      canvas.drawOval(Rect.fromCenter(center: const Offset(0, 6.4), width: 9, height: 5.6), tonguePaint);
    }
    canvas.restore();
  }

  void _drawFloatingHeart(Canvas canvas) {
    canvas.save();
    canvas.translate(120, 84);
    canvas.scale(heartScale, heartScale);

    final heartPath = Path()
      ..moveTo(0, 0)
      ..cubicTo(-8, -10, -22, -2, -14, 8)
      ..lineTo(0, 21)
      ..lineTo(14, 8)
      ..cubicTo(22, -2, 8, -10, 0, 0)
      ..close();

    final heartPaint = Paint()
      ..shader = goldGradient.createShader(const Rect.fromLTWH(-14, -10, 28, 31))
      ..style = PaintingStyle.fill;
    canvas.drawPath(heartPath, heartPaint);
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant TwinsVectorPainter oldDelegate) {
    return oldDelegate.eyeVariant != eyeVariant ||
        oldDelegate.mouthVariant != mouthVariant ||
        oldDelegate.hugProgress != hugProgress ||
        oldDelegate.bobOffset != bobOffset ||
        oldDelegate.heartScale != heartScale;
  }
}
