import 'dart:math' as math;
import 'package:flutter/material.dart';

/// 10 golden starlight sparkles (✦) bursting outward from an origin point.
class FxSparkleBurst extends StatefulWidget {
  final Offset origin;
  final VoidCallback? onComplete;

  const FxSparkleBurst({
    super.key,
    required this.origin,
    this.onComplete,
  });

  @override
  State<FxSparkleBurst> createState() => _FxSparkleBurstState();
}

class _FxSparkleBurstState extends State<FxSparkleBurst>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final List<double> _angles;
  late final List<double> _distances;
  late final List<double> _sizes;

  @override
  void initState() {
    super.initState();
    final random = math.Random();

    _angles = List.generate(10, (i) => (i / 10.0 * 2 * math.pi) + (random.nextDouble() * 0.3));
    _distances = List.generate(10, (_) => 36.0 + random.nextDouble() * 38.0);
    _sizes = List.generate(10, (_) => 10.0 + random.nextDouble() * 8.0);

    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    );

    _controller.forward().then((_) {
      widget.onComplete?.call();
    });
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
        final double t = _controller.value;
        final double opacity = (1.0 - t).clamp(0.0, 1.0);
        final double scale = 0.3 + (t * 0.9);

        return CustomPaint(
          size: Size.infinite,
          painter: _SparkleBurstPainter(
            origin: widget.origin,
            t: t,
            opacity: opacity,
            scale: scale,
            angles: _angles,
            distances: _distances,
            sizes: _sizes,
          ),
        );
      },
    );
  }
}

class _SparkleBurstPainter extends CustomPainter {
  final Offset origin;
  final double t;
  final double opacity;
  final double scale;
  final List<double> angles;
  final List<double> distances;
  final List<double> sizes;

  const _SparkleBurstPainter({
    required this.origin,
    required this.t,
    required this.opacity,
    required this.scale,
    required this.angles,
    required this.distances,
    required this.sizes,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (opacity <= 0.0) return;

    for (int i = 0; i < angles.length; i++) {
      final double dist = distances[i] * t;
      final double x = origin.dx + math.cos(angles[i]) * dist;
      final double y = origin.dy + math.sin(angles[i]) * dist;
      final double sparkleSize = sizes[i] * scale;

      canvas.save();
      canvas.translate(x, y);
      canvas.rotate(t * math.pi * 0.5);

      final path = Path()
        ..moveTo(0, -sparkleSize)
        ..quadraticBezierTo(1, -1, sparkleSize, 0)
        ..quadraticBezierTo(1, 1, 0, sparkleSize)
        ..quadraticBezierTo(-1, 1, -sparkleSize, 0)
        ..quadraticBezierTo(-1, -1, 0, -sparkleSize)
        ..close();

      final paint = Paint()
        ..color = const Color(0xFFF6DFA4).withValues(alpha: opacity)
        ..style = PaintingStyle.fill;

      canvas.drawPath(path, paint);

      // Soft glow
      final glowPaint = Paint()
        ..color = const Color(0xFFCFA44E).withValues(alpha: opacity * 0.5)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4.0);
      canvas.drawPath(path, glowPaint);

      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(covariant _SparkleBurstPainter oldDelegate) {
    return oldDelegate.t != t;
  }
}
