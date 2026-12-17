import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:hive_ce/hive.dart';
import 'package:homehq/core/di/injection.dart';
import 'package:homehq/core/services/settlement_service.dart';
import 'package:homehq/core/events/app_events.dart';
import 'package:homehq/core/theme/app_colors.dart';
import 'package:homehq/core/utils/currency_extension.dart';
import 'package:homehq/features/dashboard/domain/entities/dashboard_summary.dart';
import 'package:homehq/features/expense/data/models/expense_model.dart';
import 'package:intl/intl.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class DailySpendingCalendar extends StatefulWidget {
  final List<DailySpending> dailySpending;
  final String householdId;
  final double? totalMonth;
  final List<ExpenseModel>? initialExpenses;
  final NumberFormat? customCurrencyFormatter;
  final NumberFormat? customCompactCurrencyFormatter;
  final bool showHeader;
  final DateTime? focusedMonth;
  final ValueChanged<DateTime>? onMonthChanged;

  const DailySpendingCalendar({
    super.key,
    required this.dailySpending,
    required this.householdId,
    this.totalMonth,
    this.initialExpenses,
    this.customCurrencyFormatter,
    this.customCompactCurrencyFormatter,
    this.showHeader = true,
    this.focusedMonth,
    this.onMonthChanged,
  });

  static double computeExpenseContribution(ExpenseModel exp, String? currentUserId) {
    if (currentUserId == null) return exp.amount;
    return _DailySpendingCalendarState._computeExpenseContribution(exp, currentUserId);
  }

  @override
  State<DailySpendingCalendar> createState() => _DailySpendingCalendarState();
}

class _DailySpendingCalendarState extends State<DailySpendingCalendar> {
  late DateTime _focusedMonth;
  DateTime? _selectedDate;
  List<ExpenseModel> _cachedExpenses = [];
  StreamSubscription<ExpenseDeletedEvent>? _expenseDeletedSub;
  StreamSubscription<ExpensesSyncedEvent>? _expensesSyncedSub;

  NumberFormat get _currencyFormatter =>
      widget.customCurrencyFormatter ?? context.currencyFormatter;
  NumberFormat get _compactCurrencyFormatter =>
      widget.customCompactCurrencyFormatter ?? context.compactCurrencyFormatter;

  String? _safeCurrentUserId() {
    try {
      return Supabase.instance.client.auth.currentUser?.id;
    } catch (_) {
      return null;
    }
  }

  DateTime? _getHouseholdJoinedAt(String householdId) {
    try {
      if (Hive.isBoxOpen('settings_box')) {
        final box = Hive.box<dynamic>('settings_box');
        for (final key in box.keys) {
          if (key.toString().startsWith('cached_households')) {
            final raw = box.get(key);
            if (raw is List) {
              for (final item in raw) {
                final map = Map<String, dynamic>.from(item as Map);
                if (map['id'] == householdId) {
                  final name = (map['name'] as String? ?? '').toLowerCase();
                  if (name == 'personal') return null;
                  final createdBy = (map['created_by'] ?? map['createdBy'])?.toString() ?? '';
                  final currentUserId = _safeCurrentUserId();
                  if (currentUserId != null && createdBy.isNotEmpty && createdBy == currentUserId) {
                    return null;
                  }
                  final role = (map['role'] ?? '').toString().toLowerCase();
                  if (role == 'admin') return null;
                  final j = map['joined_at'] ?? map['joinedAt'];
                  if (j != null) return DateTime.tryParse(j.toString());
                }
              }
            }
          }
        }
      }
    } catch (_) {}
    return null;
  }

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _focusedMonth = widget.focusedMonth ?? DateTime(now.year, now.month, 1);
    _selectedDate = DateTime(now.year, now.month, now.day);
    _expenseDeletedSub = AppEventBus.on<ExpenseDeletedEvent>().listen((event) {
      if (mounted && (widget.householdId.isEmpty || widget.householdId == event.householdId)) {
        _cachedExpenses.removeWhere((e) => e.id == event.expenseId);
        _loadExpensesFromCache();
        setState(() {});
      }
    });
    _expensesSyncedSub = AppEventBus.on<ExpensesSyncedEvent>().listen((_) {
      if (mounted) {
        _loadExpensesFromCache();
        setState(() {});
      }
    });
    if (widget.initialExpenses != null) {
      final joinedAt = _getHouseholdJoinedAt(widget.householdId);
      _cachedExpenses = widget.initialExpenses!
          .where((e) =>
              e.category.trim().toLowerCase() != 'settlement' &&
              e.title.trim().toLowerCase() != 'payment')
          .where((e) {
            final currentUserId = _safeCurrentUserId();
            if (currentUserId != null && e.paidBy.containsKey(currentUserId)) {
              return true;
            }
            if (joinedAt != null && e.createdAt.isBefore(joinedAt.subtract(const Duration(minutes: 5)))) {
              return false;
            }
            return true;
          })
          .toList();
    } else {
      _loadExpensesFromCache();
    }
  }

  @override
  void dispose() {
    _expenseDeletedSub?.cancel();
    _expensesSyncedSub?.cancel();
    super.dispose();
  }

  @override
  void didUpdateWidget(covariant DailySpendingCalendar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.focusedMonth != null && widget.focusedMonth != oldWidget.focusedMonth) {
      _focusedMonth = widget.focusedMonth!;
    }
    if (widget.initialExpenses != null) {
      final joinedAt = _getHouseholdJoinedAt(widget.householdId);
      _cachedExpenses = widget.initialExpenses!
          .where((e) =>
              e.category.trim().toLowerCase() != 'settlement' &&
              e.title.trim().toLowerCase() != 'payment')
          .where((e) {
            final currentUserId = _safeCurrentUserId();
            if (currentUserId != null && e.paidBy.containsKey(currentUserId)) {
              return true;
            }
            if (joinedAt != null && e.createdAt.isBefore(joinedAt.subtract(const Duration(minutes: 5)))) {
              return false;
            }
            return true;
          })
          .toList();
    } else {
      _loadExpensesFromCache();
    }
  }

  void _loadExpensesFromCache() {
    if (widget.householdId.isEmpty) return;
    try {
      if (Hive.isBoxOpen('expenses_box')) {
        final box = Hive.box<dynamic>('expenses_box');
        final raw = box.get('cached_expenses_${widget.householdId}');
        if (raw is List) {
          final joinedAt = _getHouseholdJoinedAt(widget.householdId);
          final list = <ExpenseModel>[];
          for (final item in raw) {
            final map = Map<String, dynamic>.from(item as Map);
            final cat = (map['category'] as String? ?? '').toLowerCase();
            final title = (map['title'] as String? ?? '').toLowerCase();
            if (cat == 'settlement' || title == 'payment') continue;
            final model = ExpenseModel.fromJson(map);
            final currentUserId = _safeCurrentUserId();
            if (joinedAt != null && model.createdAt.isBefore(joinedAt.subtract(const Duration(minutes: 5)))) {
              if (currentUserId == null || !model.paidBy.containsKey(currentUserId)) {
                continue;
              }
            }
            list.add(model);
          }
          if (mounted) {
            setState(() {
              _cachedExpenses = list;
            });
          }
        } else if (raw == null) {
          if (mounted) {
            setState(() {
              _cachedExpenses = [];
            });
          }
        }
      }
    } catch (_) {}
  }

  void _previousMonth() {
    HapticFeedback.selectionClick();
    setState(() {
      _focusedMonth = DateTime(_focusedMonth.year, _focusedMonth.month - 1, 1);
    });
    widget.onMonthChanged?.call(_focusedMonth);
  }

  void _nextMonth() {
    HapticFeedback.selectionClick();
    setState(() {
      _focusedMonth = DateTime(_focusedMonth.year, _focusedMonth.month + 1, 1);
    });
    widget.onMonthChanged?.call(_focusedMonth);
  }

  void _goToCurrentMonth() {
    HapticFeedback.selectionClick();
    final now = DateTime.now();
    setState(() {
      _focusedMonth = DateTime(now.year, now.month, 1);
      _selectedDate = DateTime(now.year, now.month, now.day);
    });
    widget.onMonthChanged?.call(_focusedMonth);
  }

  static double _computeExpenseContribution(ExpenseModel exp, String currentUserId) {
    final myShare = (exp.splits[currentUserId] as num?)?.toDouble() ?? 0.0;
    final myPaid = (exp.paidBy[currentUserId] as num?)?.toDouble() ?? 0.0;

    if (exp.isSettled) {
      return myShare > 0 ? myShare : myPaid;
    } else if (exp.paidBy.containsKey(currentUserId)) {
      double reimbursements = 0.0;
      try {
        final settlements = sl<SettlementService>().getCachedCompletedSettlements(exp.householdId);
        for (final s in settlements) {
          final status = s['status']?.toString();
          if (status != null && status != 'completed') continue;
          final paidTo = s['paid_to']?.toString();
          final paidBy = s['paid_by']?.toString();
          if (paidTo != currentUserId) continue;

          if (paidBy != null && exp.splits.containsKey(paidBy)) {
            final dateStr = s['updated_at'] ?? s['created_at'];
            final sDate = dateStr != null ? DateTime.tryParse(dateStr.toString())?.toUtc() : null;
            if (sDate != null && sDate.isBefore(exp.createdAt.toUtc().subtract(const Duration(seconds: 5)))) {
              continue;
            }
            final sAmount = (s['amount'] as num?)?.toDouble() ?? 0.0;
            final friendShare = (exp.splits[paidBy] as num?)?.toDouble() ?? 0.0;
            reimbursements += sAmount < friendShare ? sAmount : friendShare;
          }
        }
      } catch (_) {}
      if (reimbursements > 0 && myPaid > myShare && myShare > 0) {
        return (myPaid - reimbursements).clamp(myShare, myPaid);
      }
      return myPaid;
    } else if (exp.splits.containsKey(currentUserId)) {
      double mySettled = 0.0;
      try {
        final settlements = sl<SettlementService>().getCachedCompletedSettlements(exp.householdId);
        for (final s in settlements) {
          final status = s['status']?.toString();
          if (status != null && status != 'completed') continue;
          if (s['paid_by'] != currentUserId) continue;
          final dateStr = s['updated_at'] ?? s['created_at'];
          final sDate = dateStr != null ? DateTime.tryParse(dateStr.toString())?.toUtc() : null;
          if (sDate != null && sDate.isBefore(exp.createdAt.toUtc().subtract(const Duration(seconds: 5)))) {
            continue;
          }
          mySettled += (s['amount'] as num?)?.toDouble() ?? 0.0;
        }
      } catch (_) {}
      return mySettled.clamp(0.0, myShare);
    }
    return exp.amount;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final now = DateTime.now();
    final isCurrentMonth = _focusedMonth.year == now.year && _focusedMonth.month == now.month;

    final daysInMonth = DateTime(_focusedMonth.year, _focusedMonth.month + 1, 0).day;
    final firstWeekday = _focusedMonth.weekday; // 1 = Mon, 7 = Sun
    final leadingBlanks = (firstWeekday - 1) % 7;

    // Calculate daily amounts for _focusedMonth
    String? currentUserId;
    try {
      currentUserId = Supabase.instance.client.auth.currentUser?.id;
    } catch (_) {}
    final dailyTotals = <int, double>{};
    for (int d = 1; d <= daysInMonth; d++) {
      dailyTotals[d] = 0.0;
    }

    if (_cachedExpenses.isNotEmpty) {
      for (final exp in _cachedExpenses) {
        // Settlements are not expenses and must never be recorded or counted as spending
        if (exp.category.trim().toLowerCase() == 'settlement' ||
            exp.title.trim().toLowerCase() == 'payment') {
          continue;
        }
        if (exp.date.year == _focusedMonth.year && exp.date.month == _focusedMonth.month) {
          double contribution = 0.0;
          if (currentUserId != null) {
            contribution = _computeExpenseContribution(exp, currentUserId);
          } else {
            contribution = exp.amount;
          }

          final day = exp.date.day;
          dailyTotals[day] = (dailyTotals[day] ?? 0.0) + contribution;
          if (dailyTotals[day]! < 0) dailyTotals[day] = 0.0;
        }
      }
    } else if (widget.totalMonth == null || widget.totalMonth! > 0.01) {
      // Fallback to widget.dailySpending only if month total is not explicitly zero
      for (final ds in widget.dailySpending) {
        if (ds.date.year == _focusedMonth.year && ds.date.month == _focusedMonth.month) {
          dailyTotals[ds.date.day] = (dailyTotals[ds.date.day] ?? 0.0) + ds.amount;
        }
      }
    }

    // Spike threshold: > 1.5x of the average daily spend on spending days
    final spendingDaysValues = dailyTotals.values.where((v) => v > 0).toList();
    final double avgSpend = spendingDaysValues.isNotEmpty
        ? spendingDaysValues.reduce((a, b) => a + b) / spendingDaysValues.length
        : 0.0;
    final double spikeThreshold = avgSpend > 0 ? avgSpend * 1.5 : double.infinity;

    final double monthTotal = dailyTotals.values.fold(0.0, (a, b) => a + b);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (widget.showHeader) ...[
          // Calendar Header: Month navigator + Total badge
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IconButton(
                    onPressed: _previousMonth,
                    icon: const Icon(Icons.chevron_left_rounded, size: 22),
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                    splashRadius: 18,
                    tooltip: 'Previous month',
                  ),
                  GestureDetector(
                    onTap: isCurrentMonth ? null : _goToCurrentMonth,
                    child: Text(
                      DateFormat('MMMM yyyy').format(_focusedMonth),
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.3,
                      ),
                    ),
                  ),
                  IconButton(
                    onPressed: _nextMonth,
                    icon: const Icon(Icons.chevron_right_rounded, size: 22),
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                    splashRadius: 18,
                    tooltip: 'Next month',
                  ),
                ],
              ),
              // Month Total Badge
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.7),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: theme.colorScheme.outlineVariant.withValues(alpha: 0.3),
                    width: 1,
                  ),
                ),
                child: Text(
                  _compactCurrencyFormatter.format(monthTotal),
                  style: theme.textTheme.labelMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                    color: isDark ? AppColors.neonGreen : const Color(0xFF047857),
                  ),
                ),
              ),
            ],
          ),

          const SizedBox(height: 14),
        ],

        // Weekdays Header Row
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4.0),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: const ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'].map((day) {
              return Expanded(
                child: Center(
                  child: Text(
                    day,
                    style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: Colors.grey,
                      letterSpacing: 0.2,
                    ),
                  ),
                ),
              );
            }).toList(),
          ),
        ),

        const SizedBox(height: 8),

        // Calendar Grid
        _buildMonthGrid(
          context,
          daysInMonth: daysInMonth,
          leadingBlanks: leadingBlanks,
          dailyTotals: dailyTotals,
          spikeThreshold: spikeThreshold,
          now: now,
          isCurrentMonth: isCurrentMonth,
        ),

        const SizedBox(height: 12),

        // Selected Day Quick Summary Banner
        if (_selectedDate != null)
          _buildSelectedDayBanner(
            context,
            dailyTotals[_selectedDate!.day] ?? 0.0,
          ),
      ],
    );
  }

  Widget _buildMonthGrid(
    BuildContext context, {
    required int daysInMonth,
    required int leadingBlanks,
    required Map<int, double> dailyTotals,
    required double spikeThreshold,
    required DateTime now,
    required bool isCurrentMonth,
  }) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final totalCells = leadingBlanks + daysInMonth;
    final totalRows = (totalCells / 7).ceil();

    return Column(
      children: List.generate(totalRows, (rowIdx) {
        return Padding(
          padding: const EdgeInsets.symmetric(vertical: 3.0),
          child: Row(
            children: List.generate(7, (colIdx) {
              final cellIdx = rowIdx * 7 + colIdx;
              final dayNumber = cellIdx - leadingBlanks + 1;

              if (dayNumber < 1 || dayNumber > daysInMonth) {
                // Empty cell for padding
                return const Expanded(child: SizedBox(height: 48));
              }

              final cellDate = DateTime(_focusedMonth.year, _focusedMonth.month, dayNumber);
              final isToday = isCurrentMonth && dayNumber == now.day;
              final isFuture = isCurrentMonth && dayNumber > now.day;
              final isSelected = _selectedDate != null &&
                  _selectedDate!.year == cellDate.year &&
                  _selectedDate!.month == cellDate.month &&
                  _selectedDate!.day == cellDate.day;

              final amount = dailyTotals[dayNumber] ?? 0.0;
              final isSpike = amount > 0 && amount >= spikeThreshold && !isSelected;

              // Format amount text compactly
              String amountText;
              if (isFuture) {
                amountText = '—';
              } else if (amount == 0) {
                amountText = '0';
              } else {
                amountText = _formatDayAmount(context, amount);
              }

              // Styling
              Color cellBgColor = Colors.transparent;
              Border? cellBorder;
              Color dayTextColor = theme.colorScheme.onSurface;
              Color amountTextColor = theme.colorScheme.onSurfaceVariant;

              if (isSelected) {
                cellBgColor = theme.colorScheme.primary;
                dayTextColor = Colors.white;
                amountTextColor = Colors.white;
              } else if (isSpike) {
                // High spend spike styling (inspired by Higxel screenshot Day 2 & 14)
                cellBgColor = isDark
                    ? const Color(0xFF1E3A8A).withValues(alpha: 0.6)
                    : const Color(0xFFDBEAFE);
                dayTextColor = isDark ? Colors.blue[200]! : const Color(0xFF1E40AF);
                amountTextColor = isDark ? Colors.blue[100]! : const Color(0xFF1E3A8A);
              } else if (isToday) {
                cellBorder = Border.all(
                  color: isDark ? AppColors.neonGreen : const Color(0xFF059669),
                  width: 1.5,
                );
              }

              if (isFuture) {
                dayTextColor = dayTextColor.withValues(alpha: 0.3);
                amountTextColor = amountTextColor.withValues(alpha: 0.2);
              }

              return Expanded(
                child: GestureDetector(
                  onTap: () {
                    HapticFeedback.selectionClick();
                    setState(() {
                      _selectedDate = cellDate;
                    });
                    _showDayExpensesSheet(
                      context,
                      cellDate,
                      amount,
                    );
                  },
                  child: Container(
                    height: 48,
                    margin: const EdgeInsets.symmetric(horizontal: 2.0),
                    decoration: BoxDecoration(
                      color: cellBgColor,
                      borderRadius: BorderRadius.circular(10),
                      border: cellBorder,
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(
                          '$dayNumber',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: (isSelected || isSpike || isToday)
                                ? FontWeight.w800
                                : FontWeight.w600,
                            color: dayTextColor,
                          ),
                        ),
                        const SizedBox(height: 2),
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 2.0),
                            child: Text(
                              amountText,
                              style: TextStyle(
                                fontSize: 9.5,
                                fontWeight: (isSelected || isSpike || amount > 0)
                                    ? FontWeight.w700
                                    : FontWeight.w500,
                                color: amountTextColor,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            }),
          ),
        );
      }),
    );
  }

  Widget _buildSelectedDayBanner(BuildContext context, double amount) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final dateStr = DateFormat('EEEE, MMM d').format(_selectedDate!);

    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Material(
        color: theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.4),
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          onTap: () {
            HapticFeedback.selectionClick();
            _showDayExpensesSheet(
              context,
              _selectedDate!,
              amount,
            );
          },
          borderRadius: BorderRadius.circular(14),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: theme.colorScheme.outlineVariant.withValues(alpha: 0.25),
              ),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  children: [
                    Icon(
                      Icons.calendar_today_rounded,
                      size: 15,
                      color: theme.colorScheme.primary,
                    ),
                    const SizedBox(width: 8),
                    Text(
                      dateStr,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
                Row(
                  children: [
                    Text(
                      _currencyFormatter.format(amount),
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w800,
                        color: amount > 0
                            ? (isDark ? AppColors.neonGreen : const Color(0xFF047857))
                            : theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Icon(
                      Icons.chevron_right_rounded,
                      size: 18,
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  String _formatDayAmount(BuildContext context, double amount) {
    final currencySymbol = _compactCurrencyFormatter.currencySymbol;
    if (amount >= 1000) {
      final compact = _compactCurrencyFormatter.format(amount);
      return compact;
    }
    return '$currencySymbol${amount.toInt()}';
  }

  void _showDayExpensesSheet(BuildContext context, DateTime date, double dayTotal) {
    String? currentUserId;
    try {
      currentUserId = Supabase.instance.client.auth.currentUser?.id;
    } catch (_) {}

    // Filter matching expenses for this day, completely excluding any fake settlements or payments
    final dayExpenses = _cachedExpenses.where((e) {
      if (e.category.trim().toLowerCase() == 'settlement' ||
          e.title.trim().toLowerCase() == 'payment') {
        return false;
      }
      if (e.date.year != date.year ||
          e.date.month != date.month ||
          e.date.day != date.day) {
        return false;
      }
      if (currentUserId != null) {
        final share = _computeExpenseContribution(e, currentUserId);
        return share > 0.01;
      }
      return true;
    }).toList();

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => _DayExpensesBottomSheet(
        date: date,
        dayTotal: dayTotal,
        expenses: dayExpenses,
        householdId: widget.householdId,
        customCurrencyFormatter: _currencyFormatter,
      ),
    );
  }
}

class _DayExpensesBottomSheet extends StatelessWidget {
  final DateTime date;
  final double dayTotal;
  final List<ExpenseModel> expenses;
  final String householdId;
  final NumberFormat? customCurrencyFormatter;

  const _DayExpensesBottomSheet({
    required this.date,
    required this.dayTotal,
    required this.expenses,
    required this.householdId,
    this.customCurrencyFormatter,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final formatter = customCurrencyFormatter ?? context.currencyFormatter;

    return Container(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.of(context).size.height * 0.75,
      ),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerHigh,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
        border: Border(
          top: BorderSide(
            color: theme.colorScheme.outlineVariant.withValues(alpha: 0.3),
          ),
        ),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Drag Handle
          Center(
            child: Container(
              margin: const EdgeInsets.only(top: 12, bottom: 8),
              width: 38,
              height: 4,
              decoration: BoxDecoration(
                color: theme.colorScheme.onSurfaceVariant.withValues(alpha: 0.3),
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),

          // Header
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      DateFormat('EEEE, MMM d, yyyy').format(date),
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${expenses.length} transaction${expenses.length == 1 ? '' : 's'}',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  decoration: BoxDecoration(
                    color: isDark
                        ? AppColors.neonGreen.withValues(alpha: 0.15)
                        : const Color(0xFFD1FAE5),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: isDark
                          ? AppColors.neonGreen.withValues(alpha: 0.4)
                          : const Color(0xFF10B981),
                    ),
                  ),
                  child: Text(
                    formatter.format(dayTotal),
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w900,
                      color: isDark ? AppColors.neonGreen : const Color(0xFF047857),
                    ),
                  ),
                ),
              ],
            ),
          ),

          const Divider(height: 1),

          // Expenses List or Empty State
          Flexible(
            child: expenses.isEmpty
                ? Padding(
                    padding: const EdgeInsets.symmetric(vertical: 40, horizontal: 24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.receipt_long_outlined,
                          size: 48,
                          color: theme.colorScheme.onSurfaceVariant.withValues(alpha: 0.4),
                        ),
                        const SizedBox(height: 12),
                        Text(
                          'No itemized expenses found for this date',
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                        const SizedBox(height: 20),
                        ElevatedButton.icon(
                          onPressed: () {
                            Navigator.pop(context);
                            context.push('/expenses');
                          },
                          icon: const Icon(Icons.arrow_forward_rounded, size: 16),
                          label: const Text('View All Expenses'),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: theme.colorScheme.primary,
                            foregroundColor: Colors.white,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                          ),
                        ),
                      ],
                    ),
                  )
                : ListView.separated(
                    shrinkWrap: true,
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                    itemCount: expenses.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 8),
                    itemBuilder: (context, index) {
                      final exp = expenses[index];
                      final catColor = AppColors.getCategoryColor(exp.category);
                      final catIcon = AppColors.getCategoryIcon(exp.category);
                      return Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.5),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: theme.colorScheme.outlineVariant.withValues(alpha: 0.2),
                          ),
                        ),
                        child: Row(
                          children: [
                            Container(
                              width: 40,
                              height: 40,
                              decoration: BoxDecoration(
                                color: catColor.withValues(alpha: isDark ? 0.22 : 0.14),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Icon(
                                catIcon,
                                color: catColor,
                                size: 20,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    exp.title,
                                    style: theme.textTheme.bodyMedium?.copyWith(
                                      fontWeight: FontWeight.w700,
                                    ),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    exp.category,
                                    style: theme.textTheme.bodySmall?.copyWith(
                                      color: theme.colorScheme.onSurfaceVariant,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Builder(
                              builder: (context) {
                                double expShare = exp.amount;

                                final bool isConverted = exp.originalCurrency != null &&
                                    exp.originalCurrency!.toUpperCase() !=
                                        (formatter.currencyName ?? '').toUpperCase();

                                if (!isConverted) {
                                  try {
                                    final uid = Supabase.instance.client.auth.currentUser?.id;
                                    if (uid != null) {
                                      expShare = _DailySpendingCalendarState._computeExpenseContribution(exp, uid);
                                    }
                                  } catch (_) {}
                                } else {
                                  try {
                                    final uid = Supabase.instance.client.auth.currentUser?.id;
                                    if (uid != null) {
                                      final rawShare = _DailySpendingCalendarState._computeExpenseContribution(exp, uid);
                                      if (exp.amount > 0 && rawShare < exp.amount) {
                                        final ratio = rawShare / exp.amount;
                                        expShare = (exp.originalAmount ?? exp.amount) * ratio;
                                      }
                                    }
                                  } catch (_) {}
                                }

                                return Wrap(
                                  alignment: WrapAlignment.end,
                                  crossAxisAlignment: WrapCrossAlignment.center,
                                  spacing: 4,
                                  children: [
                                    Text(
                                      formatter.format(expShare),
                                      style: theme.textTheme.titleSmall?.copyWith(
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                    if (isConverted)
                                      Text(
                                        '(${NumberFormat.simpleCurrency(name: exp.originalCurrency).format(exp.originalAmount ?? exp.amount)})',
                                        style: TextStyle(
                                          fontSize: 11,
                                          fontWeight: FontWeight.w600,
                                          color: theme.colorScheme.onSurfaceVariant.withValues(alpha: 0.8),
                                        ),
                                      ),
                                  ],
                                );
                              },
                            ),
                          ],
                        ),
                      );
                    },
                  ),
          ),
          const SizedBox(height: 24),
        ],
      ),
    );
  }
}
