import 'dart:async';
import 'package:go_router/go_router.dart';
import 'package:share_plus/share_plus.dart';
import 'package:homehq/core/widgets/settlesmart_loader.dart';
import 'package:flutter/material.dart';
import 'package:homehq/core/widgets/app_loading.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:homehq/core/utils/image_utils.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:homehq/core/theme/app_colors.dart';

import '../../domain/entities/household.dart';
import '../../domain/entities/household_member.dart';
import '../bloc/household_bloc.dart';

import 'package:homehq/features/auth/presentation/bloc/auth_bloc.dart';
import 'package:homehq/features/friends/presentation/bloc/friends_bloc.dart'
    as homehq_friends_bloc;
import 'package:homehq/features/friends/presentation/bloc/friends_state.dart'
    as homehq_friends_state;
import 'package:homehq/core/di/injection.dart';
import 'package:homehq/core/widgets/offline_guard.dart';
import 'package:homehq/features/expense/domain/entities/balance.dart';
import 'package:homehq/features/expense/domain/usecases/get_balances.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class HouseholdSettingsPage extends StatefulWidget {
  final String? initialHouseholdId;

  const HouseholdSettingsPage({
    super.key,
    this.initialHouseholdId,
  });

  @override
  State<HouseholdSettingsPage> createState() => _HouseholdSettingsPageState();
}

class _HouseholdSettingsPageState extends State<HouseholdSettingsPage> {
  @override
  void initState() {
    super.initState();
    if (widget.initialHouseholdId != null && widget.initialHouseholdId!.isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          final householdBloc = context.read<HouseholdBloc>();
          householdBloc.add(SetActiveHouseholdEvent(widget.initialHouseholdId!));
          householdBloc.add(LoadMembersEvent(widget.initialHouseholdId!));
        }
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Space Settings'),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () {
            if (Navigator.of(context).canPop()) {
              Navigator.of(context).pop();
            } else {
              context.go('/dashboard');
            }
          },
        ),
      ),
      body: BlocConsumer<HouseholdBloc, HouseholdState>(
        listener: (context, state) {
          if (state is HouseholdActionSuccess) {
            ScaffoldMessenger.of(context)
                .showSnackBar(SnackBar(content: Text(state.message)));
            context.read<HouseholdBloc>().add(LoadHouseholdsEvent());
          } else if (state is HouseholdError) {
            ScaffoldMessenger.of(context)
                .showSnackBar(SnackBar(content: Text(state.message)));
          }
        },
        buildWhen: (previous, current) {
          return current is HouseholdLoading ||
              current is HouseholdsLoaded ||
              current is HouseholdError;
        },
        builder: (context, state) {
          if (state is HouseholdLoading) {
            return const CustomLoadingIndicator();
          }

          if (state is HouseholdsLoaded) {
            final authState = context.watch<AuthBloc>().state;
            final userActiveId = authState is Authenticated
                ? (authState.user.activeHouseholdId ??
                      authState.user.personalHouseholdId)
                : null;

            final activeHouseholdIdToUse =
                state.activeHouseholdId ?? widget.initialHouseholdId ?? userActiveId;

            var activeHousehold = activeHouseholdIdToUse != null
                ? state.households
                      .where((h) => h.id == activeHouseholdIdToUse)
                      .firstOrNull
                : null;
            activeHousehold ??= state.households.firstOrNull;

            if (activeHousehold == null) {
              return const Center(child: Text('No spaces found.'));
            }

            return RefreshIndicator(
              onRefresh: () async {
                final householdBloc = context.read<HouseholdBloc>();
                await HapticFeedback.lightImpact();
                householdBloc.add(LoadHouseholdsEvent());
                householdBloc.add(LoadMembersEvent(activeHousehold!.id));
                await Future<void>.delayed(const Duration(milliseconds: 500));
              },
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  _buildHouseholdInfo(context, activeHousehold),
                  if (!activeHousehold.isPersonal) ...[
                    const SizedBox(height: 16),
                    _buildMembersList(context, state),
                  ],
                  const SizedBox(height: 16),
                  _buildSwitchHousehold(context, state, activeHouseholdIdToUse),
                  const SizedBox(height: 24),
                  if (!activeHousehold.isPersonal)
                    _buildLeaveButton(context, activeHousehold),
                ],
              ),
            );
          }

          return const Center(
            child: Text(
              'Please pull to refresh or switch tabs to reload data.',
            ),
          );
        },
      ),
    );
  }

  Widget _buildHouseholdInfo(BuildContext context, Household household) {
    return Container(
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        borderRadius: BorderRadius.circular(20),
        boxShadow: AppColors.shadowLevel1(Theme.of(context).brightness),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Current Space',
              style: Theme.of(context).textTheme.labelLarge
                  ?.copyWith(color: Theme.of(context).colorScheme.primary),
            ),
            const SizedBox(height: 8),
            AnimatedSwitcher(
              duration: const Duration(milliseconds: 200),
              child: Text(
                household.name,
                key: ValueKey(household.id),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.headlineSmall
                    ?.copyWith(fontWeight: FontWeight.bold),
              ),
            ),
            if (!household.isPersonal) ...[
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Theme.of(context).colorScheme.surfaceContainerHighest
                      .withValues(alpha: 0.5),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Invite Code',
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                          AnimatedSwitcher(
                            duration: const Duration(milliseconds: 200),
                            child: Text(
                              _formatInviteCode(household.inviteCode),
                              key: ValueKey(household.inviteCode),
                              style: Theme.of(context).textTheme.titleMedium
                                  ?.copyWith(
                                    letterSpacing: 2,
                                    fontWeight: FontWeight.bold,
                                  ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      tooltip: 'Copy Code',
                      icon: const Icon(Icons.copy_rounded, size: 20),
                      onPressed: () {
                        HapticFeedback.lightImpact();
                        final numbersOnly = _extractNumbersOnly(household.inviteCode);
                        Clipboard.setData(ClipboardData(text: numbersOnly));
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Row(
                              children: [
                                const Icon(Icons.check_circle_rounded, color: Colors.white, size: 18),
                                const SizedBox(width: 8),
                                Text('Copied "$numbersOnly" to clipboard'),
                              ],
                            ),
                            behavior: SnackBarBehavior.floating,
                            duration: const Duration(seconds: 2),
                          ),
                        );
                      },
                    ),
                    IconButton(
                      tooltip: 'Share Invite',
                      icon: const Icon(Icons.share_rounded, size: 20),
                      onPressed: () {
                        HapticFeedback.lightImpact();
                        final displayCode = _formatInviteCode(household.inviteCode);
                        final rawCode = household.inviteCode.replaceAll('-', '').trim();
                        final inviteLink = 'https://settle-smart.app/invite.html?space=$rawCode';
                        // ignore: deprecated_member_use
                        Share.share(
                          '''Join my space "${household.name}" on SettleSmart! Tap the link below to join automatically:

$inviteLink

Or enter Space Invite Code: $displayCode''',
                          subject: 'Join my space "${household.name}" on SettleSmart',
                        );
                      },
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildMembersList(BuildContext context, HouseholdsLoaded state) {
    final activeHouseholdId = state.activeHouseholdId;
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        boxShadow: AppColors.shadowLevel1(Theme.of(context).brightness),
      ),
      child: Material(
        color: Theme.of(context).colorScheme.surface,
        borderRadius: BorderRadius.circular(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Members',
                    style: Theme.of(context).textTheme.titleMedium
                        ?.copyWith(fontWeight: FontWeight.bold),
                  ),
                  if (activeHouseholdId != null)
                    TextButton.icon(
                      onPressed: () {
                        HapticFeedback.lightImpact();
                        OfflineGuard.run(
                          context,
                          featureName: 'Inviting members',
                          action: () {
                            _showInviteFriendsDialog(
                              context,
                              activeHouseholdId,
                              state.members.map((m) => m.uid).toList(),
                            );
                          },
                        );
                      },
                      icon: const Icon(Icons.person_add),
                      label: const Text('Invite'),
                    ),
                ],
              ),
            ),
            AnimatedSwitcher(
              duration: const Duration(milliseconds: 200),
              child: state.members.isEmpty
                  ? const Padding(
                      key: ValueKey('loading_members'),
                      padding: EdgeInsets.symmetric(horizontal: 16, vertical: 20),
                      child: Row(
                        children: [
                          SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          ),
                          SizedBox(width: 12),
                          Text('Updating members...'),
                        ],
                      ),
                    )
                  : Column(
                      key: ValueKey('members_${state.activeHouseholdId}'),
                      children: state.members.map(
                        (member) => ListTile(
                          leading: CircleAvatar(
                            backgroundImage: getAvatarProvider(member.photoUrl),
                            child: member.photoUrl == null
                                ? Text(
                                    member.displayName.isNotEmpty
                                        ? member.displayName[0].toUpperCase()
                                        : '?',
                                  )
                                : null,
                          ),
                          title: Text(member.displayName),
                          trailing: member.isAdmin
                              ? Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 4,
                                  ),
                                  decoration: BoxDecoration(
                                    color: Theme.of(context).colorScheme.primaryContainer,
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  child: Text(
                                    'Admin',
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: Theme.of(context)
                                          .colorScheme
                                          .onPrimaryContainer,
                                    ),
                                  ),
                                )
                              : null,
                        ),
                      ).toList(),
                    ),
            ),
          const SizedBox(height: 8),
        ],
      ),
    ),
  );
  }

  Widget _buildSwitchHousehold(
    BuildContext context,
    HouseholdsLoaded state,
    String? activeHouseholdId,
  ) {
    return Container(
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        borderRadius: BorderRadius.circular(20),
        boxShadow: AppColors.shadowLevel1(Theme.of(context).brightness),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
            child: Text(
              'Switch Space',
              style: Theme.of(context).textTheme.titleMedium
                  ?.copyWith(fontWeight: FontWeight.bold),
            ),
          ),
          ...(List.of(state.households)..sort((a, b) {
                if (a.isPersonal && !b.isPersonal) return -1;
                if (!a.isPersonal && b.isPersonal) return 1;
                return a.name.toLowerCase().compareTo(b.name.toLowerCase());
              }))
              .map((household) {
                final isSelected = household.id == activeHouseholdId;
                return Padding(
                  padding: const EdgeInsets.only(
                    bottom: 12.0,
                    left: 12.0,
                    right: 12.0,
                  ),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(16),
                    onTap: () {
                      if (household.id == activeHouseholdId) return;
                      HapticFeedback.selectionClick();
                      context.read<HouseholdBloc>().add(
                        SetActiveHouseholdEvent(household.id),
                      );
                    },
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 200),
                      curve: Curves.easeOutCubic,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                          color: isSelected
                              ? Theme.of(context).colorScheme.primary
                              : Theme.of(context).colorScheme.outlineVariant
                                    .withValues(alpha: 0.3),
                          width: isSelected ? 2 : 1,
                        ),
                        color: isSelected
                            ? Theme.of(context).colorScheme.primaryContainer
                                  .withValues(alpha: 0.15)
                            : Colors.transparent,
                      ),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 12,
                      ),
                      child: Row(
                        children: [
                          AnimatedContainer(
                            duration: const Duration(milliseconds: 200),
                            width: 40,
                            height: 40,
                            decoration: BoxDecoration(
                              color: isSelected
                                  ? Theme.of(context).colorScheme.primary
                                  : Theme.of(context)
                                        .colorScheme
                                        .surfaceContainerHighest,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Icon(
                              household.isPersonal
                                  ? Icons.person
                                  : Icons.home_work_rounded,
                              color: isSelected
                                  ? Theme.of(context).colorScheme.onPrimary
                                  : Theme.of(context)
                                        .colorScheme
                                        .onSurfaceVariant,
                            ),
                          ),
                          const SizedBox(width: 16),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  household.name,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: Theme.of(context).textTheme.titleMedium
                                      ?.copyWith(
                                        fontWeight: isSelected
                                            ? FontWeight.bold
                                            : FontWeight.normal,
                                        color: isSelected
                                            ? Theme.of(context)
                                                  .colorScheme
                                                  .primary
                                            : Theme.of(context)
                                                  .colorScheme
                                                  .onSurface,
                                      ),
                                ),
                                if (!household.isPersonal)
                                  Text(
                                    'Currency: ${household.currency}',
                                    style: Theme.of(context).textTheme.bodySmall
                                        ?.copyWith(
                                          color: Theme.of(context)
                                              .colorScheme
                                              .onSurfaceVariant,
                                        ),
                                  ),
                              ],
                            ),
                          ),
                          AnimatedSwitcher(
                            duration: const Duration(milliseconds: 200),
                            child: isSelected
                                ? Icon(
                                    Icons.check_circle_rounded,
                                    key: const ValueKey('checked'),
                                    color: Theme.of(context).colorScheme.primary,
                                  )
                                : Icon(
                                    Icons.circle_outlined,
                                    key: const ValueKey('unchecked'),
                                    color: Theme.of(context)
                                        .colorScheme
                                        .outlineVariant,
                                  ),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              }),
        ],
      ),
    ).animate().fadeIn(delay: 200.ms).slideY(begin: 0.1);
  }

  void _showInviteFriendsDialog(
    BuildContext context,
    String householdId,
    List<String> currentMemberIds,
  ) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (bottomSheetContext) {
        return Material(
          color: Theme.of(context).colorScheme.surface,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
          clipBehavior: Clip.antiAlias,
          child: DraggableScrollableSheet(
            expand: false,
            initialChildSize: 0.6,
            maxChildSize: 0.9,
            builder: (context, scrollController) {
              final friendsState = context
                  .watch<homehq_friends_bloc.FriendsBloc>()
                  .state;
              if (friendsState is homehq_friends_state.FriendsLoaded) {
                final acceptedFriends = friendsState.accepted
                    .where((f) => !currentMemberIds.contains(f.uid))
                    .toList();

                if (acceptedFriends.isEmpty) {
                  return Padding(
                    padding: const EdgeInsets.all(24.0),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.people_outline,
                          size: 64,
                          color: Colors.grey,
                        ),
                        const SizedBox(height: 16),
                        Text(
                          'No friends to invite',
                          style: Theme.of(context).textTheme.titleLarge,
                        ),
                        const SizedBox(height: 8),
                        const Text(
                          'All your friends are already in this space, or you need to add some friends first.',
                          textAlign: TextAlign.center,
                          style: TextStyle(color: Colors.grey),
                        ),
                      ],
                    ),
                  );
                }

                return Column(
                  children: [
                    Padding(
                      padding: const EdgeInsets.all(16.0),
                      child: Text(
                        'Invite Friends',
                        style: Theme.of(context).textTheme.titleLarge
                            ?.copyWith(fontWeight: FontWeight.bold),
                      ),
                    ),
                    Expanded(
                      child: ListView.builder(
                        controller: scrollController,
                        itemCount: acceptedFriends.length,
                        itemBuilder: (context, index) {
                          final friend = acceptedFriends[index];
                          return Material(
                            color: Colors.transparent,
                            child: ListTile(
                              leading: CircleAvatar(
                                backgroundImage: getAvatarProvider(
                                  friend.photoUrl,
                                ),
                                child: friend.photoUrl.isEmpty
                                    ? const Icon(Icons.person)
                                    : null,
                              ),
                              title: Text(
                                friend.displayName.isNotEmpty
                                    ? friend.displayName
                                    : friend.email,
                              ),
                              trailing: FilledButton.tonal(
                                onPressed: () {
                                  HapticFeedback.lightImpact();
                                  Navigator.pop(bottomSheetContext);
                                  context.read<HouseholdBloc>().add(
                                    AddFriendToHouseholdEvent(
                                      friendId: friend.uid,
                                      householdId: householdId,
                                    ),
                                  );
                                },
                                child: const Text('Add'),
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                  ],
                );
              }
              return Center(
                child: SettleSmartMascotLoader(
                  size: 140,
                  background: Theme.of(context).brightness == Brightness.dark
                      ? SettleSmartLoaderBackground.dark
                      : SettleSmartLoaderBackground.light,
                ),
              );
            },
          ),
        );
      },
    );
  }

  Widget _buildLeaveButton(BuildContext context, Household activeHousehold) {
    return Container(
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.errorContainer
            .withValues(alpha: 0.5),
        borderRadius: BorderRadius.circular(20),
        boxShadow: AppColors.shadowLevel1(Theme.of(context).brightness),
      ),
      child: Material(
        color: Colors.transparent,
        child: ListTile(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          onTap: () {
            HapticFeedback.lightImpact();
            OfflineGuard.run(
              context,
              featureName: 'Leaving this space',
              action: () async {
                await _onLeaveSpacePressed(context, activeHousehold);
              },
            );
          },
          leading: Icon(
            Icons.exit_to_app,
            color: Theme.of(context).colorScheme.error,
          ),
          title: Text(
            'Leave Space',
            style: TextStyle(
              color: Theme.of(context).colorScheme.error,
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
      ),
    ).animate().fadeIn(delay: 300.ms).slideY(begin: 0.1);
  }

  Future<void> _onLeaveSpacePressed(BuildContext context, Household activeHousehold) async {
    final currentUserId = Supabase.instance.client.auth.currentUser?.id ?? '';
    if (currentUserId.isEmpty) return;

    // Show checking dialog
    unawaited(
      showDialog<void>(
        context: context,
        barrierDismissible: false,
        builder: (_) => const Center(child: CustomLoadingIndicator()),
      ),
    );

    List<Balance> userDebts = [];
    try {
      final res = await sl<GetBalances>().call(activeHousehold.id);
      res.fold((_) {}, (balances) {
        userDebts = balances.where((b) =>
            (b.fromUserId == currentUserId || b.toUserId == currentUserId) && b.amount > 0.01).toList();
      });
    } catch (_) {}

    if (context.mounted) {
      Navigator.of(context, rootNavigator: true).pop(); // dismiss loading
    }

    if (!context.mounted) return;

    if (userDebts.isNotEmpty) {
      _showCannotLeaveDueToDebtDialog(context, activeHousehold, userDebts, currentUserId);
    } else {
      _showLeaveSpaceDialog(context, activeHousehold);
    }
  }

  void _showCannotLeaveDueToDebtDialog(
    BuildContext context,
    Household activeHousehold,
    List<Balance> debts,
    String currentUserId,
  ) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final currency = activeHousehold.currency;

    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (ctx) {
        return Container(
          decoration: BoxDecoration(
            color: theme.colorScheme.surface,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: isDark ? 0.4 : 0.1),
                blurRadius: 20,
                offset: const Offset(0, -4),
              ),
            ],
          ),
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Drag handle
              Center(
                child: Container(
                  width: 36,
                  height: 4,
                  decoration: BoxDecoration(
                    color: theme.colorScheme.onSurfaceVariant.withValues(alpha: 0.3),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 20),

              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.amber.shade700.withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Icon(
                      Icons.lock_clock_rounded,
                      color: Colors.amber.shade700,
                      size: 26,
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Cannot Leave Space',
                          style: theme.textTheme.titleLarge?.copyWith(
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'Active debts in ${activeHousehold.name}',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 20),

              // Debts list
              Container(
                decoration: BoxDecoration(
                  color: isDark ? const Color(0xFF161F28) : const Color(0xFFF9FAFB),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: Colors.amber.shade700.withValues(alpha: 0.3),
                    width: 1.2,
                  ),
                ),
                padding: const EdgeInsets.all(14),
                child: Column(
                  children: debts.map((d) {
                    final bool userOwes = d.fromUserId == currentUserId;
                    return Padding(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: Row(
                        children: [
                          Icon(
                            userOwes ? Icons.arrow_outward_rounded : Icons.arrow_downward_rounded,
                            color: userOwes ? Colors.red.shade400 : Colors.teal.shade400,
                            size: 18,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              userOwes
                                  ? 'You owe ${d.toUserName}'
                                  : '${d.fromUserName} owes you',
                              style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13.5),
                            ),
                          ),
                          Text(
                            '$currency ${d.amount.toStringAsFixed(2)}',
                            style: TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 14,
                              color: userOwes ? Colors.red.shade400 : Colors.teal.shade400,
                            ),
                          ),
                        ],
                      ),
                    );
                  }).toList(),
                ),
              ),

              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.4),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  children: [
                    Icon(
                      Icons.info_outline_rounded,
                      size: 18,
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'All debts and balances in this space must be completely settled before any member or admin can leave.',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                          fontSize: 11.5,
                          height: 1.3,
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 24),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  style: FilledButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                  ),
                  onPressed: () {
                    HapticFeedback.lightImpact();
                    Navigator.of(ctx).pop();
                  },
                  child: const Text('Understood', style: TextStyle(fontWeight: FontWeight.bold)),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  void _showLeaveSpaceDialog(BuildContext context, Household activeHousehold) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final currentUserId = Supabase.instance.client.auth.currentUser?.id ?? '';
    final bool isUserAdmin = activeHousehold.roles[currentUserId] == 'admin' || activeHousehold.createdBy == currentUserId;
    final int remainingCount = activeHousehold.memberIds.where((id) => id != currentUserId).length;

    final hState = context.read<HouseholdBloc>().state;
    final List<HouseholdMember> remainingMembers = [];
    if (hState is HouseholdsLoaded) {
      remainingMembers.addAll(hState.members.where((m) => m.uid != currentUserId));
    }
    if (remainingMembers.isEmpty && activeHousehold.memberIds.length > 1) {
      final otherIds = activeHousehold.memberIds.where((id) => id != currentUserId).toList();
      for (final id in otherIds) {
        remainingMembers.add(HouseholdMember(
          uid: id,
          displayName: 'Member (${id.substring(0, id.length > 6 ? 6 : id.length)})',
          email: '',
          role: activeHousehold.roles[id] ?? 'member',
        ));
      }
    }

    String? selectedAdminId = remainingMembers.isNotEmpty ? remainingMembers.first.uid : null;

    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setModalState) {
            return Container(
              decoration: BoxDecoration(
                color: theme.colorScheme.surface,
                borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: isDark ? 0.4 : 0.1),
                    blurRadius: 20,
                    offset: const Offset(0, -4),
                  ),
                ],
              ),
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Drag handle
                  Center(
                    child: Container(
                      width: 36,
                      height: 4,
                      decoration: BoxDecoration(
                        color: theme.colorScheme.onSurfaceVariant.withValues(
                          alpha: 0.3,
                        ),
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                  const SizedBox(height: 20),
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: theme.colorScheme.errorContainer.withValues(
                            alpha: 0.5,
                          ),
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Icon(
                          Icons.exit_to_app_rounded,
                          color: theme.colorScheme.error,
                          size: 24,
                        ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Leave ${activeHousehold.name}?',
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.titleLarge?.copyWith(
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              'Choose what happens to your expenses from this space.',
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: theme.colorScheme.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 20),

                  if (isUserAdmin && remainingCount > 0) ...[
                    Container(
                      margin: const EdgeInsets.only(bottom: 16),
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: theme.colorScheme.primaryContainer.withValues(alpha: isDark ? 0.2 : 0.35),
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                          color: theme.colorScheme.primary.withValues(alpha: 0.35),
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Icon(Icons.shield_rounded, color: theme.colorScheme.primary, size: 20),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  'Select Next Space Admin',
                                  style: TextStyle(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 14,
                                    color: theme.colorScheme.primary,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Text(
                            'Before leaving, select who will take over space leadership:',
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
                              fontSize: 11.5,
                              height: 1.3,
                            ),
                          ),
                          const SizedBox(height: 12),
                          ...remainingMembers.map((m) {
                            final bool isSelected = (m.uid == selectedAdminId);
                            final bool isSenior = (remainingMembers.first.uid == m.uid);
                            return InkWell(
                              onTap: () {
                                HapticFeedback.selectionClick();
                                setModalState(() {
                                  selectedAdminId = m.uid;
                                });
                              },
                              borderRadius: BorderRadius.circular(12),
                              child: Container(
                                margin: const EdgeInsets.only(bottom: 8),
                                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                                decoration: BoxDecoration(
                                  color: isSelected
                                      ? theme.colorScheme.primary.withValues(alpha: 0.15)
                                      : theme.colorScheme.surface,
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(
                                    color: isSelected
                                        ? theme.colorScheme.primary
                                        : theme.colorScheme.outlineVariant.withValues(alpha: 0.4),
                                    width: isSelected ? 1.5 : 1,
                                  ),
                                ),
                                child: Row(
                                  children: [
                                    CircleAvatar(
                                      radius: 16,
                                      backgroundImage: getAvatarProvider(m.photoUrl),
                                      child: m.photoUrl == null
                                          ? Text(
                                              m.displayName.isNotEmpty ? m.displayName[0].toUpperCase() : '?',
                                              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
                                            )
                                          : null,
                                    ),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            m.displayName,
                                            style: TextStyle(
                                              fontWeight: isSelected ? FontWeight.bold : FontWeight.w600,
                                              fontSize: 13,
                                            ),
                                          ),
                                          if (isSenior)
                                            Text(
                                              'Recommended (Longest-standing)',
                                              style: TextStyle(
                                                fontSize: 10.5,
                                                color: theme.colorScheme.primary,
                                                fontWeight: FontWeight.w600,
                                              ),
                                            ),
                                        ],
                                      ),
                                    ),
                                    Icon(
                                      isSelected ? Icons.check_circle_rounded : Icons.radio_button_unchecked_rounded,
                                      color: isSelected ? theme.colorScheme.primary : theme.colorScheme.outlineVariant,
                                      size: 20,
                                    ),
                                  ],
                                ),
                              ),
                            );
                          }),
                        ],
                      ),
                    ),
                  ] else if (isUserAdmin && remainingCount == 0) ...[
                    Container(
                      margin: const EdgeInsets.only(bottom: 16),
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: theme.colorScheme.errorContainer.withValues(alpha: isDark ? 0.25 : 0.4),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: theme.colorScheme.error.withValues(alpha: 0.3),
                        ),
                      ),
                      child: Row(
                        children: [
                          Icon(Icons.warning_amber_rounded, color: theme.colorScheme.error, size: 20),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              'You are the sole member of this space. Leaving will permanently delete this space and all associated records.',
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: theme.colorScheme.error,
                                fontWeight: FontWeight.w600,
                                fontSize: 11.5,
                                height: 1.3,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],

                  // Option 1: Keep Expenses
                  InkWell(
                    onTap: () {
                      HapticFeedback.lightImpact();
                      Navigator.of(ctx).pop();
                      context.read<HouseholdBloc>().add(
                        LeaveHouseholdEvent(
                          activeHousehold.id,
                          keepExpenses: true,
                          newAdminId: selectedAdminId,
                        ),
                      );
                    },
                    borderRadius: BorderRadius.circular(18),
                    child: Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: theme.colorScheme.primaryContainer.withValues(
                          alpha: isDark ? 0.2 : 0.35,
                        ),
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(
                          color: theme.colorScheme.primary.withValues(alpha: 0.3),
                        ),
                      ),
                      child: Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: theme.colorScheme.primary.withValues(
                                alpha: 0.15,
                              ),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Icon(
                              Icons.bookmark_added_rounded,
                              color: theme.colorScheme.primary,
                              size: 22,
                            ),
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  isUserAdmin && remainingCount > 0
                                      ? 'Keep Expenses & Transfer Ownership'
                                      : 'Keep Expenses & Leave',
                                  style: theme.textTheme.titleSmall?.copyWith(
                                    fontWeight: FontWeight.bold,
                                    color: theme.colorScheme.primary,
                                  ),
                                ),
                                const SizedBox(height: 3),
                                Text(
                                  'Transfers your share of expenses to your Personal space so your spending history and reports stay complete.',
                                  style: theme.textTheme.bodySmall?.copyWith(
                                    color: theme.colorScheme.onSurfaceVariant,
                                    fontSize: 11,
                                    height: 1.3,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),

                  const SizedBox(height: 12),

                  // Option 2: Delete Expenses
                  InkWell(
                    onTap: () {
                      HapticFeedback.lightImpact();
                      Navigator.of(ctx).pop();
                      context.read<HouseholdBloc>().add(
                        LeaveHouseholdEvent(
                          activeHousehold.id,
                          keepExpenses: false,
                          newAdminId: selectedAdminId,
                        ),
                      );
                    },
                    borderRadius: BorderRadius.circular(18),
                    child: Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: theme.colorScheme.surfaceContainerHighest.withValues(
                          alpha: 0.3,
                        ),
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(
                          color: theme.colorScheme.outlineVariant.withValues(
                            alpha: 0.4,
                          ),
                        ),
                      ),
                      child: Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: theme.colorScheme.error.withValues(alpha: 0.1),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Icon(
                              Icons.delete_outline_rounded,
                              color: theme.colorScheme.error,
                              size: 22,
                            ),
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  isUserAdmin && remainingCount > 0
                                      ? 'Delete Expenses & Transfer Ownership'
                                      : 'Delete Expenses & Leave',
                                  style: theme.textTheme.titleSmall?.copyWith(
                                    fontWeight: FontWeight.bold,
                                    color: theme.colorScheme.error,
                                  ),
                                ),
                                const SizedBox(height: 3),
                                Text(
                                  'Leaves the space without saving any of these expenses to your Personal space.',
                                  style: theme.textTheme.bodySmall?.copyWith(
                                    color: theme.colorScheme.onSurfaceVariant,
                                    fontSize: 11,
                                    height: 1.3,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),

                  const SizedBox(height: 16),

                  // Cancel button
                  SizedBox(
                    width: double.infinity,
                    child: TextButton(
                      onPressed: () => Navigator.of(ctx).pop(),
                      child: const Text('Cancel'),
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  String _formatInviteCode(String code) {
    final clean = code.trim().toUpperCase();
    if (clean.startsWith('HQ') && !clean.startsWith('HQ-') && clean.length > 2) {
      return 'HQ-${clean.substring(2)}';
    }
    return clean;
  }

  String _extractNumbersOnly(String code) {
    final clean = code.trim().toUpperCase();
    if (clean.startsWith('HQ-')) {
      return clean.substring(3);
    } else if (clean.startsWith('HQ')) {
      return clean.substring(2);
    }
    return clean.replaceAll(RegExp(r'[^0-9]'), '');
  }
}
