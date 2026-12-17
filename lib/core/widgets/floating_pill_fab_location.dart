import 'dart:math' as math;
import 'package:flutter/material.dart';

/// Custom [FloatingActionButtonLocation] that positions the Floating Action Button
/// in the lower-right section, comfortably above the floating glass navigation bar.
class FloatingPillFabLocation extends FloatingActionButtonLocation {
  const FloatingPillFabLocation({
    this.bottomOffset = 118.0,
    this.endMargin = 16.0,
  });

  /// The vertical clearance above the bottom safe area inset.
  /// Elevated to float with comfortable breathing room well above the navigation island.
  final double bottomOffset;

  /// The horizontal margin from the screen edge (right in LTR, left in RTL).
  final double endMargin;

  @override
  Offset getOffset(ScaffoldPrelayoutGeometry scaffoldGeometry) {
    final double fabWidth = scaffoldGeometry.floatingActionButtonSize.width;
    final double fabHeight = scaffoldGeometry.floatingActionButtonSize.height;

    // Horizontally positioned in the lower-right (or lower-left in RTL)
    final double fabX;
    if (scaffoldGeometry.textDirection == TextDirection.rtl) {
      fabX = scaffoldGeometry.minViewPadding.left + endMargin;
    } else {
      fabX = scaffoldGeometry.scaffoldSize.width -
          fabWidth -
          scaffoldGeometry.minViewPadding.right -
          endMargin;
    }

    // Accurately respect the system gesture bar / safe area inset + keyboard insets
    final double safeBottom = scaffoldGeometry.minViewPadding.bottom;
    final double viewInsetsBottom = scaffoldGeometry.minInsets.bottom;
    final double bottomInset = math.max(safeBottom, viewInsetsBottom);

    final double fabY = scaffoldGeometry.scaffoldSize.height -
        fabHeight -
        bottomInset -
        bottomOffset;

    return Offset(fabX, fabY);
  }
}
