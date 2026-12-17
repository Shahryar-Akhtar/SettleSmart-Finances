import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:homehq/features/auth/presentation/bloc/auth_bloc.dart';
import 'package:homehq/features/household/presentation/bloc/household_bloc.dart';
import 'package:homehq/core/utils/currency_extension.dart';
import 'package:intl/intl.dart';
import 'package:homehq/features/expense/domain/entities/expense.dart';

import 'package:homehq/core/theme/app_colors.dart';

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

  @override
  Widget build(BuildContext context) {
    final currencyFormatter = context.currencyFormatter; // Use locale eventually
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final categoryColor = AppColors.getCategoryColor(expense.category);
    final categoryIcon = AppColors.getCategoryIcon(expense.category);

    final authState = context.read<AuthBloc>().state;
    final currentUserId = authState is Authenticated ? authState.user.uid : null;
    final bool isSplit = expense.splitType != SplitType.none && expense.splits.length > 1;
    final bool isUserParticipant = currentUserId != null &&
        (expense.paidBy.containsKey(currentUserId) || expense.splits.containsKey(currentUserId));
    final double myShare = currentUserId != null
        ? ((expense.splits[currentUserId] as num?)?.toDouble() ?? 0.0)
        : 0.0;
    final bool showShareSubtitle = isSplit && isUserParticipant && myShare > 0;

    return Container(
      decoration: BoxDecoration(
        boxShadow: AppColors.shadowLevel1(theme.brightness),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Card(
        elevation: 0,
        margin: EdgeInsets.zero,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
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
          borderRadius: BorderRadius.circular(20),
          child: IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (!isDark)
                  Container(
                    width: 4,
                    color: categoryColor,
                  ),
                Expanded(
                  child: Padding(
                    padding: EdgeInsets.fromLTRB(isDark ? 16 : 12, 16, 16, 16),
                    child: Row(
                      children: [
                        Container(
                          width: 48,
                          height: 48,
                          decoration: BoxDecoration(
                            color: categoryColor.withValues(alpha: isDark ? 0.18 : 0.12),
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: Icon(
                            categoryIcon,
                            color: categoryColor,
                          ),
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      expense.title,
                                      style: TextStyle(
                                        fontWeight: FontWeight.bold,
                                        fontSize: 16,
                                        color: isDark ? Colors.white : null,
                                      ),
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                  if (expense.isPendingSync) ...[
                                    const SizedBox(width: 6),
                                    Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                      decoration: BoxDecoration(
                                        color: Colors.amber.withValues(alpha: 0.15),
                                        borderRadius: BorderRadius.circular(6),
                                        border: Border.all(
                                          color: Colors.amber.withValues(alpha: 0.4),
                                          width: 0.8,
                                        ),
                                      ),
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Icon(
                                            Icons.cloud_upload_outlined,
                                            size: 11,
                                            color: Colors.amber.shade800,
                                          ),
                                          const SizedBox(width: 3),
                                          Text(
                                            'Pending Sync',
                                            style: TextStyle(
                                              color: Colors.amber.shade800,
                                              fontSize: 10,
                                              fontWeight: FontWeight.w600,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                              const SizedBox(height: 4),
                              Text(
                                '${DateFormat.yMMMd().format(expense.date)} • ${expense.category}',
                                style: TextStyle(
                                  color: isDark ? const Color(0xFF94A3B8) : Colors.grey.shade600,
                                  fontSize: 12,
                                ),
                              ),
                              if (expense.paidBy.isNotEmpty || (expense.paidByNames != null && expense.paidByNames!.isNotEmpty)) ...[
                                const SizedBox(height: 2),
                                Text(
                                  'Paid by ${_formatPaidBy(context, expense)}',
                                  style: TextStyle(
                                    color: isDark ? const Color(0xFF64748B) : Colors.grey.shade500,
                                    fontSize: 11,
                                    fontStyle: FontStyle.italic,
                                  ),
                                ),
                              ],
                              if (expense.splitType != SplitType.none && expense.splits.length > 1) ...[
                                const SizedBox(height: 4),
                                Text(
                                  'Split with ${expense.splits.length} people',
                                  style: TextStyle(
                                    color: isDark ? const Color(0xFF38BDF8) : Colors.blue,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ]
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 130),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              FittedBox(
                                fit: BoxFit.scaleDown,
                                child: Text(
                                  currencyFormatter.format(expense.amount),
                                  style: TextStyle(
                                    fontWeight: FontWeight.w800,
                                    fontSize: 18,
                                    color: isDark ? Colors.white : null,
                                  ),
                                ),
                              ),
                              if (showShareSubtitle) ...[
                                const SizedBox(height: 2),
                                FittedBox(
                                  fit: BoxFit.scaleDown,
                                  child: Text(
                                    'Your Share: ${currencyFormatter.format(myShare)}',
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w600,
                                      color: isDark ? const Color(0xFF86EFAC) : const Color(0xFF16A34A),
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
              ],
            ),
          ),
        ),
      ),
    );
  }
}




