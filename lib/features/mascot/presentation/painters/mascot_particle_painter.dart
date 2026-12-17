import 'dart:math';
import 'package:flutter/material.dart';
import '../../domain/models/mascot_particle.dart';

class MascotParticlePainter extends CustomPainter {
  final List<MascotParticle> particles;
  final DateTime now;

  MascotParticlePainter({
    required this.particles,
    required this.now,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (particles.isEmpty) return;

    for (final p in particles) {
      final t = p.progress(now);
      if (t >= 1.0) continue;

      // Arc/curved motion
      final curX = p.startOffset.dx + (p.delta.dx * t);
      final curY = p.startOffset.dy + (p.delta.dy * t);

      // Opacity: fade in quick, fade out at end
      double opacity = 1.0;
      if (t < 0.2) {
        opacity = t / 0.2;
      } else if (t > 0.7) {
        opacity = (1.0 - t) / 0.3;
      }

      final curScale = p.scale * (1.0 - (t * 0.25));
      final curRot = p.rotation * t;

      canvas.save();
      canvas.translate(curX, curY);
      canvas.rotate(curRot);
      canvas.scale(curScale, curScale);

      switch (p.type) {
        case ParticleType.spark:
          _drawSpark(canvas, opacity, p.color ?? const Color(0xFFF6DFA4));
          break;
        case ParticleType.heart:
          _drawHeart(canvas, opacity, p.color ?? const Color(0xFFF29C94));
          break;
        case ParticleType.coin:
          _drawCoin(canvas, opacity, t);
          break;
        case ParticleType.receipt:
          _drawReceipt(canvas, opacity);
          break;
        case ParticleType.orbitStar:
          _drawSpark(canvas, opacity, const Color(0xFFF6DFA4));
          break;
      }

      canvas.restore();
    }
  }

  void _drawSpark(Canvas canvas, double opacity, Color color) {
    final path = Path()
      ..moveTo(0, -13)
      ..quadraticBezierTo(1, -1, 13, 0)
      ..quadraticBezierTo(1, 1, 0, 13)
      ..quadraticBezierTo(-1, 1, -13, 0)
      ..quadraticBezierTo(-1, -1, 0, -13)
      ..close();

    final paint = Paint()
      ..color = color.withValues(alpha: opacity.clamp(0.0, 1.0))
      ..style = PaintingStyle.fill;
    canvas.drawPath(path, paint);
  }

  void _drawHeart(Canvas canvas, double opacity, Color color) {
    final path = Path()
      ..moveTo(0, -8)
      ..cubicTo(-8, -18, -22, -10, -14, 0)
      ..lineTo(0, 13)
      ..lineTo(14, 0)
      ..cubicTo(22, -10, 8, -18, 0, -8)
      ..close();

    final paint = Paint()
      ..color = color.withValues(alpha: opacity.clamp(0.0, 1.0))
      ..style = PaintingStyle.fill;
    canvas.drawPath(path, paint);
  }

  void _drawCoin(Canvas canvas, double opacity, double t) {
    // 3D spin effect across t
    final spinScaleX = cos(t * pi * 4).abs().clamp(0.15, 1.0);
    canvas.scale(spinScaleX, 1.0);

    final paint = Paint()
      ..color = const Color(0xFFCFA44E).withValues(alpha: opacity.clamp(0.0, 1.0))
      ..style = PaintingStyle.fill;
    final strokePaint = Paint()
      ..color = const Color(0xFF9C7430).withValues(alpha: opacity.clamp(0.0, 1.0))
      ..strokeWidth = 2.0
      ..style = PaintingStyle.stroke;

    canvas.drawCircle(Offset.zero, 14, paint);
    canvas.drawCircle(Offset.zero, 14, strokePaint);

    // Inner rim
    canvas.drawCircle(
      Offset.zero,
      9,
      Paint()
        ..color = const Color(0xFFF6DFA4).withValues(alpha: opacity.clamp(0.0, 1.0))
        ..strokeWidth = 1.6
        ..style = PaintingStyle.stroke,
    );

    // Specular shine
    final shinePath = Path()
      ..moveTo(-5, -6)
      ..quadraticBezierTo(-2, -9, 5, -8);
    canvas.drawPath(
      shinePath,
      Paint()
        ..color = Colors.white.withValues(alpha: (opacity * 0.75).clamp(0.0, 1.0))
        ..strokeWidth = 2.0
        ..strokeCap = StrokeCap.round
        ..style = PaintingStyle.stroke,
    );
  }

  void _drawReceipt(Canvas canvas, double opacity) {
    final bodyPaint = Paint()
      ..color = const Color(0xFFF5EFE0).withValues(alpha: opacity.clamp(0.0, 1.0))
      ..style = PaintingStyle.fill;

    // Serrated bottom edge receipt
    final path = Path()
      ..moveTo(-22, -30)
      ..lineTo(22, -30)
      ..lineTo(22, 30)
      ..lineTo(16, 26)
      ..lineTo(10, 30)
      ..lineTo(4, 26)
      ..lineTo(-2, 30)
      ..lineTo(-8, 26)
      ..lineTo(-14, 30)
      ..lineTo(-22, 26)
      ..close();
    canvas.drawPath(path, bodyPaint);

    // Expense item lines
    final linePaint = Paint()
      ..color = const Color(0xFF0B2A24).withValues(alpha: (opacity * 0.5).clamp(0.0, 1.0))
      ..strokeWidth = 3.0
      ..strokeCap = StrokeCap.round;

    canvas.drawLine(const Offset(-14, -18), const Offset(14, -18), linePaint);
    canvas.drawLine(const Offset(-14, -9), const Offset(14, -9), linePaint);
    canvas.drawLine(const Offset(-14, 0), const Offset(6, 0), linePaint);
    canvas.drawLine(const Offset(-14, 9), const Offset(10, 9), linePaint);
  }

  @override
  bool shouldRepaint(covariant MascotParticlePainter oldDelegate) => true;
}
