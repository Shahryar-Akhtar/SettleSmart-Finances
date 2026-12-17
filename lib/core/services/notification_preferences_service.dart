import 'package:flutter/material.dart';
import 'package:hive_ce_flutter/hive_flutter.dart';

/// Central service managing fine-grained notification preferences.
/// Replaces random, unwanted push notifications with deterministic user preferences.
class NotificationPreferencesService {
  NotificationPreferencesService._();

  static const String _boxKey = 'settings_box';

  // --- ValueNotifiers for reactive UI ---
  static final ValueNotifier<bool> masterNotifier =
      ValueNotifier<bool>(_readBool('notificationsEnabled', true));

  static final ValueNotifier<bool> dailyChoreBriefingNotifier =
      ValueNotifier<bool>(_readBool('notif_chore_briefing_enabled', true));

  static final ValueNotifier<TimeOfDay> dailyChoreBriefingTimeNotifier =
      ValueNotifier<TimeOfDay>(_readTime('notif_chore_briefing_time', const TimeOfDay(hour: 9, minute: 0)));

  static final ValueNotifier<bool> choreAlarmsNotifier =
      ValueNotifier<bool>(_readBool('notif_chore_alarms_enabled', true));

  static final ValueNotifier<bool> expenseDueRemindersNotifier =
      ValueNotifier<bool>(_readBool('notif_expense_reminders_enabled', true));

  static final ValueNotifier<bool> expenseSplitAlertsNotifier =
      ValueNotifier<bool>(_readBool('notif_expense_split_alerts_enabled', true));

  static final ValueNotifier<bool> budgetThresholdAlertsNotifier =
      ValueNotifier<bool>(_readBool('notif_budget_threshold_enabled', true));

  static final ValueNotifier<bool> paymentRequestsNotifier =
      ValueNotifier<bool>(_readBool('notif_payment_requests_enabled', true));

  static final ValueNotifier<bool> spaceInvitesNotifier =
      ValueNotifier<bool>(_readBool('notif_space_invites_enabled', true));

  static final ValueNotifier<bool> spaceMessagesNotifier =
      ValueNotifier<bool>(_readBool('notif_space_messages_enabled', true));

  // --- Getters ---
  static bool get masterEnabled => masterNotifier.value;
  static bool get dailyChoreBriefingEnabled => dailyChoreBriefingNotifier.value;
  static TimeOfDay get dailyChoreBriefingTime => dailyChoreBriefingTimeNotifier.value;
  static bool get choreAlarmsEnabled => choreAlarmsNotifier.value;
  static bool get expenseDueRemindersEnabled => expenseDueRemindersNotifier.value;
  static bool get expenseSplitAlertsEnabled => expenseSplitAlertsNotifier.value;
  static bool get budgetThresholdAlertsEnabled => budgetThresholdAlertsNotifier.value;
  static bool get paymentRequestsEnabled => paymentRequestsNotifier.value;
  static bool get spaceInvitesEnabled => spaceInvitesNotifier.value;
  static bool get spaceMessagesEnabled => spaceMessagesNotifier.value;

  // Permission evaluation helpers
  static bool get canShowChoreBriefing => masterEnabled && dailyChoreBriefingEnabled;
  static bool get canShowChoreAlarm => masterEnabled && choreAlarmsEnabled;
  static bool get canShowExpenseReminder => masterEnabled && expenseDueRemindersEnabled;
  static bool get canShowExpenseSplit => masterEnabled && expenseSplitAlertsEnabled;
  static bool get canShowBudgetAlert => masterEnabled && budgetThresholdAlertsEnabled;
  static bool get canShowPaymentRequest => masterEnabled && paymentRequestsEnabled;
  static bool get canShowSpaceInvite => masterEnabled && spaceInvitesEnabled;
  static bool get canShowSpaceMessage => masterEnabled && spaceMessagesEnabled;

  // --- Persistence helpers ---
  static bool _readBool(String key, bool defaultValue) {
    try {
      if (Hive.isBoxOpen(_boxKey)) {
        final box = Hive.box<dynamic>(_boxKey);
        final val = box.get(key);
        if (val is bool) return val;
      }
    } catch (_) {}
    return defaultValue;
  }

  static TimeOfDay _readTime(String key, TimeOfDay defaultTime) {
    try {
      if (Hive.isBoxOpen(_boxKey)) {
        final box = Hive.box<dynamic>(_boxKey);
        final val = box.get(key);
        if (val is String && val.contains(':')) {
          final parts = val.split(':');
          final h = int.tryParse(parts[0]);
          final m = int.tryParse(parts[1]);
          if (h != null && m != null) {
            return TimeOfDay(hour: h, minute: m);
          }
        }
      }
    } catch (_) {}
    return defaultTime;
  }

  static Future<void> _persist(String key, dynamic value) async {
    try {
      if (Hive.isBoxOpen(_boxKey)) {
        final box = Hive.box<dynamic>(_boxKey);
        await box.put(key, value);
      }
    } catch (_) {}
  }

  // --- Setters ---
  static Future<void> setMasterEnabled(bool value) async {
    masterNotifier.value = value;
    await _persist('notificationsEnabled', value);
  }

  static Future<void> setDailyChoreBriefingEnabled(bool value) async {
    dailyChoreBriefingNotifier.value = value;
    await _persist('notif_chore_briefing_enabled', value);
  }

  static Future<void> setDailyChoreBriefingTime(TimeOfDay time) async {
    dailyChoreBriefingTimeNotifier.value = time;
    await _persist('notif_chore_briefing_time', '${time.hour}:${time.minute}');
  }

  static Future<void> setChoreAlarmsEnabled(bool value) async {
    choreAlarmsNotifier.value = value;
    await _persist('notif_chore_alarms_enabled', value);
  }

  static Future<void> setExpenseDueRemindersEnabled(bool value) async {
    expenseDueRemindersNotifier.value = value;
    await _persist('notif_expense_reminders_enabled', value);
  }

  static Future<void> setExpenseSplitAlertsEnabled(bool value) async {
    expenseSplitAlertsNotifier.value = value;
    await _persist('notif_expense_split_alerts_enabled', value);
  }

  static Future<void> setBudgetThresholdAlertsEnabled(bool value) async {
    budgetThresholdAlertsNotifier.value = value;
    await _persist('notif_budget_threshold_enabled', value);
  }

  static Future<void> setPaymentRequestsEnabled(bool value) async {
    paymentRequestsNotifier.value = value;
    await _persist('notif_payment_requests_enabled', value);
  }

  static Future<void> setSpaceInvitesEnabled(bool value) async {
    spaceInvitesNotifier.value = value;
    await _persist('notif_space_invites_enabled', value);
  }

  static Future<void> setSpaceMessagesEnabled(bool value) async {
    spaceMessagesNotifier.value = value;
    await _persist('notif_space_messages_enabled', value);
  }
}
