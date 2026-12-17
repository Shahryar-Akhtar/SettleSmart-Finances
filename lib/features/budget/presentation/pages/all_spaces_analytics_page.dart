import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:homehq/core/constants/category_constants.dart';
import 'package:homehq/core/di/injection.dart';
import 'package:homehq/core/events/app_events.dart';
import 'package:homehq/core/services/currency_exchange_service.dart';
import 'package:homehq/core/services/network_info_service.dart';
import 'package:homehq/core/services/settlement_service.dart';
import 'package:homehq/core/theme/app_colors.dart';
import 'package:homehq/core/utils/currency_extension.dart';
import 'package:homehq/features/auth/presentation/bloc/auth_bloc.dart';
import 'package:homehq/features/budget/services/budget_service.dart';
import 'package:homehq/features/dashboard/domain/entities/dashboard_summary.dart';
import 'package:homehq/features/dashboard/presentation/widgets/category_chart.dart';
import 'package:homehq/features/dashboard/presentation/widgets/daily_spending_calendar.dart';
import 'package:homehq/features/dashboard/presentation/widgets/spending_pace_chart.dart';
import 'package:homehq/features/expense/data/datasources/expense_local_data_source.dart';
import 'package:homehq/features/expense/data/models/expense_model.dart';
import 'package:homehq/features/expense/domain/utils/expense_cache_manager.dart';
import 'package:homehq/features/expense/domain/utils/expense_sort_comparator.dart';
import 'package:homehq/features/household/domain/entities/household.dart';
import 'package:homehq/features/household/presentation/bloc/household_bloc.dart';
import 'package:homehq/features/settings/presentation/bloc/settings_bloc.dart';

/// Comprehensive Analytics Page aggregating spending across ALL user spaces (households + personal).
/// Displays every graph and visualization individually stacked (no tab switching needed).
class AllSpacesAnalyticsPage extends StatefulWidget {
  final DateTime? initialMonth;

  const AllSpacesAnalyticsPage({
    super.key,
    this.initialMonth,
  });

  @override
  State<AllSpacesAnalyticsPage> createState() => _AllSpacesAnalyticsPageState();
}

class _AllSpacesAnalyticsPageState extends State<AllSpacesAnalyticsPage> {
  final BudgetService _budgetService = BudgetService();

  late DateTime _focusedMonth;
  String? _selectedSpaceId;

  String get _selectedSpaceName {
    if (_selectedSpaceId == null || _selectedSpaceId!.isEmpty) return 'All Spaces';
    for (final h in _households) {
      if (h.id == _selectedSpaceId) return h.name;
    }
    return 'Space';
  }

  // Cross-space aggregated data
  double _totalSpent = 0.0;
  List<DailySpending> _dailySpending = [];
  Map<String, double> _spendingByCategory = {};
  Map<String, double> _spendingBySpace = {};
  List<ExpenseModel> _processedExpenses = [];
  BudgetData? _budgetData;
  List<Household> _households = [];
  final List<ExpenseModel> _allCachedExpenses = [];
  StreamSubscription<ExpenseDeletedEvent>? _expenseDeletedSub;
  StreamSubscription<ExpensesSyncedEvent>? _expensesSyncedSub;

  @override
  void initState() {
    super.initState();
    final now = widget.initialMonth ?? DateTime.now();
    _focusedMonth = DateTime(now.year, now.month, 1);
    _expenseDeletedSub = AppEventBus.on<ExpenseDeletedEvent>().listen((event) {
      if (mounted) {
        ExpenseCacheManager.removeExpense(event.expenseId, event.householdId);
        _allCachedExpenses.removeWhere((e) => e.id == event.expenseId);
        setState(() {
          _computeAnalyticsForCurrentMonth();
        });
      }
    });
    _expensesSyncedSub = AppEventBus.on<ExpensesSyncedEvent>().listen((_) {
      if (mounted) {
        _loadLocalHiveExpenses();
        _loadAllSpacesData(isSilent: true);
      }
    });
    _loadLocalHiveExpenses();
    _loadAllSpacesData(isSilent: true);
  }

  @override
  void dispose() {
    _expenseDeletedSub?.cancel();
    _expensesSyncedSub?.cancel();
    super.dispose();
  }

  void _previousMonth() {
    HapticFeedback.selectionClick();
    setState(() {
      _focusedMonth = DateTime(_focusedMonth.year, _focusedMonth.month - 1, 1);
      _computeAnalyticsForCurrentMonth();
    });
    _loadAllSpacesData(isSilent: true);
  }

  void _nextMonth() {
    HapticFeedback.selectionClick();
    setState(() {
      _focusedMonth = DateTime(_focusedMonth.year, _focusedMonth.month + 1, 1);
      _computeAnalyticsForCurrentMonth();
    });
    _loadAllSpacesData(isSilent: true);
  }

  void _resetToCurrentMonth() {
    HapticFeedback.selectionClick();
    final now = DateTime.now();
    setState(() {
      _focusedMonth = DateTime(now.year, now.month, 1);
      _computeAnalyticsForCurrentMonth();
    });
    _loadAllSpacesData(isSilent: true);
  }

  void _loadLocalHiveExpenses() {
    try {
      final hState = context.read<HouseholdBloc>().state;
      if (hState is HouseholdsLoaded) {
        _households = hState.households;
      }
      final validHouseholdIds = _households.map((h) => h.id).toSet();
      if (validHouseholdIds.isNotEmpty) {
        ExpenseCacheManager.purgeOrphanHouseholds(validHouseholdIds);
      }
      final cached = ExpenseCacheManager.getAllCachedExpenses();
      if (cached.isNotEmpty) {
        _allCachedExpenses.clear();
        if (validHouseholdIds.isNotEmpty) {
          _allCachedExpenses.addAll(cached.where((e) => validHouseholdIds.contains(e.householdId)));
        } else {
          _allCachedExpenses.addAll(cached);
        }
      }
      _computeAnalyticsForCurrentMonth();
    } catch (_) {}
  }

  void _computeAnalyticsForCurrentMonth() {
    try {
      String? userId;
      try {
        final authState = context.read<AuthBloc>().state;
        if (authState is Authenticated) {
          userId = authState.user.uid;
        }
      } catch (_) {}
      if (userId == null) {
        try {
          userId = Supabase.instance.client.auth.currentUser?.id;
        } catch (_) {}
      }

      final hState = context.read<HouseholdBloc>().state;
      if (hState is HouseholdsLoaded) {
        _households = hState.households;
      }

      if (userId == null || _households.isEmpty) {
        _totalSpent = 0.0;
        _dailySpending = [];
        _spendingByCategory = {};
        _spendingBySpace = {};
        _processedExpenses = [];
        return;
      }

      final households = _households;
      final Map<String, String> householdNames = {for (var h in households) h.id: h.name};
      final Map<String, DateTime?> householdJoinedAt = {for (var h in households) h.id: h.joinedAt};
      String myCurrency = 'USD';
      try {
        myCurrency = context.read<SettingsBloc>().state.currencyCode;
      } catch (_) {}
      final Map<String, String> householdCurrencies = {
        for (var h in households)
          h.id: (h.isPersonal || h.name.toLowerCase() == 'personal') ? myCurrency : h.currency
      };

      final startOfMonth = DateTime(_focusedMonth.year, _focusedMonth.month, 1);
      final endOfMonth = DateTime(_focusedMonth.year, _focusedMonth.month + 1, 0, 23, 59, 59, 999);

      final monthExpenses = _allCachedExpenses.where((e) {
        return (e.date.isAfter(startOfMonth) || e.date.isAtSameMomentAs(startOfMonth)) &&
            (e.date.isBefore(endOfMonth) || e.date.isAtSameMomentAs(endOfMonth));
      }).toList();

      monthExpenses.sort(expenseSortComparator);

      final daysInMonth = DateTime(_focusedMonth.year, _focusedMonth.month + 1, 0).day;
      final dailyMap = <int, double>{};
      for (int i = 1; i <= daysInMonth; i++) {
        dailyMap[i] = 0.0;
      }

      double total = 0.0;
      final catMap = <String, double>{};
      final spaceMap = <String, double>{};
      final processed = <ExpenseModel>[];

      for (final expense in monthExpenses) {
        // Guard against orphan expenses from left or deleted spaces
        if (!householdNames.containsKey(expense.householdId)) {
          continue;
        }

        // Filter by selected space if set
        if (_selectedSpaceId != null && _selectedSpaceId!.isNotEmpty) {
          if (expense.householdId != _selectedSpaceId) {
            continue;
          }
        }

        // When a user rejoins a space, pre-join expenses are ignored to prevent duplication with Personal
        final hhName = (householdNames[expense.householdId] ?? '').toLowerCase();
        final bool isPersonal = hhName == 'personal';
        final joinedAt = householdJoinedAt[expense.householdId];
        final bool iPaid = expense.paidBy.containsKey(userId);
        if (!isPersonal && !iPaid && joinedAt != null) {
          if (expense.createdAt.isBefore(joinedAt.subtract(const Duration(minutes: 5)))) {
            continue;
          }
        }

        // Settlements are not expenses and must never be recorded or counted as spending
        if (expense.category.trim().toLowerCase() == 'settlement' ||
            expense.title.trim().toLowerCase() == 'payment') {
          continue;
        }

        double personalAmount = 0.0;
        final myShare = (expense.splits[userId] as num?)?.toDouble() ?? 0.0;
        final myPaid = (expense.paidBy[userId] as num?)?.toDouble() ?? 0.0;

        if (expense.isSettled) {
          personalAmount = myShare > 0 ? myShare : myPaid;
        } else if (expense.paidBy.containsKey(userId)) {
          // Unsettled expense: payer bore the out-of-pocket amount initially.
          // Check if reimbursements have been received in this space to offset towards myShare
          double reimbursements = 0.0;
          try {
            final settlements = sl<SettlementService>().getCachedCompletedSettlements(expense.householdId);
            for (final s in settlements) {
              final status = s['status']?.toString();
              if (status != null && status != 'completed') continue;
              final paidTo = s['paid_to']?.toString();
              final paidBy = s['paid_by']?.toString();
              if (paidTo != userId) continue;

              if (paidBy != null && expense.splits.containsKey(paidBy)) {
                final dateStr = s['updated_at'] ?? s['created_at'];
                final sDate = dateStr != null ? DateTime.tryParse(dateStr.toString())?.toUtc() : null;
                // Settlement must have occurred AFTER or at the time this expense was created!
                if (sDate != null && sDate.isBefore(expense.createdAt.toUtc().subtract(const Duration(seconds: 5)))) {
                  continue;
                }
                final sAmount = (s['amount'] as num?)?.toDouble() ?? 0.0;
                final friendShare = (expense.splits[paidBy] as num?)?.toDouble() ?? 0.0;
                reimbursements += sAmount < friendShare ? sAmount : friendShare;
              }
            }
          } catch (_) {}
          if (reimbursements > 0 && myPaid > myShare && myShare > 0) {
            personalAmount = (myPaid - reimbursements).clamp(myShare, myPaid);
          } else {
            personalAmount = myPaid;
          }
        } else if (expense.splits.containsKey(userId)) {
          // User participated in split but someone else paid upfront.
          // User's spending on this expense is what they have repaid
          double mySettled = 0.0;
          try {
            final settlements = sl<SettlementService>().getCachedCompletedSettlements(expense.householdId);
            for (final s in settlements) {
              final status = s['status']?.toString();
              if (status != null && status != 'completed') continue;
              if (s['paid_by'] != userId) continue;
              final dateStr = s['updated_at'] ?? s['created_at'];
              final sDate = dateStr != null ? DateTime.tryParse(dateStr.toString())?.toUtc() : null;
              // Settlement must have occurred AFTER or at the time this expense was created!
              if (sDate != null && sDate.isBefore(expense.createdAt.toUtc().subtract(const Duration(seconds: 5)))) {
                continue;
              }
              mySettled += (s['amount'] as num?)?.toDouble() ?? 0.0;
            }
          } catch (_) {}
          personalAmount = mySettled.clamp(0.0, myShare);
        }

        if (personalAmount != 0.0) {
          final hhCurrency = householdCurrencies[expense.householdId] ?? 'USD';
          final resolvedOrig = OriginalPaymentResolver.resolve(expense);

          double convertedAmount = personalAmount;
          double origAmount = personalAmount;
          String origCurrency = hhCurrency;

          if (resolvedOrig.currency != null &&
              resolvedOrig.currency!.toUpperCase() != myCurrency.toUpperCase()) {
            origCurrency = resolvedOrig.currency!;
            origAmount = resolvedOrig.amount ?? personalAmount;
            if (hhCurrency.toUpperCase() != myCurrency.toUpperCase()) {
              convertedAmount = CurrencyExchangeService.convert(personalAmount, hhCurrency, myCurrency);
            } else {
              convertedAmount = personalAmount;
            }
          } else if (hhCurrency.toUpperCase() != myCurrency.toUpperCase()) {
            convertedAmount = CurrencyExchangeService.convert(personalAmount, hhCurrency, myCurrency);
            origAmount = personalAmount;
            origCurrency = hhCurrency;
          } else {
            convertedAmount = personalAmount;
            origAmount = personalAmount;
            origCurrency = myCurrency;
          }
          
          final effectiveCat = ExpenseCategoryExtension.normalize(expense.category);
          final spaceName = householdNames[expense.householdId] ?? 'Other';

          total += convertedAmount;
          catMap[effectiveCat] = (catMap[effectiveCat] ?? 0.0) + convertedAmount;
          if (catMap[effectiveCat]! <= 0) {
            catMap.remove(effectiveCat);
          }
          spaceMap[spaceName] = (spaceMap[spaceName] ?? 0.0) + convertedAmount;
          if (spaceMap[spaceName]! <= 0) {
            spaceMap.remove(spaceName);
          }

          if (expense.date.year == _focusedMonth.year && expense.date.month == _focusedMonth.month) {
            final day = expense.date.day;
            dailyMap[day] = (dailyMap[day] ?? 0.0) + convertedAmount;
            if (dailyMap[day]! < 0) dailyMap[day] = 0.0;
          }

          if (convertedAmount > 0) {
            processed.add(expense.copyWith(
              category: effectiveCat,
              amount: convertedAmount,
              paidBy: {userId: convertedAmount},
              splits: {userId: convertedAmount},
              originalAmount: origAmount,
              originalCurrency: origCurrency,
            ));
          }
        }
      }

      if (total < 0) total = 0.0;

      // Hard safety check: ensure 'Settlement' and 'Payment' never exist in catMap
      catMap.remove('Settlement');
      catMap.remove('settlement');
      catMap.remove('Payment');
      catMap.remove('payment');

      final dailyList = <DailySpending>[];
      for (int d = 1; d <= daysInMonth; d++) {
        dailyList.add(DailySpending(
          date: DateTime(_focusedMonth.year, _focusedMonth.month, d),
          amount: dailyMap[d] ?? 0.0,
        ));
      }

      try {
        final targetHhId = (_selectedSpaceId != null && _selectedSpaceId!.isNotEmpty)
            ? _selectedSpaceId!
            : (households.firstWhere(
                (h) => h.isPersonal || h.name.toLowerCase() == 'personal',
                orElse: () => households.first,
              ).id);
        final cachedBudget = _budgetService.getCachedData(targetHhId);
        if (cachedBudget != null) {
          _budgetData = cachedBudget;
        }
      } catch (_) {}

      _totalSpent = total;
      _dailySpending = dailyList;
      _spendingByCategory = catMap;
      _spendingBySpace = spaceMap;
      _processedExpenses = processed;
    } catch (_) {}
  }

  Future<void> _loadAllSpacesData({bool isSilent = true}) async {
    try {
      String? userId;
      try {
        final authState = context.read<AuthBloc>().state;
        if (authState is Authenticated) {
          userId = authState.user.uid;
        }
      } catch (_) {}
      if (userId == null) {
        try {
          userId = Supabase.instance.client.auth.currentUser?.id;
        } catch (_) {}
      }

      final hState = context.read<HouseholdBloc>().state;
      if (hState is HouseholdsLoaded) {
        _households = hState.households;
      }

      if (userId == null || _households.isEmpty) {
        if (mounted) {
          setState(() {
            _totalSpent = 0.0;
            _dailySpending = [];
            _spendingByCategory = {};
            _spendingBySpace = {};
            _processedExpenses = [];
          });
        }
        return;
      }

      final households = _households;
      final householdIds = households.map((h) => h.id).toList();

      final startOfMonth = DateTime(_focusedMonth.year, _focusedMonth.month, 1);
      final endOfMonth = DateTime(_focusedMonth.year, _focusedMonth.month + 1, 0, 23, 59, 59, 999);

      bool isOnline = false;
      try {
        isOnline = NetworkInfoService.lastKnownOnline;
      } catch (_) {}

      List<ExpenseModel> rawExpenses = [];

      if (!isOnline) {
        try {
          final localDataSource = sl<ExpenseLocalDataSource>();
          for (final hid in householdIds) {
            try {
              final cached = await localDataSource.getCachedExpenses(hid);
              rawExpenses.addAll(cached);
            } catch (_) {}
          }
          try {
            final queued = await localDataSource.getOfflineExpenses();
            for (final q in queued) {
              if (householdIds.contains(q.householdId)) {
                rawExpenses.removeWhere((e) => e.id == q.id);
                rawExpenses.add(q.copyWith(isPendingSync: true));
              }
            }
          } catch (_) {}
        } catch (_) {}
      } else {
        try {
          final supabase = Supabase.instance.client;
          final data = await supabase
              .from('expenses')
              .select()
              .inFilter('household_id', householdIds)
              .gte('date', startOfMonth.toIso8601String())
              .lte('date', endOfMonth.toIso8601String())
              .order('date', ascending: false)
              .timeout(const Duration(seconds: 5));

          rawExpenses = (data as List)
              .map((row) => ExpenseModel.fromSupabase(row as Map<String, dynamic>))
              .toList();
        } catch (_) {
          try {
            final localDataSource = sl<ExpenseLocalDataSource>();
            for (final hid in householdIds) {
              try {
                final cached = await localDataSource.getCachedExpenses(hid);
                rawExpenses.addAll(cached);
              } catch (_) {}
            }
            try {
              final queued = await localDataSource.getOfflineExpenses();
              for (final q in queued) {
                if (householdIds.contains(q.householdId)) {
                  rawExpenses.removeWhere((e) => e.id == q.id);
                  rawExpenses.add(q.copyWith(isPendingSync: true));
                }
              }
            } catch (_) {}
          } catch (_) {}
        }
      }

      ExpenseCacheManager.syncMonthExpenses(householdIds, startOfMonth, endOfMonth, rawExpenses);
      _allCachedExpenses.removeWhere((e) =>
          householdIds.contains(e.householdId) &&
          !e.date.isBefore(startOfMonth) &&
          !e.date.isAfter(endOfMonth));
      _allCachedExpenses.addAll(rawExpenses);

      // Load budget data (Personal household preferred or first household)
      BudgetData? bData;
      try {
        final personalHh = households.firstWhere(
          (h) => h.isPersonal || h.name.toLowerCase() == 'personal',
          orElse: () => households.first,
        );
        bData = await _budgetService.computeBudgetData(personalHh.id);
      } catch (_) {}

      if (mounted) {
        setState(() {
          _computeAnalyticsForCurrentMonth();
          if (bData != null) _budgetData = bData;
        });
      }
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return Scaffold(
      appBar: AppBar(
        title: Column(
          children: [
            Text(
              'All Analytics',
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 2),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
              decoration: BoxDecoration(
                color: (isDark ? AppColors.neonGreen : const Color(0xFF10B981))
                    .withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                _selectedSpaceId == null || _selectedSpaceId!.isEmpty
                    ? 'All Spaces Combined'
                    : '$_selectedSpaceName Space',
                style: TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w700,
                  color: isDark ? AppColors.neonGreen : const Color(0xFF047857),
                ),
              ),
            ),
          ],
        ),
        centerTitle: true,
        actions: [
          IconButton(
            tooltip: 'View Itemized Expenses',
            icon: const Icon(Icons.receipt_long_rounded),
            onPressed: () {
              final start = DateTime(_focusedMonth.year, _focusedMonth.month, 1);
              final end = DateTime(_focusedMonth.year, _focusedMonth.month + 1, 0, 23, 59, 59);
              context.pushNamed(
                'personal_expenses',
                extra: {
                  'startDate': start,
                  'endDate': end,
                  'spaceId': _selectedSpaceId,
                },
              );
            },
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () => _loadAllSpacesData(isSilent: true),
        child: SingleChildScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Month Navigator Bar
                    _buildMonthNavigator(context),

                    const SizedBox(height: 12),

                    // Space Filter Bar
                    _buildSpaceFilterBar(context),

                    const SizedBox(height: 16),

                    // Hero Overview Card (Total Spent, Active Spaces, Quick Metrics)
                    _buildHeroOverviewCard(context),

                    const SizedBox(height: 24),

                    // Section 1: Cumulative Spending Trend & Pace Chart
                    _buildSectionHeader(
                      context,
                      icon: Icons.trending_up_rounded,
                      title: 'SPENDING PACE & TREND',
                      subtitle: 'Cumulative trajectory vs monthly budget pace',
                    ),
                    const SizedBox(height: 12),
                    _buildPaceChartCard(context),

                    const SizedBox(height: 24),

                    // Section 2: Category Breakdown
                    _buildSectionHeader(
                      context,
                      icon: Icons.pie_chart_rounded,
                      title: 'CATEGORY BREAKDOWN',
                      subtitle: 'Combined expenditure by category',
                    ),
                    const SizedBox(height: 12),
                    _buildCategoryChartCard(context),

                    const SizedBox(height: 24),

                    // Section 3: Daily Spending Calendar Grid
                    _buildSectionHeader(
                      context,
                      icon: Icons.calendar_month_rounded,
                      title: 'DAILY SPENDING CALENDAR',
                      subtitle: 'Day-by-day heatmap and day inspector',
                    ),
                    const SizedBox(height: 12),
                    _buildCalendarCard(context),

                    const SizedBox(height: 24),

                    // Section 4: Spending by Space Breakdown
                    if (_spendingBySpace.isNotEmpty) ...[
                      _buildSectionHeader(
                        context,
                        icon: Icons.home_work_rounded,
                        title: 'SPENDING BY SPACE',
                        subtitle: 'Distribution across your households',
                      ),
                      const SizedBox(height: 12),
                      _buildSpaceBreakdownCard(context),
                      const SizedBox(height: 24),
                    ],

                    const SizedBox(height: 20),
                  ],
                ),
              ),
            ),
    );
  }

  Widget _buildMonthNavigator(BuildContext context) {
    final theme = Theme.of(context);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.5),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: theme.colorScheme.outlineVariant.withValues(alpha: 0.2),
        ),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          IconButton(
            onPressed: _previousMonth,
            icon: const Icon(Icons.chevron_left_rounded, size: 24),
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
            splashRadius: 18,
            tooltip: 'Previous month',
          ),
          GestureDetector(
            onTap: _resetToCurrentMonth,
            child: Text(
              DateFormat('MMMM yyyy').format(_focusedMonth),
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
          IconButton(
            onPressed: _nextMonth,
            icon: const Icon(Icons.chevron_right_rounded, size: 24),
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
            splashRadius: 18,
            tooltip: 'Next month',
          ),
        ],
      ),
    );
  }

  Widget _buildSpaceFilterBar(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final households = _households;
    if (households.isEmpty) return const SizedBox.shrink();

    final bool isAllSelected = _selectedSpaceId == null || _selectedSpaceId!.isEmpty;

    return SizedBox(
      height: 38,
      child: ListView(
        scrollDirection: Axis.horizontal,
        clipBehavior: Clip.none,
        children: [
          _buildSpaceChip(
            context: context,
            label: 'All Spaces',
            icon: Icons.hub_rounded,
            isSelected: isAllSelected,
            isDark: isDark,
            onTap: () {
              if (!isAllSelected) {
                HapticFeedback.selectionClick();
                setState(() {
                  _selectedSpaceId = null;
                  _computeAnalyticsForCurrentMonth();
                });
              }
            },
          ),
          const SizedBox(width: 8),
          ...households.map((h) {
            final bool isSelected = _selectedSpaceId == h.id;
            final bool isPersonal = h.isPersonal || h.name.toLowerCase() == 'personal';
            final IconData icon = isPersonal ? Icons.person_rounded : Icons.home_work_rounded;

            return Padding(
              padding: const EdgeInsets.only(right: 8),
              child: _buildSpaceChip(
                context: context,
                label: h.name,
                icon: icon,
                isSelected: isSelected,
                isDark: isDark,
                onTap: () {
                  HapticFeedback.selectionClick();
                  setState(() {
                    _selectedSpaceId = isSelected ? null : h.id;
                    _computeAnalyticsForCurrentMonth();
                  });
                },
              ),
            );
          }),
        ],
      ),
    );
  }

  Widget _buildSpaceChip({
    required BuildContext context,
    required String label,
    required IconData icon,
    required bool isSelected,
    required bool isDark,
    required VoidCallback onTap,
  }) {
    final activeColor = isDark ? AppColors.neonGreen : const Color(0xFF047857);
    final activeBg = isDark
        ? AppColors.neonGreen.withValues(alpha: 0.18)
        : const Color(0xFFD1FAE5);
    final inactiveBg = isDark
        ? const Color(0xFF161F28)
        : Theme.of(context).colorScheme.surfaceContainerHighest.withValues(alpha: 0.6);

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        curve: Curves.easeOutCubic,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: isSelected ? activeBg : inactiveBg,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: isSelected
                ? activeColor.withValues(alpha: 0.6)
                : (isDark
                    ? Colors.white.withValues(alpha: 0.08)
                    : Theme.of(context).colorScheme.outlineVariant.withValues(alpha: 0.25)),
            width: isSelected ? 1.4 : 1.0,
          ),
          boxShadow: isSelected
              ? [
                  BoxShadow(
                    color: activeColor.withValues(alpha: 0.2),
                    blurRadius: 8,
                    offset: const Offset(0, 2),
                  ),
                ]
              : null,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: 14,
              color: isSelected
                  ? activeColor
                  : (isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B)),
            ),
            const SizedBox(width: 6),
            Text(
              label,
              style: TextStyle(
                fontSize: 12,
                fontWeight: isSelected ? FontWeight.w800 : FontWeight.w600,
                color: isSelected
                    ? (isDark ? Colors.white : const Color(0xFF064E3B))
                    : (isDark ? const Color(0xFFCBD5E1) : const Color(0xFF334155)),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHeroOverviewCard(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final daysInMonth = DateTime(_focusedMonth.year, _focusedMonth.month + 1, 0).day;
    final now = DateTime.now();
    final elapsedDays = (_focusedMonth.year == now.year && _focusedMonth.month == now.month)
        ? math.min(now.day, daysInMonth)
        : daysInMonth;
    final avgDaily = elapsedDays > 0 ? (_totalSpent / elapsedDays) : 0.0;

    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: isDark
              ? const [
                  Color(0xFF064E3B),
                  Color(0xFF047857),
                  Color(0xFF065F46),
                ]
              : const [
                  Color(0xFF1B4332),
                  Color(0xFF2D6A4F),
                ],
        ),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.12),
          width: 1,
        ),
        boxShadow: AppColors.shadowLevel3(
          theme.colorScheme.primary,
          theme.brightness,
        ),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                _selectedSpaceId == null || _selectedSpaceId!.isEmpty
                    ? 'TOTAL COMBINED SPEND'
                    : 'TOTAL SPEND (${_selectedSpaceName.toUpperCase()})',
                style: theme.textTheme.labelSmall?.copyWith(
                  color: Colors.white.withValues(alpha: 0.8),
                  fontWeight: FontWeight.w800,
                  letterSpacing: 1.1,
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.hub_rounded, size: 12, color: Colors.white),
                    const SizedBox(width: 4),
                    Text(
                      _selectedSpaceId == null || _selectedSpaceId!.isEmpty
                          ? '${_households.length} Spaces'
                          : _selectedSpaceName,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            context.personalCurrencyFormatter.format(_totalSpent),
            style: const TextStyle(
              fontSize: 32,
              fontWeight: FontWeight.w900,
              color: Colors.white,
              letterSpacing: -0.8,
            ),
          ),
          const SizedBox(height: 16),
          // Sub-metrics row
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: Colors.black.withValues(alpha: 0.15),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                _buildHeroSubMetric(
                  label: 'Transactions',
                  value: '${_processedExpenses.length}',
                ),
                Container(
                  width: 1,
                  height: 24,
                  color: Colors.white.withValues(alpha: 0.15),
                ),
                _buildHeroSubMetric(
                  label: 'Daily Avg',
                  value: context.personalCompactCurrencyFormatter.format(avgDaily),
                ),
                Container(
                  width: 1,
                  height: 24,
                  color: Colors.white.withValues(alpha: 0.15),
                ),
                _buildHeroSubMetric(
                  label: 'Top Category',
                  value: _spendingByCategory.isNotEmpty
                      ? _spendingByCategory.entries.reduce((a, b) => a.value > b.value ? a : b).key
                      : 'None',
                ),
              ],
            ),
          ),

          // Space chips
          if (_spendingBySpace.isNotEmpty) ...[
            const SizedBox(height: 14),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: _spendingBySpace.entries.map((entry) {
                return Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: Colors.white.withValues(alpha: 0.2),
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        entry.key,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(width: 4),
                      Text(
                        context.personalCompactCurrencyFormatter.format(entry.value),
                        style: TextStyle(
                          color: Colors.greenAccent.shade100,
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ],
                  ),
                );
              }).toList(),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildHeroSubMetric({required String label, required String value}) {
    return Column(
      children: [
        Text(
          value,
          style: const TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.w800,
            fontSize: 13,
          ),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        const SizedBox(height: 2),
        Text(
          label,
          style: TextStyle(
            color: Colors.white.withValues(alpha: 0.7),
            fontSize: 10.5,
            fontWeight: FontWeight.w500,
          ),
        ),
      ],
    );
  }

  Widget _buildSectionHeader(
    BuildContext context, {
    required IconData icon,
    required String title,
    required String subtitle,
  }) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return Row(
      children: [
        Container(
          padding: const EdgeInsets.all(7),
          decoration: BoxDecoration(
            color: (isDark ? AppColors.neonGreen : const Color(0xFF10B981))
                .withValues(alpha: 0.15),
            shape: BoxShape.circle,
          ),
          child: Icon(
            icon,
            size: 15,
            color: isDark ? AppColors.neonGreen : const Color(0xFF047857),
          ),
        ),
        const SizedBox(width: 10),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: theme.textTheme.labelMedium?.copyWith(
                fontWeight: FontWeight.w900,
                letterSpacing: 1.1,
              ),
            ),
            Text(
              subtitle,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
                fontSize: 11,
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildCardContainer(BuildContext context, {required Widget child}) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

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
            color: Colors.black.withValues(alpha: isDark ? 0.25 : 0.06),
            blurRadius: 18,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 20),
      child: child,
    );
  }

  Widget _buildPaceChartCard(BuildContext context) {
    return _buildCardContainer(
      context,
      child: SpendingPaceChart(
        dailySpending: _dailySpending,
        budgetData: _budgetData,
        totalSpentThisMonth: _totalSpent,
        customCurrencyFormatter: context.personalCurrencyFormatter,
        customCompactCurrencyFormatter: context.personalCompactCurrencyFormatter,
      ),
    );
  }

  Widget _buildCategoryChartCard(BuildContext context) {
    return _buildCardContainer(
      context,
      child: CategoryChart(
        spendingByCategory: _spendingByCategory,
        customCurrencyFormatter: context.personalCurrencyFormatter,
      ),
    );
  }

  Widget _buildCalendarCard(BuildContext context) {
    return _buildCardContainer(
      context,
      child: DailySpendingCalendar(
        dailySpending: _dailySpending,
        householdId: '',
        totalMonth: _totalSpent,
        initialExpenses: _processedExpenses,
        customCurrencyFormatter: context.personalCurrencyFormatter,
        customCompactCurrencyFormatter: context.personalCompactCurrencyFormatter,
      ),
    );
  }

  Widget _buildSpaceBreakdownCard(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final sortedSpaces = _spendingBySpace.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));

    return _buildCardContainer(
      context,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ListView.separated(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: sortedSpaces.length,
            separatorBuilder: (_, __) => const SizedBox(height: 12),
            itemBuilder: (context, index) {
              final item = sortedSpaces[index];
              final percent = _totalSpent > 0 ? (item.value / _totalSpent) : 0.0;

              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Row(
                        children: [
                          Icon(
                            Icons.home_rounded,
                            size: 16,
                            color: theme.colorScheme.primary,
                          ),
                          const SizedBox(width: 8),
                          Text(
                            item.key,
                            style: theme.textTheme.bodyMedium?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                      Row(
                        children: [
                          Text(
                            context.personalCurrencyFormatter.format(item.value),
                            style: theme.textTheme.titleSmall?.copyWith(
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const SizedBox(width: 6),
                          Text(
                            '(${(percent * 100).toStringAsFixed(1)}%)',
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(6),
                    child: LinearProgressIndicator(
                      value: percent.clamp(0.0, 1.0),
                      minHeight: 8,
                      backgroundColor: theme.colorScheme.surfaceContainerHighest,
                      valueColor: AlwaysStoppedAnimation<Color>(
                        index == 0
                            ? (isDark ? AppColors.neonGreen : const Color(0xFF047857))
                            : theme.colorScheme.primary.withValues(
                                alpha: (1.0 - (index * 0.15)).clamp(0.4, 1.0),
                              ),
                      ),
                    ),
                  ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}
