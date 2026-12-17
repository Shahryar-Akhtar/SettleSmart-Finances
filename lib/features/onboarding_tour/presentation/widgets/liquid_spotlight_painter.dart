import 'package:flutter/material.dart';

/// CustomPainter rendering the "Liquid Gold" spotlight cutout over the screen.
///
/// Features:
/// - Dark scrim (#06120F at 78% opacity)
/// - Perfectly crisp inner target cutout (content is 100% clear and unblurred)
/// - Crisp inner gold accent ring (#F6DFA4, 2dp)
/// - Outer ambient pulsating gold glow (#CFA44E with Gaussian blur)
/// - Exact corner radius cutout matching the target widget
class LiquidSpotlightPainter extends CustomPainter {
  final RRect? targetRRect;
  final double glowProgress; // 0.0 to 1.0 sine pulse
  final double scrimOpacity;

  const LiquidSpotlightPainter({
    required this.targetRRect,
    this.glowProgress = 0.5,
    this.scrimOpacity = 0.78,
  });

  static const Color scrimColor = Color(0xFF06120F);
  static const Color innerRingColor = Color(0xFFF6DFA4);
  static const Color outerGlowColor = Color(0xFFCFA44E);

  @override
  void paint(Canvas canvas, Size size) {
    final fullRect = Rect.fromLTWH(0, 0, size.width, size.height);

    // If no target or zero size (e.g. Welcome screen or Final celebration), paint full scrim
    if (targetRRect == null || targetRRect!.width <= 1 || targetRRect!.height <= 1) {
      canvas.drawRect(
        fullRect,
        Paint()..color = scrimColor.withValues(alpha: scrimOpacity),
      );
      return;
    }

    final rrect = targetRRect!;

    // 1. Draw Backdrop Scrim with RRect hole cut out (keeping target 100% clear & sharp)
    final scrimPath = Path.combine(
      PathOperation.difference,
      Path()..addRect(fullRect),
      Path()..addRRect(rrect),
    );

    canvas.drawPath(
      scrimPath,
      Paint()
        ..color = scrimColor.withValues(alpha: scrimOpacity)
        ..style = PaintingStyle.fill,
    );

    // 2. Outer Ambient Golden Pulsing Glow
    final double pulseBlur = 8.0 + (glowProgress * 10.0); // 8 to 18 blur radius
    final double pulseOpacity = 0.40 + (glowProgress * 0.35); // 0.40 to 0.75

    final outerGlowPaint = Paint()
      ..color = outerGlowColor.withValues(alpha: pulseOpacity)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.5
      ..maskFilter = MaskFilter.blur(BlurStyle.normal, pulseBlur);

    canvas.drawRRect(rrect, outerGlowPaint);

    // 3. Inner Crisp Golden Accent Ring
    final innerRingPaint = Paint()
      ..color = innerRingColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0;

    canvas.drawRRect(rrect, innerRingPaint);
  }

  @override
  bool shouldRepaint(covariant LiquidSpotlightPainter oldDelegate) {
    return oldDelegate.targetRRect != targetRRect ||
        oldDelegate.glowProgress != glowProgress ||
        oldDelegate.scrimOpacity != scrimOpacity;
  }
}
