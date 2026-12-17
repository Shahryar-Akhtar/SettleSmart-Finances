import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'liquid_spotlight_painter.dart';

/// An animated widget that smoothly morphs the spotlight cutout between different
/// targets (position, size, and corner radius) without any TweenAnimationBuilder assertion issues.
class MorphingSpotlight extends StatefulWidget {
  final RRect? targetRRect;
  final Duration morphDuration;
  final Curve morphCurve;
  final double scrimOpacity;

  const MorphingSpotlight({
    super.key,
    required this.targetRRect,
    this.morphDuration = const Duration(milliseconds: 240),
    this.morphCurve = Curves.easeOutCubic,
    this.scrimOpacity = 0.78,
  });

  @override
  State<MorphingSpotlight> createState() => _MorphingSpotlightState();
}

class _MorphingSpotlightState extends State<MorphingSpotlight>
    with TickerProviderStateMixin {
  late final AnimationController _pulseController;
  late final AnimationController _morphController;

  RRect? _previousRRect;
  RRect? _currentRRect;

  @override
  void initState() {
    super.initState();

    _previousRRect = widget.targetRRect;
    _currentRRect = widget.targetRRect;

    // 1.8s sine cycle for golden glow aura breathing
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1800),
    )..repeat(reverse: true);

    _morphController = AnimationController(
      vsync: this,
      duration: widget.morphDuration,
    )..value = 1.0;
  }

  @override
  void didUpdateWidget(covariant MorphingSpotlight oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.targetRRect != widget.targetRRect) {
      final oldR = oldWidget.targetRRect;
      final newR = widget.targetRRect;

      // Check if this is a minor scroll/layout tracking update while settled or animating
      final bool isMinorDelta = oldR != null &&
          newR != null &&
          (oldR.outerRect.center - newR.outerRect.center).distance < 48.0 &&
          (oldR.width - newR.width).abs() < 4.0 &&
          (oldR.height - newR.height).abs() < 4.0;

      if (isMinorDelta && _morphController.isCompleted) {
        // Direct tracking: immediately paint at the new position without restarting animation
        _previousRRect = newR;
        _currentRRect = newR;
      } else if (isMinorDelta && _morphController.isAnimating) {
        // If it's a minor tracking delta during an in-flight morph, adjust destination seamlessly
        _currentRRect = newR;
      } else {
        _previousRRect = _lerpRRect(_previousRRect, _currentRRect, _morphController.value);
        _currentRRect = newR;
        _morphController.duration = widget.morphDuration;
        _morphController.forward(from: 0.0);
      }
    }
  }

  @override
  void dispose() {
    _pulseController.dispose();
    _morphController.dispose();
    super.dispose();
  }

  RRect? _lerpRRect(RRect? a, RRect? b, double t) {
    if (a == null && b == null) return null;
    if (a == null) {
      if (t <= 0.0) return null;
      final center = b!.outerRect.center;
      final lerpedRect = Rect.lerp(
        Rect.fromCenter(center: center, width: 0, height: 0),
        b.outerRect,
        t,
      );
      if (lerpedRect == null || lerpedRect.width <= 1.0 || lerpedRect.height <= 1.0) {
        return null;
      }
      return RRect.fromRectAndRadius(lerpedRect, b.tlRadius);
    }
    if (b == null) {
      if (t >= 1.0) return null;
      final center = a.outerRect.center;
      final lerpedRect = Rect.lerp(
        a.outerRect,
        Rect.fromCenter(center: center, width: 0, height: 0),
        t,
      );
      if (lerpedRect == null || lerpedRect.width <= 1.0 || lerpedRect.height <= 1.0) {
        return null;
      }
      return RRect.fromRectAndRadius(lerpedRect, a.tlRadius);
    }
    return RRect.lerp(a, b, t);
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: Listenable.merge([_pulseController, _morphController]),
      builder: (context, _) {
        final double glowProgress = math.sin(_pulseController.value * math.pi);
        final double morphT = widget.morphCurve.transform(_morphController.value);
        final RRect? interpolated = _lerpRRect(_previousRRect, _currentRRect, morphT);

        return CustomPaint(
          size: Size.infinite,
          painter: LiquidSpotlightPainter(
            targetRRect: interpolated,
            glowProgress: glowProgress,
            scrimOpacity: widget.scrimOpacity,
          ),
        );
      },
    );
  }
}
