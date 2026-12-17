import 'package:flutter/material.dart';

/// Immutable state describing Notey's real-time proximity and hug interaction
/// with the bottom navigation Dashboard button (Design 1: Leap & Squeeze).
@immutable
class MascotHugState {
  final bool isNear;
  final double nearFactor; // 0.0 (far) to 1.0 (directly overhead)
  final bool isHugging;
  final double capScaleX;
  final double capScaleY;
  final double capGlow; // 0.0 to 1.0
  final double armHugProgress; // 0.0 (open) to 1.0 (fully wrapped around pill)
  final Offset? targetHugPoint;

  const MascotHugState({
    this.isNear = false,
    this.nearFactor = 0.0,
    this.isHugging = false,
    this.capScaleX = 1.0,
    this.capScaleY = 1.0,
    this.capGlow = 0.0,
    this.armHugProgress = 0.0,
    this.targetHugPoint,
  });

  MascotHugState copyWith({
    bool? isNear,
    double? nearFactor,
    bool? isHugging,
    double? capScaleX,
    double? capScaleY,
    double? capGlow,
    double? armHugProgress,
    Offset? targetHugPoint,
  }) {
    return MascotHugState(
      isNear: isNear ?? this.isNear,
      nearFactor: nearFactor ?? this.nearFactor,
      isHugging: isHugging ?? this.isHugging,
      capScaleX: capScaleX ?? this.capScaleX,
      capScaleY: capScaleY ?? this.capScaleY,
      capGlow: capGlow ?? this.capGlow,
      armHugProgress: armHugProgress ?? this.armHugProgress,
      targetHugPoint: targetHugPoint ?? this.targetHugPoint,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is MascotHugState &&
          runtimeType == other.runtimeType &&
          isNear == other.isNear &&
          nearFactor == other.nearFactor &&
          isHugging == other.isHugging &&
          capScaleX == other.capScaleX &&
          capScaleY == other.capScaleY &&
          capGlow == other.capGlow &&
          armHugProgress == other.armHugProgress &&
          targetHugPoint == other.targetHugPoint;

  @override
  int get hashCode => Object.hash(
        isNear,
        nearFactor,
        isHugging,
        capScaleX,
        capScaleY,
        capGlow,
        armHugProgress,
        targetHugPoint,
      );
}

/// Service managing reactive state coordination between Notey companion
/// and the LuxuryBottomNavBar Dashboard capsule button.
class MascotButtonHugService {
  static final ValueNotifier<MascotHugState> hugNotifier =
      ValueNotifier<MascotHugState>(const MascotHugState());

  static MascotHugState get state => hugNotifier.value;

  /// Updates proximity tracking when Notey is dragged near the Dashboard button.
  static void updateNear({
    required bool isNear,
    double nearFactor = 0.0,
    Offset? targetPoint,
  }) {
    hugNotifier.value = hugNotifier.value.copyWith(
      isNear: isNear,
      nearFactor: nearFactor,
      targetHugPoint: targetPoint,
    );
  }

  /// Updates button squish, glow, and arm wrapping during active hug animations.
  static void updateHug({
    required bool isHugging,
    double capScaleX = 1.0,
    double capScaleY = 1.0,
    double capGlow = 0.0,
    double armProgress = 0.0,
  }) {
    hugNotifier.value = hugNotifier.value.copyWith(
      isHugging: isHugging,
      capScaleX: capScaleX,
      capScaleY: capScaleY,
      capGlow: capGlow,
      armHugProgress: armProgress,
    );
  }

  /// Releases the hug, smoothly restoring the Dashboard button to resting state.
  static void releaseHug() {
    hugNotifier.value = const MascotHugState();
  }

  /// Complete reset of all hug state.
  static void reset() {
    hugNotifier.value = const MascotHugState();
  }
}
