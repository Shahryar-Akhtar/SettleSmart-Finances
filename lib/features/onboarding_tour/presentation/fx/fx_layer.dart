import 'package:flutter/material.dart';
import '../../domain/models/tour_step.dart';
import 'fx_confetti.dart';
import 'fx_scan_beam.dart';
import 'fx_sparkle_burst.dart';

/// Top-level visual effects layer coordinating confetti, scan beams, and sparkles.
class FxLayer extends StatelessWidget {
  final TourFxType fxType;
  final Rect? targetRect;

  const FxLayer({
    super.key,
    required this.fxType,
    this.targetRect,
  });

  @override
  Widget build(BuildContext context) {
    switch (fxType) {
      case TourFxType.confettiRain:
        return const IgnorePointer(
          child: FxConfetti(),
        );

      case TourFxType.sparkleBurst:
        final origin = targetRect != null
            ? targetRect!.center
            : MediaQuery.of(context).size.center(const Offset(0, -60));
        return IgnorePointer(
          child: FxSparkleBurst(origin: origin),
        );

      case TourFxType.scanBeam:
        if (targetRect == null) return const SizedBox.shrink();
        return IgnorePointer(
          child: FxScanBeam(targetRect: targetRect!),
        );

      case TourFxType.coinArc:
      case TourFxType.houseIcon:
      case TourFxType.gemTwinkle:
      case TourFxType.none:
        return const SizedBox.shrink();
    }
  }
}
