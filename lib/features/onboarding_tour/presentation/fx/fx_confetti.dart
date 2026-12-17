import 'dart:math' as math;
import 'package:flutter/material.dart';

/// 46 physics-simulated falling confetti ribbons with random rotation, wobble, and color variations.
class FxConfetti extends StatefulWidget {
  final int count;

  const FxConfetti({super.key, this.count = 46});

  @override
  State<FxConfetti> createState() => _FxConfettiState();
}

class _FxConfettiState extends State<FxConfetti>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final List<_ConfettiPiece> _pieces;

  static const List<Color> confettiColors = [
    Color(0xFFF6DFA4), // Gold light
    Color(0xFFCFA44E), // Gold rich
    Color(0xFF5CF28C), // Mint green
    Color(0xFFF4707F), // Coral pink
    Color(0xFF7CC8FF), // Sky blue
    Colors.white,
  ];

  @override
  void initState() {
    super.initState();
    final random = math.Random();

    _pieces = List.generate(widget.count, (index) {
      return _ConfettiPiece(
        xRatio: random.nextDouble(),
        speed: 0.65 + random.nextDouble() * 0.7,
        delay: random.nextDouble() * 0.4,
        size: Size(8 + random.nextDouble() * 4, 12 + random.nextDouble() * 6),
        color: confettiColors[index % confettiColors.length],
        wobbleSpeed: 2.0 + random.nextDouble() * 3.0,
        rotationSpeed: 1.5 + random.nextDouble() * 2.5,
      );
    });

    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 3800),
    )..forward();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        return CustomPaint(
          size: Size.infinite,
          painter: _ConfettiPainter(
            progress: _controller.value,
            pieces: _pieces,
          ),
        );
      },
    );
  }
}

class _ConfettiPiece {
  final double xRatio;
  final double speed;
  final double delay;
  final Size size;
  final Color color;
  final double wobbleSpeed;
  final double rotationSpeed;

  const _ConfettiPiece({
    required this.xRatio,
    required this.speed,
    required this.delay,
    required this.size,
    required this.color,
    required this.wobbleSpeed,
    required this.rotationSpeed,
  });
}

class _ConfettiPainter extends CustomPainter {
  final double progress;
  final List<_ConfettiPiece> pieces;

  const _ConfettiPainter({
    required this.progress,
    required this.pieces,
  });

  @override
  void paint(Canvas canvas, Size size) {
    for (final piece in pieces) {
      if (progress < piece.delay) continue;
      final effectiveT = (progress - piece.delay) / (1.0 - piece.delay);
      if (effectiveT > 1.0) continue;

      final double y = -30.0 + (effectiveT * piece.speed * (size.height + 60.0));
      final double wobble = math.sin(effectiveT * piece.wobbleSpeed * math.pi * 2) * 24.0;
      final double x = (piece.xRatio * size.width) + wobble;
      final double rotation = effectiveT * piece.rotationSpeed * math.pi * 2;
      final double scaleY = math.cos(effectiveT * piece.wobbleSpeed * math.pi * 2);

      canvas.save();
      canvas.translate(x, y);
      canvas.rotate(rotation);
      canvas.scale(1.0, scaleY.abs().clamp(0.2, 1.0));

      final paint = Paint()
        ..color = piece.color.withValues(alpha: (1.0 - (effectiveT * 0.4)).clamp(0.0, 1.0))
        ..style = PaintingStyle.fill;

      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(center: Offset.zero, width: piece.size.width, height: piece.size.height),
          const Radius.circular(2),
        ),
        paint,
      );

      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(covariant _ConfettiPainter oldDelegate) {
    return oldDelegate.progress != progress;
  }
}
