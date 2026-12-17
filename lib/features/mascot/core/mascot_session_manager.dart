import 'package:flutter/foundation.dart';
import 'package:hive_ce_flutter/hive_flutter.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'mascot_game_service.dart';
import 'mascot_settings_service.dart';
import 'mascot_streak_service.dart';

/// Coordinates per-account mascot state isolation and Guest Mode resets.
///
/// - When authenticated (`uid != null`), mascot customization, name, streak,
///   coins, mini-game scores, and unlocks are isolated per `uid` in Hive and
///   synchronized with Supabase `userMetadata`.
/// - When logged out / in Guest Mode, mascot customization and streak progress
///   reset immediately in memory to a plain, uncustomized Notey with zero
///   knowledge of any previously signed-in user, without deleting that user's
///   saved data so re-logging in restores everything cleanly.
class MascotSessionManager {
  MascotSessionManager._();

  static const String _boxKey = 'settings_box';
  static const String _legacyMigratedKey = 'mascot_legacy_migrated_v1';

  static String? _activeUserId;
  static bool _isGuestMode = false;

  static String? get activeUserId => _activeUserId;
  static bool get isGuestMode => _isGuestMode;

  /// Returns a storage key scoped to the active authenticated user ID, or
  /// the base key when running without an active user session (e.g. unit tests).
  static String scopedKey(String baseKey, [String? uid]) {
    final effectiveUid = uid ?? _activeUserId;
    if (effectiveUid != null && effectiveUid.isNotEmpty) {
      return '${baseKey}_$effectiveUid';
    }
    return baseKey;
  }

  /// Synchronously switches all mascot services to [uid] using cached Hive data.
  /// Safe to call during constructor initialization before first UI frame.
  static void activateUserSync(String uid) {
    if (uid.isEmpty) {
      activateGuestSync();
      return;
    }
    _activeUserId = uid;
    _isGuestMode = false;
    _migrateLegacyKeysOnce(uid);
    MascotSettingsService.reloadFromStorage();
    MascotStreakService.reloadFromStorage();
    MascotGameService.reloadFromStorage();
  }

  /// Activates [uid] locally and synchronizes customization, streak, coins,
  /// high scores, and unlocks with Supabase cloud metadata.
  static Future<void> activateUser(String uid) async {
    activateUserSync(uid);
    await MascotGameService.initialize();
    await MascotGameService.syncWithCloud();
  }

  /// Synchronously switches all mascot services into clean Guest Mode defaults
  /// without erasing any authenticated user's `uid`-scoped Hive entries.
  static void activateGuestSync() {
    _activeUserId = null;
    _isGuestMode = true;
    MascotSettingsService.resetForGuest();
    MascotStreakService.resetForGuest();
    MascotGameService.resetForGuest();
  }

  /// Switches to Guest Mode cleanly on sign-out / delete-account / unauthenticated.
  static Future<void> activateGuest() async {
    activateGuestSync();
  }

  /// Pushes current outfit, name, streak, coins, scores, and unlocks to Supabase.
  static Future<void> syncCloudForCurrentUser() async {
    if (_isGuestMode || _activeUserId == null) return;
    await MascotGameService.syncWithCloud();
  }

  /// Migrates legacy unscoped `mascot_*` Hive keys from earlier app versions
  /// exactly once to the first authenticated user's namespace so subsequent
  /// Guest sessions or different accounts never inherit them.
  static void _migrateLegacyKeysOnce(String uid) {
    try {
      if (!Hive.isBoxOpen(_boxKey)) return;
      final box = Hive.box<dynamic>(_boxKey);
      if (box.get(_legacyMigratedKey) == true) return;

      const legacyKeys = [
        'mascot_outfit',
        'mascot_name',
        'mascot_companion_enabled',
        'mascot_sound_enabled',
        'mascot_volume',
        'mascot_haptic_enabled',
        'mascot_mood_budget',
        'mascot_idle_antics',
        'mascot_streak_days',
        'mascot_last_interacted_day',
        'mascot_last_visit_timestamp',
        'mascot_coins_total',
        'mascot_best_coin_catch',
        'mascot_best_pad_memory',
        'mascot_streak_coins_granted_day',
        'mascot_unlocked_items',
      ];

      bool migratedAny = false;
      for (final key in legacyKeys) {
        if (box.containsKey(key)) {
          final targetKey = '${key}_$uid';
          if (!box.containsKey(targetKey)) {
            box.put(targetKey, box.get(key));
          }
          box.delete(key);
          migratedAny = true;
        }
      }

      if (migratedAny || box.containsKey('mascot_outfit_$uid')) {
        box.put(_legacyMigratedKey, true);
      } else {
        box.put(_legacyMigratedKey, true);
      }
    } catch (e) {
      debugPrint('Mascot legacy migration skipped: $e');
    }
  }

  /// Convenience helper for restoring from an already-authenticated Supabase user.
  static void syncFromSupabaseSessionIfNeeded() {
    try {
      final user = Supabase.instance.client.auth.currentUser;
      if (user != null) {
        activateUserSync(user.id);
      } else {
        activateGuestSync();
      }
    } catch (_) {}
  }

  @visibleForTesting
  static void resetForTest() {
    _activeUserId = null;
    _isGuestMode = false;
  }
}
