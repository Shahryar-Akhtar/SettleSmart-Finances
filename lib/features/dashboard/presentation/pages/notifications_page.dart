
import 'package:homehq/core/widgets/skeleton_list.dart';
import 'package:homehq/features/expense/domain/utils/expense_cache_manager.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:homehq/features/household/presentation/bloc/household_bloc.dart';
import 'package:homehq/features/dashboard/presentation/bloc/dashboard_bloc.dart';
import 'package:homehq/features/dashboard/data/repositories/dashboard_repository_impl.dart';
import 'package:homehq/features/budget/services/budget_service.dart';
import 'package:homehq/features/expense/presentation/bloc/balance_bloc.dart';
import 'package:homehq/features/expense/presentation/bloc/expense_list_bloc.dart';
import 'package:homehq/core/services/settlement_service.dart';
import 'package:homehq/core/di/injection.dart';
import 'package:homehq/core/utils/currency_extension.dart';
import 'package:homehq/features/chore/data/models/chore_model.dart';
import 'package:homehq/features/chore/domain/entities/chore.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:intl/intl.dart';
import 'package:homehq/features/settings/presentation/widgets/notification_preferences_sheet.dart';

/// A notification item representing a chore from any household.
class _ChoreNotification {
  final ChoreModel chore;
  final String householdName;
  final bool isOverdue;

  _ChoreNotification({
    required this.chore,
    required this.householdName,
    required this.isOverdue,
  });
}

class NotificationsPage extends StatefulWidget {
  const NotificationsPage({super.key});

  @override
  State<NotificationsPage> createState() => _NotificationsPageState();
}

class _NotificationsPageState extends State<NotificationsPage> {
  static List<_ChoreNotification>? _cachedNotifications;
  List<_ChoreNotification> _choreNotifications = [];
  List<Map<String, dynamic>> _invites = [];
  bool _isLoading = true;
  final Set<String> _hiddenSettlements = {};
  RealtimeChannel? _invitesSub;

  @override
    void initState() {
    super.initState();
    if (_cachedNotifications != null) {
      _choreNotifications = _cachedNotifications!;
      _isLoading = false;
    }
    _loadAllHouseholdChores();
    _loadInvites();
    _setupInvitesRealtime();
  }

  @override
  void dispose() {
    if (_invitesSub != null) Supabase.instance.client.removeChannel(_invitesSub!);
    super.dispose();
  }


    void _setupInvitesRealtime() {
    final client = Supabase.instance.client;
    final currentUserId = client.auth.currentUser?.id;
    if (currentUserId == null) return;

    _invitesSub = client
        .channel('user_invites_$currentUserId')
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'household_invites',
          filter: PostgresChangeFilter(type: PostgresChangeFilterType.eq, column: 'invited_user', value: currentUserId),
          callback: (payload) {
            _loadInvites();
          },
        )
        .subscribe();
  }

  Future<void> _loadInvites() async {
    final supabase = Supabase.instance.client;
    final currentUserId = supabase.auth.currentUser?.id;
    if (currentUserId == null) return;

    try {
      final invitesData = await supabase
          .from('household_invites')
          .select('id, household_id, invited_by')
          .eq('invited_user', currentUserId)
          .eq('status', 'pending');

      final List<Map<String, dynamic>> loadedInvites = [];
      for (final row in invitesData) {
        final hId = row['household_id'] as String;
        final inviterId = row['invited_by'] as String;

        final hData = await supabase.from('households').select('name').eq('id', hId).maybeSingle();
        final pData = await supabase.from('profiles').select('display_name').eq('id', inviterId).maybeSingle();

        loadedInvites.add({
          'id': row['id'],
          'household_id': hId,
          'household_name': hData?['name'] ?? 'a space',
          'inviter_name': pData?['display_name'] ?? 'Someone',
        });
      }
      if (mounted) {
        setState(() {
          _invites = loadedInvites;
        });
      }
    } catch (e) {
      debugPrint('Failed to load invites: $e');
    }
  }

  Future<void> _loadAllHouseholdChores() async {
    try {
      final hState = context.read<HouseholdBloc>().state;
      if (hState is! HouseholdsLoaded) {
        setState(() => _isLoading = false);
        return;
      }

      final households = hState.households;
      if (households.isEmpty) {
        setState(() => _isLoading = false);
        return;
      }

      final supabase = Supabase.instance.client;
      final now = DateTime.now();
      final today = DateTime(now.year, now.month, now.day);
      final todayStr = today.toIso8601String().split('T').first;

      final List<_ChoreNotification> allNotifications = [];

      // Build a map of householdId -> householdName
      final Map<String, String> householdNames = {};
      for (final h in households) {
        householdNames[h.id] = h.name;
      }

      // Fetch chores for ALL households in one batch
      final householdIds = households.map((h) => h.id).toList();

      // Supabase .in_() filter for all household IDs at once
      final data = await supabase
          .from('chores')
          .select()
          .inFilter('household_id', householdIds)
          .eq('is_completed', false)
          .lte('due_date', todayStr)
          .order('due_date', ascending: true);

      final currentUserId = supabase.auth.currentUser?.id;

      for (final row in data) {
        final chore = ChoreModel.fromSupabase(row);

        // Filter: only show chore notification if assigned to current user or anyone/everyone
        final aTo = chore.assignedTo.trim().toLowerCase();
        final aName = (chore.assignedToName ?? '').trim().toLowerCase();
        final isAnyone = aTo == 'anyone' ||
            aTo == 'everyone' ||
            aTo.isEmpty ||
            aName == 'anyone' ||
            aName == 'all members';

        final isAssignedToMe = currentUserId != null && (
            chore.assignedTo == currentUserId ||
            chore.rotationList.contains(currentUserId)
        );

        if (!isAnyone && !isAssignedToMe) {
          continue;
        }

        final due = DateTime(chore.dueDate.year, chore.dueDate.month, chore.dueDate.day);
        final isOverdue = due.isBefore(today);
        final householdName = householdNames[chore.householdId] ?? 'Unknown';

        allNotifications.add(_ChoreNotification(
          chore: chore,
          householdName: householdName,
          isOverdue: isOverdue,
        ));
      }

      if (currentUserId != null) {
        try {
          final invitesData = await supabase
              .from('household_invites')
              .select('id, household_id, invited_by')
              .eq('invited_user', currentUserId)
              .eq('status', 'pending');
              
          final List<Map<String, dynamic>> loadedInvites = [];
          for (final row in invitesData) {
            final hId = row['household_id'] as String;
            final inviterId = row['invited_by'] as String;
            
            final hData = await supabase.from('households').select('name').eq('id', hId).maybeSingle();
            final pData = await supabase.from('profiles').select('display_name').eq('id', inviterId).maybeSingle();
            
            loadedInvites.add({
              'id': row['id'],
              'household_id': hId,
              'household_name': hData?['name'] ?? 'a space',
              'inviter_name': pData?['display_name'] ?? 'Someone',
            });
          }
          if (mounted) {
            setState(() {
              _invites = loadedInvites;
            });
          }
        } catch (e) {
          debugPrint('Failed to load invites: $e');
        }
      }

      if (mounted) {
                  setState(() {
            _choreNotifications = allNotifications;
            _cachedNotifications = allNotifications;
            _isLoading = false;
          });

      }
    } catch (e) {
      debugPrint('Failed to load all household chores: $e');
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final hState = context.watch<HouseholdBloc>().state;
    final householdId = (hState is HouseholdsLoaded) ? hState.activeHouseholdId : null;

    return Scaffold(
      appBar: AppBar(
        title: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.notifications_active_rounded, size: 22, color: theme.colorScheme.primary),
            const SizedBox(width: 10),
            const Text('Notifications'),
          ],
        ),
        centerTitle: true,
        actions: [
          IconButton(
            icon: const Icon(Icons.tune_rounded),
            tooltip: 'Notification Preferences',
            onPressed: () {
              HapticFeedback.lightImpact();
              NotificationPreferencesSheet.show(context);
            },
          ),
        ],
      ),
      body: _isLoading
          ? const SkeletonList()
          : householdId == null
              ? _buildEmptyState(context)
              : StreamBuilder<List<Map<String, dynamic>>>(
                  stream: sl<SettlementService>().watchPendingSettlements(householdId),
                  builder: (context, snapshot) {
                    final pendingSettlements = (snapshot.data ?? [])
                        .where((s) => !_hiddenSettlements.contains(s['id'] as String))
                        .toList();

                    final List<Widget> listItems = [];

                    // Section: Space Invites
                    if (_invites.isNotEmpty) {
                      listItems.add(_buildSectionHeader(
                        context,
                        icon: Icons.group_add_rounded,
                        title: 'Space Invites',
                        count: _invites.length,
                        color: theme.colorScheme.secondary,
                      ));
                      for (final invite in _invites) {
                        listItems.add(_buildInviteCard(context, invite));
                      }
                    }

                    // Section: Pending Settlements
                    if (pendingSettlements.isNotEmpty) {
                      listItems.add(_buildSectionHeader(
                        context,
                        icon: Icons.payments_rounded,
                        title: 'Payment Requests',
                        count: pendingSettlements.length,
                        color: theme.colorScheme.primary,
                      ));
                      for (final settlement in pendingSettlements) {
                        listItems.add(_buildSettlementCard(context, settlement));
                      }
                    }



                    // Section: Overdue Chores
                    final overdueChores = _choreNotifications.where((n) => n.isOverdue).toList();
                    if (overdueChores.isNotEmpty) {
                      listItems.add(_buildSectionHeader(
                        context,
                        icon: Icons.warning_amber_rounded,
                        title: 'Overdue',
                        count: overdueChores.length,
                        color: theme.colorScheme.error,
                      ));
                      for (final notif in overdueChores) {
                        listItems.add(_buildChoreCard(context, notif));
                      }
                    }

                    // Section: Due Today
                    final todayChores = _choreNotifications.where((n) => !n.isOverdue).toList();
                    if (todayChores.isNotEmpty) {
                      listItems.add(_buildSectionHeader(
                        context,
                        icon: Icons.today_rounded,
                        title: 'Due Today',
                        count: todayChores.length,
                        color: theme.colorScheme.tertiary,
                      ));
                      for (final notif in todayChores) {
                        listItems.add(_buildChoreCard(context, notif));
                      }
                    }

                    if (listItems.isEmpty) {
                      return _buildEmptyState(context);
                    }

                    return RefreshIndicator(
                      onRefresh: _loadAllHouseholdChores,
                      child: ListView.builder(
                        padding: const EdgeInsets.only(top: 8, bottom: 24),
                        itemCount: listItems.length,
                        itemBuilder: (context, index) => listItems[index],
                      ),
                    );
                  },
                ),
    );
  }

  Widget _buildSectionHeader(
    BuildContext context, {
    required IconData icon,
    required String title,
    required int count,
    required Color color,
  }) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 8),
      child: Row(
        children: [
          Icon(icon, size: 20, color: color),
          const SizedBox(width: 10),
          Text(
            title,
            style: Theme.of(context).textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.bold,
                  color: color,
                  letterSpacing: 0.5,
                ),
          ),
          const SizedBox(width: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
            decoration: BoxDecoration(
              color: color.withOpacity(0.15),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Text(
              '$count',
              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                    color: color,
                    fontWeight: FontWeight.bold,
                  ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildInviteCard(BuildContext context, Map<String, dynamic> invite) {
    final theme = Theme.of(context);
    final inviteId = invite['id'];
    final householdId = invite['household_id'];
    final householdName = invite['household_name'] ?? invite['households']?['name'] ?? 'A Space';
    final inviterName = invite['inviter_name'] ?? invite['invited_by_name'] ?? 'Someone';

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      decoration: BoxDecoration(
        color: theme.colorScheme.secondaryContainer.withOpacity(0.3),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: theme.colorScheme.secondary.withOpacity(0.3)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                CircleAvatar(
                  backgroundColor: theme.colorScheme.secondaryContainer,
                  child: Icon(Icons.mail_rounded, color: theme.colorScheme.secondary),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Join $householdName',
                        style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '$inviterName invited you.',
                        style: TextStyle(color: theme.colorScheme.onSurfaceVariant, fontSize: 14),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () async {
                      setState(() => _invites.removeWhere((i) => i['id'] == inviteId));
                      await Supabase.instance.client.from('household_invites').update({'status': 'rejected'}).eq('id', inviteId as Object);
                    },
                    child: const Text('Decline'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: FilledButton(
                    onPressed: () async {
                      setState(() => _invites.removeWhere((i) => i['id'] == inviteId));
                      await Supabase.instance.client.from('household_invites').update({'status': 'accepted'}).eq('id', inviteId as Object);
                      final userId = Supabase.instance.client.auth.currentUser?.id;
                      if (userId != null) {
                         await Supabase.instance.client.from('household_members').insert({
                            'household_id': householdId,
                            'user_id': userId,
                            'role': 'member',
                            'joined_at': DateTime.now().toUtc().toIso8601String(),
                         });
                         ExpenseCacheManager.removeHouseholdExpenses(householdId.toString());
                         DashboardRepositoryImpl.clearCache(householdId.toString());
                         BudgetService.clearHouseholdCache(householdId.toString());
                         ExpenseListBloc.clearHouseholdCache(householdId.toString());
                         context.read<HouseholdBloc>().add(LoadHouseholdsEvent());
                         ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Joined $householdName!')));
                      }
                    },
                    child: const Text('Accept'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSettlementCard(BuildContext context, Map<String, dynamic> settlement) {
    final amount = (settlement['amount'] as num).toDouble();
    final senderProfile = settlement['sender'] as Map<String, dynamic>?;
    final senderName = senderProfile?['display_name'] as String? ?? 'Someone';
    final settlementId = settlement['id'] as String;
    final theme = Theme.of(context);

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            theme.colorScheme.primaryContainer.withOpacity(0.4),
            theme.colorScheme.primaryContainer.withOpacity(0.15),
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: theme.colorScheme.primary.withOpacity(0.3),
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: theme.colorScheme.primary,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Icon(
                    Icons.payments_rounded,
                    color: theme.colorScheme.onPrimary,
                    size: 22,
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Payment Request',
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.bold,
                          color: theme.colorScheme.primary,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '$senderName says they paid you ${context.currencyFormatter.format(amount)}',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () async {
                      setState(() {
                        _hiddenSettlements.add(settlementId);
                      });
                      try {
                        await sl<SettlementService>().rejectSettlement(settlementId);
                      } catch (e) {
                        if (context.mounted) {
                          setState(() {
                            _hiddenSettlements.remove(settlementId);
                          });
                          ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Error: $e')));
                        }
                      }
                    },
                    icon: const Icon(Icons.close_rounded, size: 18),
                    label: const Text('Reject'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: theme.colorScheme.error,
                      side: BorderSide(color: theme.colorScheme.error.withOpacity(0.4)),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: FilledButton.icon(
                    onPressed: () async {
                      setState(() {
                        _hiddenSettlements.add(settlementId);
                      });
                      try {
                        await sl<SettlementService>().acceptSettlement(settlementId);
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(content: Text('Payment confirmed! Balance updated.')),
                          );
                          try {
                            final hState = context.read<HouseholdBloc>().state;
                            final hid = hState is HouseholdsLoaded ? hState.activeHouseholdId : null;
                            if (hid != null && hid.isNotEmpty) {
                              context.read<BalanceBloc>().add(LoadBalancesEvent(hid));
                              context.read<DashboardBloc>().add(LoadDashboard(hid));
                              context.read<ExpenseListBloc>().add(LoadExpenses(hid));
                            }
                          } catch (_) {}
                        }
                      } catch (e) {
                        if (context.mounted) {
                          setState(() {
                            _hiddenSettlements.remove(settlementId);
                          });
                          ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Error: $e')));
                        }
                      }
                    },
                    icon: const Icon(Icons.check_rounded, size: 18),
                    label: const Text('Confirm'),
                    style: FilledButton.styleFrom(
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildChoreCard(BuildContext context, _ChoreNotification notif) {
    return NotificationChoreCard(
      chore: notif.chore,
      householdName: notif.householdName,
      isOverdue: notif.isOverdue,
    );
  }

  Widget _buildEmptyState(BuildContext context) {
    final theme = Theme.of(context);
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: theme.colorScheme.surfaceContainerHighest.withOpacity(0.5),
              shape: BoxShape.circle,
            ),
            child: Icon(
              Icons.notifications_off_outlined,
              size: 48,
              color: theme.colorScheme.outline,
            ),
          ),
          const SizedBox(height: 20),
          Text(
            'All caught up!',
            style: theme.textTheme.titleLarge?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'No pending chores or payments right now.',
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.outline,
            ),
          ),
        ],
      ),
    );
  }
}

class NotificationChoreCard extends StatelessWidget {
  final Chore chore;
  final String householdName;
  final bool isOverdue;

  const NotificationChoreCard({
    super.key,
    required this.chore,
    required this.householdName,
    required this.isOverdue,
  });

  static String formatAssigneeName(String raw) {
    final parts = raw
        .split(',')
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty)
        .toList();
    if (parts.isEmpty) return raw.trim();
    if (parts.length == 1) return parts.first;
    if (parts.length == 2) return '${parts[0]}, ${parts[1]}';
    return '${parts.first}, +${parts.length - 1} others';
  }

  void _showAssigneesModal(BuildContext context, String rawName) {
    HapticFeedback.lightImpact();
    final theme = Theme.of(context);
    final members = rawName
        .split(',')
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty)
        .toList();

    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (ctx) => Container(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
        decoration: BoxDecoration(
          color: theme.colorScheme.surface,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          border: Border.all(
            color: theme.colorScheme.outlineVariant.withValues(alpha: 0.2),
          ),
        ),
        child: SafeArea(
          top: false,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 36,
                  height: 4,
                  margin: const EdgeInsets.only(bottom: 16),
                  decoration: BoxDecoration(
                    color: theme.colorScheme.onSurfaceVariant.withValues(alpha: 0.3),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: theme.colorScheme.primary.withValues(alpha: 0.12),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      Icons.group_rounded,
                      size: 20,
                      color: theme.colorScheme.primary,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Assigned Members',
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        Text(
                          chore.title,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              ...members.map(
                (name) => Container(
                  margin: const EdgeInsets.only(bottom: 8),
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                  decoration: BoxDecoration(
                    color: theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.35),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: theme.colorScheme.outlineVariant.withValues(alpha: 0.15),
                    ),
                  ),
                  child: Row(
                    children: [
                      CircleAvatar(
                        radius: 16,
                        backgroundColor: theme.colorScheme.primary.withValues(alpha: 0.2),
                        child: Text(
                          name.isNotEmpty ? name[0].toUpperCase() : '?',
                          style: TextStyle(
                            color: theme.colorScheme.primary,
                            fontWeight: FontWeight.bold,
                            fontSize: 14,
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          name,
                          style: theme.textTheme.bodyMedium?.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: const Color(0xFF10B981).withValues(alpha: 0.15),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: const Text(
                          'Assigned',
                          style: TextStyle(
                            color: Color(0xFF10B981),
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final accentColor = isOverdue ? theme.colorScheme.error : theme.colorScheme.tertiary;

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 14, vertical: 5),
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        borderRadius: BorderRadius.circular(18),
        boxShadow: [
          BoxShadow(
            color: theme.colorScheme.shadow.withValues(alpha: 0.05),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
        border: Border.all(
          color: accentColor.withValues(alpha: 0.25),
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
        child: Row(
          children: [
            // Icon
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: isOverdue
                    ? theme.colorScheme.errorContainer
                    : theme.colorScheme.tertiaryContainer,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(
                isOverdue ? Icons.warning_amber_rounded : Icons.check_circle_outline_rounded,
                color: isOverdue
                    ? theme.colorScheme.onErrorContainer
                    : theme.colorScheme.onTertiaryContainer,
                size: 20,
              ),
            ),
            const SizedBox(width: 10),
            // Content
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    chore.title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 5),
                  Wrap(
                    spacing: 6,
                    runSpacing: 4,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      // Household badge
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2.5),
                        decoration: BoxDecoration(
                          color: theme.colorScheme.primaryContainer.withValues(alpha: 0.6),
                          borderRadius: BorderRadius.circular(7),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.home_rounded, size: 11, color: theme.colorScheme.primary),
                            const SizedBox(width: 3),
                            Flexible(
                              child: ConstrainedBox(
                                constraints: const BoxConstraints(maxWidth: 110),
                                child: Text(
                                  householdName,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: theme.textTheme.labelSmall?.copyWith(
                                    color: theme.colorScheme.primary,
                                    fontWeight: FontWeight.w600,
                                    fontSize: 10,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      // Due date badge (in Wrap, no artificial truncation)
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.schedule_rounded,
                            size: 12,
                            color: accentColor,
                          ),
                          const SizedBox(width: 3.5),
                          Flexible(
                            child: Text(
                              isOverdue
                                  ? 'Overdue · ${DateFormat("MMM d").format(chore.dueDate)}'
                                  : 'Due Today',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.labelSmall?.copyWith(
                                color: accentColor,
                                fontWeight: FontWeight.bold,
                                fontSize: 10,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ],
              ),
            ),
            // Assigned person (hidden in Personal space since user is individual)
            Builder(
              builder: (context) {
                final isPersonal = householdName.toLowerCase() == 'personal';
                if (isPersonal) {
                  return const SizedBox.shrink();
                }

                final rawName = chore.assignedToName?.trim();
                if (rawName == null || rawName.isEmpty) {
                  return const SizedBox.shrink();
                }

                final formattedName = formatAssigneeName(rawName);

                return Padding(
                  padding: const EdgeInsets.only(left: 6),
                  child: InkWell(
                    onTap: () => _showAssigneesModal(context, rawName),
                    borderRadius: BorderRadius.circular(10),
                    child: Tooltip(
                      message: rawName,
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 130),
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 4),
                          decoration: BoxDecoration(
                            color: theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.7),
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(
                              color: theme.colorScheme.outlineVariant.withValues(alpha: 0.25),
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.person_outline_rounded,
                                size: 12,
                                color: theme.colorScheme.onSurfaceVariant.withValues(alpha: 0.8),
                              ),
                              const SizedBox(width: 3.5),
                              Flexible(
                                child: Text(
                                  formattedName,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: theme.textTheme.labelSmall?.copyWith(
                                    color: theme.colorScheme.onSurfaceVariant,
                                    fontWeight: FontWeight.w600,
                                    fontSize: 10.5,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}
