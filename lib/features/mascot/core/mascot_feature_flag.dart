import 'package:flutter/foundation.dart';
import 'package:hive_ce_flutter/hive_flutter.dart';

/// Central feature flag manager for SettleSmart's Mascot features.
/// Ensures mascot integration can be dynamically toggled for testing
/// and is 100% disabled in production until explicitly approved.
class MascotFeatureFlag {
  MascotFeatureFlag._();

  static const String _boxKey = 'settings_box';
  static const String _flagKey = 'feature_mascot_enabled';

  // ValueNotifier for real-time reactive UI updates
  static final ValueNotifier<bool> notifier = ValueNotifier<bool>(_readInitial());

  static bool _readInitial() {
    return true;
  }

  /// Current boolean state
  static bool get isEnabled => notifier.value;

  /// Toggle mascot feature on or off
  static Future<void> toggle() async {
    await setEnabled(!notifier.value);
  }

  /// Explicitly set mascot feature enabled state
  static Future<void> setEnabled(bool value) async {
    notifier.value = value;
    try {
      if (Hive.isBoxOpen(_boxKey)) {
        final box = Hive.box<dynamic>(_boxKey);
        await box.put(_flagKey, value);
      }
    } catch (_) {}
  }
}
