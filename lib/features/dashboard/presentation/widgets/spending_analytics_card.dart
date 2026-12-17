import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:hive_ce/hive.dart';
import 'package:intl/intl.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:homehq/core/constants/category_constants.dart';
import 'package:homehq/core/events/app_events.dart';
import 'package:homehq/core/theme/app_colors.dart';
import 'package:homehq/core/utils/currency_extension.dart';
import 'package:homehq/features/budget/services/budget_service.dart';
import 'package:homehq/features/dashboard/domain/entities/dashboard_summary.dart';
import 'package:homehq/features/dashboard/presentation/widgets/category_chart.dart';
import 'package:homehq/features/dashboard/presentation/widgets/daily_spending_calendar.dart';
import 'package:homehq/features/dashboard/presentation/widgets/spending_pace_chart.dart';
import 'package:homehq/features/expense/data/models/expense_model.dart';

enum AnalyticsViewMode {
  categories,
  trend,
  calendar,
}

class SpendingAnalyticsCard extends StatefulWidget {
  final DashboardSummary summary;
  final BudgetData? budgetData;
  final String householdId;

  const SpendingAnalyticsCard({
    super.key,
    required this.summary,
    this.budgetData,
    required this.householdId,
  });

  @override
  State<SpendingAnalyticsCard> createState() => _SpendingAnalyticsCardState();
}

class _SpendingAnalyticsCardState extends State<SpendingAnalyticsCard> {
  AnalyticsViewMode _selectedView = AnalyticsViewMode.trend;
  late DateTime _selectedMonth;
  List<ExpenseModel> _cachedExpenses = [];
  StreamSubscription<ExpenseDeletedEvent>? _expenseDeletedSub;
  StreamSubscription<ExpensesSyncedEvent>? _expensesSyncedSub;

  String? _safeCurrentUserId() {
    try {
      return Supabase.instance.client.auth.currentUser?.id;
    } catch (_) {
      return null;
    }
  }

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _selectedMonth = DateTime(now.year, now.month, 1);
    _loadExpensesFromCache();

    _expenseDeletedSub = AppEventBus.on<ExpenseDeletedEvent>().listen((event) {
      if (mounted && (widget.householdId.isEmpty || widget.householdId == event.householdId)) {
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
  }

  @override
  void dispose() {
    _expenseDeletedSub?.cancel();
    _expensesSyncedSub?.cancel();
    super.dispose();
  }

  void _loadExpensesFromCache() {
    try {
      if (Hive.isBoxOpen('expenses_box')) {
        final box = Hive.box<dynamic>('expenses_box');
        final raw = box.get('cached_expenses_${widget.householdId}') ??
            (widget.householdId == 'demo' ? Hive.box<dynamic>('settings_box').get('cached_expenses_demo') : null);
        if (raw is List) {
          final allCached = raw
              .map((item) => ExpenseModel.fromJson(Map<String, dynamic>.from(item as Map)))
              .where((e) =>
                  e.category.trim().toLowerCase() != 'settlement' &&
                  e.title.trim().toLowerCase() != 'payment')
              .toList();
          allCached.sort((a, b) => b.date.compareTo(a.date));
          _cachedExpenses = allCached;
        }
      }
    } catch (_) {}
  }

  void _previousMonth() {
    HapticFeedback.selectionClick();
    setState(() {
      _selectedMonth = DateTime(_selectedMonth.year, _selectedMonth.month - 1, 1);
    });
  }

  void _nextMonth() {
    HapticFeedback.selectionClick();
    setState(() {
      _selectedMonth = DateTime(_selectedMonth.year, _selectedMonth.month + 1, 1);
    });
  }

  void _goToCurrentMonth() {
    HapticFeedback.selectionClick();
    final now = DateTime.now();
    setState(() {
      _selectedMonth = DateTime(now.year, now.month, 1);
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final now = DateTime.now();
    final isCurrentMonth = _selectedMonth.year == now.year && _selectedMonth.month == now.month;
    final daysInSelectedMonth = DateTime(_selectedMonth.year, _selectedMonth.month + 1, 0).day;
    final currentUserId = _safeCurrentUserId();

    double effectiveMonthTotal = 0.0;
    List<DailySpending> effectiveDailySpending = [];
    Map<String, double> effectiveCategories = {};

    if (_cachedExpenses.isNotEmpty) {
      final monthExpenses = _cachedExpenses.where((e) =>
          e.date.year == _selectedMonth.year && e.date.month == _selectedMonth.month).toList();

      final dailyMap = <int, double>{};
      for (int i = 1; i <= daysInSelectedMonth; i++) {
        dailyMap[i] = 0.0;
      }

      for (final exp in monthExpenses) {
        final contrib = DailySpendingCalendar.computeExpenseContribution(exp, currentUserId);
        if (contrib <= 0.0) continue;

        effectiveMonthTotal += contrib;
        final day = exp.date.day;
        dailyMap[day] = (dailyMap[day] ?? 0.0) + contrib;

        final cat = ExpenseCategoryExtension.normalize(exp.category);
        effectiveCategories[cat] = (effectiveCategories[cat] ?? 0.0) + contrib;
        if (effectiveCategories[cat]! <= 0) {
          effectiveCategories.remove(cat);
        }
      }

      effectiveDailySpending = dailyMap.entries
          .map((e) => DailySpending(
                date: DateTime(_selectedMonth.year, _selectedMonth.month, e.key),
                amount: e.value,
              ))
          .toList()
        ..sort((a, b) => a.date.compareTo(b.date));
    } else if (isCurrentMonth) {
      // Fallback for tests or initial load before cache is read
      effectiveMonthTotal = widget.summary.totalSpentThisMonth;
      effectiveDailySpending = widget.summary.dailySpending;
      effectiveCategories = Map<String, double>.from(widget.summary.spendingByCategory);
    } else {
      // Another month with no cached expenses
      effectiveMonthTotal = 0.0;
      effectiveDailySpending = List.generate(
        daysInSelectedMonth,
        (i) => DailySpending(
          date: DateTime(_selectedMonth.year, _selectedMonth.month, i + 1),
          amount: 0.0,
        ),
      );
      effectiveCategories = {};
    }

    return Container(
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF161F28) : theme.colorScheme.surfaceContainerHigh,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(
          color: isDark
              ? Colors.white.withValues(alpha: 0.08)
              : theme.colorScheme.outlineVariant.withValues(alpha: 0.2),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isDark ? 0.25 : 0.08),
            blurRadius: 20,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Header: Title & 3-Way Segment Switcher
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(7),
                    decoration: BoxDecoration(
                      color: isDark
                          ? AppColors.neonGreen.withValues(alpha: 0.15)
                          : const Color(0xFFD1FAE5),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      Icons.insights_rounded,
                      size: 16,
                      color: isDark ? AppColors.neonGreen : const Color(0xFF047857),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    'ANALYTICS',
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w900,
                      letterSpacing: 1.2,
                      color: theme.colorScheme.onSurface,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              // Segmented 3-Way Controller
              Container(
                padding: const EdgeInsets.all(3.5),
                decoration: BoxDecoration(
                  color: isDark
                      ? const Color(0xFF0F1720)
                      : const Color(0xFFF1F5F9),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: isDark
                        ? Colors.white.withValues(alpha: 0.07)
                        : const Color(0xFFE2E8F0),
                    width: 1,
                  ),
                ),
                child: Row(
                  children: [
                    _buildSegment(
                      label: 'Trends',
                      icon: Icons.trending_up_rounded,
                      mode: AnalyticsViewMode.trend,
                    ),
                    _buildSegment(
                      label: 'Categories',
                      icon: Icons.pie_chart_outline_rounded,
                      mode: AnalyticsViewMode.categories,
                    ),
                    _buildSegment(
                      label: 'Calendar',
                      icon: Icons.calendar_month_rounded,
                      mode: AnalyticsViewMode.calendar,
                    ),
                  ],
                ),
              ),
            ],
          ),

          const SizedBox(height: 16),

          // Unified Month Navigator & Total Badge Row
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
                      DateFormat('MMMM yyyy').format(_selectedMonth),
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
                  context.compactCurrencyFormatter.format(effectiveMonthTotal),
                  style: theme.textTheme.labelMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                    color: isDark ? AppColors.neonGreen : const Color(0xFF047857),
                  ),
                ),
              ),
            ],
          ),

          const SizedBox(height: 14),

          // Active View Content
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 300),
            switchInCurve: Curves.easeOutCubic,
            switchOutCurve: Curves.easeInCubic,
            transitionBuilder: (child, animation) {
              return FadeTransition(
                opacity: animation,
                child: child,
              );
            },
            child: _buildCurrentView(
              context,
              effectiveMonthTotal: effectiveMonthTotal,
              effectiveDailySpending: effectiveDailySpending,
              effectiveCategories: effectiveCategories,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSegment({
    required String label,
    required IconData icon,
    required AnalyticsViewMode mode,
  }) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final isSelected = _selectedView == mode;

    final selectedBg = isDark
        ? const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFF243242), Color(0xFF1B2633)],
          )
        : null;

    final unselectedTextColor = isDark
        ? const Color(0xFF8899A8)
        : const Color(0xFF64748B);

    final selectedTextColor = isDark
        ? Colors.white
        : const Color(0xFF0F172A);

    return Expanded(
      child: GestureDetector(
        onTap: () {
          if (!isSelected) {
            HapticFeedback.selectionClick();
            setState(() {
              _selectedView = mode;
            });
          }
        },
        behavior: HitTestBehavior.opaque,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          curve: Curves.easeOutCubic,
          padding: const EdgeInsets.symmetric(vertical: 8),
          decoration: BoxDecoration(
            color: isSelected
                ? (isDark ? null : Colors.white)
                : Colors.transparent,
            gradient: isSelected ? selectedBg : null,
            borderRadius: BorderRadius.circular(12.5),
            border: Border.all(
              color: isSelected
                  ? (isDark
                      ? Colors.white.withValues(alpha: 0.12)
                      : const Color(0xFFE2E8F0))
                  : Colors.transparent,
              width: 1,
            ),
            boxShadow: isSelected
                ? [
                    BoxShadow(
                      color: isDark
                          ? Colors.black.withValues(alpha: 0.35)
                          : const Color(0xFF0F172A).withValues(alpha: 0.08),
                      blurRadius: isDark ? 8 : 6,
                      offset: const Offset(0, 2),
                    ),
                  ]
                : null,
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                icon,
                size: 13.5,
                color: isSelected
                    ? (isDark ? AppColors.neonGreen : const Color(0xFF059669))
                    : unselectedTextColor,
              ),
              const SizedBox(width: 5),
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12.0,
                    fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
                    letterSpacing: 0.15,
                    color: isSelected ? selectedTextColor : unselectedTextColor,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildCurrentView(
    BuildContext context, {
    required double effectiveMonthTotal,
    required List<DailySpending> effectiveDailySpending,
    required Map<String, double> effectiveCategories,
  }) {
    switch (_selectedView) {
      case AnalyticsViewMode.trend:
        return KeyedSubtree(
          key: ValueKey('analytics_trend_${_selectedMonth.year}_${_selectedMonth.month}'),
          child: SpendingPaceChart(
            selectedMonth: _selectedMonth,
            dailySpending: effectiveDailySpending,
            budgetData: widget.budgetData,
            totalSpentThisMonth: effectiveMonthTotal,
            showBudgetTarget: false,
          ),
        );
      case AnalyticsViewMode.categories:
        return KeyedSubtree(
          key: ValueKey('analytics_categories_${_selectedMonth.year}_${_selectedMonth.month}'),
          child: CategoryChart(
            spendingByCategory: effectiveCategories,
          ),
        );
      case AnalyticsViewMode.calendar:
        return KeyedSubtree(
          key: ValueKey('analytics_calendar_${_selectedMonth.year}_${_selectedMonth.month}'),
          child: DailySpendingCalendar(
            showHeader: false,
            focusedMonth: _selectedMonth,
            onMonthChanged: (newMonth) {
              setState(() {
                _selectedMonth = newMonth;
              });
            },
            dailySpending: effectiveDailySpending,
            householdId: widget.householdId,
            totalMonth: effectiveMonthTotal,
            initialExpenses: effectiveMonthTotal <= 0.01 ? const [] : null,
          ),
        );
    }
  }
}
