import 'package:flutter/foundation.dart';
import 'package:homehq/core/di/injection.dart';
import 'package:homehq/core/services/currency_exchange_service.dart';
import 'package:homehq/core/services/settlement_service.dart';
import 'package:homehq/core/constants/category_constants.dart';
import 'package:hive_ce_flutter/hive_flutter.dart';
import 'package:homehq/core/services/network_info_service.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class BudgetHistoryItem {
  final DateTime month;
  final double budget;
  final double spent;
  final double savings;
  final bool hasBudget;

  BudgetHistoryItem({
    required this.month,
    required this.budget,
    required this.spent,
    this.savings = 0.0,
    bool? hasBudget,
  }) : hasBudget = hasBudget ?? (budget > 0);

  double get difference => budget - spent;
  double get percentageUsed => budget > 0 ? (spent / budget) * 100 : 0;
  bool get isUnderBudget => spent <= budget;
}

class BudgetData {
  final double monthlyBudget;
  final double spentThisMonth;
  final double spentLastMonth;
  final double rollover; // positive = savings, negative = overspent
  final double unallocatedRollover; // rollover minus allocated savings goals
  final double effectiveBudget; // monthlyBudget + rollover
  final double remaining; // effectiveBudget - spentThisMonth
  final double safeToSpendPerDay;
  final int daysLeftInMonth;
  final Map<String, double> spentByCategoryThisMonth;
  final double fixedBillsTotal;
  final double disposableBudget;
  final double pendingReceivables;
  final double pendingPayables;

  const BudgetData({
    required this.monthlyBudget,
    required this.spentThisMonth,
    required this.spentLastMonth,
    required this.rollover,
    required this.unallocatedRollover,
    required this.effectiveBudget,
    required this.remaining,
    required this.safeToSpendPerDay,
    required this.daysLeftInMonth,
    required this.spentByCategoryThisMonth,
    required this.fixedBillsTotal,
    required this.disposableBudget,
    this.pendingReceivables = 0.0,
    this.pendingPayables = 0.0,
  });

  static const BudgetData demo = BudgetData(
    monthlyBudget: 3500.0,
    spentThisMonth: 1420.0,
    spentLastMonth: 3200.0,
    rollover: 300.0,
    unallocatedRollover: 100.0,
    effectiveBudget: 3800.0,
    remaining: 2380.0,
    safeToSpendPerDay: 119.0,
    daysLeftInMonth: 20,
    spentByCategoryThisMonth: {
      'Groceries': 450.0,
      'Dining': 320.0,
      'Utilities': 280.0,
      'Transport': 180.0,
      'Shopping': 190.0,
    },
    fixedBillsTotal: 650.0,
    disposableBudget: 2850.0,
    pendingReceivables: 150.0,
    pendingPayables: 75.0,
  );

  BudgetData copyWith({
    double? monthlyBudget,
    double? spentThisMonth,
    double? spentLastMonth,
    double? rollover,
    double? unallocatedRollover,
    double? effectiveBudget,
    double? remaining,
    double? safeToSpendPerDay,
    int? daysLeftInMonth,
    Map<String, double>? spentByCategoryThisMonth,
    double? fixedBillsTotal,
    double? disposableBudget,
    double? pendingReceivables,
    double? pendingPayables,
  }) {
    return BudgetData(
      monthlyBudget: monthlyBudget ?? this.monthlyBudget,
      spentThisMonth: spentThisMonth ?? this.spentThisMonth,
      spentLastMonth: spentLastMonth ?? this.spentLastMonth,
      rollover: rollover ?? this.rollover,
      unallocatedRollover: unallocatedRollover ?? this.unallocatedRollover,
      effectiveBudget: effectiveBudget ?? this.effectiveBudget,
      remaining: remaining ?? this.remaining,
      safeToSpendPerDay: safeToSpendPerDay ?? this.safeToSpendPerDay,
      daysLeftInMonth: daysLeftInMonth ?? this.daysLeftInMonth,
      spentByCategoryThisMonth:
          spentByCategoryThisMonth ?? this.spentByCategoryThisMonth,
      fixedBillsTotal: fixedBillsTotal ?? this.fixedBillsTotal,
      disposableBudget: disposableBudget ?? this.disposableBudget,
      pendingReceivables: pendingReceivables ?? this.pendingReceivables,
      pendingPayables: pendingPayables ?? this.pendingPayables,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'monthlyBudget': monthlyBudget,
      'spentThisMonth': spentThisMonth,
      'spentLastMonth': spentLastMonth,
      'rollover': rollover,
      'unallocatedRollover': unallocatedRollover,
      'effectiveBudget': effectiveBudget,
      'remaining': remaining,
      'safeToSpendPerDay': safeToSpendPerDay,
      'daysLeftInMonth': daysLeftInMonth,
      'spentByCategoryThisMonth': spentByCategoryThisMonth,
      'fixedBillsTotal': fixedBillsTotal,
      'disposableBudget': disposableBudget,
      'pendingReceivables': pendingReceivables,
      'pendingPayables': pendingPayables,
    };
  }

  factory BudgetData.fromJson(Map<String, dynamic> json) {
    return BudgetData(
      monthlyBudget: (json['monthlyBudget'] as num?)?.toDouble() ?? 0.0,
      spentThisMonth: (json['spentThisMonth'] as num?)?.toDouble() ?? 0.0,
      spentLastMonth: (json['spentLastMonth'] as num?)?.toDouble() ?? 0.0,
      rollover: (json['rollover'] as num?)?.toDouble() ?? 0.0,
      unallocatedRollover: (json['unallocatedRollover'] as num?)?.toDouble() ?? 0.0,
      effectiveBudget: (json['effectiveBudget'] as num?)?.toDouble() ?? 0.0,
      remaining: (json['remaining'] as num?)?.toDouble() ?? 0.0,
      safeToSpendPerDay: (json['safeToSpendPerDay'] as num?)?.toDouble() ?? 0.0,
      daysLeftInMonth: (json['daysLeftInMonth'] as num?)?.toInt() ?? 30,
      spentByCategoryThisMonth: (json['spentByCategoryThisMonth'] as Map?)?.map(
            (k, v) => MapEntry(k.toString(), (v as num).toDouble()),
          ) ??
          const {},
      fixedBillsTotal: (json['fixedBillsTotal'] as num?)?.toDouble() ?? 0.0,
      disposableBudget: (json['disposableBudget'] as num?)?.toDouble() ?? 0.0,
      pendingReceivables: (json['pendingReceivables'] as num?)?.toDouble() ?? 0.0,
      pendingPayables: (json['pendingPayables'] as num?)?.toDouble() ?? 0.0,
    );
  }
}

class BudgetService {
  static DateTime? _lastOptimisticUpdate;
  static final Map<String, BudgetData> _cache = {};
  static const String _budgetKey = 'monthly_budget';
  static const String _rolloverKey = 'current_rollover';
  static const String _categoryBudgetsKey = 'category_budgets';
  static const String _fixedBillsKey = 'fixed_bills';
  static const String _savingsGoalsKey = 'savings_goals';
  static const String _historicalBudgetsKey = 'historical_budgets';
  static const String _historicalSavingsKey = 'historical_savings';

  static void clearCache() {
    _cache.clear();
    try {
      if (Hive.isBoxOpen('settings_box')) {
        final box = Hive.box<dynamic>('settings_box');
        for (final key in box.keys) {
          if (key.toString().startsWith('cached_budget_data_')) {
            box.delete(key);
          }
        }
      }
    } catch (_) {}
  }

  static void clearHouseholdCache(String householdId) {
    _cache.remove(householdId);
    try {
      if (Hive.isBoxOpen('settings_box')) {
        Hive.box<dynamic>('settings_box').delete('cached_budget_data_$householdId');
      }
    } catch (_) {}
  }

  static Future<void> clearUserData() async {
    _cache.clear();
    try {
      final box = Hive.box('settings_box');
      await box.delete(_budgetKey);
      await box.delete('budget');
      await box.delete(_rolloverKey);
      await box.delete('rollover');
      await box.delete(_categoryBudgetsKey);
      await box.delete(_fixedBillsKey);
      await box.delete(_savingsGoalsKey);
      await box.delete(_historicalBudgetsKey);
      await box.delete(_historicalSavingsKey);
      await box.delete('budget_month');
    } catch (e) {
      debugPrint('Error clearing budget user data: $e');
    }
  }

  void applyOptimisticExpense(
    double amount,
    String category,
    String householdId, [
    String? expenseCurrency,
  ]) {
    _lastOptimisticUpdate = DateTime.now();
    final box = Hive.box('settings_box');
    final userCurrency =
        (box.get('currencyCode', defaultValue: 'USD') as String?) ?? 'USD';

    double convertedAmount = amount;
    if (expenseCurrency != null && expenseCurrency != userCurrency) {
      convertedAmount = CurrencyExchangeService.convert(
        amount,
        expenseCurrency,
        userCurrency,
      );
    }

    final now = DateTime.now();
    final lastDay = DateTime(now.year, now.month + 1, 0).day;
    final daysLeft = lastDay - now.day + 1;

    for (final hid in _cache.keys.toList()) {
      final old = _cache[hid]!;
      final normCat = ExpenseCategoryExtension.normalize(category);
      final updatedCatMap = Map<String, double>.from(
        old.spentByCategoryThisMonth,
      );
      updatedCatMap[category] =
          (updatedCatMap[category] ?? 0) + convertedAmount;
      if (normCat != category) {
        updatedCatMap[normCat] =
            (updatedCatMap[normCat] ?? 0) + convertedAmount;
      }
      final newSpent = old.spentThisMonth + convertedAmount;
      final newRemaining = old.remaining - convertedAmount;
      final newSafe = daysLeft > 0 && newRemaining > 0
          ? newRemaining / daysLeft
          : 0.0;

      final updatedData = old.copyWith(
        spentThisMonth: newSpent,
        remaining: newRemaining,
        safeToSpendPerDay: newSafe,
        spentByCategoryThisMonth: updatedCatMap,
      );
      _cache[hid] = updatedData;
      try {
        if (Hive.isBoxOpen('settings_box')) {
          Hive.box<dynamic>('settings_box').put('cached_budget_data_$hid', updatedData.toJson());
        }
      } catch (_) {}
    }
  }

  void removeOptimisticExpense(
    double amount,
    String category,
    String householdId, [
    String? expenseCurrency,
  ]) {
    _lastOptimisticUpdate = DateTime.now();
    final box = Hive.box('settings_box');
    final userCurrency =
        (box.get('currencyCode', defaultValue: 'USD') as String?) ?? 'USD';

    double convertedAmount = amount;
    if (expenseCurrency != null && expenseCurrency != userCurrency) {
      convertedAmount = CurrencyExchangeService.convert(
        amount,
        expenseCurrency,
        userCurrency,
      );
    }

    final now = DateTime.now();
    final lastDay = DateTime(now.year, now.month + 1, 0).day;
    final daysLeft = lastDay - now.day + 1;

    for (final hid in _cache.keys.toList()) {
      final old = _cache[hid]!;
      final normCat = ExpenseCategoryExtension.normalize(category);
      final updatedCatMap = Map<String, double>.from(
        old.spentByCategoryThisMonth,
      );
      final newAmt = (updatedCatMap[category] ?? 0) - convertedAmount;
      updatedCatMap[category] = newAmt > 0 ? newAmt : 0;
      if (normCat != category) {
        final newNormAmt = (updatedCatMap[normCat] ?? 0) - convertedAmount;
        updatedCatMap[normCat] = newNormAmt > 0 ? newNormAmt : 0;
      }
      final newSpent = old.spentThisMonth - convertedAmount > 0
          ? old.spentThisMonth - convertedAmount
          : 0.0;
      final newRemaining = old.remaining + convertedAmount;
      final newSafe = daysLeft > 0 && newRemaining > 0
          ? newRemaining / daysLeft
          : 0.0;

      final updatedData = old.copyWith(
        spentThisMonth: newSpent,
        remaining: newRemaining,
        safeToSpendPerDay: newSafe,
        spentByCategoryThisMonth: updatedCatMap,
      );
      _cache[hid] = updatedData;
      try {
        if (Hive.isBoxOpen('settings_box')) {
          Hive.box<dynamic>('settings_box').put('cached_budget_data_$hid', updatedData.toJson());
        }
      } catch (_) {}
    }
  }

  BudgetData? getCachedData([String? householdId]) {
    String hid = householdId ?? '';
    try {
      if (Hive.isBoxOpen('settings_box')) {
        final box = Hive.box<dynamic>('settings_box');
        if (hid.isEmpty) {
          final savedHid = box.get('last_active_household_id');
          if (savedHid is String && savedHid.isNotEmpty) {
            hid = savedHid;
          }
        }
        if (hid.isNotEmpty && _cache.containsKey(hid)) return _cache[hid];

        if (hid.isNotEmpty) {
          final raw = box.get('cached_budget_data_$hid');
          if (raw is Map) {
            final data = BudgetData.fromJson(Map<String, dynamic>.from(raw));
            _cache[hid] = data;
            return data;
          }
        }

        // If hid was empty or no cache found for hid, check if we have any cached budget in memory or box
        if (_cache.isNotEmpty) {
          return _cache.values.first;
        }

        for (final key in box.keys) {
          if (key.toString().startsWith('cached_budget_data_')) {
            final raw = box.get(key);
            if (raw is Map) {
              final data = BudgetData.fromJson(Map<String, dynamic>.from(raw));
              if (hid.isNotEmpty) _cache[hid] = data;
              return data;
            }
          }
        }

        // Fallback: Synthesize from saved monthly budget in Hive if user already configured a budget
        final monthlyBudget = getMonthlyBudget();
        if (monthlyBudget > 0) {
          final rollover = getCurrentRollover();
          final effective = monthlyBudget + rollover;
          final synthetic = BudgetData(
            monthlyBudget: monthlyBudget,
            spentThisMonth: 0.0,
            spentLastMonth: 0.0,
            rollover: rollover,
            unallocatedRollover: rollover,
            effectiveBudget: effective,
            remaining: effective,
            safeToSpendPerDay: effective / 30,
            daysLeftInMonth: 30,
            spentByCategoryThisMonth: const {},
            fixedBillsTotal: 0.0,
            disposableBudget: effective,
          );
          if (hid.isNotEmpty) _cache[hid] = synthetic;
          return synthetic;
        }
      }
    } catch (_) {}
    if (hid.isNotEmpty && _cache.containsKey(hid)) return _cache[hid];
    if (_cache.isNotEmpty) return _cache.values.first;
    return null;
  }

  final SupabaseClient _supabase;

  static SupabaseClient _getSupabaseSafe() {
    try {
      return Supabase.instance.client;
    } catch (_) {
      return SupabaseClient(
        'https://dummy.supabase.co',
        'dummy_anon_key',
        authOptions: const AuthClientOptions(autoRefreshToken: false),
      );
    }
  }

  BudgetService([SupabaseClient? supabase]) : _supabase = supabase ?? _getSupabaseSafe();

  double getMonthlyBudget() {
    final box = Hive.box('settings_box');
    return (box.get(_budgetKey, defaultValue: 0.0) as num).toDouble();
  }

  double getCurrentRollover() {
    final box = Hive.box('settings_box');
    return (box.get(_rolloverKey, defaultValue: 0.0) as num).toDouble();
  }

  Future<void> setMonthlyBudgetWithRollover(
    double amount,
    double initialRollover,
  ) async {
    final box = Hive.box('settings_box');
    await box.put(_budgetKey, amount);
    await box.put(_rolloverKey, initialRollover);

    final now = DateTime.now();
    await box.put(
      'budget_month',
      '${now.year}-${now.month.toString().padLeft(2, '0')}',
    );
    await _syncToCloud();
  }

  Map<String, double> getCategoryBudgets() {
    final box = Hive.box('settings_box');
    final Map<dynamic, dynamic> data = box.get(
      _categoryBudgetsKey,
      defaultValue: <dynamic, dynamic>{},
    ) as Map<dynamic, dynamic>;
    return data.map(
      (key, value) => MapEntry(key.toString(), (value as num).toDouble()),
    );
  }

  Future<void> setCategoryBudget(String category, double amount) async {
    final box = Hive.box('settings_box');
    final Map<dynamic, dynamic> data = box.get(
      _categoryBudgetsKey,
      defaultValue: <dynamic, dynamic>{},
    ) as Map<dynamic, dynamic>;
    data[category] = amount;
    await box.put(_categoryBudgetsKey, data);
    await _syncToCloud();
  }

  Future<void> removeCategoryBudget(String category) async {
    final box = Hive.box('settings_box');
    final Map<dynamic, dynamic> data = box.get(
      _categoryBudgetsKey,
      defaultValue: <dynamic, dynamic>{},
    ) as Map<dynamic, dynamic>;
    data.remove(category);
    await box.put(_categoryBudgetsKey, data);
    await _syncToCloud();
  }

  List<Map<String, dynamic>> getFixedBills() {
    final box = Hive.box('settings_box');
    final List<dynamic> data =
        box.get(_fixedBillsKey, defaultValue: <dynamic>[]) as List<dynamic>;
    return data.map((e) => Map<String, dynamic>.from(e as Map)).toList();
  }

  Future<void> addFixedBill(String name, double amount) async {
    final box = Hive.box('settings_box');
    final bills = getFixedBills();
    bills.add({'name': name, 'amount': amount});
    await box.put(_fixedBillsKey, bills);
    await _syncToCloud();
  }

  Future<void> removeFixedBill(String name) async {
    final box = Hive.box('settings_box');
    final bills = getFixedBills();
    bills.removeWhere((b) => b['name'] == name);
    await box.put(_fixedBillsKey, bills);
    await _syncToCloud();
  }

  List<Map<String, dynamic>> getSavingsGoals() {
    final box = Hive.box('settings_box');
    final List<dynamic> data =
        box.get(_savingsGoalsKey, defaultValue: <dynamic>[]) as List<dynamic>;
    return data.map((e) => Map<String, dynamic>.from(e as Map)).toList();
  }

  Future<void> addSavingsGoal(String name, double targetAmount) async {
    final box = Hive.box('settings_box');
    final goals = getSavingsGoals();
    goals.add({
      'id': DateTime.now().millisecondsSinceEpoch.toString(),
      'name': name,
      'target': targetAmount,
      'current': 0.0,
    });
    await box.put(_savingsGoalsKey, goals);
    await _syncToCloud();
  }

  Future<void> fundSavingsGoal(String id, double amount) async {
    final box = Hive.box('settings_box');
    final goals = getSavingsGoals();
    final idx = goals.indexWhere((g) => g['id'] == id);
    if (idx != -1) {
      goals[idx]['current'] =
          (goals[idx]['current'] as num).toDouble() + amount;
      await box.put(_savingsGoalsKey, goals);
    }
    await _syncToCloud();
  }

  Future<void> deleteSavingsGoal(String id) async {
    final box = Hive.box('settings_box');
    final goals = getSavingsGoals();
    goals.removeWhere((g) => g['id'] == id);
    await box.put(_savingsGoalsKey, goals);
    await _syncToCloud();
  }

  Map<String, double> getHistoricalBudgets() {
    final box = Hive.box('settings_box');
    final raw = box.get(_historicalBudgetsKey);
    if (raw is Map) {
      return raw.map((k, v) => MapEntry(k.toString(), (v as num).toDouble()));
    }
    return {};
  }

  Map<String, double> getHistoricalSavings() {
    final box = Hive.box('settings_box');
    final raw = box.get(_historicalSavingsKey);
    if (raw is Map) {
      return raw.map((k, v) => MapEntry(k.toString(), (v as num).toDouble()));
    }
    return {};
  }

  Future<void> setHistoricalBudget(
    String yearMonth,
    double budget, {
    double? savings,
  }) async {
    final box = Hive.box('settings_box');
    final budgets = getHistoricalBudgets();
    budgets[yearMonth] = budget;
    await box.put(_historicalBudgetsKey, budgets);

    if (savings != null) {
      final savingsMap = getHistoricalSavings();
      savingsMap[yearMonth] = savings;
      await box.put(_historicalSavingsKey, savingsMap);
    }
    await _syncToCloud();
  }

  Future<List<BudgetHistoryItem>> getBudgetHistory() async {
    final box = Hive.box('settings_box');
    final myCurrency = box.get('currencyCode', defaultValue: 'USD') as String;
    final userId = _supabase.auth.currentUser?.id;
    if (userId == null) return [];

    final membersData = await _supabase
        .from('household_members')
        .select('household_id')
        .eq('user_id', userId);
    final householdIds = (membersData as List)
        .map((e) => e['household_id'] as String)
        .toList();

    if (householdIds.isEmpty) return [];

    final hhData = await _supabase
        .from('households')
        .select('id, name, currency')
        .inFilter('id', householdIds);
    final hhCurrencies = <String, String>{};
    for (var hh in (hhData as List)) {
      final name = (hh['name'] as String? ?? '').trim();
      final isPersonal = name.toLowerCase() == 'personal';
      hhCurrencies[hh['id'] as String] = isPersonal
          ? myCurrency
          : ((hh['currency'] as String?) ?? 'USD');
    }

    final now = DateTime.now();
    final currentMonthStart = DateTime(now.year, now.month, 1);

    // Only query expenses strictly before the current month
    final expensesData = await _supabase
        .from('expenses')
        .select('amount, date, splits, paid_by, household_id, category')
        .inFilter('household_id', householdIds)
        .lt('date', currentMonthStart.toIso8601String());

    final Map<String, double> monthlySpent = {};

    for (final row in (expensesData as List)) {
      final hhId = row['household_id'] as String;
      final hhCurrency = hhCurrencies[hhId] ?? 'USD';
      final paidBy = row['paid_by'] as Map<String, dynamic>? ?? {};
      final splits = row['splits'] as Map<String, dynamic>? ?? {};
      final category = row['category'] as String? ?? 'Other';
      final dateStr = row['date'] as String;
      final date = DateTime.parse(dateStr);
      final key = '${date.year}-${date.month.toString().padLeft(2, '0')}';

      double myContribution = 0.0;
      if (category == 'Settlement') {
        if (paidBy.containsKey(userId)) {
          myContribution = (paidBy[userId] as num).toDouble();
        } else if (splits.containsKey(userId)) {
          myContribution = -((splits[userId] as num).toDouble());
        }
      } else {
        if (paidBy.containsKey(userId)) {
          myContribution = (paidBy[userId] as num).toDouble();
        }
      }

      if (myContribution != 0.0) {
        final convertedShare = CurrencyExchangeService.convert(
          myContribution,
          hhCurrency,
          myCurrency,
        );
        if (convertedShare > 0) {
          monthlySpent[key] = (monthlySpent[key] ?? 0.0) + convertedShare;
        }
      }
    }

    final historicalBudgets = getHistoricalBudgets();
    final historicalSavings = getHistoricalSavings();

    // Only include past months that have recorded expenses or an explicitly entered budget
    final Set<String> relevantMonths = {
      ...monthlySpent.keys.where((k) => (monthlySpent[k] ?? 0.0) > 0),
      ...historicalBudgets.keys.where((k) {
        try {
          final parts = k.split('-');
          final mDate = DateTime(int.parse(parts[0]), int.parse(parts[1]), 1);
          return mDate.isBefore(currentMonthStart);
        } catch (_) {
          return false;
        }
      }),
    };

    final List<BudgetHistoryItem> history = [];
    for (final key in relevantMonths) {
      try {
        final parts = key.split('-');
        final m = DateTime(int.parse(parts[0]), int.parse(parts[1]), 1);
        final spent = monthlySpent[key] ?? 0.0;
        final hasCustomBudget = historicalBudgets.containsKey(key);
        final budget = historicalBudgets[key] ?? 0.0;
        final savings = historicalSavings[key] ?? 0.0;

        history.add(
          BudgetHistoryItem(
            month: m,
            budget: budget,
            spent: spent,
            savings: savings,
            hasBudget: hasCustomBudget && budget > 0,
          ),
        );
      } catch (_) {}
    }

    // Sort newest first
    history.sort((a, b) => b.month.compareTo(a.month));

    return history;
  }

  Future<BudgetData> computeBudgetData(
    String householdId, {
    bool forceRefresh = false,
  }) async {
    if (!forceRefresh &&
        _lastOptimisticUpdate != null &&
        DateTime.now().difference(_lastOptimisticUpdate!) <
            const Duration(seconds: 5)) {
      if (_cache.containsKey(householdId)) return _cache[householdId]!;
    }
    final isOnline = NetworkInfoService.lastKnownOnline;
    if (!isOnline) {
      if (_cache.containsKey(householdId)) return _cache[householdId]!;
      final budget = getMonthlyBudget();
      final currentRollover = getCurrentRollover();
      return BudgetData(
        monthlyBudget: budget,
        spentThisMonth: 0.0,
        spentLastMonth: 0.0,
        rollover: currentRollover,
        unallocatedRollover: currentRollover,
        effectiveBudget: budget + currentRollover,
        remaining: budget + currentRollover,
        safeToSpendPerDay: 0.0,
        daysLeftInMonth: 30,
        spentByCategoryThisMonth: const {},
        fixedBillsTotal: 0.0,
        disposableBudget: budget + currentRollover,
      );
    }

    // Fire and forget sync to keep local data fresh over time, without blocking.
    // However, if we have NO local budget, await it so we don't flash the "Set Budget" screen to returning users on a fresh install.
    if (getMonthlyBudget() <= 0.0) {
      await _syncFromCloud().catchError((_) {});
    } else {
      _syncFromCloud().catchError((_) {});
    }

    // We will save to cache before returning

    final userId = _supabase.auth.currentUser?.id;
    if (userId == null) {
      throw Exception('User not logged in');
    }

    // Hydrate latest data from cloud before doing calculations

    final box = Hive.box('settings_box');
    final budget = getMonthlyBudget();
    double currentRollover = getCurrentRollover();
    String savedMonth = box.get('budget_month', defaultValue: '').toString();
    final userCurrency =
        (box.get('currencyCode', defaultValue: 'USD') as String?) ?? 'USD';

    final now = DateTime.now();
    final currentMonthStr =
        '${now.year}-${now.month.toString().padLeft(2, '0')}';

    // Month boundaries
    final thisMonthStart = DateTime(now.year, now.month, 1);
    final thisMonthEnd = DateTime(now.year, now.month + 1, 0, 23, 59, 59);
    final lastMonthStart = DateTime(now.year, now.month - 1, 1);
    final lastMonthEnd = DateTime(now.year, now.month, 0, 23, 59, 59);

    try {
      // 1. Fetch all households the user belongs to
      final membersData = await _supabase
          .from('household_members')
          .select('household_id, role, joined_at')
          .eq('user_id', userId);
      final householdIds = membersData
          .map((e) => e['household_id'] as String)
          .toList();
      final Map<String, DateTime?> hhJoinedAt = {};
      final Map<String, bool> hhIsAdmin = {};
      for (final m in membersData) {
        final hid = m['household_id'] as String?;
        final j = m['joined_at'];
        final r = (m['role'] as String? ?? '').toLowerCase();
        if (hid != null) {
          if (r == 'admin') hhIsAdmin[hid] = true;
          if (j != null) {
            hhJoinedAt[hid] = DateTime.tryParse(j.toString());
          }
        }
      }

    // 2-5. Fetch dependent data in parallel
    final results = await Future.wait([
      _supabase
          .from('households')
          .select('id, name, currency, created_by')
          .inFilter('id', householdIds),
      _supabase
          .from('expenses')
          .select(
            'amount, category, title, splits, paid_by, household_id, split_type, is_settled, created_at',
          )
          .inFilter('household_id', householdIds)
          .gte('date', thisMonthStart.toIso8601String())
          .lte('date', thisMonthEnd.toIso8601String()),
      _supabase
          .from('expenses')
          .select('splits, paid_by, household_id, split_type, created_at')
          .inFilter('household_id', householdIds)
          .eq('is_settled', false),
      _supabase
          .from('expenses')
          .select('amount, category, title, splits, paid_by, household_id, split_type, is_settled, created_at')
          .inFilter('household_id', householdIds)
          .gte('date', lastMonthStart.toIso8601String())
          .lte('date', lastMonthEnd.toIso8601String()),
      _supabase
          .from('settlements')
          .select('id, household_id, paid_by, paid_to, amount, status, created_at, updated_at')
          .inFilter('household_id', householdIds)
          .eq('status', 'completed')
          .catchError((_) => <dynamic>[]),
    ]);

    final hhData = results[0] as List<dynamic>;
    final thisMonthData = results[1] as List<dynamic>;
    final unsettledData = results[2] as List<dynamic>;
    final lastMonthData = results[3] as List<dynamic>;
    final settlementsData = results.length > 4 ? results[4] as List<dynamic> : <dynamic>[];

    final Map<String, List<Map<String, dynamic>>> settlementsByHh = {};
    for (final s in settlementsData) {
      if (s is Map) {
        final hid = s['household_id']?.toString();
        if (hid != null) {
          settlementsByHh.putIfAbsent(hid, () => []).add(Map<String, dynamic>.from(s));
        }
      }
    }

    List<Map<String, dynamic>> getSettlementsForHh(String hhId) {
      if (settlementsByHh.containsKey(hhId) && settlementsByHh[hhId]!.isNotEmpty) {
        return settlementsByHh[hhId]!;
      }
      try {
        final slSettlements = sl<SettlementService>().getCachedCompletedSettlements(hhId);
        if (slSettlements.isNotEmpty) return slSettlements;
      } catch (_) {}
      try {
        if (Hive.isBoxOpen('settings_box')) {
          final raw = Hive.box<dynamic>('settings_box').get('cached_settlements_$hhId');
          if (raw is List) {
            return raw.map((e) => Map<String, dynamic>.from(e as Map)).toList();
          }
        }
      } catch (_) {}
      return [];
    }

    double computeContribution(Map<String, dynamic> row) {
      final rawCategory = row['category'] as String? ?? 'Other';
      final title = row['title'] as String? ?? '';
      if (rawCategory.trim().toLowerCase() == 'settlement' ||
          title.trim().toLowerCase() == 'payment') {
        return 0.0;
      }

      final hhId = row['household_id'] as String? ?? '';
      final bool isSettled = row['is_settled'] == true;
      final paidBy = row['paid_by'] as Map<String, dynamic>? ?? {};
      final splits = row['splits'] as Map<String, dynamic>? ?? {};
      final myShare = (splits[userId] as num?)?.toDouble() ?? 0.0;
      final myPaid = (paidBy[userId] as num?)?.toDouble() ?? 0.0;
      final createdAtStr = row['created_at']?.toString();
      final createdAt = createdAtStr != null ? DateTime.tryParse(createdAtStr)?.toUtc() : null;
      final settlements = getSettlementsForHh(hhId);

      if (isSettled) {
        return myShare > 0 ? myShare : myPaid;
      } else if (paidBy.containsKey(userId)) {
        double reimbursements = 0.0;
        for (final s in settlements) {
          final status = s['status']?.toString();
          if (status != null && status != 'completed') continue;
          final paidTo = s['paid_to']?.toString();
          final sPaidBy = s['paid_by']?.toString();
          if (paidTo != userId) continue;

          if (sPaidBy != null && splits.containsKey(sPaidBy)) {
            final dateStr = s['updated_at'] ?? s['created_at'];
            final sDate = dateStr != null ? DateTime.tryParse(dateStr.toString())?.toUtc() : null;
            if (sDate != null && createdAt != null && sDate.isBefore(createdAt.subtract(const Duration(seconds: 5)))) {
              continue;
            }
            final sAmount = (s['amount'] as num?)?.toDouble() ?? 0.0;
            final friendShare = (splits[sPaidBy] as num?)?.toDouble() ?? 0.0;
            reimbursements += sAmount < friendShare ? sAmount : friendShare;
          }
        }
        if (reimbursements > 0 && myPaid > myShare && myShare > 0) {
          return (myPaid - reimbursements).clamp(myShare, myPaid);
        }
        return myPaid;
      } else if (splits.containsKey(userId)) {
        double mySettled = 0.0;
        for (final s in settlements) {
          final status = s['status']?.toString();
          if (status != null && status != 'completed') continue;
          if (s['paid_by'] != userId) continue;
          final dateStr = s['updated_at'] ?? s['created_at'];
          final sDate = dateStr != null ? DateTime.tryParse(dateStr.toString())?.toUtc() : null;
          if (sDate != null && createdAt != null && sDate.isBefore(createdAt.subtract(const Duration(seconds: 5)))) {
            continue;
          }
          mySettled += (s['amount'] as num?)?.toDouble() ?? 0.0;
        }
        return mySettled.clamp(0.0, myShare);
      }
      return 0.0;
    }

    final hhCurrencies = <String, String>{};
    final hhIsPersonal = <String, bool>{};
    for (var hh in hhData) {
      final id = hh['id'] as String;
      final name = (hh['name'] as String? ?? '').trim();
      final isPersonal = name.toLowerCase() == 'personal';
      final createdBy = (hh['created_by'] as String? ?? '').trim();
      if (createdBy == userId) hhIsAdmin[id] = true;
      hhIsPersonal[id] = isPersonal;
      hhCurrencies[id] = isPersonal
          ? userCurrency
          : ((hh['currency'] as String?) ?? 'USD');
    }

    final myCurrency = userCurrency;

    double spentThisMonth = 0;
    double pendingReceivables = 0;
    double pendingPayables = 0;
    final Map<String, double> spentByCategory = {};

    for (final row in thisMonthData) {
      final hhId = row['household_id'] as String;
      final isPersonal = hhIsPersonal[hhId] ?? false;
      final isCreatorOrAdmin = hhIsAdmin[hhId] ?? false;
      final joinedAt = hhJoinedAt[hhId];
      final createdAtStr = row['created_at']?.toString();
      final paidBy = row['paid_by'] as Map<String, dynamic>? ?? {};
      final bool iPaid = paidBy.containsKey(userId);
      if (!isPersonal && !isCreatorOrAdmin && !iPaid && joinedAt != null && createdAtStr != null) {
        final createdAt = DateTime.tryParse(createdAtStr);
        if (createdAt != null && createdAt.isBefore(joinedAt.subtract(const Duration(minutes: 5)))) {
          continue;
        }
      }
      final hhCurrency = hhCurrencies[hhId] ?? 'USD';

      final rawCategory = row['category'] as String? ?? 'Other';
      final category = ExpenseCategoryExtension.normalize(rawCategory);

      final myContribution = computeContribution(Map<String, dynamic>.from(row as Map));

      if (myContribution != 0.0) {
        final convertedShare = CurrencyExchangeService.convert(
          myContribution,
          hhCurrency,
          myCurrency,
        );
        spentThisMonth += convertedShare;

        if (convertedShare > 0 &&
            category.toLowerCase() != 'settlement' &&
            rawCategory.toLowerCase() != 'settlement') {
          spentByCategory[category] =
              (spentByCategory[category] ?? 0) + convertedShare;
          if (rawCategory != category) {
            spentByCategory[rawCategory] =
                (spentByCategory[rawCategory] ?? 0) + convertedShare;
          }
        }
      }
    }

    spentByCategory.remove('Settlement');
    spentByCategory.remove('settlement');
    spentByCategory.remove('Payment');
    spentByCategory.remove('payment');

    if (spentThisMonth < 0) spentThisMonth = 0;

    // Fetch ALL unsettled expenses (across all time) to calculate true pending debts

    // Calculate net balance per household to accurately reflect debts
    final Map<String, double> netBalancesPerHousehold = {};
    for (final row in unsettledData) {
      final hhId = row['household_id'] as String;
      final isPersonal = hhIsPersonal[hhId] ?? false;
      final isCreatorOrAdmin = hhIsAdmin[hhId] ?? false;
      final joinedAt = hhJoinedAt[hhId];
      final createdAtStr = row['created_at']?.toString();
      final paidBy = row['paid_by'] as Map<String, dynamic>? ?? {};
      final bool iPaid = paidBy.containsKey(userId);
      if (!isPersonal && !isCreatorOrAdmin && !iPaid && joinedAt != null && createdAtStr != null) {
        final createdAt = DateTime.tryParse(createdAtStr);
        if (createdAt != null && createdAt.isBefore(joinedAt.subtract(const Duration(minutes: 5)))) {
          continue;
        }
      }
      final splits = row['splits'] as Map<String, dynamic>? ?? {};
      final splitType = row['split_type'] as String? ?? 'none';

      double iPaidAmt = (paidBy[userId] as num?)?.toDouble() ?? 0.0;
      double myShare = (splitType == 'none' || splits.isEmpty)
          ? iPaidAmt
          : ((splits[userId] as num?)?.toDouble() ?? 0.0);

      double difference = iPaidAmt - myShare;
      netBalancesPerHousehold[hhId] =
          (netBalancesPerHousehold[hhId] ?? 0.0) + difference;
    }

    pendingReceivables = 0.0;
    pendingPayables = 0.0;
    for (final hhId in netBalancesPerHousehold.keys) {
      final hhCurrency = hhCurrencies[hhId] ?? 'USD';
      final balance = netBalancesPerHousehold[hhId]!;

      if (balance > 0) {
        pendingReceivables += CurrencyExchangeService.convert(
          balance,
          hhCurrency,
          myCurrency,
        );
      } else if (balance < 0) {
        pendingPayables += CurrencyExchangeService.convert(
          balance.abs(),
          hhCurrency,
          myCurrency,
        );
      }
    }

    // Fetch last month's expenses

    double spentLastMonth = 0;
    for (final row in lastMonthData) {
      final hhId = row['household_id'] as String;
      final isPersonal = hhIsPersonal[hhId] ?? false;
      final isCreatorOrAdmin = hhIsAdmin[hhId] ?? false;
      final joinedAt = hhJoinedAt[hhId];
      final createdAtStr = row['created_at']?.toString();
      final paidBy = row['paid_by'] as Map<String, dynamic>? ?? {};
      final bool iPaid = paidBy.containsKey(userId);
      if (!isPersonal && !isCreatorOrAdmin && !iPaid && joinedAt != null && createdAtStr != null) {
        final createdAt = DateTime.tryParse(createdAtStr);
        if (createdAt != null && createdAt.isBefore(joinedAt.subtract(const Duration(minutes: 5)))) {
          continue;
        }
      }
      final hhCurrency = hhCurrencies[hhId] ?? 'USD';

      final myShare = computeContribution(Map<String, dynamic>.from(row as Map));

      if (myShare != 0.0) {
        spentLastMonth += CurrencyExchangeService.convert(
          myShare,
          hhCurrency,
          myCurrency,
        );
      }
    }

    // Calculate fixed bills FIRST
    final fixedBills = getFixedBills();
    double fixedBillsTotal = 0;
    for (var b in fixedBills) {
      fixedBillsTotal += (b['amount'] as num).toDouble();
    }

    // Auto-rollover logic
    if (savedMonth.isNotEmpty && savedMonth != currentMonthStr && budget > 0) {
      double totalSpentLastMonth = spentLastMonth + fixedBillsTotal;
      double newlySaved = (budget + currentRollover) - totalSpentLastMonth;
      currentRollover = newlySaved;
      await box.put(_rolloverKey, currentRollover);
      await box.put('budget_month', currentMonthStr);
      await _syncToCloud();
    } else if (savedMonth.isEmpty && budget > 0) {
      await box.put('budget_month', currentMonthStr);
      await _syncToCloud();
    }

    final double effectiveBudget = budget;
    final double disposableBudget = effectiveBudget - fixedBillsTotal;
    final double remaining = disposableBudget - spentThisMonth;

    final lastDay = DateTime(now.year, now.month + 1, 0).day;
    final daysLeft = lastDay - now.day + 1;
    final double safeToSpendPerDay = daysLeft > 0 && remaining > 0
        ? remaining / daysLeft
        : 0;

    final goals = getSavingsGoals();
    double allocatedTotal = 0;
    for (var g in goals) {
      allocatedTotal += (g['current'] as num).toDouble();
    }
    double unallocatedRollover = currentRollover - allocatedTotal;

    final result = BudgetData(
      monthlyBudget: budget,

      spentThisMonth: spentThisMonth,
      spentLastMonth: spentLastMonth,
      rollover: currentRollover,
      unallocatedRollover: unallocatedRollover,
      effectiveBudget: effectiveBudget,
      remaining: remaining,
      safeToSpendPerDay: safeToSpendPerDay,
      daysLeftInMonth: daysLeft,
      spentByCategoryThisMonth: spentByCategory,
      fixedBillsTotal: fixedBillsTotal,
      disposableBudget: disposableBudget,
      pendingReceivables: pendingReceivables,
      pendingPayables: pendingPayables,
    );
      _cache[householdId] = result;
      try {
        if (Hive.isBoxOpen('settings_box')) {
          Hive.box<dynamic>('settings_box').put('cached_budget_data_$householdId', result.toJson());
        }
      } catch (_) {}
      return result;
    } catch (_) {
      if (_cache.containsKey(householdId)) {
        return _cache[householdId]!;
      }
      final lastDay = DateTime(now.year, now.month + 1, 0).day;
      final daysLeft = lastDay - now.day + 1;
      final effectiveBudget = budget + currentRollover;
      return BudgetData(
        monthlyBudget: budget,
        spentThisMonth: 0.0,
        spentLastMonth: 0.0,
        rollover: currentRollover,
        unallocatedRollover: currentRollover,
        effectiveBudget: effectiveBudget,
        remaining: effectiveBudget,
        safeToSpendPerDay: daysLeft > 0 ? effectiveBudget / daysLeft : 0.0,
        daysLeftInMonth: daysLeft,
        spentByCategoryThisMonth: const {},
        fixedBillsTotal: 0.0,
        disposableBudget: effectiveBudget,
      );
    }
  }

  Future<void> _syncToCloud() async {
    final userId = _supabase.auth.currentUser?.id;
    if (userId == null) return;

    final box = Hive.box('settings_box');
    final budget = getMonthlyBudget();
    final rollover = getCurrentRollover();
    final fixedBills = getFixedBills();
    final categoryBudgets = getCategoryBudgets();
    final savingsGoals = getSavingsGoals();
    final budgetMonth = box.get('budget_month', defaultValue: '').toString();

    try {
      await _supabase.from('user_budgets').upsert({
        'user_id': userId,
        'monthly_budget': budget,
        'previous_rollover': rollover,
        'fixed_bills': fixedBills,
        'category_budgets': categoryBudgets,
        'savings_goals': savingsGoals,
        'budget_month': budgetMonth,
        'updated_at': DateTime.now().toIso8601String(),
      });
    } catch (e) {
      // ignore silently to not block
    }
  }

  Future<void> _syncFromCloud() async {
    final userId = _supabase.auth.currentUser?.id;
    if (userId == null) return;

    try {
      final data = await _supabase
          .from('user_budgets')
          .select()
          .eq('user_id', userId)
          .maybeSingle();
      if (data != null) {
        final box = Hive.box('settings_box');
        if (data['monthly_budget'] != null)
          await box.put(_budgetKey, (data['monthly_budget'] as num).toDouble());
        if (data['previous_rollover'] != null)
          await box.put(
            _rolloverKey,
            (data['previous_rollover'] as num).toDouble(),
          );

        if (data['fixed_bills'] != null) {
          final List<dynamic> bills = data['fixed_bills'] as List<dynamic>;
          await box.put(
            _fixedBillsKey,
            bills.map((e) => Map<dynamic, dynamic>.from(e as Map)).toList(),
          );
        }

        if (data['category_budgets'] != null) {
          final Map<String, dynamic> cats =
              data['category_budgets'] as Map<String, dynamic>;
          await box.put(_categoryBudgetsKey, cats);
        }

        if (data['savings_goals'] != null) {
          final List<dynamic> goals = data['savings_goals'] as List<dynamic>;
          await box.put(
            _savingsGoalsKey,
            goals.map((e) => Map<dynamic, dynamic>.from(e as Map)).toList(),
          );
        }

        if (data['budget_month'] != null)
          await box.put('budget_month', data['budget_month']);
      }
    } catch (e) {
      // ignore silently
    }
  }
}
