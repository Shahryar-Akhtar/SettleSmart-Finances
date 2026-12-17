import 'package:flutter/material.dart';
import 'package:homehq/core/theme/app_colors.dart';
import 'package:homehq/core/utils/currency_extension.dart';
import 'package:intl/intl.dart';
import 'package:homehq/features/expense/domain/entities/expense.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:homehq/features/auth/presentation/bloc/auth_bloc.dart';
import 'package:homehq/features/household/presentation/bloc/household_bloc.dart';

class ExpenseCard extends StatelessWidget {
  final Expense expense;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final VoidCallback? onDelete;

  const ExpenseCard({
    super.key,
    required this.expense,
    this.onTap,
    this.onLongPress,
    this.onDelete,
  });

  String _formatPaidBy(BuildContext context, Expense expense) {
    final paidByUids = expense.paidBy.keys.toList();
    final hState = context.read<HouseholdBloc>().state;
    final Map<String, String> memberMap = {};
    if (hState is HouseholdsLoaded) {
      for (final m in hState.members) {
        if (m.displayName.trim().isNotEmpty) {
          memberMap[m.uid] = m.displayName.trim();
        }
      }
    }
    final authState = context.read<AuthBloc>().state;
    if (authState is Authenticated && authState.user.displayName.trim().isNotEmpty) {
      memberMap[authState.user.uid] = authState.user.displayName.trim();
    }

    final List<String> resolvedNames = [];
    final allUids = paidByUids.isNotEmpty ? paidByUids : (expense.paidByNames?.keys.toList() ?? []);
    for (final uid in allUids) {
      if (memberMap.containsKey(uid)) {
        resolvedNames.add(memberMap[uid]!);
      } else if (expense.paidByNames != null &&
          expense.paidByNames!.containsKey(uid) &&
          expense.paidByNames![uid]!.trim().isNotEmpty) {
        resolvedNames.add(expense.paidByNames![uid]!.trim());
      }
    }

    if (resolvedNames.isEmpty) {
      if (expense.paidByNames != null && expense.paidByNames!.isNotEmpty) {
        final fallback = expense.paidByNames!.values.where((v) => v.trim().isNotEmpty).toList();
        if (fallback.isNotEmpty) return fallback[0];
      }
      return 'Someone';
    }

    if (resolvedNames.length == 1) return resolvedNames[0];
    if (resolvedNames.length == 2) return '${resolvedNames[0]} & ${resolvedNames[1]}';
    return '${resolvedNames[0]} & ${resolvedNames.length - 1} others';
  }

  Color _getCategoryColor(String category) => AppColors.getCategoryColor(category);

  IconData _getCategoryIcon(String category) => AppColors.getCategoryIcon(category);

  @override
  Widget build(BuildContext context) {
    final currencyFormatter = context.currencyFormatter; // Use locale eventually

    final authState = context.read<AuthBloc>().state;
    final currentUserId = authState is Authenticated ? authState.user.uid : null;
    final bool isSplit = expense.splitType != SplitType.none && expense.splits.length > 1;
    final bool isUserParticipant = currentUserId != null &&
        (expense.paidBy.containsKey(currentUserId) || expense.splits.containsKey(currentUserId));
    final double userPaid = currentUserId != null
        ? ((expense.paidBy[currentUserId] as num?)?.toDouble() ?? 0.0)
        : expense.amount;
    final double displayAmount = (isSplit && isUserParticipant) ? userPaid : expense.amount;
    final bool showTotalSubtitle = isSplit && isUserParticipant && (userPaid != expense.amount);

    return Card(
      elevation: 2,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: InkWell(
        onTap: onTap,
        onLongPress: onLongPress ?? (onDelete == null ? null : () {
          showDialog<void>(
            context: context,
            builder: (ctx) => AlertDialog(
              title: const Text('Delete Expense?'),
              content: const Text('Are you sure you want to delete this expense?'),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(ctx),
                  child: const Text('Cancel'),
                ),
                TextButton(
                  onPressed: () {
                    Navigator.pop(ctx);
                    onDelete!();
                  },
                  child: const Text('Delete', style: TextStyle(color: Colors.red)),
                ),
              ],
            ),
          );
        }),
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.all(16.0),
          child: Row(
            children: [
              CircleAvatar(
                backgroundColor: _getCategoryColor(expense.category).withValues(alpha: 0.2),
                child: Icon(
                  _getCategoryIcon(expense.category),
                  color: _getCategoryColor(expense.category),
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      expense.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${DateFormat.yMMMd().format(expense.date)} • ${expense.category}',
                      style: TextStyle(color: Colors.grey.shade600, fontSize: 12),
                    ),
                    if (expense.paidBy.isNotEmpty || (expense.paidByNames != null && expense.paidByNames!.isNotEmpty)) ...[
                      const SizedBox(height: 2),
                      Text(
                        'Paid by ${_formatPaidBy(context, expense)}',
                        style: TextStyle(color: Colors.grey.shade500, fontSize: 11, fontStyle: FontStyle.italic),
                      ),
                    ],
                    if (expense.splitType != SplitType.none && expense.splits.length > 1) ...[
                      const SizedBox(height: 4),
                      Text(
                        'Split with ${expense.splits.length} people',
                        style: const TextStyle(color: Colors.blue, fontSize: 12, fontWeight: FontWeight.w500),
                      ),
                    ]
                  ],
                ),
              ),
              const SizedBox(width: 8),
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 120),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        currencyFormatter.format(displayAmount),
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 16,
                        ),
                      ),
                    ),
                    if (showTotalSubtitle) ...[
                      const SizedBox(height: 2),
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          'of ${currencyFormatter.format(expense.amount)}',
                          style: TextStyle(
                            fontSize: 11,
                            color: Colors.grey.shade500,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}



