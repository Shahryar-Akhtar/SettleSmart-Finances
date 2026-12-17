import 'dart:async';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:homehq/core/widgets/app_loading.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:homehq/core/utils/currency_extension.dart';
import 'package:homehq/core/theme/app_colors.dart';
import 'package:homehq/features/expense/domain/entities/balance.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:homehq/features/dashboard/presentation/bloc/dashboard_bloc.dart';
import 'package:homehq/features/expense/presentation/bloc/expense_list_bloc.dart';
import 'package:homehq/features/expense/presentation/bloc/balance_bloc.dart';
import 'package:homehq/core/services/settlement_service.dart';
import 'package:homehq/core/widgets/offline_guard.dart';
import 'package:homehq/core/di/injection.dart';
import 'package:homehq/core/widgets/app_avatar.dart';
import 'package:homehq/features/household/presentation/bloc/household_bloc.dart';
import 'package:homehq/features/friends/presentation/bloc/friends_bloc.dart';
import 'package:homehq/features/friends/presentation/bloc/friends_state.dart';
import 'package:homehq/features/mascot/presentation/widgets/mascot_celebration_dialog.dart';

class BalanceCard extends StatefulWidget {
  final List<Balance> balances;
  final String? currentUserId;
  final String? householdId;
  final Map<String, String?>? memberPhotoUrls;

  const BalanceCard({
    super.key,
    required this.balances,
    this.currentUserId,
    this.householdId,
    this.memberPhotoUrls,
  });

  @override
  State<BalanceCard> createState() => _BalanceCardState();
}

class _BalanceCardState extends State<BalanceCard> {
  final Map<String, bool> _pendingRequests = {};
  RealtimeChannel? _settlementsSub;

  @override
  void initState() {
    super.initState();
    _loadPendingRequests();
    _setupRealtimeSubscription();
  }

  void _setupRealtimeSubscription() {
    if (_settlementsSub != null) {
      Supabase.instance.client.removeChannel(_settlementsSub!);
      _settlementsSub = null;
    }
    if (widget.householdId != null && widget.householdId!.isNotEmpty) {
      _settlementsSub = Supabase.instance.client
          .channel('balance_card_settlements_${widget.householdId}')
          .onPostgresChanges(
            event: PostgresChangeEvent.all,
            schema: 'public',
            table: 'settlements',
            filter: PostgresChangeFilter(
              type: PostgresChangeFilterType.eq,
              column: 'household_id',
              value: widget.householdId!,
            ),
            callback: (payload) {
              _loadPendingRequests();
              if (mounted && widget.householdId != null) {
                context.read<BalanceBloc>().add(LoadBalancesEvent(widget.householdId!));
              }
            },
          )
          .subscribe();
    }
  }

  @override
  void dispose() {
    if (_settlementsSub != null) {
      Supabase.instance.client.removeChannel(_settlementsSub!);
      _settlementsSub = null;
    }
    super.dispose();
  }

  @override
  void didUpdateWidget(BalanceCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.householdId != oldWidget.householdId) {
      _setupRealtimeSubscription();
      _loadPendingRequests();
    } else if (widget.balances != oldWidget.balances) {
      _loadPendingRequests();
    }
  }

  Future<void> _loadPendingRequests() async {
    final hid = widget.householdId;
    if (hid == null || hid.isEmpty) return;

    final debtors = widget.balances.where((b) => b.fromUserId == widget.currentUserId).toList();
    if (debtors.isEmpty) {
      if (_pendingRequests.isNotEmpty && mounted) {
        setState(() => _pendingRequests.clear());
      }
      return;
    }

    try {
      final pendingRecipients = await sl<SettlementService>().getPendingSettlementRecipients(hid);
      if (!mounted) return;

      final updated = <String, bool>{};
      for (final balance in debtors) {
        updated[balance.toUserId] = pendingRecipients.contains(balance.toUserId);
      }

      setState(() {
        _pendingRequests.addAll(updated);
      });
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    final balances = widget.balances;
    final currentUserId = widget.currentUserId;

    final relevantBalances = currentUserId != null
        ? balances
              .where(
                (b) =>
                    b.fromUserId == currentUserId ||
                    b.toUserId == currentUserId,
              )
              .toList()
        : balances;
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return Container(
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF161F28) : theme.cardColor,
        borderRadius: BorderRadius.circular(20),
        border: isDark
            ? Border.all(
                color: Colors.white.withValues(alpha: 0.08),
                width: 1,
              )
            : null,
        boxShadow: AppColors.shadowLevel1(theme.brightness),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Who Owes Who',
              style: Theme.of(context).textTheme.titleLarge
                  ?.copyWith(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 16),
            if (relevantBalances.isEmpty)
              Center(
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 24.0),
                  child: Text(
                    'All settled up!',
                    style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
              )
            else
              ...relevantBalances.map(
                (balance) => _buildBalanceRow(context, balance),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildBalanceRow(BuildContext context, Balance balance) {
    final theme = Theme.of(context);
    final bool isDark = theme.brightness == Brightness.dark;
    final bool isOwedToMe = balance.toUserId == widget.currentUserId;
    final bool iOwe = balance.fromUserId == widget.currentUserId;

    final Color badgeBg;
    final Color badgeBorder;
    final Color badgeTextColor;

    if (isOwedToMe) {
      badgeBg = isDark
          ? const Color(0xFF047857).withValues(alpha: 0.25)
          : const Color(0xFF1B4332).withValues(alpha: 0.10);
      badgeBorder = isDark
          ? const Color(0xFF10B981).withValues(alpha: 0.35)
          : const Color(0xFF1B4332).withValues(alpha: 0.20);
      badgeTextColor = isDark
          ? const Color(0xFF34D399)
          : const Color(0xFF1B4332);
    } else if (iOwe) {
      badgeBg = const Color(0xFFEF4444).withValues(alpha: isDark ? 0.2 : 0.1);
      badgeBorder = const Color(0xFFEF4444).withValues(alpha: isDark ? 0.35 : 0.25);
      badgeTextColor = isDark ? const Color(0xFFF87171) : const Color(0xFFDC2626);
    } else {
      badgeBg = theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.5);
      badgeBorder = theme.colorScheme.outlineVariant.withValues(alpha: 0.4);
      badgeTextColor = theme.colorScheme.onSurfaceVariant;
    }

    final String targetUserId = isOwedToMe
        ? balance.fromUserId
        : (iOwe ? balance.toUserId : balance.fromUserId);
    final String name = isOwedToMe
        ? balance.fromUserName
        : (iOwe ? balance.toUserName : balance.fromUserName);
    final String actionText = isOwedToMe ? 'Owes you' : (iOwe ? 'You owe' : 'Owes ');

    String? photoUrl = widget.memberPhotoUrls?[targetUserId];
    if (photoUrl == null || photoUrl.isEmpty) {
      try {
        final hState = context.read<HouseholdBloc>().state;
        if (hState is HouseholdsLoaded) {
          for (final m in hState.members) {
            if (m.uid == targetUserId) {
              photoUrl = m.photoUrl;
              break;
            }
          }
        }
      } catch (_) {}
    }
    if (photoUrl == null || photoUrl.isEmpty) {
      try {
        final fState = context.read<FriendsBloc>().state;
        if (fState is FriendsLoaded) {
          for (final f in fState.friends) {
            if (f.uid == targetUserId) {
              photoUrl = f.photoUrl;
              break;
            }
          }
        }
      } catch (_) {}
    }

    return Container(
      margin: const EdgeInsets.only(bottom: 12.0),
      padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 12.0),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surfaceContainerHighest
            .withValues(alpha: 0.3),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: Theme.of(context).colorScheme.outlineVariant
              .withValues(alpha: 0.5),
        ),
      ),
      child: Column(
        children: [
          Row(
            children: [
              AppAvatar(
                photoUrl: photoUrl,
                name: name,
                radius: 20,
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      name,
                      style: Theme.of(context).textTheme.titleMedium
                          ?.copyWith(fontWeight: FontWeight.bold),
                    ),
                    Text(
                      actionText,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 140),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: badgeBg,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                      color: badgeBorder,
                      width: 1,
                    ),
                  ),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: TweenAnimationBuilder<double>(
                      tween: Tween<double>(begin: 0, end: balance.amount),
                      duration: const Duration(milliseconds: 250),
                      curve: Curves.easeOutCubic,
                      builder: (context, value, child) {
                        return Text(
                          context.currencyFormatter.format(value),
                          style: Theme.of(context).textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w800,
                            color: badgeTextColor,
                          ),
                        );
                      },
                    ),
                  ),
                ),
              ),
            ],
          ),
          if (isOwedToMe && widget.householdId != null) ...[
            const SizedBox(height: 12),
            Container(
              width: double.infinity,
              constraints: const BoxConstraints(minHeight: 44),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(14),
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: isDark
                      ? const [Color(0xFF064E3B), Color(0xFF047857), Color(0xFF065F46)]
                      : const [Color(0xFF1B4332), Color(0xFF2D6A4F)],
                ),
                border: Border.all(
                  color: Colors.white.withValues(alpha: isDark ? 0.15 : 0.1),
                  width: 1,
                ),
                boxShadow: [
                  BoxShadow(
                    color: const Color(0xFF047857).withValues(alpha: isDark ? 0.35 : 0.2),
                    blurRadius: 10,
                    offset: const Offset(0, 3),
                  ),
                ],
              ),
              child: Material(
                color: Colors.transparent,
                child: InkWell(
                  borderRadius: BorderRadius.circular(14),
                  onTap: () {
                    HapticFeedback.lightImpact();
                    OfflineGuard.run(
                      context,
                      featureName: 'Settling balances',
                      action: () {
                        _showMarkAsPaidDialog(context, balance, name);
                      },
                    );
                  },
                  child: const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                    child: Center(
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.check_circle_outline_rounded, size: 18, color: Colors.white),
                          SizedBox(width: 8),
                          Text(
                            'Mark as Paid',
                            style: TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w700,
                              fontSize: 14,
                              letterSpacing: 0.3,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
          if (iOwe && widget.householdId != null) ...[
            const SizedBox(height: 12),
            Builder(
              builder: (context) {
                final hasPending = _pendingRequests[balance.toUserId] ?? false;
                return Container(
                  width: double.infinity,
                  constraints: const BoxConstraints(minHeight: 44),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(14),
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: hasPending
                          ? (isDark
                              ? [const Color(0xFF374151), const Color(0xFF1F2937)]
                              : [const Color(0xFF9CA3AF), const Color(0xFF6B7280)])
                          : (isDark
                              ? const [Color(0xFF064E3B), Color(0xFF047857), Color(0xFF065F46)]
                              : const [Color(0xFF1B4332), Color(0xFF2D6A4F)]),
                    ),
                    border: Border.all(
                      color: Colors.white.withValues(alpha: isDark ? 0.15 : 0.1),
                      width: 1,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: (hasPending
                                ? Colors.black
                                : const Color(0xFF047857))
                            .withValues(alpha: isDark ? 0.35 : 0.2),
                        blurRadius: 10,
                        offset: const Offset(0, 3),
                      ),
                    ],
                  ),
                  child: Material(
                    color: Colors.transparent,
                    child: InkWell(
                      borderRadius: BorderRadius.circular(14),
                      onTap: hasPending
                          ? null
                          : () {
                              HapticFeedback.lightImpact();
                              OfflineGuard.run(
                                context,
                                featureName: 'Requesting a settlement',
                                action: () {
                                  _showSettleUpDialog(context, balance, name);
                                },
                              );
                            },
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                        child: Center(
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(
                                hasPending ? Icons.hourglass_top_rounded : Icons.send_rounded,
                                size: 16,
                                color: Colors.white,
                              ),
                              const SizedBox(width: 8),
                              Text(
                                hasPending ? 'Pending...' : 'Settle Up',
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w700,
                                  fontSize: 14,
                                  letterSpacing: 0.3,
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
        ],
      ),
    );
  }

  void _showMarkAsPaidDialog(BuildContext context, Balance balance, String name) {
    showDialog<void>(
      context: context,
      builder: (context) {
        bool isLoading = false;
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return PopScope(
              canPop: !isLoading,
              child: AlertDialog(
                title: const Text('Mark as Paid'),
                content: Text('Confirm that $name has paid you ${context.currencyFormatter.format(balance.amount)}?'),
                actions: [
                  TextButton(
                    onPressed: isLoading ? null : () => Navigator.pop(context),
                    child: Text(
                      'Cancel',
                      style: TextStyle(
                        color: Theme.of(context).brightness == Brightness.dark
                            ? Colors.white60
                            : Theme.of(context).colorScheme.onSurfaceVariant,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  Container(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(12),
                      gradient: LinearGradient(
                        colors: Theme.of(context).brightness == Brightness.dark
                            ? const [Color(0xFF064E3B), Color(0xFF047857)]
                            : const [Color(0xFF1B4332), Color(0xFF2D6A4F)],
                      ),
                    ),
                    child: ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.transparent,
                        shadowColor: Colors.transparent,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
                      ),
                      onPressed: isLoading
                          ? null
                          : () async {
                              setDialogState(() => isLoading = true);
                              try {
                                await sl<SettlementService>().markAsPaid(
                                  householdId: widget.householdId!,
                                  paidBy: balance.fromUserId,
                                  amount: balance.amount,
                                );
                                if (context.mounted) {
                                  Navigator.pop(context);
                                  unawaited(
                                    MascotCelebrationDialog.showBillSettled(
                                      context,
                                      friendName: name,
                                      amount: balance.amount,
                                    ),
                                  );
                                  try {
                                    context.read<BalanceBloc>().add(LoadBalancesEvent(widget.householdId!));
                                  } catch (_) {}
                                  try {
                                    context.read<DashboardBloc>().add(LoadDashboard(widget.householdId!));
                                  } catch (_) {}
                                  try {
                                    context.read<ExpenseListBloc>().add(LoadExpenses(widget.householdId!));
                                  } catch (_) {}
                                  unawaited(_loadPendingRequests());
                                }
                              } catch (e) {
                                setDialogState(() => isLoading = false);
                                if (context.mounted) {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(content: Text('Error: $e')),
                                  );
                                }
                              }
                            },
                      child: isLoading
                          ? const CustomLoadingIndicator.button(size: 24)
                          : const Text('Confirm', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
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

  void _showSettleUpDialog(BuildContext context, Balance balance, String name) {
    showDialog<void>(
      context: context,
      builder: (context) {
        bool isLoading = false;
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              title: Text('Settle Up with $name'),
              content: Text(
                'Send a request to $name to confirm you paid ${context.currencyFormatter.format(balance.amount)}?',
              ),
              actions: [
                TextButton(
                  onPressed: isLoading ? null : () => Navigator.pop(context),
                  child: Text(
                    'Cancel',
                    style: TextStyle(
                      color: Theme.of(context).brightness == Brightness.dark
                          ? Colors.white60
                          : Theme.of(context).colorScheme.onSurfaceVariant,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                Container(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(12),
                    gradient: LinearGradient(
                      colors: Theme.of(context).brightness == Brightness.dark
                          ? const [Color(0xFF064E3B), Color(0xFF047857)]
                          : const [Color(0xFF1B4332), Color(0xFF2D6A4F)],
                    ),
                  ),
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.transparent,
                      shadowColor: Colors.transparent,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
                    ),
                    onPressed: isLoading
                        ? null
                        : () async {
                            setDialogState(() => isLoading = true);
                            try {
                              await sl<SettlementService>().requestSettlement(
                                householdId: widget.householdId!,
                                paidTo: balance.toUserId,
                                amount: balance.amount,
                              );
                              if (context.mounted) {
                                Navigator.pop(context);
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(
                                    content: Text('Settlement request sent!'),
                                  ),
                                );
                                unawaited(_loadPendingRequests());
                              }
                            } catch (e) {
                              setDialogState(() => isLoading = false);
                              if (context.mounted) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(content: Text('Error: $e')),
                                );
                              }
                            }
                          },
                    child: isLoading
                        ? const CustomLoadingIndicator.button(size: 24)
                        : const Text('Send Request', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                  ),
                ),
              ],
            );
          },
        );
      },
    );
  }
}
