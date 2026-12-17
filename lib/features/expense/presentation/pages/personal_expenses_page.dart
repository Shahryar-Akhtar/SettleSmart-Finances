import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:homehq/features/auth/presentation/bloc/auth_bloc.dart';
import 'package:homehq/features/expense/domain/utils/expense_cache_manager.dart';
import 'package:homehq/features/expense/domain/entities/expense.dart';
import 'package:homehq/features/expense/domain/utils/expense_sort_comparator.dart';
import 'package:homehq/features/expense/data/models/expense_model.dart';
import 'package:homehq/core/utils/currency_extension.dart';
import 'package:intl/intl.dart';
import 'package:homehq/core/services/currency_exchange_service.dart';
import 'package:homehq/features/settings/presentation/bloc/settings_bloc.dart';
import 'package:homehq/features/household/presentation/bloc/household_bloc.dart';
import 'package:homehq/features/household/domain/entities/household.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:homehq/core/theme/app_colors.dart';
import 'package:homehq/core/services/network_info_service.dart';
import 'package:homehq/features/expense/data/datasources/expense_local_data_source.dart';
import 'package:homehq/features/expense/presentation/widgets/expense_filter_sheet.dart';
import 'package:homehq/core/di/injection.dart';
import 'package:homehq/core/services/settlement_service.dart';
import 'package:homehq/core/constants/category_constants.dart';
import 'package:homehq/core/services/receipt_scanner_service.dart';
import 'package:homehq/features/expense/presentation/widgets/category_picker.dart';
import 'package:homehq/features/expense/domain/usecases/update_expense.dart';
import 'package:homehq/core/events/app_events.dart';

class PersonalExpensesPage extends StatefulWidget {
  final DateTime? startDate;
  final DateTime? endDate;
  final String? initialCategory;
  final String? initialSpaceId;
  const PersonalExpensesPage({
    super.key,
    this.startDate,
    this.endDate,
    this.initialCategory,
    this.initialSpaceId,
  });

  static ({double? amount, String? currency}) resolveOriginalPayment(Expense expense) =>
      _PersonalExpensesPageState._resolveOriginalPayment(expense);

  @override
  State<PersonalExpensesPage> createState() => _PersonalExpensesPageState();
}

class _PersonalExpensesPageState extends State<PersonalExpensesPage> {
  late DateTime _focusedMonth;
  DateTimeRange? _selectedDateRange;
  List<_PersonalExpenseItem>? _expenses;
  List<_PersonalExpenseItem> _filteredExpenses = [];
  List<String> _distinctCategories = [];
  Map<String, int> _categoryCounts = {};
  double _totalPersonalSpending = 0.0;
  double _avgPersonalExpense = 0.0;
  String _topCategorySummary = 'None';
  String? _selectedCategory;
  String? _selectedSpaceId;
  String _searchQuery = '';
  bool _isSearchActive = false;
  final TextEditingController _searchController = TextEditingController();
  final List<ExpenseModel> _allCachedExpenses = [];
  StreamSubscription<ExpenseDeletedEvent>? _expenseDeletedSub;
  StreamSubscription<ExpensesSyncedEvent>? _expensesSyncedSub;

  String get _selectedSpaceName {
    if (_selectedSpaceId == null || _selectedSpaceId == 'All' || _selectedSpaceId!.isEmpty) {
      return 'All Spaces';
    }
    try {
      final hState = context.read<HouseholdBloc>().state;
      if (hState is HouseholdsLoaded) {
        for (final h in hState.households) {
          if (h.id == _selectedSpaceId) return h.name;
        }
      }
    } catch (_) {}
    return 'Space';
  }

  @override
  void initState() {
    super.initState();
    final initial = widget.startDate ?? DateTime.now();
    _focusedMonth = DateTime(initial.year, initial.month, 1);
    if (widget.initialCategory != null && widget.initialCategory!.isNotEmpty) {
      _selectedCategory = widget.initialCategory;
    }
    if (widget.initialSpaceId != null && widget.initialSpaceId!.isNotEmpty) {
      _selectedSpaceId = widget.initialSpaceId;
    }
    _expenseDeletedSub = AppEventBus.on<ExpenseDeletedEvent>().listen((event) {
      if (mounted) {
        ExpenseCacheManager.removeExpense(event.expenseId, event.householdId);
        _allCachedExpenses.removeWhere((e) => e.id == event.expenseId);
        setState(() {
          _computeMonthDataFromCache();
        });
      }
    });
    _expensesSyncedSub = AppEventBus.on<ExpensesSyncedEvent>().listen((_) {
      if (mounted) {
        _loadLocalHiveExpenses();
        _loadAllPersonalExpenses(isSilent: true);
      }
    });
    _loadLocalHiveExpenses();
    _loadAllPersonalExpenses(isSilent: true);
  }

  void _previousMonth() {
    HapticFeedback.selectionClick();
    setState(() {
      _focusedMonth = DateTime(_focusedMonth.year, _focusedMonth.month - 1, 1);
      _selectedDateRange = null;
      _computeMonthDataFromCache();
    });
    _loadAllPersonalExpenses(isSilent: true);
  }

  void _nextMonth() {
    HapticFeedback.selectionClick();
    setState(() {
      _focusedMonth = DateTime(_focusedMonth.year, _focusedMonth.month + 1, 1);
      _selectedDateRange = null;
      _computeMonthDataFromCache();
    });
    _loadAllPersonalExpenses(isSilent: true);
  }

  @override
  void dispose() {
    _expenseDeletedSub?.cancel();
    _expensesSyncedSub?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  void _updateFilteredExpenses() {
    if (_expenses == null) {
      _filteredExpenses = [];
      return;
    }
    final query = _searchQuery.toLowerCase();
    final filterCat = (_selectedCategory != null && _selectedCategory != 'All')
        ? _selectedCategory
        : null;
    final filterSpace = (_selectedSpaceId != null &&
            _selectedSpaceId != 'All' &&
            _selectedSpaceId!.isNotEmpty)
        ? _selectedSpaceId
        : null;

    _filteredExpenses = _expenses!.where((item) {
      // 0. Space Filter
      if (filterSpace != null && item.expense.householdId != filterSpace) {
        return false;
      }
      // 1. Category Filter
      if (filterCat != null && item.normalizedCategory != filterCat) {
        return false;
      }
      // 2. Date Range Filter
      if (_selectedDateRange != null) {
        final expDate = DateTime(item.expense.date.year, item.expense.date.month, item.expense.date.day);
        final start = DateTime(_selectedDateRange!.start.year, _selectedDateRange!.start.month, _selectedDateRange!.start.day);
        final end = DateTime(_selectedDateRange!.end.year, _selectedDateRange!.end.month, _selectedDateRange!.end.day);
        if (expDate.isBefore(start) || expDate.isAfter(end)) {
          return false;
        }
      }
      // 3. Search Query Filter
      if (query.isNotEmpty) {
        final matchesTitle = item.expense.title.toLowerCase().contains(query);
        final matchesHh = item.householdName.toLowerCase().contains(query);
        final matchesCat = item.normalizedCategory.toLowerCase().contains(query);
        final matchesAmount = item.expense.amount.toString().contains(query) ||
            item.personalAmount.toStringAsFixed(2).contains(query) ||
            item.originalAmount.toStringAsFixed(2).contains(query);
        final matchesNotes = (item.expense.notes ?? '').toLowerCase().contains(query);
        if (!matchesTitle && !matchesHh && !matchesCat && !matchesAmount && !matchesNotes) return false;
      }
      return true;
    }).toList();
  }

  static ({double? amount, String? currency}) _resolveOriginalPayment(Expense expense) {
    return OriginalPaymentResolver.resolve(expense);
  }

  void _loadLocalHiveExpenses() {
    try {
      final hState = context.read<HouseholdBloc>().state;
      final Set<String> validHouseholdIds = hState is HouseholdsLoaded
          ? hState.households.map((h) => h.id).toSet()
          : <String>{};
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
        _computeMonthDataFromCache();
      }
    } catch (_) {}
  }

  void _computeMonthDataFromCache() {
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
      if (userId == null) return;

      final hState = context.read<HouseholdBloc>().state;
      if (hState is! HouseholdsLoaded) return;
      final households = hState.households;
      if (households.isEmpty) {
        _expenses = [];
        _filteredExpenses = [];
        return;
      }

      final householdNames = {for (var h in households) h.id: h.name};
      final householdJoinedAt = {for (var h in households) h.id: h.joinedAt};
      final myCurrency = context.read<SettingsBloc>().state.currencyCode;
      final householdCurrencies = {
        for (var h in households)
          h.id: (h.isPersonal || h.name.toLowerCase() == 'personal') ? myCurrency : h.currency
      };

      final startOfMonth = DateTime(_focusedMonth.year, _focusedMonth.month, 1);
      final endOfMonth = DateTime(_focusedMonth.year, _focusedMonth.month + 1, 0, 23, 59, 59, 999);

      final monthExpenses = _allCachedExpenses.where((e) {
        if (_selectedDateRange != null) {
          final expDate = DateTime(e.date.year, e.date.month, e.date.day);
          final start = DateTime(_selectedDateRange!.start.year, _selectedDateRange!.start.month, _selectedDateRange!.start.day);
          final end = DateTime(_selectedDateRange!.end.year, _selectedDateRange!.end.month, _selectedDateRange!.end.day);
          return !expDate.isBefore(start) && !expDate.isAfter(end);
        }
        return (e.date.isAfter(startOfMonth) || e.date.isAtSameMomentAs(startOfMonth)) &&
            (e.date.isBefore(endOfMonth) || e.date.isAtSameMomentAs(endOfMonth));
      }).toList();

      monthExpenses.sort(expenseSortComparator);

      final List<_PersonalExpenseItem> items = [];
      double totalSpent = 0.0;
      final Map<String, double> catSpendingMap = {};
      final Map<String, int> catCounts = {};
      final Set<String> distinctSet = {};

      for (final expense in monthExpenses) {
        // Guard against orphan expenses from left or deleted spaces
        if (!householdNames.containsKey(expense.householdId)) {
          continue;
        }

        // When a user rejoins a space, that space starts fresh/empty for them.
        // Expenses created prior to the user joining this space belong to past sessions (or other members)
        // and their resaved copies remain in Personal space without duplicating.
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
          // Settled expense: all dues have been paid back! The user's actual spending is their own split share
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

        if (personalAmount > 0) {
          final hhCurrency = householdCurrencies[expense.householdId] ?? 'USD';
          final resolvedOrig = _resolveOriginalPayment(expense);

          bool isConverted = false;
          double convertedAmount = personalAmount;
          double origAmount = personalAmount;
          String origCurrency = hhCurrency;

          if (resolvedOrig.amount != null &&
              resolvedOrig.currency != null &&
              resolvedOrig.currency!.toUpperCase() != myCurrency.toUpperCase()) {
            isConverted = true;
            origCurrency = resolvedOrig.currency!;
            if (expense.amount > 0 && personalAmount < expense.amount) {
              final ratio = personalAmount / expense.amount;
              origAmount = resolvedOrig.amount! * ratio;
            } else {
              origAmount = resolvedOrig.amount!;
            }

            if (hhCurrency.toUpperCase() != myCurrency.toUpperCase()) {
              convertedAmount = CurrencyExchangeService.convert(personalAmount, hhCurrency, myCurrency);
            } else {
              convertedAmount = personalAmount;
            }
          } else if (hhCurrency.toUpperCase() != myCurrency.toUpperCase()) {
            isConverted = true;
            convertedAmount = CurrencyExchangeService.convert(personalAmount, hhCurrency, myCurrency);
            origAmount = personalAmount;
            origCurrency = hhCurrency;
          } else {
            isConverted = false;
            convertedAmount = personalAmount;
            origAmount = personalAmount;
            origCurrency = myCurrency;
          }

          final normCat = ExpenseCategoryExtension.normalize(expense.category);

          final item = _PersonalExpenseItem(
            expense: expense,
            personalAmount: convertedAmount,
            householdName: householdNames[expense.householdId] ?? 'Unknown',
            householdCurrency: hhCurrency,
            normalizedCategory: normCat,
            categoryColor: AppColors.getCategoryColor(normCat),
            categoryIcon: AppColors.getCategoryIcon(normCat),
            formattedDate: DateFormat('MMM d').format(expense.date),
            isSplit: expense.splits.isNotEmpty && !expense.isPersonal,
            originalAmount: origAmount,
            originalCurrency: origCurrency,
            isConverted: isConverted,
          );

          items.add(item);
          totalSpent += convertedAmount;
          catSpendingMap[normCat] = (catSpendingMap[normCat] ?? 0.0) + convertedAmount;
          catCounts[normCat] = (catCounts[normCat] ?? 0) + 1;
          distinctSet.add(normCat);
        }
      }

      String topCatSummary = 'None';
      if (catSpendingMap.isNotEmpty && totalSpent > 0) {
        var topCat = catSpendingMap.keys.first;
        var topVal = catSpendingMap[topCat]!;
        for (final entry in catSpendingMap.entries) {
          if (entry.value > topVal) {
            topCat = entry.key;
            topVal = entry.value;
          }
        }
        final percent = ((topVal / totalSpent) * 100).round();
        topCatSummary = '$topCat ($percent%)';
      }

      final distinctList = distinctSet.toList()..sort();
      final avgExpense = items.isNotEmpty ? (totalSpent / items.length) : 0.0;

      _expenses = items;
      _totalPersonalSpending = totalSpent;
      _avgPersonalExpense = avgExpense;
      _topCategorySummary = topCatSummary;
      _distinctCategories = distinctList;
      _categoryCounts = catCounts;
      _updateFilteredExpenses();
    } catch (_) {}
  }

  Future<void> _loadAllPersonalExpenses({bool isSilent = true}) async {
    try {
      final supabase = Supabase.instance.client;
      final userId = supabase.auth.currentUser?.id;
      if (userId == null) {
        return;
      }

      final hState = context.read<HouseholdBloc>().state;
      if (hState is! HouseholdsLoaded) {
        return;
      }

      final households = hState.households;
      if (households.isEmpty) {
        if (mounted) {
          setState(() {
            _expenses = [];
            _filteredExpenses = [];
          });
        }
        return;
      }

      final householdIds = households.map((h) => h.id).toList();
      final startOfMonth = DateTime(_focusedMonth.year, _focusedMonth.month, 1);
      final endOfMonth = DateTime(_focusedMonth.year, _focusedMonth.month + 1, 0, 23, 59, 59, 999);

      final isOnline = NetworkInfoService.lastKnownOnline;
      List<ExpenseModel> rawExpenses = [];

      if (!isOnline) {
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
      } else {
        try {
          final query = supabase
              .from('expenses')
              .select()
              .inFilter('household_id', householdIds)
              .gte('date', startOfMonth.toIso8601String())
              .lte('date', endOfMonth.toIso8601String());

          final data = await query
              .order('date', ascending: false)
              .timeout(const Duration(seconds: 5));
          rawExpenses = (data as List).map((row) => ExpenseModel.fromSupabase(row as Map<String, dynamic>)).toList();
        } catch (_) {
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
        }
      }

      ExpenseCacheManager.syncMonthExpenses(householdIds, startOfMonth, endOfMonth, rawExpenses);
      _allCachedExpenses.removeWhere((e) =>
          householdIds.contains(e.householdId) &&
          !e.date.isBefore(startOfMonth) &&
          !e.date.isAfter(endOfMonth));
      _allCachedExpenses.addAll(rawExpenses);

      if (mounted) {
        setState(() {
          _computeMonthDataFromCache();
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _expenses ??= [];
        });
      }
    }
  }

  void _showDateRangeSheet() {
    HapticFeedback.selectionClick();
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) => ExpenseFilterSheet(
        initialStartDate: _selectedDateRange?.start,
        initialEndDate: _selectedDateRange?.end,
        onApply: (start, end) {
          if (start == null || end == null) {
            setState(() {
              _selectedDateRange = null;
              _computeMonthDataFromCache();
            });
          } else {
            final picked = DateTimeRange(start: start, end: end);
            if (picked.start.year != _focusedMonth.year || picked.start.month != _focusedMonth.month) {
              setState(() {
                _focusedMonth = DateTime(picked.start.year, picked.start.month, 1);
                _selectedDateRange = picked;
                _computeMonthDataFromCache();
              });
              _loadAllPersonalExpenses(isSilent: true);
            } else {
              setState(() {
                _selectedDateRange = picked;
                _computeMonthDataFromCache();
              });
            }
          }
        },
      ),
    );
  }

  void _clearDateRange() {
    HapticFeedback.selectionClick();
    setState(() {
      _selectedDateRange = null;
      _computeMonthDataFromCache();
    });
  }

  Future<void> _updateExpenseCategory(_PersonalExpenseItem item, String newCategory) async {
    final updatedModel = item.expense.copyWith(
      category: newCategory,
      updatedAt: DateTime.now(),
    );

    try {
      final updateExpense = sl<UpdateExpense>();
      final result = await updateExpense(updatedModel);
      result.fold(
        (failure) {
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(content: Text('Failed to update category: ${failure.message}')),
            );
          }
        },
        (_) {
          item.expense = updatedModel;
          item.normalizedCategory = ExpenseCategoryExtension.normalize(newCategory);
          item.categoryColor = AppColors.getCategoryColor(item.normalizedCategory);
          item.categoryIcon = AppColors.getCategoryIcon(item.normalizedCategory);

          final idx = _allCachedExpenses.indexWhere((e) => e.id == updatedModel.id);
          if (idx != -1) {
            _allCachedExpenses[idx] = updatedModel;
          }
          ExpenseCacheManager.saveExpenses([updatedModel]);

          _computeMonthDataFromCache();
          if (mounted) {
            setState(() {});
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Row(
                  children: [
                    const Icon(Icons.check_circle_outline_rounded, color: Colors.white, size: 20),
                    const SizedBox(width: 8),
                    Text('Category changed to $newCategory'),
                  ],
                ),
                backgroundColor: const Color(0xFF047857),
                behavior: SnackBarBehavior.floating,
                duration: const Duration(seconds: 2),
              ),
            );
          }

          AppEventBus.emit(ExpenseCreatedEvent(
            householdId: updatedModel.householdId,
            amount: updatedModel.amount,
            category: updatedModel.category,
            expense: updatedModel,
          ));
          AppEventBus.emit(const ExpensesSyncedEvent());
        },
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error updating category: $e')),
        );
      }
    }
  }

  void _showExpenseDetailsSheet(BuildContext context, _PersonalExpenseItem item, NumberFormat formatter) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    String currentCat = ExpenseCategoryExtension.normalize(item.expense.category);
    Color currentCatColor = AppColors.getCategoryColor(currentCat);
    IconData currentCatIcon = AppColors.getCategoryIcon(currentCat);
    final isSplit = item.expense.splits.isNotEmpty && !item.expense.isPersonal;

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) {
        return StatefulBuilder(
          builder: (sheetContext, setSheetState) {
            void onPickCategory() {
              CategoryPicker.show(
                sheetContext,
                selectedCategory: currentCat,
                onSelected: (newCat) async {
                  final norm = ExpenseCategoryExtension.normalize(newCat);
                  setSheetState(() {
                    currentCat = norm;
                    currentCatColor = AppColors.getCategoryColor(norm);
                    currentCatIcon = AppColors.getCategoryIcon(norm);
                  });
                  await _updateExpenseCategory(item, newCat);
                },
              );
            }

            return Material(
              color: isDark ? const Color(0xFF161F28) : Colors.white,
              borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
              clipBehavior: Clip.antiAlias,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(24, 12, 24, 32),
                child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Center(
                    child: Container(
                      width: 40,
                      height: 4,
                      decoration: BoxDecoration(
                        color: (isDark ? Colors.white : Colors.black).withValues(alpha: 0.2),
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                  const SizedBox(height: 20),
                  Row(
                    children: [
                      Container(
                        width: 52,
                        height: 52,
                        decoration: BoxDecoration(
                          color: currentCatColor.withValues(alpha: isDark ? 0.2 : 0.14),
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: currentCatColor.withValues(alpha: 0.35), width: 1.2),
                        ),
                        child: Icon(currentCatIcon, color: currentCatColor, size: 28),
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
                                    item.expense.title,
                                    style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 20),
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                                if (item.expense.isPendingSync) ...[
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
                            const SizedBox(height: 6),
                            Row(
                              children: [
                                InkWell(
                                  onTap: onPickCategory,
                                  borderRadius: BorderRadius.circular(8),
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                    decoration: BoxDecoration(
                                      color: currentCatColor.withValues(alpha: 0.14),
                                      borderRadius: BorderRadius.circular(8),
                                      border: Border.all(
                                        color: currentCatColor.withValues(alpha: 0.35),
                                        width: 0.8,
                                      ),
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Text(
                                          currentCat,
                                          style: TextStyle(
                                            color: currentCatColor,
                                            fontWeight: FontWeight.bold,
                                            fontSize: 11,
                                          ),
                                        ),
                                        const SizedBox(width: 4),
                                        Icon(
                                          Icons.edit_rounded,
                                          size: 11,
                                          color: currentCatColor,
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Text(
                                  DateFormat('MMM d, yyyy • h:mm a').format(item.expense.date),
                                  style: theme.textTheme.bodySmall?.copyWith(
                                    color: theme.colorScheme.onSurfaceVariant,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 20),

                  // Dedicated Interactive Category Tile
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
                    decoration: BoxDecoration(
                      color: (isDark ? Colors.white : Colors.black).withValues(alpha: 0.04),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: (isDark ? Colors.white : Colors.black).withValues(alpha: 0.07),
                      ),
                    ),
                    child: Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(7),
                          decoration: BoxDecoration(
                            color: currentCatColor.withValues(alpha: 0.16),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Icon(currentCatIcon, size: 18, color: currentCatColor),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Category',
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                  color: theme.colorScheme.onSurfaceVariant,
                                ),
                              ),
                              const SizedBox(height: 1),
                              Text(
                                currentCat,
                                style: TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.bold,
                                  color: isDark ? Colors.white : const Color(0xFF0F172A),
                                ),
                              ),
                            ],
                          ),
                        ),
                        FilledButton.tonalIcon(
                          onPressed: onPickCategory,
                          icon: const Icon(Icons.edit_rounded, size: 14),
                          label: const Text('Edit', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                          style: FilledButton.styleFrom(
                            visualDensity: VisualDensity.compact,
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                          ),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 16),
                  // Amount Breakdown Card
              Container(
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  color: isDark ? const Color(0xFF1E293B) : const Color(0xFFF3F4F6),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(
                    color: (isDark ? Colors.white : Colors.black).withValues(alpha: 0.06),
                  ),
                ),
                child: Column(
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Your Personal Share',
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Text(
                              formatter.format(item.personalAmount),
                              style: TextStyle(
                                fontSize: 22,
                                fontWeight: FontWeight.w900,
                                color: isDark ? const Color(0xFF86EFAC) : const Color(0xFF1B5E20),
                              ),
                            ),
                            if (item.isConverted) ...[
                              const SizedBox(height: 2),
                              Text(
                                'Paid: ${item.formattedOriginalPayment} (${item.originalCurrency})',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: theme.colorScheme.onSurfaceVariant.withValues(alpha: 0.85),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ],
                    ),
                    if (isSplit) ...[
                      const Divider(height: 24),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Total Expense (Split)',
                            style: TextStyle(
                              fontSize: 13,
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              Text(
                                formatter.format(
                                  (item.householdCurrency.toUpperCase() != (formatter.currencyName ?? 'PKR').toUpperCase())
                                      ? CurrencyExchangeService.convert(
                                          item.expense.amount,
                                          item.householdCurrency,
                                          formatter.currencyName ?? 'PKR',
                                        )
                                      : item.expense.amount,
                                ),
                                style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
                              ),
                              if (item.isConverted) ...[
                                const SizedBox(height: 2),
                                Text(
                                  'Original: ${NumberFormat.simpleCurrency(name: item.originalCurrency).format(item.expense.originalAmount ?? (item.isSplit && item.personalAmount > 0 ? (item.originalAmount * (item.expense.amount / item.personalAmount)) : item.originalAmount))} (${item.originalCurrency})',
                                  style: TextStyle(
                                    fontSize: 11,
                                    color: theme.colorScheme.onSurfaceVariant.withValues(alpha: 0.8),
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 16),
              // Household Details
              Material(
                color: Colors.transparent,
                child: ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: (isDark ? Colors.white : Colors.black).withValues(alpha: 0.08),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Icon(Icons.home_work_rounded, size: 20),
                  ),
                  title: const Text('Household', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
                  subtitle: Text(
                    item.householdName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                  ),
                ),
              ),
              if (item.expense.notes != null && item.expense.notes!.trim().isNotEmpty) ...[
                () {
                  final parsedItems = ReceiptItem.parseListFromNotes(item.expense.notes!);
                  final userNotes = ReceiptItem.extractFreeformNotes(item.expense.notes!);

                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (parsedItems.isNotEmpty) ...[
                        const SizedBox(height: 12),
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: isDark ? const Color(0xFF11171E) : const Color(0xFFF9FAFB),
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(
                              color: isDark ? Colors.white.withValues(alpha: 0.08) : Colors.black.withValues(alpha: 0.06),
                            ),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  const Icon(Icons.receipt_long_rounded, size: 16, color: Color(0xFF10B981)),
                                  const SizedBox(width: 8),
                                  const Text(
                                    'Itemized Expenses',
                                    style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13),
                                  ),
                                  const Spacer(),
                                  Text(
                                    '${parsedItems.length} items',
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w700,
                                      color: Theme.of(sheetContext).colorScheme.onSurfaceVariant,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 8),
                              ...parsedItems.map((pi) {
                                final catColor = AppColors.getCategoryColor(pi.category);
                                final catIcon = AppColors.getCategoryIcon(pi.category);
                                final sym = pi.currencySymbol ?? '';

                                return Padding(
                                  padding: const EdgeInsets.symmetric(vertical: 4),
                                  child: Row(
                                    children: [
                                      Container(
                                        padding: const EdgeInsets.all(5),
                                        decoration: BoxDecoration(
                                          color: catColor.withValues(alpha: 0.12),
                                          shape: BoxShape.circle,
                                        ),
                                        child: Icon(catIcon, size: 13, color: catColor),
                                      ),
                                      const SizedBox(width: 8),
                                      Expanded(
                                        child: Text(
                                          pi.name,
                                          style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      ),
                                      if (pi.quantity > 1) ...[
                                        Text(' (x${pi.quantity}) ', style: const TextStyle(fontSize: 12)),
                                      ],
                                      Column(
                                        crossAxisAlignment: CrossAxisAlignment.end,
                                        children: [
                                          Text(
                                            '$sym${pi.amount.toStringAsFixed(2)}',
                                            style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
                                          ),
                                          if (pi.secondaryText != null && pi.secondaryText!.isNotEmpty)
                                            Text(
                                              pi.secondaryText!,
                                              style: TextStyle(
                                                fontSize: 10,
                                                fontWeight: FontWeight.w600,
                                                color: Theme.of(sheetContext).colorScheme.onSurfaceVariant,
                                              ),
                                            ),
                                        ],
                                      ),
                                    ],
                                  ),
                                );
                              }),
                            ],
                          ),
                        ),
                      ],
                      if (userNotes.isNotEmpty) ...[
                        const SizedBox(height: 8),
                        Material(
                          color: Colors.transparent,
                          child: ListTile(
                            contentPadding: EdgeInsets.zero,
                            leading: Container(
                              padding: const EdgeInsets.all(8),
                              decoration: BoxDecoration(
                                color: (isDark ? Colors.white : Colors.black).withValues(alpha: 0.08),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: const Icon(Icons.notes_rounded, size: 20),
                            ),
                            title: const Text('Notes', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
                            subtitle: Text(
                              userNotes,
                              style: const TextStyle(fontSize: 14),
                            ),
                          ),
                        ),
                      ],
                    ],
                  );
                }(),
              ],
              const SizedBox(height: 20),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor: isDark ? const Color(0xFF047857) : const Color(0xFF2E7D32),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                    padding: const EdgeInsets.symmetric(vertical: 14),
                  ),
                  onPressed: () => Navigator.pop(sheetContext),
                  child: const Text('Done', style: TextStyle(fontWeight: FontWeight.bold)),
                ),
              ),
            ],
          ),
        ),
      );
    },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final formatter = context.personalCurrencyFormatter;
    final filtered = _filteredExpenses;
    final distinctCats = _distinctCategories;

    return Scaffold(
      appBar: AppBar(
        title: _isSearchActive
            ? TextField(
                controller: _searchController,
                autofocus: true,
                style: const TextStyle(fontSize: 16),
                textInputAction: TextInputAction.search,
                decoration: InputDecoration(
                  hintText: 'Search expense or household...',
                  border: InputBorder.none,
                  hintStyle: TextStyle(
                    color: theme.colorScheme.onSurfaceVariant.withValues(alpha: 0.7),
                  ),
                  suffixIcon: _searchQuery.isNotEmpty
                      ? IconButton(
                          icon: const Icon(Icons.clear_rounded, size: 18),
                          onPressed: () {
                            _searchController.clear();
                            setState(() {
                              _searchQuery = '';
                              _updateFilteredExpenses();
                            });
                          },
                        )
                      : null,
                ),
                onChanged: (val) {
                  setState(() {
                    _searchQuery = val.trim();
                    _updateFilteredExpenses();
                  });
                },
                onSubmitted: (val) {
                  setState(() {
                    _searchQuery = val.trim();
                    _updateFilteredExpenses();
                  });
                },
              )
            : const Text(
                'All Expenses',
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
              ),
        centerTitle: true,
        actions: [
          IconButton(
            tooltip: _isSearchActive ? 'Close Search' : 'Search Expenses',
            icon: Icon(_isSearchActive ? Icons.close_rounded : Icons.search_rounded),
            onPressed: () {
              setState(() {
                if (_isSearchActive) {
                  _searchController.clear();
                  _searchQuery = '';
                  _isSearchActive = false;
                  _updateFilteredExpenses();
                } else {
                  _isSearchActive = true;
                }
              });
            },
          ),
        ],
        elevation: 0,
      ),
      body: RefreshIndicator(
        onRefresh: () => _loadAllPersonalExpenses(isSilent: true),
        child: CustomScrollView(
                physics: const AlwaysScrollableScrollPhysics(parent: BouncingScrollPhysics()),
                slivers: [
                  // Month Navigator
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                      child: _buildMonthNavigator(context),
                    ),
                  ),
                  // Space Filter Bar
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
                      child: _buildSpaceFilterBar(context, theme, isDark),
                    ),
                  ),
                  // Month Hero Card
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
                      child: _buildHeroCard(theme, isDark, formatter),
                    ),
                  ),
                  // Filter Chips
                  if (_expenses != null && _expenses!.isNotEmpty)
                    SliverToBoxAdapter(
                      child: Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: SizedBox(
                          height: 42,
                          child: ListView(
                            scrollDirection: Axis.horizontal,
                            padding: const EdgeInsets.symmetric(horizontal: 16),
                            children: [
                              _buildDateRangeChip(isDark),
                              const SizedBox(width: 8),
                              _buildCategoryFilterChip(
                                label: 'All',
                                count: _expenses!.length,
                                isSelected: _selectedCategory == null || _selectedCategory == 'All',
                                icon: Icons.all_inclusive_rounded,
                                color: isDark ? const Color(0xFF10B981) : const Color(0xFF2E7D32),
                                isDark: isDark,
                                onSelected: () {
                                  setState(() {
                                    _selectedCategory = 'All';
                                    _updateFilteredExpenses();
                                  });
                                },
                              ),
                              const SizedBox(width: 8),
                              ...distinctCats.map((cat) {
                                final count = _categoryCounts[cat] ?? 0;
                                final catColor = AppColors.getCategoryColor(cat);
                                final catIcon = AppColors.getCategoryIcon(cat);

                                return Padding(
                                  padding: const EdgeInsets.only(right: 8),
                                  child: _buildCategoryFilterChip(
                                    label: cat,
                                    count: count,
                                    isSelected: _selectedCategory == cat,
                                    icon: catIcon,
                                    color: catColor,
                                    isDark: isDark,
                                    onSelected: () {
                                      setState(() {
                                        _selectedCategory = (_selectedCategory == cat) ? 'All' : cat;
                                        _updateFilteredExpenses();
                                      });
                                    },
                                  ),
                                );
                              }),
                            ],
                          ),
                        ),
                      ),
                    ),
                  // Content / List
                  if (_expenses == null || _expenses!.isEmpty)
                    SliverFillRemaining(
                      hasScrollBody: false,
                      child: _buildEmptyState(theme),
                    )
                  else if (filtered.isEmpty)
                    SliverFillRemaining(
                      hasScrollBody: false,
                      child: _buildNoFilterMatchState(theme),
                    )
                  else
                    SliverPadding(
                      padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
                      sliver: SliverList(
                        delegate: SliverChildBuilderDelegate(
                          (context, index) {
                            final item = filtered[index];
                            return _buildExpenseCard(theme, isDark, formatter, item);
                          },
                          childCount: filtered.length,
                          addAutomaticKeepAlives: true,
                          addRepaintBoundaries: true,
                        ),
                      ),
                    ),
                ],
              ),
            ),
    );
  }

  Widget _buildDateRangeChip(bool isDark) {
    final hasRange = _selectedDateRange != null;
    final rangeText = hasRange
        ? '${DateFormat('MMM d').format(_selectedDateRange!.start)} – ${DateFormat('MMM d').format(_selectedDateRange!.end)}'
        : 'Date Range';

    return InkWell(
      borderRadius: BorderRadius.circular(20),
      onTap: _showDateRangeSheet,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: hasRange
              ? (isDark ? const Color(0xFF047857) : const Color(0xFF2E7D32))
              : (isDark ? const Color(0xFF161F28) : const Color(0xFFF3F4F6)),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: hasRange
                ? Colors.transparent
                : (isDark ? Colors.white.withValues(alpha: 0.1) : Colors.black.withValues(alpha: 0.08)),
          ),
          boxShadow: hasRange
              ? [
                  BoxShadow(
                    color: (isDark ? const Color(0xFF10B981) : const Color(0xFF2E7D32)).withValues(alpha: 0.3),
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
              hasRange ? Icons.event_available_rounded : Icons.date_range_rounded,
              size: 15,
              color: hasRange ? Colors.white : (isDark ? Colors.white70 : Colors.black87),
            ),
            const SizedBox(width: 6),
            Text(
              rangeText,
              style: TextStyle(
                color: hasRange ? Colors.white : (isDark ? Colors.white : Colors.black87),
                fontWeight: hasRange ? FontWeight.bold : FontWeight.w600,
                fontSize: 12,
              ),
            ),
            if (hasRange) ...[
              const SizedBox(width: 6),
              GestureDetector(
                onTap: _clearDateRange,
                behavior: HitTestBehavior.opaque,
                child: Container(
                  padding: const EdgeInsets.all(2),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.25),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.close_rounded,
                    size: 12,
                    color: Colors.white,
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildCategoryFilterChip({
    required String label,
    required int count,
    required bool isSelected,
    required IconData icon,
    required Color color,
    required bool isDark,
    required VoidCallback onSelected,
  }) {
    return InkWell(
      borderRadius: BorderRadius.circular(20),
      onTap: onSelected,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: isSelected
              ? (isDark ? const Color(0xFF047857) : const Color(0xFF2E7D32))
              : (isDark ? const Color(0xFF161F28) : const Color(0xFFF3F4F6)),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: isSelected
                ? Colors.transparent
                : (isDark ? Colors.white.withValues(alpha: 0.1) : Colors.black.withValues(alpha: 0.08)),
          ),
          boxShadow: isSelected
              ? [
                  BoxShadow(
                    color: (isDark ? const Color(0xFF10B981) : const Color(0xFF2E7D32)).withValues(alpha: 0.3),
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
              size: 15,
              color: isSelected ? Colors.white : color,
            ),
            const SizedBox(width: 6),
            Text(
              '$label ($count)',
              style: TextStyle(
                color: isSelected ? Colors.white : (isDark ? Colors.white : Colors.black87),
                fontWeight: isSelected ? FontWeight.bold : FontWeight.w600,
                fontSize: 12,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSpaceFilterBar(BuildContext context, ThemeData theme, bool isDark) {
    final hState = context.watch<HouseholdBloc>().state;
    final households = hState is HouseholdsLoaded ? hState.households : <Household>[];
    if (households.isEmpty) return const SizedBox.shrink();

    final bool isAllSelected = _selectedSpaceId == null ||
        _selectedSpaceId == 'All' ||
        _selectedSpaceId!.isEmpty;

    return SizedBox(
      height: 38,
      child: ListView(
        scrollDirection: Axis.horizontal,
        clipBehavior: Clip.none,
        children: [
          _buildSpaceChip(
            label: 'All Spaces',
            icon: Icons.hub_rounded,
            isSelected: isAllSelected,
            isDark: isDark,
            onTap: () {
              if (!isAllSelected) {
                HapticFeedback.selectionClick();
                setState(() {
                  _selectedSpaceId = 'All';
                  _updateFilteredExpenses();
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
                label: h.name,
                icon: icon,
                isSelected: isSelected,
                isDark: isDark,
                onTap: () {
                  HapticFeedback.selectionClick();
                  setState(() {
                    _selectedSpaceId = isSelected ? 'All' : h.id;
                    _updateFilteredExpenses();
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
    required String label,
    required IconData icon,
    required bool isSelected,
    required bool isDark,
    required VoidCallback onTap,
  }) {
    final activeBg = isDark ? const Color(0xFF10B981) : const Color(0xFF047857);
    final inactiveBg = isDark ? const Color(0xFF161F28) : const Color(0xFFF3F4F6);

    return InkWell(
      borderRadius: BorderRadius.circular(20),
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: isSelected ? activeBg : inactiveBg,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: isSelected
                ? Colors.transparent
                : (isDark ? Colors.white.withValues(alpha: 0.1) : Colors.black.withValues(alpha: 0.08)),
          ),
          boxShadow: isSelected
              ? [
                  BoxShadow(
                    color: activeBg.withValues(alpha: 0.35),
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
              size: 15,
              color: isSelected ? Colors.white : (isDark ? Colors.white70 : Colors.black87),
            ),
            const SizedBox(width: 6),
            Text(
              label,
              style: TextStyle(
                color: isSelected ? Colors.white : (isDark ? Colors.white : Colors.black87),
                fontWeight: isSelected ? FontWeight.bold : FontWeight.w600,
                fontSize: 12,
              ),
            ),
          ],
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
          Text(
            DateFormat('MMMM yyyy').format(_focusedMonth),
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w800,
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

  Widget _buildHeroCard(ThemeData theme, bool isDark, NumberFormat formatter) {
    final bool isSpaceFiltered = _selectedSpaceId != null &&
        _selectedSpaceId != 'All' &&
        _selectedSpaceId!.isNotEmpty;
    final bool isFiltered = _selectedDateRange != null ||
        (_selectedCategory != null && _selectedCategory != 'All') ||
        isSpaceFiltered ||
        _searchQuery.isNotEmpty;

    double totalSpent = 0.0;
    int count = 0;
    double avgExpense = 0.0;
    String topCat = 'None';

    if (isFiltered) {
      count = _filteredExpenses.length;
      totalSpent = _filteredExpenses.fold(0.0, (sum, item) => sum + item.personalAmount);
      avgExpense = count > 0 ? (totalSpent / count) : 0.0;

      final catMap = <String, double>{};
      for (final item in _filteredExpenses) {
        catMap[item.normalizedCategory] =
            (catMap[item.normalizedCategory] ?? 0.0) + item.personalAmount;
      }
      if (catMap.isNotEmpty && totalSpent > 0) {
        var top = catMap.keys.first;
        var topVal = catMap[top]!;
        for (final entry in catMap.entries) {
          if (entry.value > topVal) {
            top = entry.key;
            topVal = entry.value;
          }
        }
        final percent = ((topVal / totalSpent) * 100).round();
        topCat = '$top ($percent%)';
      }
    } else {
      totalSpent = _totalPersonalSpending;
      avgExpense = _avgPersonalExpense;
      topCat = _topCategorySummary;
      count = _expenses?.length ?? 0;
    }

    final String baseMonthLabel = _selectedDateRange != null
        ? '${DateFormat('MMM d').format(_selectedDateRange!.start)} – ${DateFormat('MMM d, yyyy').format(_selectedDateRange!.end)}'.toUpperCase()
        : DateFormat('MMMM yyyy').format(_focusedMonth).toUpperCase();
    final monthLabel = isSpaceFiltered
        ? '$baseMonthLabel • ${_selectedSpaceName.toUpperCase()}'
        : baseMonthLabel;

    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(28),
        gradient: LinearGradient(
          colors: isDark
              ? [
                  const Color(0xFF064E3B),
                  const Color(0xFF047857),
                  const Color(0xFF065F46),
                ]
              : [
                  const Color(0xFFE8F5E9),
                  const Color(0xFFD0F0D8),
                  const Color(0xFFC8E6C9),
                ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        boxShadow: [
          BoxShadow(
            color: (isDark ? const Color(0xFF10B981) : const Color(0xFF2E7D32)).withValues(alpha: isDark ? 0.16 : 0.12),
            blurRadius: 22,
            offset: const Offset(0, 8),
          ),
        ],
        border: Border.all(
          color: (isDark ? const Color(0xFF10B981) : const Color(0xFF4CAF50)).withValues(alpha: 0.25),
          width: 1.2,
        ),
      ),
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: (isDark ? const Color(0xFF10B981) : const Color(0xFF2E7D32)).withValues(alpha: 0.18),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: (isDark ? const Color(0xFF10B981) : const Color(0xFF2E7D32)).withValues(alpha: 0.3),
                    width: 1,
                  ),
                ),
                child: Icon(
                  Icons.account_balance_wallet_rounded,
                  color: isDark ? const Color(0xFF86EFAC) : const Color(0xFF1B5E20),
                  size: 26,
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(
                  color: (isDark ? Colors.white : Colors.black).withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(
                    color: (isDark ? Colors.white : Colors.black).withValues(alpha: 0.12),
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 7,
                      height: 7,
                      decoration: const BoxDecoration(
                        color: Color(0xFF10B981),
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      '$count ${count == 1 ? 'TRANSACTION' : 'TRANSACTIONS'}',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.8,
                        color: isDark ? const Color(0xFF86EFAC) : const Color(0xFF1B5E20),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          Text(
            monthLabel,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w800,
              letterSpacing: 1.2,
              color: isDark ? const Color(0xFF86EFAC).withValues(alpha: 0.8) : const Color(0xFF2E7D32),
            ),
          ),
          const SizedBox(height: 6),
          Text(
            formatter.format(totalSpent),
            style: TextStyle(
              fontSize: 34,
              fontWeight: FontWeight.w900,
              letterSpacing: -0.8,
              color: isDark ? Colors.white : const Color(0xFF0F2419),
            ),
          ),
          const SizedBox(height: 20),
          // 3-Metric Stat Badges
          Row(
            children: [
              Expanded(
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
                  decoration: BoxDecoration(
                    color: (isDark ? Colors.black : Colors.white).withValues(alpha: 0.25),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: (isDark ? Colors.white : Colors.black).withValues(alpha: 0.08),
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Text(
                          'Total Count',
                          style: TextStyle(
                            fontSize: 11,
                            color: (isDark ? Colors.white : Colors.black).withValues(alpha: 0.6),
                            fontWeight: FontWeight.w600,
                          ),
                          maxLines: 1,
                        ),
                      ),
                      const SizedBox(height: 3),
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Text(
                          '$count ${count == 1 ? 'Record' : 'Records'}',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w800,
                            color: isDark ? Colors.white : const Color(0xFF0F2419),
                          ),
                          maxLines: 1,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
                  decoration: BoxDecoration(
                    color: (isDark ? Colors.black : Colors.white).withValues(alpha: 0.25),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: (isDark ? Colors.white : Colors.black).withValues(alpha: 0.08),
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Text(
                          'Avg / Record',
                          style: TextStyle(
                            fontSize: 11,
                            color: (isDark ? Colors.white : Colors.black).withValues(alpha: 0.6),
                            fontWeight: FontWeight.w600,
                          ),
                          maxLines: 1,
                        ),
                      ),
                      const SizedBox(height: 3),
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Text(
                          formatter.format(avgExpense >= 100 ? avgExpense.round() : avgExpense),
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w800,
                            color: isDark ? const Color(0xFF86EFAC) : const Color(0xFF1B5E20),
                          ),
                          maxLines: 1,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
                  decoration: BoxDecoration(
                    color: (isDark ? Colors.black : Colors.white).withValues(alpha: 0.25),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: (isDark ? Colors.white : Colors.black).withValues(alpha: 0.08),
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Text(
                          'Top Category',
                          style: TextStyle(
                            fontSize: 11,
                            color: (isDark ? Colors.white : Colors.black).withValues(alpha: 0.6),
                            fontWeight: FontWeight.w600,
                          ),
                          maxLines: 1,
                        ),
                      ),
                      const SizedBox(height: 3),
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Text(
                          topCat,
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w800,
                            color: isDark ? Colors.white : const Color(0xFF0F2419),
                          ),
                          maxLines: 1,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildExpenseCard(
    ThemeData theme,
    bool isDark,
    NumberFormat formatter,
    _PersonalExpenseItem item,
  ) {
    final cat = item.normalizedCategory;
    final catColor = item.categoryColor;
    final catIcon = item.categoryIcon;
    final isSplit = item.isSplit;
    final authState = context.read<AuthBloc>().state;
    final currentUserId = authState is Authenticated ? authState.user.uid : null;
    final myShare = currentUserId != null
        ? ((item.expense.splits[currentUserId] as num?)?.toDouble() ?? 0.0)
        : 0.0;

    return RepaintBoundary(
      child: Container(
        margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF161F28) : Colors.white,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(
          color: isDark
              ? catColor.withValues(alpha: 0.2)
              : theme.colorScheme.outlineVariant.withValues(alpha: 0.6),
          width: 1.1,
        ),
        boxShadow: [
          BoxShadow(
            color: isDark ? Colors.black.withValues(alpha: 0.28) : Colors.black.withValues(alpha: 0.04),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(22),
          onTap: () => _showExpenseDetailsSheet(context, item, formatter),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            child: Row(
              children: [
                // Category Tinted Icon
                Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(
                    color: catColor.withValues(alpha: isDark ? 0.18 : 0.12),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: catColor.withValues(alpha: 0.3),
                      width: 1,
                    ),
                  ),
                  child: Icon(catIcon, color: catColor, size: 24),
                ),
                const SizedBox(width: 14),
                // Title and Metadata
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        item.expense.title,
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 16,
                          letterSpacing: -0.2,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 5),
                      Wrap(
                        spacing: 6,
                        runSpacing: 4,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          // Household Pill
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                            decoration: BoxDecoration(
                              color: (isDark ? Colors.white : Colors.black).withValues(alpha: 0.06),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  item.householdName.toLowerCase() == 'personal'
                                      ? Icons.person_rounded
                                      : Icons.home_rounded,
                                  size: 11,
                                  color: theme.colorScheme.onSurfaceVariant,
                                ),
                                const SizedBox(width: 4),
                                ConstrainedBox(
                                  constraints: const BoxConstraints(maxWidth: 75),
                                  child: Text(
                                    item.householdName,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      color: theme.colorScheme.onSurfaceVariant,
                                      fontSize: 11,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          // Category badge
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                            decoration: BoxDecoration(
                              color: catColor.withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: ConstrainedBox(
                              constraints: const BoxConstraints(maxWidth: 85),
                              child: Text(
                                cat,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: catColor,
                                  fontSize: 10,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                          ),
                          Text(
                            item.formattedDate,
                            style: TextStyle(
                              color: theme.colorScheme.onSurfaceVariant.withValues(alpha: 0.75),
                              fontSize: 11,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                // Amount Column
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Wrap(
                      alignment: WrapAlignment.end,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: 4,
                      children: [
                        Text(
                          formatter.format(item.personalAmount),
                          style: TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 16,
                            letterSpacing: -0.3,
                            color: isDark ? const Color(0xFFFCA5A5) : const Color(0xFFDC2626), // Outgoing expense tint
                          ),
                        ),
                        if (item.isConverted)
                          Text(
                            '(${item.formattedOriginalPayment})',
                            style: TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 12,
                              color: theme.colorScheme.onSurfaceVariant.withValues(alpha: 0.85),
                            ),
                          ),
                      ],
                    ),
                    if (isSplit) ...[
                      const SizedBox(height: 2),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                        decoration: BoxDecoration(
                          color: (isDark ? Colors.white : Colors.black).withValues(alpha: 0.06),
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: Text(
                          item.expense.isSettled
                              ? 'Your Share • Settled'
                              : (myShare > 0 && item.personalAmount > myShare
                                  ? 'Your Share: ${formatter.format(myShare)}'
                                  : 'Your Share'),
                          style: TextStyle(
                            color: theme.colorScheme.onSurfaceVariant.withValues(alpha: 0.8),
                            fontSize: 10,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}

  Widget _buildEmptyState(ThemeData theme) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 48),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                color: theme.colorScheme.primary.withValues(alpha: 0.1),
                shape: BoxShape.circle,
              ),
              child: Icon(Icons.receipt_long_rounded, size: 64, color: theme.colorScheme.primary),
            ),
            const SizedBox(height: 20),
            Text(
              'No Personal Expenses',
              style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            Text(
              'Your recorded expenses for this period will appear here with complete categorization and breakdown.',
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
                height: 1.4,
              ),
            ),
          ],
        ),
      ),
    ).animate().fadeIn().slideY(begin: 0.1);
  }

  Widget _buildNoFilterMatchState(ThemeData theme) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 48),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.filter_list_off_rounded, size: 54, color: theme.colorScheme.onSurfaceVariant.withValues(alpha: 0.4)),
            const SizedBox(height: 16),
            Text(
              'No Matching Expenses',
              style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            Text(
              'No expenses match your selected category or search filter.',
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant),
            ),
            const SizedBox(height: 16),
            TextButton.icon(
              onPressed: () {
                setState(() {
                  _selectedCategory = 'All';
                  _selectedSpaceId = 'All';
                  _searchQuery = '';
                  _searchController.clear();
                  _isSearchActive = false;
                  _updateFilteredExpenses();
                });
              },
              icon: const Icon(Icons.refresh_rounded),
              label: const Text('Reset Filters'),
            ),
          ],
        ),
      ),
    );
  }
}

class _PersonalExpenseItem {
  ExpenseModel expense;
  final double personalAmount;
  final String householdName;
  final String householdCurrency;
  String normalizedCategory;
  Color categoryColor;
  IconData categoryIcon;
  final String formattedDate;
  final bool isSplit;
  final double originalAmount;
  final String originalCurrency;
  final bool isConverted;

  _PersonalExpenseItem({
    required this.expense,
    required this.personalAmount,
    required this.householdName,
    required this.householdCurrency,
    required this.normalizedCategory,
    required this.categoryColor,
    required this.categoryIcon,
    required this.formattedDate,
    required this.isSplit,
    required this.originalAmount,
    required this.originalCurrency,
    required this.isConverted,
  });

  String get formattedOriginalPayment {
    final format = NumberFormat.simpleCurrency(name: originalCurrency);
    format.maximumFractionDigits = 2;
    format.minimumFractionDigits = 0;
    return format.format(originalAmount);
  }
}
