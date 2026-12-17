import 'package:flutter/material.dart';
import '../../core/mascot_button_hug_service.dart';

/// Wraps the Dashboard pill inside LuxuryBottomNavBar with real-time reactive
/// animations for Design 1 (Leap & Squeeze):
/// 1. Glowing dashed drop-target circle and tip when Notey is dragged near.
/// 2. Synchronized squish transform (scaleX / scaleY) when Notey squeezes the button.
/// 3. Warm amber/gold radiant glow during squish and cuddle.
/// 4. Front wrap-around hug arms that clasp around the front of the pill.
class DashboardButtonHugWrapper extends StatelessWidget {
  final Widget child;
  final bool isSelected;

  const DashboardButtonHugWrapper({
    super.key,
    required this.child,
    required this.isSelected,
  });

  @override
  Widget build(BuildContext context) {
    if (!isSelected) {
      return child;
    }

    return ValueListenableBuilder<MascotHugState>(
      valueListenable: MascotButtonHugService.hugNotifier,
      builder: (context, hugState, _) {
        return Stack(
          clipBehavior: Clip.none,
          alignment: Alignment.center,
          children: [
            // 1. The Main Pill with Dynamic Squish Transform and Radiant Glow
            // This is the ONLY non-positioned child, so the Stack strictly sizes to the button!
            Transform.scale(
              scaleX: hugState.capScaleX,
              scaleY: hugState.capScaleY,
              alignment: Alignment.bottomCenter,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(32),
                  boxShadow: (hugState.capGlow > 0.0 || hugState.nearFactor > 0.0)
                      ? [
                          BoxShadow(
                            color: const Color(0xFFCFA44E).withValues(
                              alpha: (0.35 + 0.35 * hugState.capGlow + 0.15 * hugState.nearFactor)
                                  .clamp(0.0, 0.9),
                            ),
                            blurRadius: 16.0 + 28.0 * hugState.capGlow,
                            spreadRadius: 4.0 * hugState.capGlow + 2.0 * hugState.nearFactor,
                          ),
                        ]
                      : const [],
                ),
                child: child,
              ),
            ),

            // 2. Front Wrap-Around Hug Arms (wrapping in front of the pill)
            if (hugState.armHugProgress > 0.01)
              Positioned.fill(
                child: IgnorePointer(
                  child: CustomPaint(
                    painter: _FrontHugArmsPainter(progress: hugState.armHugProgress),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}


/// Paints the front arms clasping forward around the Dashboard button pill.
class _FrontHugArmsPainter extends CustomPainter {
  final double progress;

  _FrontHugArmsPainter({required this.progress});

  @override
  void paint(Canvas canvas, Size size) {
    if (progress <= 0.0) return;
    final p = progress.clamp(0.0, 1.0);

    final w = size.width;
    final h = size.height;

    // Left arm starts just above left shoulder and curves around front
    final leftPath = Path()
      ..moveTo(0, -4)
      ..cubicTo(-14, h * 0.35, -8, h * 0.85, w * 0.28, h * 0.90);

    // Right arm starts just above right shoulder and curves around front
    final rightPath = Path()
      ..moveTo(w, -4)
      ..cubicTo(w + 14, h * 0.35, w + 8, h * 0.85, w * 0.72, h * 0.90);

    final shadowPaint = Paint()
      ..color = const Color(0xFF0B2A24).withValues(alpha: 0.35)
      ..strokeWidth = 19.0
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final leftArmPaint = Paint()
      ..color = const Color(0xFFF1E9D4)
      ..strokeWidth = 14.0
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final rightArmPaint = Paint()
      ..color = const Color(0xFFB88A2C)
      ..strokeWidth = 14.0
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    for (final metric in leftPath.computeMetrics()) {
      final extracted = metric.extractPath(0, metric.length * p);
      canvas.drawPath(extracted, shadowPaint);
      canvas.drawPath(extracted, leftArmPaint);
    }

    for (final metric in rightPath.computeMetrics()) {
      final extracted = metric.extractPath(0, metric.length * p);
      canvas.drawPath(extracted, shadowPaint);
      canvas.drawPath(extracted, rightArmPaint);
    }
  }

  @override
  bool shouldRepaint(_FrontHugArmsPainter oldDelegate) => oldDelegate.progress != progress;
}
