import 'package:homehq/features/chore/domain/entities/chore.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:homehq/features/chore/data/models/chore_model.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter/material.dart';
import 'package:timezone/timezone.dart' as tz;
import 'package:timezone/data/latest.dart' as tz;
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:homehq/core/services/notification_preferences_service.dart';
import 'package:homehq/core/services/expense_reminder_service.dart';

@pragma('vm:entry-point')
void _notificationTapBackground(NotificationResponse notificationResponse) {
  if (notificationResponse.id != null) {
    FlutterLocalNotificationsPlugin().cancel(id: notificationResponse.id!);
  }
}

class ChoreReminderService {
  static final FlutterLocalNotificationsPlugin _notifications =
      FlutterLocalNotificationsPlugin();

  static const String choreAlarmChannelId = 'settlesmart_chore_alarms_v3';
  static const String dailyChoreChannelId = 'settlesmart_daily_brief_v2';
  static const String alarmSoundName = 'settlesmart_alarm_chime';

  static bool _areNotificationsEnabled() {
    return NotificationPreferencesService.masterEnabled;
  }

  static Future<void> initialize() async {
    tz.initializeTimeZones();
    try {
      final timeZoneName = await FlutterTimezone.getLocalTimezone();
      tz.setLocalLocation(tz.getLocation(timeZoneName.identifier));
    } catch (e) {
      debugPrint('[ChoreReminderService] Timezone initialization fallback: $e');
    }

    const androidSettings = AndroidInitializationSettings('@drawable/ic_notification');
    const iosSettings = DarwinInitializationSettings(
      requestAlertPermission: true,
      requestBadgePermission: true,
      requestSoundPermission: true,
    );
    const settings = InitializationSettings(
      android: androidSettings,
      iOS: iosSettings,
    );
    await _notifications.initialize(
      settings: settings,
      onDidReceiveNotificationResponse: (NotificationResponse response) {
        if (response.id != null) {
          _notifications.cancel(id: response.id!);
        }
      },
      onDidReceiveBackgroundNotificationResponse: _notificationTapBackground,
    );

    final androidImplementation =
        _notifications.resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin>();
    await androidImplementation?.requestNotificationsPermission();
    await androidImplementation?.requestExactAlarmsPermission();

    // Delete legacy channel so Android re-registers the new escalating alarm chime
    await androidImplementation?.deleteNotificationChannel(channelId: 'settlesmart_chore_alarms_v2');

    // High-priority exact alarm channel for designated chore alarm hours with 18.5s escalating chime
    const choreAlarmChannel = AndroidNotificationChannel(
      choreAlarmChannelId,
      'Chore Alarms & Timers',
      description: '18-second escalating alarm chime for scheduled chores',
      importance: Importance.max,
      playSound: true,
      enableVibration: true,
      showBadge: true,
      sound: RawResourceAndroidNotificationSound(alarmSoundName),
      audioAttributesUsage: AudioAttributesUsage.alarm,
    );

    // 9:00 AM daily briefing channel
    const dailyChoreChannel = AndroidNotificationChannel(
      dailyChoreChannelId,
      'Daily Chore Briefing',
      description: '9:00 AM daily briefing for chores due today',
      importance: Importance.max,
      playSound: true,
      enableVibration: true,
      showBadge: true,
    );

    await androidImplementation?.createNotificationChannel(choreAlarmChannel);
    await androidImplementation?.createNotificationChannel(dailyChoreChannel);

    // Initialize expense & budget channels
    await ExpenseReminderService.initializeChannels();
  }

  static Future<bool> requestExactAlarmsPermission() async {
    try {
      final android = _notifications.resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>();
      return (await android?.requestExactAlarmsPermission()) ?? true;
    } catch (_) {
      return true;
    }
  }

  /// Triggers a test alarm scheduled [delaySeconds] into the future to verify device sound & pop-up
  static Future<bool> testAlarm({int delaySeconds = 5}) async {
    try {
      final now = DateTime.now();
      final fireTime = now.add(Duration(seconds: delaySeconds));
      final tzFireTime = tz.TZDateTime.from(fireTime, tz.local);

      const testId = 999991;
      const details = NotificationDetails(
        android: AndroidNotificationDetails(
          choreAlarmChannelId,
          'Chore Alarms & Timers',
          channelDescription: 'Designated-hour alarm sound for scheduled chores',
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
          id: testId,
          title: '⏰ SettleSmart Alarm Test',
          body: 'Your loud designated chore alarm is working perfectly!',
          scheduledDate: tzFireTime,
          notificationDetails: details,
          androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
        );
      } catch (e) {
        debugPrint('[ChoreReminderService] Test alarm exact schedule fallback: $e');
        await _notifications.zonedSchedule(
          id: testId,
          title: '⏰ SettleSmart Alarm Test',
          body: 'Your loud designated chore alarm is working perfectly!',
          scheduledDate: tzFireTime,
          notificationDetails: details,
          androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        );
      }
      return true;
    } catch (e) {
      debugPrint('[ChoreReminderService] Error scheduling test alarm: $e');
      return false;
    }
  }

  static Future<void> _safeZonedSchedule({
    required int id,
    required String title,
    required String body,
    required tz.TZDateTime scheduledDate,
    required String channelId,
    required String channelName,
    required String channelDescription,
    bool isAlarm = false,
  }) async {
    final details = NotificationDetails(
      android: AndroidNotificationDetails(
        channelId,
        channelName,
        channelDescription: channelDescription,
        importance: Importance.max,
        priority: Priority.max,
        playSound: true,
        enableVibration: true,
        autoCancel: true,
        sound: isAlarm ? const RawResourceAndroidNotificationSound(alarmSoundName) : null,
        audioAttributesUsage: isAlarm ? AudioAttributesUsage.alarm : AudioAttributesUsage.notification,
        category: isAlarm ? AndroidNotificationCategory.alarm : AndroidNotificationCategory.reminder,
        visibility: NotificationVisibility.public,
        icon: '@drawable/ic_notification',
        largeIcon: const DrawableResourceAndroidBitmap('@drawable/ic_notification_large'),
        actions: isAlarm
            ? const <AndroidNotificationAction>[
                AndroidNotificationAction(
                  'dismiss_alarm',
                  'Dismiss',
                  cancelNotification: true,
                  showsUserInterface: false,
                ),
              ]
            : null,
      ),
      iOS: DarwinNotificationDetails(
        presentAlert: true,
        presentBadge: true,
        presentSound: true,
        sound: isAlarm ? '$alarmSoundName.wav' : null,
        interruptionLevel: isAlarm ? InterruptionLevel.timeSensitive : InterruptionLevel.active,
      ),
    );

    try {
      await _notifications.zonedSchedule(
        id: id,
        title: title,
        body: body,
        scheduledDate: scheduledDate,
        notificationDetails: details,
        androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
      );
    } catch (e) {
      debugPrint('[ChoreReminderService] Exact scheduling failed, trying fallback: $e');
      try {
        await _notifications.zonedSchedule(
          id: id,
          title: title,
          body: body,
          scheduledDate: scheduledDate,
          notificationDetails: details,
          androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        );
      } catch (fallbackError) {
        debugPrint('[ChoreReminderService] Scheduled notification failed: $fallbackError');
      }
    }
  }

  static Future<void> cancelAllReminders() async {
    try {
      await _notifications.cancelAll();
    } catch (e) {
      debugPrint('Error cancelling all reminders: $e');
    }
  }

  static Future<void> scheduleChoreReminder({
    required String choreId,
    required String choreTitle,
    required DateTime dueDate,
    required TimeOfDay reminderTime,
    String? householdName,
    String? assignedTo,
    String? assignedToName,
    List<String>? rotationList,
  }) async {
    if (!NotificationPreferencesService.canShowChoreAlarm) return;

    final userId = Supabase.instance.client.auth.currentUser?.id;
    if (assignedTo != null || rotationList != null) {
      final aTo = (assignedTo ?? '').trim().toLowerCase();
      final aName = (assignedToName ?? '').trim().toLowerCase();
      final isAnyone = aTo == 'anyone' ||
          aTo == 'everyone' ||
          aTo.isEmpty ||
          aName == 'anyone' ||
          aName == 'all members';

      final isAssignedToMe = userId != null && (
          (assignedTo ?? '') == userId ||
          (rotationList ?? []).contains(userId)
      );

      if (!isAnyone && !isAssignedToMe) {
        return; // Current user is not assigned; do not schedule reminder on their device
      }
    }

    final notifId = choreId.hashCode.abs() % 2147483647;

    final scheduledDate = DateTime(
      dueDate.year,
      dueDate.month,
      dueDate.day,
      reminderTime.hour,
      reminderTime.minute,
    );

    // Don't schedule if the time is in the past
    if (scheduledDate.isBefore(DateTime.now())) {
      debugPrint('[ChoreReminderService] Skipping chore alarm in past: $scheduledDate');
      return;
    }

    final tzScheduledDate = tz.TZDateTime.from(scheduledDate, tz.local);
    final hSuffix = householdName != null && householdName.isNotEmpty ? ' • $householdName' : '';

    await _safeZonedSchedule(
      id: notifId,
      title: '⏰ Chore Alarm: $choreTitle',
      body: 'Time to get this chore done.$hSuffix',
      scheduledDate: tzScheduledDate,
      channelId: choreAlarmChannelId,
      channelName: 'Chore Alarms & Timers',
      channelDescription: 'Designated-hour alarm sound for scheduled chores',
      isAlarm: true,
    );
  }

  static Future<void> sync9AMReminders(List<Chore> chores, {String? householdName}) async {
    if (!NotificationPreferencesService.canShowChoreBriefing) {
      return;
    }

    final briefingTime = NotificationPreferencesService.dailyChoreBriefingTime;
    final now = DateTime.now();
    for (final chore in chores) {
      final notifId = ('${chore.id}_9am').hashCode.abs() % 2147483647;
      
      if (chore.isCompleted) {
        await _notifications.cancel(id: notifId);
        continue;
      }

      final scheduledDate = DateTime(
        chore.dueDate.year,
        chore.dueDate.month,
        chore.dueDate.day,
        briefingTime.hour,
        briefingTime.minute,
      );

      if (scheduledDate.isBefore(now)) {
        continue;
      }

      final tzScheduledDate = tz.TZDateTime.from(scheduledDate, tz.local);
      final title = householdName != null ? '📋 Chores Due Today ($householdName)' : '📋 Chores Due Today!';

      await _safeZonedSchedule(
        id: notifId,
        title: title,
        body: 'Morning briefing: "${chore.title}" is due today.',
        scheduledDate: tzScheduledDate,
        channelId: dailyChoreChannelId,
        channelName: 'Daily Chore Briefing',
        channelDescription: '9:00 AM daily briefing for chores due today',
        isAlarm: false,
      );
    }
  }

  static Future<void> syncAllHouseholdReminders() async {
    try {
      if (!_areNotificationsEnabled()) {
        await cancelAllReminders();
        return;
      }

      final supabase = Supabase.instance.client;
      final userId = supabase.auth.currentUser?.id;
      if (userId == null) return;

      // 1. Get all households for this user
      final membersResponse = await supabase.from('household_members').select('household_id').eq('user_id', userId);
      final householdIds = (membersResponse as List).map((m) => m['household_id'] as String).toList();
      
      final Map<String, String> householdNames = {};
      if (householdIds.isNotEmpty) {
        final hResponse = await supabase.from('households').select('id, name').inFilter('id', householdIds);
        for (final h in (hResponse as List)) {
          householdNames[h['id'] as String] = h['name'] as String;
        }
      }

      // 2. Query pending chores (household-based and personal)
      final now = DateTime.now();
      final todayStr = DateTime(now.year, now.month, now.day).toIso8601String().split('T').first;

      List<dynamic> choresRows = [];
      if (householdIds.isNotEmpty) {
        final res = await supabase
            .from('chores')
            .select()
            .inFilter('household_id', householdIds)
            .gte('due_date', todayStr);
        choresRows = res as List<dynamic>;
      }

      if (choresRows.isEmpty) {
        return;
      }

      final briefingTime = NotificationPreferencesService.dailyChoreBriefingTime;

      for (final row in choresRows) {
        final chore = ChoreModel.fromSupabase(row as Map<String, dynamic>);

        // If completed, ensure reminder is cancelled
        if (chore.isCompleted) {
          await cancelChoreReminder(chore.id);
          continue;
        }

        // Filter: only schedule for current user if assigned to current user or anyone/everyone
        final aTo = chore.assignedTo.trim().toLowerCase();
        final aName = (chore.assignedToName ?? '').trim().toLowerCase();
        final isAnyone = aTo == 'anyone' ||
            aTo == 'everyone' ||
            aTo.isEmpty ||
            aName == 'anyone' ||
            aName == 'all members';

        final isAssignedToMe = chore.assignedTo == userId ||
            chore.rotationList.contains(userId);

        if (!isAnyone && !isAssignedToMe) {
          continue;
        }

        final hName = householdNames[chore.householdId] ?? 'Household';

        // 1. 9:00 AM Daily Briefing
        if (NotificationPreferencesService.canShowChoreBriefing) {
          final notif9AMId = ('${chore.id}_9am_sync').hashCode.abs() % 2147483647;
          final scheduled9AM = DateTime(
            chore.dueDate.year,
            chore.dueDate.month,
            chore.dueDate.day,
            briefingTime.hour,
            briefingTime.minute,
          );
          if (!scheduled9AM.isBefore(now)) {
            final tz9AM = tz.TZDateTime.from(scheduled9AM, tz.local);
            await _safeZonedSchedule(
              id: notif9AMId,
              title: '📋 Chores Due Today ($hName)',
              body: 'Morning briefing: "${chore.title}" is due today.',
              scheduledDate: tz9AM,
              channelId: dailyChoreChannelId,
              channelName: 'Daily Chore Briefing',
              channelDescription: '9:00 AM daily briefing for chores due today',
              isAlarm: false,
            );
          }
        }

        // 2. Designated Hour Alarm
        if (chore.reminderTime != null && NotificationPreferencesService.canShowChoreAlarm) {
          await scheduleChoreReminder(
            choreId: chore.id,
            choreTitle: chore.title,
            dueDate: chore.dueDate,
            reminderTime: chore.reminderTime!,
            householdName: hName,
            assignedTo: chore.assignedTo,
            assignedToName: chore.assignedToName,
            rotationList: chore.rotationList,
          );
        }
      }
    } catch (e) {
      debugPrint('Failed to sync global chore reminders: $e');
    }
  }

  static Future<void> cancelChoreReminder(String choreId) async {
    final notifId = choreId.hashCode.abs() % 2147483647;
    final notif9AMId = ('${choreId}_9am').hashCode.abs() % 2147483647;
    final notif9AMSyncId = ('${choreId}_9am_sync').hashCode.abs() % 2147483647;
    try {
      await _notifications.cancel(id: notifId);
      await _notifications.cancel(id: notif9AMId);
      await _notifications.cancel(id: notif9AMSyncId);
    } catch (e) {
      debugPrint('[ChoreReminderService] Error cancelling chore reminder $choreId: $e');
    }
  }
}
