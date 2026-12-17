import 'package:flutter/material.dart';
import 'mascot_pose.dart';
import '../../presentation/mascots/mascot_stage.dart';

enum TourFxType {
  none,
  sparkleBurst,
  scanBeam,
  coinArc,
  houseIcon,
  gemTwinkle,
  confettiRain,
}

enum BubbleVerticalPosition {
  auto,
  top,
  bottom,
}

class TourChapter {
  final int id;
  final String badgeText;
  final String title;
  final String description;
  final MascotStageLayout mascotLayout;
  final NoteyPose noteyPose;
  final TwinsPose twinsPose;
  final GemmyPose gemmyPose;
  final GlobalKey? targetWidgetKey;
  final List<GlobalKey>? candidateKeys;
  final Rect? fallbackRect;
  final double targetCornerRadius;
  final BubbleVerticalPosition bubblePosition;
  final TourFxType fx;
  final bool isBrandScreen;
  final bool isFinal;
  final int? targetTabIndex; // 0: Dashboard, 1: Expenses, 2: Chores, 3: Friends
  final String? targetRoute; // e.g. '/settings'

  const TourChapter({
    required this.id,
    required this.badgeText,
    required this.title,
    required this.description,
    this.mascotLayout = MascotStageLayout.noteyOnly,
    this.noteyPose = NoteyPose.idle,
    this.twinsPose = TwinsPose.idle,
    this.gemmyPose = GemmyPose.idle,
    this.targetWidgetKey,
    this.candidateKeys,
    this.fallbackRect,
    this.targetCornerRadius = 16.0,
    this.bubblePosition = BubbleVerticalPosition.auto,
    this.fx = TourFxType.none,
    this.isBrandScreen = false,
    this.isFinal = false,
    this.targetTabIndex,
    this.targetRoute,
  });
}
