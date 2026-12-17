import 'package:flutter/material.dart';

/// A holographic green laser beam that sweeps vertically across the spotlight cutout.
class FxScanBeam extends StatefulWidget {
  final Rect targetRect;

  const FxScanBeam({
    super.key,
    required this.targetRect,
  });

  @override
  State<FxScanBeam> createState() => _FxScanBeamState();
}

class _FxScanBeamState extends State<FxScanBeam>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1600),
    )..repeat(reverse: true);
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
        final double y = widget.targetRect.top + 8.0 + (t * (widget.targetRect.height - 16.0));

        return CustomPaint(
          size: Size.infinite,
          painter: _ScanBeamPainter(
            y: y,
            left: widget.targetRect.left + 12.0,
            width: widget.targetRect.width - 24.0,
          ),
        );
      },
    );
  }
}

class _ScanBeamPainter extends CustomPainter {
  final double y;
  final double left;
  final double width;

  _ScanBeamPainter({
    required this.y,
    required this.left,
    required this.width,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (width <= 0) return;
    final rect = Rect.fromLTWH(left, y, width, 3.5);
    final paint = Paint()
      ..shader = const LinearGradient(
        colors: [
          Colors.transparent,
          Color(0xFF5CF28C),
          Colors.transparent,
        ],
      ).createShader(rect);

    final glowPaint = Paint()
      ..color = const Color(0xFF5CF28C).withValues(alpha: 0.5)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6);

    canvas.drawRRect(RRect.fromRectAndRadius(rect, const Radius.circular(2)), glowPaint);
    canvas.drawRRect(RRect.fromRectAndRadius(rect, const Radius.circular(2)), paint);
  }

  @override
  bool shouldRepaint(covariant _ScanBeamPainter oldDelegate) {
    return oldDelegate.y != y || oldDelegate.left != left || oldDelegate.width != width;
  }
}
