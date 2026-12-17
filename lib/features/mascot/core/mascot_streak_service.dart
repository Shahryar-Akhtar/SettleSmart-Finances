import 'package:flutter/foundation.dart';
import 'package:hive_ce_flutter/hive_flutter.dart';
import 'mascot_game_service.dart';
import 'mascot_session_manager.dart';

/// Central streak service for SettleSmart's mascot companion.
/// Implements a daily personal streak cycle (visit daily to keep the flame alive).
/// Ensures real-time streak synchronization between the Home Dashboard, the Smart Budget
/// card hub, and friend profiles.
class MascotStreakService {
  MascotStreakService._();

  static const String _boxKey = 'settings_box';
  static const String _streakKey = 'mascot_streak_days';
  static const String _lastDayKey = 'mascot_last_interacted_day';
  static const String _lastVisitTimestampKey = 'mascot_last_visit_timestamp';

  /// Grace period window in hours to maintain the personal streak.
  static const int streakWindowHours = 24;

  // ValueNotifier for instant reactive UI updates across pages
  static final ValueNotifier<int> streakNotifier = ValueNotifier<int>(_readInitialStreak());

  static int get streak => streakNotifier.value;

  static String get _scopedStreakKey => MascotSessionManager.scopedKey(_streakKey);
  static String get _scopedLastDayKey => MascotSessionManager.scopedKey(_lastDayKey);
  static String get _scopedLastVisitTimestampKey =>
      MascotSessionManager.scopedKey(_lastVisitTimestampKey);

  static String? get lastInteractedDay {
    if (MascotSessionManager.isGuestMode) return null;
    try {
      if (Hive.isBoxOpen(_boxKey)) {
        final box = Hive.box<dynamic>(_boxKey);
        return box.get(_scopedLastDayKey) as String?;
      }
    } catch (_) {}
    return null;
  }

  static void reloadFromStorage() {
    streakNotifier.value = _readInitialStreak();
  }

  static void resetForGuest() {
    streakNotifier.value = 1;
  }

  static int _readInitialStreak() {
    if (MascotSessionManager.isGuestMode) return 1;
    try {
      if (Hive.isBoxOpen(_boxKey)) {
        final box = Hive.box<dynamic>(_boxKey);
        final stored = box.get(_scopedStreakKey);
        if (stored is int) return stored;
      }
    } catch (_) {}
    return 1;
  }

  static bool isInteractedToday() {
    if (MascotSessionManager.isGuestMode) return false;
    try {
      if (Hive.isBoxOpen(_boxKey)) {
        final box = Hive.box<dynamic>(_boxKey);
        final lastDay = box.get(_scopedLastDayKey) as String?;
        final todayKey = DateTime.now().toIso8601String().substring(0, 10);
        return lastDay == todayKey;
      }
    } catch (_) {}
    return false;
  }

  /// Calculates remaining time until midnight (the end of the current calendar day).
  /// This provides a dynamic, non-hardcoded countdown that accurately updates every hour/minute.
  static Duration timeRemainingInStreak() {
    final now = DateTime.now();
    final endOfDay = DateTime(now.year, now.month, now.day, 23, 59, 59);
    final remaining = endOfDay.difference(now);
    return remaining.isNegative ? Duration.zero : remaining;
  }

  /// Records an app visit or interaction and manages the daily streak cycle.
  /// - Consecutive calendar day (diffDays == 1): increments streak.
  /// - Same calendar day (diffDays == 0): preserves streak and awards daily coins.
  /// - Missed a whole day (diffDays > 1): resets streak to 1.
  static Future<bool> recordAppVisit() async {
    if (MascotSessionManager.isGuestMode) return false;
    final now = DateTime.now();
    final todayKey = now.toIso8601String().substring(0, 10);
    try {
      if (Hive.isBoxOpen(_boxKey)) {
        final box = Hive.box<dynamic>(_boxKey);
        final lastDay = box.get(_scopedLastDayKey) as String?;
        final current = (box.get(_scopedStreakKey, defaultValue: 1) as int?) ?? 1;

        if (lastDay != null) {
          final lastDate = DateTime.tryParse(lastDay);
          if (lastDate != null) {
            final todayDate = DateTime(now.year, now.month, now.day);
            final lastCalendarDate = DateTime(lastDate.year, lastDate.month, lastDate.day);
            final diffDays = todayDate.difference(lastCalendarDate).inDays;

            if (diffDays == 1) {
              // Exact consecutive calendar day -> streak increment!
              final newStreak = current + 1;
              await box.put(_scopedStreakKey, newStreak);
              await box.put(_scopedLastDayKey, todayKey);
              await box.put(_scopedLastVisitTimestampKey, now.toIso8601String());
              streakNotifier.value = newStreak;
              await MascotGameService.checkAndAwardStreakCoins(newStreak);
              MascotGameService.pushCloudState();
              return true;
            } else if (diffDays > 1) {
              // Missed at least one whole calendar day -> reset streak to 1
              await box.put(_scopedStreakKey, 1);
              await box.put(_scopedLastDayKey, todayKey);
              await box.put(_scopedLastVisitTimestampKey, now.toIso8601String());
              streakNotifier.value = 1;
              await MascotGameService.checkAndAwardStreakCoins(1);
              MascotGameService.pushCloudState();
              return false;
            } else {
              // Same calendar day visit -> preserve streak and ensure coins awarded
              await MascotGameService.checkAndAwardStreakCoins(current);
              return false;
            }
          }
        }

        // First recorded visit
        final initial = current > 0 ? current : 1;
        await box.put(_scopedStreakKey, initial);
        await box.put(_scopedLastDayKey, todayKey);
        await box.put(_scopedLastVisitTimestampKey, now.toIso8601String());
        streakNotifier.value = initial;
        await MascotGameService.checkAndAwardStreakCoins(initial);
        MascotGameService.pushCloudState();
      }
    } catch (_) {}
    return false;
  }

  /// Records an interaction and updates streak.
  static Future<bool> recordInteraction() async {
    if (MascotSessionManager.isGuestMode) return false;
    return recordAppVisit();
  }

  /// Manually set or restore streak (e.g. cloud restore or tests).
  static Future<void> setStreak(
    int streak, {
    String? lastDay,
    bool awardCoins = true,
  }) async {
    if (MascotSessionManager.isGuestMode) return;
    streakNotifier.value = streak;
    try {
      if (Hive.isBoxOpen(_boxKey)) {
        final box = Hive.box<dynamic>(_boxKey);
        await box.put(_scopedStreakKey, streak);
        if (lastDay != null) {
          await box.put(_scopedLastDayKey, lastDay);
        }
        await box.put(_scopedLastVisitTimestampKey, DateTime.now().toIso8601String());
      }
    } catch (_) {}
    if (awardCoins) {
      await MascotGameService.checkAndAwardStreakCoins(streak);
    }
  }
}
