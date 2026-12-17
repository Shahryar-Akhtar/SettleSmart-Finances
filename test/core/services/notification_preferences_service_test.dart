import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:homehq/core/services/notification_preferences_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('NotificationPreferencesService Unit Tests', () {
    test('Default values and initial state are defined properly', () {
      expect(NotificationPreferencesService.masterNotifier.value, isNotNull);
      expect(NotificationPreferencesService.dailyChoreBriefingNotifier.value, isNotNull);
      expect(NotificationPreferencesService.dailyChoreBriefingTimeNotifier.value, isNotNull);
      expect(NotificationPreferencesService.dailyChoreBriefingTime.hour, equals(9));
      expect(NotificationPreferencesService.dailyChoreBriefingTime.minute, equals(0));
      expect(NotificationPreferencesService.choreAlarmsEnabled, isTrue);
      expect(NotificationPreferencesService.expenseDueRemindersEnabled, isTrue);
      expect(NotificationPreferencesService.expenseSplitAlertsEnabled, isTrue);
      expect(NotificationPreferencesService.budgetThresholdAlertsEnabled, isTrue);
    });

    test('Toggling preferences updates notifiers and permission evaluation', () async {
      await NotificationPreferencesService.setMasterEnabled(true);
      await NotificationPreferencesService.setDailyChoreBriefingEnabled(true);
      await NotificationPreferencesService.setChoreAlarmsEnabled(true);
      await NotificationPreferencesService.setExpenseDueRemindersEnabled(true);
      await NotificationPreferencesService.setExpenseSplitAlertsEnabled(true);
      await NotificationPreferencesService.setBudgetThresholdAlertsEnabled(true);

      expect(NotificationPreferencesService.canShowChoreBriefing, isTrue);
      expect(NotificationPreferencesService.canShowChoreAlarm, isTrue);
      expect(NotificationPreferencesService.canShowExpenseReminder, isTrue);
      expect(NotificationPreferencesService.canShowExpenseSplit, isTrue);
      expect(NotificationPreferencesService.canShowBudgetAlert, isTrue);

      // Disable individual preference
      await NotificationPreferencesService.setExpenseDueRemindersEnabled(false);
      expect(NotificationPreferencesService.expenseDueRemindersEnabled, isFalse);
      expect(NotificationPreferencesService.canShowExpenseReminder, isFalse);
      // Others remain unaffected
      expect(NotificationPreferencesService.canShowChoreAlarm, isTrue);

      // Master switch muting overrides everything
      await NotificationPreferencesService.setMasterEnabled(false);
      expect(NotificationPreferencesService.canShowChoreBriefing, isFalse);
      expect(NotificationPreferencesService.canShowChoreAlarm, isFalse);
      expect(NotificationPreferencesService.canShowExpenseReminder, isFalse);
      expect(NotificationPreferencesService.canShowExpenseSplit, isFalse);
      expect(NotificationPreferencesService.canShowBudgetAlert, isFalse);

      // Re-enable master switch
      await NotificationPreferencesService.setMasterEnabled(true);
      await NotificationPreferencesService.setExpenseDueRemindersEnabled(true);
      expect(NotificationPreferencesService.canShowExpenseReminder, isTrue);
    });

    test('Daily chore briefing time can be updated', () async {
      const customTime = TimeOfDay(hour: 8, minute: 30);
      await NotificationPreferencesService.setDailyChoreBriefingTime(customTime);
      expect(NotificationPreferencesService.dailyChoreBriefingTime.hour, equals(8));
      expect(NotificationPreferencesService.dailyChoreBriefingTime.minute, equals(30));

      // Reset to 9:00 AM
      await NotificationPreferencesService.setDailyChoreBriefingTime(const TimeOfDay(hour: 9, minute: 0));
      expect(NotificationPreferencesService.dailyChoreBriefingTime.hour, equals(9));
      expect(NotificationPreferencesService.dailyChoreBriefingTime.minute, equals(0));
    });
  });
}
