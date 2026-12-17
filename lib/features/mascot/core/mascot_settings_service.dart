import 'package:flutter/foundation.dart';
import 'package:hive_ce_flutter/hive_flutter.dart';
import '../domain/models/mascot_outfit.dart';
import 'mascot_game_service.dart';
import 'mascot_session_manager.dart';

/// Central persistence and state management for Mascot Settings.
class MascotSettingsService {
  MascotSettingsService._();

  static const String _boxKey = 'settings_box';

  static final ValueNotifier<String> nameNotifier =
      ValueNotifier<String>(_readString('mascot_name', 'Notey'));
  static final ValueNotifier<bool> companionNotifier =
      ValueNotifier<bool>(_readCompanionInitial());
  static final ValueNotifier<bool> soundNotifier =
      ValueNotifier<bool>(_readBool('mascot_sound_enabled', true));
  static final ValueNotifier<double> volumeNotifier =
      ValueNotifier<double>(_readDouble('mascot_volume', 1.0));
  static final ValueNotifier<bool> hapticNotifier =
      ValueNotifier<bool>(_readBool('mascot_haptic_enabled', true));
  static final ValueNotifier<bool> moodBudgetNotifier =
      ValueNotifier<bool>(_readBool('mascot_mood_budget', true));
  static final ValueNotifier<bool> idleAnticsNotifier =
      ValueNotifier<bool>(_readBool('mascot_idle_antics', true));
  static final ValueNotifier<MascotOutfit> outfitNotifier =
      ValueNotifier<MascotOutfit>(_readOutfit());

  static String get name => nameNotifier.value;
  static bool get companionEnabled => companionNotifier.value;
  static bool get soundEnabled => soundNotifier.value;
  static double get volume => volumeNotifier.value;
  static bool get hapticEnabled => hapticNotifier.value;
  static bool get moodFollowsBudget => moodBudgetNotifier.value;
  static bool get idleAnticsEnabled => idleAnticsNotifier.value;
  static MascotOutfit get outfit => outfitNotifier.value;

  static String _storageKey(String key) => MascotSessionManager.scopedKey(key);

  static bool _readCompanionInitial() {
    if (MascotSessionManager.isGuestMode) return true;
    try {
      if (Hive.isBoxOpen(_boxKey)) {
        final box = Hive.box<dynamic>(_boxKey);
        final val = box.get(_storageKey('mascot_companion_enabled'));
        if (val is bool) return val;
        final flag = box.get('feature_mascot_enabled');
        if (flag is bool) return flag;
      }
    } catch (_) {}
    return true;
  }

  static bool _readBool(String key, bool defaultValue) {
    if (MascotSessionManager.isGuestMode &&
        (key == 'mascot_mood_budget' || key == 'mascot_idle_antics')) {
      return defaultValue;
    }
    try {
      if (Hive.isBoxOpen(_boxKey)) {
        final box = Hive.box<dynamic>(_boxKey);
        final val = box.get(_storageKey(key));
        if (val is bool) return val;
      }
    } catch (_) {}
    return defaultValue;
  }

  static double _readDouble(String key, double defaultValue) {
    try {
      if (Hive.isBoxOpen(_boxKey)) {
        final box = Hive.box<dynamic>(_boxKey);
        final val = box.get(_storageKey(key));
        if (val is num) return val.toDouble();
      }
    } catch (_) {}
    return defaultValue;
  }

  static String _readString(String key, String defaultValue) {
    if (MascotSessionManager.isGuestMode && key == 'mascot_name') {
      return defaultValue;
    }
    try {
      if (Hive.isBoxOpen(_boxKey)) {
        final box = Hive.box<dynamic>(_boxKey);
        final val = box.get(_storageKey(key));
        if (val is String && val.trim().isNotEmpty) return val.trim();
      }
    } catch (_) {}
    return defaultValue;
  }

  static MascotOutfit _readOutfit() {
    if (MascotSessionManager.isGuestMode) return const MascotOutfit();
    try {
      if (Hive.isBoxOpen(_boxKey)) {
        final box = Hive.box<dynamic>(_boxKey);
        final val = box.get(_storageKey('mascot_outfit'));
        if (val is Map) {
          return MascotOutfit.fromJson(Map<String, dynamic>.from(val));
        }
      }
    } catch (_) {}
    return const MascotOutfit();
  }

  /// Returns true when the current user has a persisted outfit saved locally.
  static bool hasLocalOutfitForActiveUser() {
    try {
      if (Hive.isBoxOpen(_boxKey)) {
        final box = Hive.box<dynamic>(_boxKey);
        return box.containsKey(_storageKey('mascot_outfit'));
      }
    } catch (_) {}
    return false;
  }

  /// Returns true when the current user has a persisted mascot name saved locally.
  static bool hasLocalNameForActiveUser() {
    try {
      if (Hive.isBoxOpen(_boxKey)) {
        final box = Hive.box<dynamic>(_boxKey);
        return box.containsKey(_storageKey('mascot_name'));
      }
    } catch (_) {}
    return false;
  }

  static Future<void> setOutfit(MascotOutfit newOutfit, {bool syncCloud = true}) async {
    if (MascotSessionManager.isGuestMode) return;
    outfitNotifier.value = newOutfit;
    await _persist('mascot_outfit', newOutfit.toJson());
    if (syncCloud) {
      MascotGameService.pushCloudState();
    }
  }

  /// Reloads all settings and outfit from Hive storage if the box was opened after bootstrap.
  static void reloadFromStorage() {
    outfitNotifier.value = _readOutfit();
    nameNotifier.value = _readString('mascot_name', 'Notey');
    companionNotifier.value = _readCompanionInitial();
    soundNotifier.value = _readBool('mascot_sound_enabled', true);
    volumeNotifier.value = _readDouble('mascot_volume', 1.0);
    hapticNotifier.value = _readBool('mascot_haptic_enabled', true);
    moodBudgetNotifier.value = _readBool('mascot_mood_budget', true);
    idleAnticsNotifier.value = _readBool('mascot_idle_antics', true);
  }

  /// Resets in-memory customization for Guest Mode without touching saved user keys.
  static void resetForGuest() {
    outfitNotifier.value = const MascotOutfit();
    nameNotifier.value = 'Notey';
    companionNotifier.value = true;
    moodBudgetNotifier.value = true;
    idleAnticsNotifier.value = true;
    soundNotifier.value = _readBool('mascot_sound_enabled', true);
    volumeNotifier.value = _readDouble('mascot_volume', 1.0);
    hapticNotifier.value = _readBool('mascot_haptic_enabled', true);
  }

  static Future<void> setName(String newName, {bool syncCloud = true}) async {
    if (MascotSessionManager.isGuestMode) return;
    final trimmed = newName.trim();
    if (trimmed.isEmpty) return;
    nameNotifier.value = trimmed;
    await _persist('mascot_name', trimmed);
    if (syncCloud) {
      MascotGameService.pushCloudState();
    }
  }

  static Future<void> setCompanionEnabled(bool value) async {
    companionNotifier.value = value;
    if (!MascotSessionManager.isGuestMode) {
      await _persist('mascot_companion_enabled', value);
    }
  }

  static Future<void> setSoundEnabled(bool value) async {
    soundNotifier.value = value;
    await _persist('mascot_sound_enabled', value);
  }

  static Future<void> setVolume(double value) async {
    final clamped = value.clamp(0.0, 1.0);
    volumeNotifier.value = clamped;
    await _persist('mascot_volume', clamped);
  }

  static Future<void> setHapticEnabled(bool value) async {
    hapticNotifier.value = value;
    await _persist('mascot_haptic_enabled', value);
  }

  static Future<void> setMoodFollowsBudget(bool value) async {
    moodBudgetNotifier.value = value;
    if (!MascotSessionManager.isGuestMode) {
      await _persist('mascot_mood_budget', value);
    }
  }

  static Future<void> setIdleAnticsEnabled(bool value) async {
    idleAnticsNotifier.value = value;
    if (!MascotSessionManager.isGuestMode) {
      await _persist('mascot_idle_antics', value);
    }
  }

  static Future<void> _persist(String key, dynamic value) async {
    try {
      if (Hive.isBoxOpen(_boxKey)) {
        final box = Hive.box<dynamic>(_boxKey);
        await box.put(_storageKey(key), value);
      }
    } catch (_) {}
  }
}
