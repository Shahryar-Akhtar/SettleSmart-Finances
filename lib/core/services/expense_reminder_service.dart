import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/timezone.dart' as tz;
import 'package:homehq/core/services/notification_preferences_service.dart';
import 'package:homehq/features/expense/domain/entities/expense.dart';
import 'package:homehq/features/budget/services/budget_service.dart';

/// Service dedicated to scheduling and handling Expense & Bill alarms,
/// upcoming payment reminders, and budget threshold warnings.
/// Uses [AndroidScheduleMode.exactAllowWhileIdle] with [SCHEDULE_EXACT_ALARM]
/// to ensure precision at the designated minute, falling back to inexact if needed.
class ExpenseReminderService {
  ExpenseReminderService._();

  static final FlutterLocalNotificationsPlugin _notifications =
      FlutterLocalNotificationsPlugin();

  static const String alarmChannelId = 'settlesmart_bill_alarms_v3';
  static const String alertChannelId = 'settlesmart_budget_alerts_v2';
  static const String alarmSoundName = 'settlesmart_alarm_chime';

  static Future<void> initializeChannels() async {
    final androidImplementation = _notifications.resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin>();
    if (androidImplementation == null) return;

    // Delete legacy channel so Android re-registers the new escalating alarm chime
    await androidImplementation.deleteNotificationChannel(channelId: 'settlesmart_bill_alarms_v2');

    const alarmChannel = AndroidNotificationChannel(
      alarmChannelId,
      'Expense & Bill Alarms',
      description: 'Loud escalating alarm sound for upcoming bills and expenses',
      importance: Importance.max,
      playSound: true,
      enableVibration: true,
      showBadge: true,
      sound: RawResourceAndroidNotificationSound(alarmSoundName),
      audioAttributesUsage: AudioAttributesUsage.alarm,
    );

    const alertChannel = AndroidNotificationChannel(
      alertChannelId,
      'Budget & Spending Alerts',
      description: 'Important notifications when reaching 80% or 100% of your budget',
      importance: Importance.high,
      playSound: true,
      enableVibration: true,
      showBadge: true,
    );

    await androidImplementation.createNotificationChannel(alarmChannel);
    await androidImplementation.createNotificationChannel(alertChannel);
  }

  /// Schedules a designated-hour alarm for an expense or bill.
  static Future<void> scheduleExpenseAlarm({
    required String expenseId,
    required String title,
    required double amount,
    required String currencySymbol,
    required DateTime reminderDateTime,
    String? spaceName,
  }) async {
    if (!NotificationPreferencesService.canShowExpenseReminder) return;

    // Check if the scheduled time is in the past
    if (reminderDateTime.isBefore(DateTime.now())) {
      debugPrint('[ExpenseReminderService] Skipping bill alarm in past: $reminderDateTime');
      return;
    }

    final notifId = ('exp_$expenseId').hashCode.abs() % 2147483647;
    final tzDate = tz.TZDateTime.from(reminderDateTime, tz.local);

    final formattedAmount = '$currencySymbol${amount.toStringAsFixed(amount.truncateToDouble() == amount ? 0 : 2)}';
    final spaceSuffix = spaceName != null && spaceName.isNotEmpty ? ' ($spaceName)' : '';

    const details = NotificationDetails(
      android: AndroidNotificationDetails(
        alarmChannelId,
        'Expense & Bill Alarms',
        channelDescription: 'Loud escalating alarm sound for upcoming bills and expenses',
        importance: Importance.max,
        priority: Priority.max,
        playSound: true,
        enableVibration: true,
        autoCancel: true,
        sound: RawResourceAndroidNotificationSound(alarmSoundName),
        audioAttributesUsage: AudioAttributesUsage.alarm,
        category: AndroidNotificationCategory.alarm,
        visibility: NotificationVisibility.public,
        icon: '@drawable/ic_notification',
        largeIcon: DrawableResourceAndroidBitmap('@drawable/ic_notification_large'),
        actions: <AndroidNotificationAction>[
          AndroidNotificationAction(
            'dismiss_alarm',
            'Dismiss',
            cancelNotification: true,
            showsUserInterface: false,
          ),
        ],
      ),
      iOS: DarwinNotificationDetails(
        presentAlert: true,
        presentBadge: true,
        presentSound: true,
        sound: '$alarmSoundName.wav',
        interruptionLevel: InterruptionLevel.timeSensitive,
      ),
    );

    try {
      await _notifications.zonedSchedule(
        id: notifId,
        title: '💸 Bill Due Alarm: $title$spaceSuffix',
        body: 'Upcoming expense payment of $formattedAmount is due now.',
        scheduledDate: tzDate,
        notificationDetails: details,
        androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
      );
    } catch (e) {
      debugPrint('[ExpenseReminderService] exactAllowWhileIdle failed, falling back to inexact: $e');
      try {
        await _notifications.zonedSchedule(
          id: notifId,
          title: '💸 Bill Due Alarm: $title$spaceSuffix',
          body: 'Upcoming expense payment of $formattedAmount is due now.',
          scheduledDate: tzDate,
          notificationDetails: details,
          androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        );
      } catch (fallbackError) {
        debugPrint('[ExpenseReminderService] Error scheduling expense alarm: $fallbackError');
      }
    }
  }

  /// Cancels an expense alarm.
  static Future<void> cancelExpenseAlarm(String expenseId) async {
    final notifId = ('exp_$expenseId').hashCode.abs() % 2147483647;
    try {
      await _notifications.cancel(id: notifId);
    } catch (_) {}
  }

  /// Convenience helper to check thresholds directly by householdId.
  static Future<void> checkAndNotifyBudgetThreshold({
    required String householdId,
    required String currencySymbol,
    String? spaceName,
  }) async {
    try {
      var budgetData = BudgetService().getCachedData(householdId);
      budgetData ??= await BudgetService().computeBudgetData(householdId);
      await checkBudgetThresholds(
        budgetData: budgetData,
        spaceName: spaceName ?? (householdId.isEmpty ? 'Personal' : 'Current Space'),
        currencySymbol: currencySymbol,
      );
    } catch (e) {
      debugPrint('[ExpenseReminderService] Error checking budget threshold: $e');
    }
  }

  /// Evaluates monthly budget threshold warnings (80% and 100%).
  static Future<void> checkBudgetThresholds({
    required BudgetData budgetData,
    required String spaceName,
    required String currencySymbol,
  }) async {
    if (!NotificationPreferencesService.canShowBudgetAlert) return;
    if (budgetData.effectiveBudget <= 0) return;

    final ratio = budgetData.spentThisMonth / budgetData.effectiveBudget;
    final notifId = ('budget_alert_$spaceName').hashCode.abs() % 2147483647;

    String? title;
    String? body;

    if (ratio >= 1.0) {
      title = '⚠️ Budget Limit Reached ($spaceName)';
      body = 'You have reached 100% of your budget ($currencySymbol${budgetData.effectiveBudget.toStringAsFixed(0)}). Caution advised for further spends.';
    } else if (ratio >= 0.8) {
      title = '📊 Budget Notice: 80% Used ($spaceName)';
      body = 'You have used ${(ratio * 100).toInt()}% of your monthly disposable budget.';
    }

    if (title != null && body != null) {
      const details = NotificationDetails(
        android: AndroidNotificationDetails(
          alertChannelId,
          'Budget & Spending Alerts',
          channelDescription: 'Important notifications when reaching 80% or 100% of your budget',
          importance: Importance.high,
          priority: Priority.high,
          playSound: true,
          enableVibration: true,
          visibility: NotificationVisibility.public,
          icon: '@drawable/ic_notification',
          largeIcon: DrawableResourceAndroidBitmap('@drawable/ic_notification_large'),
        ),
        iOS: DarwinNotificationDetails(
          presentAlert: true,
          presentBadge: true,
          presentSound: true,
        ),
      );

      try {
        await _notifications.show(
          id: notifId,
          title: title,
          body: body,
          notificationDetails: details,
        );
      } catch (_) {}
    }
  }

  /// Sends a local notification when an expense split involves the current user.
  static Future<void> notifyExpenseSplit({
    required Expense expense,
    required String currentUserId,
    required String currencySymbol,
    String? spaceName,
  }) async {
    if (!NotificationPreferencesService.canShowExpenseSplit) return;
    if (!expense.splits.containsKey(currentUserId)) return;
    if (expense.paidBy.containsKey(currentUserId)) return; // user paid for it

    final myShare = (expense.splits[currentUserId] as num?)?.toDouble() ?? 0.0;
    if (myShare <= 0) return;

    final notifId = ('split_${expense.id}').hashCode.abs() % 2147483647;
    final spaceSuffix = spaceName != null && spaceName.isNotEmpty ? ' in $spaceName' : '';
    final formattedShare = '$currencySymbol${myShare.toStringAsFixed(myShare.truncateToDouble() == myShare ? 0 : 2)}';

    const details = NotificationDetails(
      android: AndroidNotificationDetails(
        alertChannelId,
        'Budget & Spending Alerts',
        channelDescription: 'Important notifications when reaching 80% or 100% of your budget',
        importance: Importance.high,
        priority: Priority.high,
        playSound: true,
        enableVibration: true,
        visibility: NotificationVisibility.public,
        icon: '@drawable/ic_notification',
        largeIcon: DrawableResourceAndroidBitmap('@drawable/ic_notification_large'),
      ),
      iOS: DarwinNotificationDetails(
        presentAlert: true,
        presentBadge: true,
        presentSound: true,
      ),
    );

    try {
      await _notifications.show(
        id: notifId,
        title: 'New Shared Expense$spaceSuffix',
        body: '${expense.title}: Your share is $formattedShare',
        notificationDetails: details,
      );
    } catch (_) {}
  }
}
