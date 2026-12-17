import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:homehq/core/services/chore_reminder_service.dart';
import 'package:homehq/core/services/notification_preferences_service.dart';

/// Modal bottom sheet allowing users to fine-tune all notification & alarm behaviors.
/// Eliminates random unwanted push notifications and guarantees deterministic, user-controlled delivery.
class NotificationPreferencesSheet extends StatefulWidget {
  const NotificationPreferencesSheet({super.key});

  static Future<void> show(BuildContext context) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => const NotificationPreferencesSheet(),
    );
  }

  @override
  State<NotificationPreferencesSheet> createState() => _NotificationPreferencesSheetState();
}

class _NotificationPreferencesSheetState extends State<NotificationPreferencesSheet> {
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final primaryColor = theme.colorScheme.primary;

    return Container(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.of(context).size.height * 0.88,
      ),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF0F172A) : Colors.white,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.35),
            blurRadius: 24,
            offset: const Offset(0, -4),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Drag handle
          Center(
            child: Container(
              margin: const EdgeInsets.only(top: 12, bottom: 8),
              width: 44,
              height: 4,
              decoration: BoxDecoration(
                color: isDark ? Colors.white24 : Colors.black12,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),

          // Header
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [primaryColor, primaryColor.withValues(alpha: 0.75)],
                    ),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: const Icon(Icons.notifications_active_rounded, color: Colors.white, size: 22),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Notification Preferences',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                          color: isDark ? Colors.white : const Color(0xFF0F172A),
                        ),
                      ),
                      Text(
                        'Only receive notifications you explicitly enable',
                        style: TextStyle(
                          fontSize: 12.5,
                          color: isDark ? Colors.white60 : Colors.black54,
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.close_rounded),
                  onPressed: () => Navigator.of(context).pop(),
                ),
              ],
            ),
          ),

          const Divider(height: 1),

          // Content list
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(18, 14, 18, 30),
              children: [
                // Master Switch Card
                ValueListenableBuilder<bool>(
                  valueListenable: NotificationPreferencesService.masterNotifier,
                  builder: (context, masterEnabled, _) {
                    return Container(
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                      decoration: BoxDecoration(
                        color: masterEnabled
                            ? primaryColor.withValues(alpha: 0.12)
                            : (isDark ? const Color(0xFF1E293B) : const Color(0xFFF1F5F9)),
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(
                          color: masterEnabled
                              ? primaryColor.withValues(alpha: 0.35)
                              : (isDark ? Colors.white10 : Colors.black12),
                        ),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            masterEnabled ? Icons.notifications_active_rounded : Icons.notifications_off_rounded,
                            color: masterEnabled ? primaryColor : (isDark ? Colors.white38 : Colors.black38),
                            size: 24,
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Master Notification Switch',
                                  style: TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.bold,
                                    color: isDark ? Colors.white : const Color(0xFF0F172A),
                                  ),
                                ),
                                Text(
                                  masterEnabled ? 'All enabled preferences are active' : 'All notifications & alarms muted',
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: isDark ? Colors.white60 : Colors.black54,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Switch(
                            value: masterEnabled,
                            activeThumbColor: primaryColor,
                            onChanged: (val) {
                              HapticFeedback.selectionClick();
                              NotificationPreferencesService.setMasterEnabled(val);
                              if (val) {
                                ChoreReminderService.syncAllHouseholdReminders();
                              } else {
                                ChoreReminderService.cancelAllReminders();
                              }
                              setState(() {});
                            },
                          ),
                        ],
                      ),
                    );
                  },
                ),

                const SizedBox(height: 18),

                // Section 1: 🧹 Chores & Daily Briefing
                _buildSectionTitle(context, '🧹 Chores & Daily Alarms', isDark),
                const SizedBox(height: 8),

                _buildCardWrapper(
                  isDark: isDark,
                  children: [
                    // 9:00 AM Daily Briefing
                    ValueListenableBuilder<bool>(
                      valueListenable: NotificationPreferencesService.dailyChoreBriefingNotifier,
                      builder: (context, briefingEnabled, _) {
                        return ValueListenableBuilder<TimeOfDay>(
                          valueListenable: NotificationPreferencesService.dailyChoreBriefingTimeNotifier,
                          builder: (context, briefingTime, _) {
                            final timeFormatted = briefingTime.format(context);
                            return Column(
                              children: [
                                _buildToggleTile(
                                  icon: Icons.wb_sunny_rounded,
                                  iconColor: const Color(0xFFF59E0B),
                                  title: 'Daily Morning Chores Briefing',
                                  subtitle: 'Notifies summary of all chores due today at $timeFormatted local time',
                                  value: briefingEnabled,
                                  onChanged: (val) {
                                    NotificationPreferencesService.setDailyChoreBriefingEnabled(val);
                                    ChoreReminderService.syncAllHouseholdReminders();
                                    setState(() {});
                                  },
                                  isDark: isDark,
                                ),
                                if (briefingEnabled) ...[
                                  const Divider(height: 1, indent: 56),
                                  ListTile(
                                    contentPadding: const EdgeInsets.only(left: 56, right: 16),
                                    title: Text(
                                      'Briefing Time',
                                      style: TextStyle(
                                        fontSize: 13.5,
                                        fontWeight: FontWeight.w600,
                                        color: isDark ? Colors.white70 : Colors.black87,
                                      ),
                                    ),
                                    subtitle: Text(
                                      'Tap to customize briefing hour (Default: 9:00 AM)',
                                      style: TextStyle(
                                        fontSize: 11.5,
                                        color: isDark ? Colors.white38 : Colors.black45,
                                      ),
                                    ),
                                    trailing: OutlinedButton.icon(
                                      style: OutlinedButton.styleFrom(
                                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                                      ),
                                      icon: const Icon(Icons.schedule_rounded, size: 16),
                                      label: Text(timeFormatted),
                                      onPressed: () async {
                                        final picked = await showTimePicker(
                                          context: context,
                                          initialTime: briefingTime,
                                        );
                                        if (picked != null) {
                                          await NotificationPreferencesService.setDailyChoreBriefingTime(picked);
                                          await ChoreReminderService.syncAllHouseholdReminders();
                                          setState(() {});
                                        }
                                      },
                                    ),
                                  ),
                                ],
                              ],
                            );
                          },
                        );
                      },
                    ),

                    const Divider(height: 1, indent: 56),

                    // Designated Hour Chore Alarms
                    ValueListenableBuilder<bool>(
                      valueListenable: NotificationPreferencesService.choreAlarmsNotifier,
                      builder: (context, alarmsEnabled, _) {
                        return _buildToggleTile(
                          icon: Icons.alarm_rounded,
                          iconColor: const Color(0xFFEF4444),
                          title: 'Designated Hour Chore Alarms',
                          subtitle: 'Sounds a loud local alarm when a chore\'s designated time arrives (e.g. 4:30 PM)',
                          value: alarmsEnabled,
                          onChanged: (val) {
                            NotificationPreferencesService.setChoreAlarmsEnabled(val);
                            ChoreReminderService.syncAllHouseholdReminders();
                            setState(() {});
                          },
                          isDark: isDark,
                        );
                      },
                    ),
                  ],
                ),

                const SizedBox(height: 20),

                // Section 2: 💳 Expenses & Budget
                _buildSectionTitle(context, '💳 Expenses & Budget Focus', isDark),
                const SizedBox(height: 8),

                _buildCardWrapper(
                  isDark: isDark,
                  children: [
                    // Bill Due Alarms
                    ValueListenableBuilder<bool>(
                      valueListenable: NotificationPreferencesService.expenseDueRemindersNotifier,
                      builder: (context, val, _) {
                        return _buildToggleTile(
                          icon: Icons.receipt_long_rounded,
                          iconColor: const Color(0xFF10B981),
                          title: 'Bill & Expense Due Alarms',
                          subtitle: 'Heads-up alarm when scheduled recurring bills and expenses become due',
                          value: val,
                          onChanged: (v) {
                            NotificationPreferencesService.setExpenseDueRemindersEnabled(v);
                            setState(() {});
                          },
                          isDark: isDark,
                        );
                      },
                    ),

                    const Divider(height: 1, indent: 56),

                    // Shared Expense Split Alerts
                    ValueListenableBuilder<bool>(
                      valueListenable: NotificationPreferencesService.expenseSplitAlertsNotifier,
                      builder: (context, val, _) {
                        return _buildToggleTile(
                          icon: Icons.call_split_rounded,
                          iconColor: const Color(0xFF3B82F6),
                          title: 'Expense Split Alerts',
                          subtitle: 'Alerts you when a friend or roommate splits an expense with you',
                          value: val,
                          onChanged: (v) {
                            NotificationPreferencesService.setExpenseSplitAlertsEnabled(v);
                            setState(() {});
                          },
                          isDark: isDark,
                        );
                      },
                    ),

                    const Divider(height: 1, indent: 56),

                    // Budget Threshold Alerts
                    ValueListenableBuilder<bool>(
                      valueListenable: NotificationPreferencesService.budgetThresholdAlertsNotifier,
                      builder: (context, val, _) {
                        return _buildToggleTile(
                          icon: Icons.pie_chart_rounded,
                          iconColor: const Color(0xFF8B5CF6),
                          title: 'Budget Threshold Warnings',
                          subtitle: 'Notifies when spending crosses 80% or 100% of your disposable budget',
                          value: val,
                          onChanged: (v) {
                            NotificationPreferencesService.setBudgetThresholdAlertsEnabled(v);
                            setState(() {});
                          },
                          isDark: isDark,
                        );
                      },
                    ),

                    const Divider(height: 1, indent: 56),

                    // Payment Requests & Settlements
                    ValueListenableBuilder<bool>(
                      valueListenable: NotificationPreferencesService.paymentRequestsNotifier,
                      builder: (context, val, _) {
                        return _buildToggleTile(
                          icon: Icons.payments_rounded,
                          iconColor: const Color(0xFF06B6D4),
                          title: 'Payment & Settle Requests',
                          subtitle: 'Realtime updates when someone requests a balance settlement',
                          value: val,
                          onChanged: (v) {
                            NotificationPreferencesService.setPaymentRequestsEnabled(v);
                            setState(() {});
                          },
                          isDark: isDark,
                        );
                      },
                    ),
                  ],
                ),

                const SizedBox(height: 20),

                // Section 3: 👥 Spaces & Activity
                _buildSectionTitle(context, '👥 Spaces & Activity', isDark),
                const SizedBox(height: 8),

                _buildCardWrapper(
                  isDark: isDark,
                  children: [
                    // Space Invites
                    ValueListenableBuilder<bool>(
                      valueListenable: NotificationPreferencesService.spaceInvitesNotifier,
                      builder: (context, val, _) {
                        return _buildToggleTile(
                          icon: Icons.group_add_rounded,
                          iconColor: const Color(0xFFEC4899),
                          title: 'Space Invitations',
                          subtitle: 'Invitations to join a shared household or apartment space',
                          value: val,
                          onChanged: (v) {
                            NotificationPreferencesService.setSpaceInvitesEnabled(v);
                            setState(() {});
                          },
                          isDark: isDark,
                        );
                      },
                    ),

                    const Divider(height: 1, indent: 56),

                    // Space Messages
                    ValueListenableBuilder<bool>(
                      valueListenable: NotificationPreferencesService.spaceMessagesNotifier,
                      builder: (context, val, _) {
                        return _buildToggleTile(
                          icon: Icons.chat_bubble_outline_rounded,
                          iconColor: const Color(0xFF14B8A6),
                          title: 'Space Activity & Chat',
                          subtitle: 'New messages and notes posted inside your shared spaces',
                          value: val,
                          onChanged: (v) {
                            NotificationPreferencesService.setSpaceMessagesEnabled(v);
                            setState(() {});
                          },
                          isDark: isDark,
                        );
                      },
                    ),
                  ],
                ),


              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSectionTitle(BuildContext context, String title, bool isDark) {
    return Padding(
      padding: const EdgeInsets.only(left: 6),
      child: Text(
        title,
        style: TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.bold,
          letterSpacing: 0.3,
          color: isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B),
        ),
      ),
    );
  }

  Widget _buildCardWrapper({
    required bool isDark,
    required List<Widget> children,
  }) {
    return Container(
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1E293B) : const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: isDark ? Colors.white.withValues(alpha: 0.08) : Colors.black.withValues(alpha: 0.06),
        ),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: children,
      ),
    );
  }

  Widget _buildToggleTile({
    required IconData icon,
    required Color iconColor,
    required String title,
    required String subtitle,
    required bool value,
    required ValueChanged<bool> onChanged,
    required bool isDark,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: iconColor.withValues(alpha: 0.15),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, color: iconColor, size: 20),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: isDark ? Colors.white : const Color(0xFF0F172A),
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  style: TextStyle(
                    fontSize: 11.5,
                    color: isDark ? Colors.white54 : Colors.black54,
                    height: 1.3,
                  ),
                ),
              ],
            ),
          ),
          Switch(
            value: value,
            activeThumbColor: iconColor,
            onChanged: (v) {
              HapticFeedback.selectionClick();
              onChanged(v);
            },
          ),
        ],
      ),
    );
  }
}
