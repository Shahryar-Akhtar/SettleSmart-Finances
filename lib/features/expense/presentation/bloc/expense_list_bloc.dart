import 'package:homehq/core/services/network_info_service.dart';
import 'package:homehq/features/dashboard/data/repositories/dashboard_repository_impl.dart';
import 'package:homehq/features/budget/services/budget_service.dart';
import 'package:homehq/core/events/app_events.dart';
import 'dart:async';
import 'dart:convert';
import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:injectable/injectable.dart';
import 'package:fpdart/fpdart.dart';
import 'package:hive_ce_flutter/hive_flutter.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:homehq/core/error/failures.dart';
import 'package:homehq/features/expense/data/models/expense_model.dart';
import 'package:homehq/features/expense/domain/entities/expense.dart';
import 'package:homehq/features/expense/domain/utils/expense_sort_comparator.dart';
import 'package:homehq/features/expense/domain/usecases/delete_expense.dart';
import 'package:homehq/features/expense/domain/usecases/get_expenses.dart';
import 'package:homehq/features/expense/domain/usecases/watch_expenses.dart';

// Events
sealed class ExpenseListEvent extends Equatable {
  const ExpenseListEvent();

  @override
  List<Object?> get props => [];
}

class ClearExpensesEvent extends ExpenseListEvent {
  const ClearExpensesEvent();
}

class LoadExpenses extends ExpenseListEvent {
  final String householdId;

  const LoadExpenses(this.householdId);

  @override
  List<Object?> get props => [householdId];
}

class WatchExpensesEvent extends ExpenseListEvent {
  final String householdId;

  const WatchExpensesEvent(this.householdId);

  @override
  List<Object?> get props => [householdId];
}

class ExpensesUpdated extends ExpenseListEvent {
  final List<Expense> expenses;

  const ExpensesUpdated(this.expenses);

  @override
  List<Object?> get props => [expenses];
}

class DeleteExpenseEvent extends ExpenseListEvent {
  final String householdId;
  final String expenseId;

  const DeleteExpenseEvent(this.householdId, this.expenseId);

  @override
  List<Object?> get props => [householdId, expenseId];
}

class FilterByCategory extends ExpenseListEvent {
  final String? category;

  const FilterByCategory(this.category);

  @override
  List<Object?> get props => [category];
}

class FilterByDateRange extends ExpenseListEvent {
  final DateTime? start;
  final DateTime? end;

  const FilterByDateRange(this.start, this.end);

  @override
  List<Object?> get props => [start, end];
}

class ExpensesErrorEvent extends ExpenseListEvent {
  final String message;
  const ExpensesErrorEvent(this.message);
  @override
  List<Object?> get props => [message];
}

class ExpenseCreatedInternalEvent extends ExpenseListEvent {
  final Expense expense;
  const ExpenseCreatedInternalEvent(this.expense);
  @override
  List<Object?> get props => [expense];
}

// States
sealed class ExpenseListState extends Equatable {
  const ExpenseListState();

  @override
  List<Object?> get props => [];
}

class ExpenseListInitial extends ExpenseListState {}

class ExpenseListLoading extends ExpenseListState {}

class ExpenseListLoaded extends ExpenseListState {
  final List<Expense> expenses;
  final List<Expense> filteredExpenses;
  final String? activeCategory;
  final DateTime? startDate;
  final DateTime? endDate;

  const ExpenseListLoaded({
    required this.expenses,
    required this.filteredExpenses,
    this.activeCategory,
    this.startDate,
    this.endDate,
  });

  ExpenseListLoaded copyWith({
    List<Expense>? expenses,
    List<Expense>? filteredExpenses,
    String? Function()? activeCategory,
    DateTime? Function()? startDate,
    DateTime? Function()? endDate,
  }) {
    return ExpenseListLoaded(
      expenses: expenses ?? this.expenses,
      filteredExpenses: filteredExpenses ?? this.filteredExpenses,
      activeCategory: activeCategory != null ? activeCategory() : this.activeCategory,
      startDate: startDate != null ? startDate() : this.startDate,
      endDate: endDate != null ? endDate() : this.endDate,
    );
  }

  @override
  List<Object?> get props => [
        expenses,
        filteredExpenses,
        activeCategory,
        startDate,
        endDate,
      ];
}

class ExpenseListError extends ExpenseListState {
  final String message;

  const ExpenseListError(this.message);

  @override
  List<Object?> get props => [message];
}

// Bloc
@injectable
class ExpenseListBloc extends Bloc<ExpenseListEvent, ExpenseListState> {
  static final Map<String, List<Expense>> _householdExpensesCache = {};

  static void clearHouseholdCache(String householdId) {
    _householdExpensesCache.remove(householdId);
  }

  static String? _safeCurrentUserId() {
    try {
      final suid = Supabase.instance.client.auth.currentUser?.id;
      if (suid != null && suid.isNotEmpty) return suid;
      if (Hive.isBoxOpen('settings_box')) {
        final raw = Hive.box<dynamic>('settings_box').get('cached_user_profile');
        if (raw is String) {
          final map = jsonDecode(raw) as Map<String, dynamic>?;
          return (map?['id'] ?? map?['uid'])?.toString();
        } else if (raw is Map) {
          return (raw['id'] ?? raw['uid'])?.toString();
        }
      }
    } catch (_) {}
    return null;
  }

  static DateTime? _getHouseholdJoinedAt(String householdId) {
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

  String _currentWatchId = "";
  String? _pendingCategory;
  DateTime? _pendingStartDate;
  DateTime? _pendingEndDate;
  final GetExpenses _getExpenses;
  final WatchExpenses _watchExpenses;
  final DeleteExpense _deleteExpense;

  StreamSubscription<Either<Failure, List<Expense>>>? _expensesSubscription;
  StreamSubscription<ConnectivityRestoredEvent>? _connectivitySub;
  StreamSubscription<ExpensesSyncedEvent>? _expensesSyncedSub;
  StreamSubscription<ExpenseCreatedEvent>? _expenseCreatedSub;

  ExpenseListBloc(
    this._getExpenses,
    this._watchExpenses,
    this._deleteExpense,
  ) : super(ExpenseListInitial()) {
    on<LoadExpenses>(_onLoadExpenses);
    on<WatchExpensesEvent>(_onWatchExpenses);
    on<ClearExpensesEvent>((event, emit) => emit(ExpenseListInitial()));
    on<ExpensesErrorEvent>(_onExpensesError);
    on<ExpensesUpdated>(_onExpensesUpdated);
    on<DeleteExpenseEvent>(_onDeleteExpense);
    on<FilterByCategory>(_onFilterByCategory);
    on<FilterByDateRange>(_onFilterByDateRange);
    on<ExpenseCreatedInternalEvent>(_onExpenseCreatedInternal);

    _connectivitySub = AppEventBus.on<ConnectivityRestoredEvent>().listen((_) {
      if (_currentWatchId.isNotEmpty) {
        add(WatchExpensesEvent(_currentWatchId));
      }
    });

    _expensesSyncedSub = AppEventBus.on<ExpensesSyncedEvent>().listen((_) {
      if (_currentWatchId.isNotEmpty) {
        add(WatchExpensesEvent(_currentWatchId));
      }
    });

    _expenseCreatedSub = AppEventBus.on<ExpenseCreatedEvent>().listen((event) {
      if (event.householdId == _currentWatchId && event.expense != null) {
        add(ExpenseCreatedInternalEvent(event.expense!));
      }
    });
  }

  Future<void> _onLoadExpenses(
    LoadExpenses event,
    Emitter<ExpenseListState> emit,
  ) async {
        _currentWatchId = event.householdId;
    if (_householdExpensesCache.containsKey(event.householdId)) {
      final cached = List<Expense>.from(_householdExpensesCache[event.householdId]!);
      final joinedAt = _getHouseholdJoinedAt(event.householdId);
      if (joinedAt != null) {
        final currentUserId = _safeCurrentUserId();
        cached.removeWhere((e) =>
            (currentUserId == null || !e.paidBy.containsKey(currentUserId)) &&
            e.createdAt.isBefore(joinedAt.subtract(const Duration(minutes: 5))));
      }
      final filtered = _applyFilters(
        cached,
        _pendingCategory,
        _pendingStartDate,
        _pendingEndDate,
      );
      emit(ExpenseListLoaded(
        expenses: cached,
        filteredExpenses: filtered,
        activeCategory: _pendingCategory,
        startDate: _pendingStartDate,
        endDate: _pendingEndDate,
      ));
      _pendingCategory = null;
      _pendingStartDate = null;
      _pendingEndDate = null;
    } else {
      emit(ExpenseListLoading());
    }

    final result = await _getExpenses(GetExpensesParams(householdId: event.householdId));
    result.fold(
      (failure) => emit(ExpenseListError(failure.message)),
      (expenses) {
        final joinedAt = _getHouseholdJoinedAt(event.householdId);
        final currentUserId = _safeCurrentUserId();
        final noSettlements = expenses
            .where((e) =>
                e.category.trim().toLowerCase() != 'settlement' &&
                e.title.trim().toLowerCase() != 'payment')
            .where((e) {
              if (currentUserId != null && e.paidBy.containsKey(currentUserId)) {
                return true;
              }
              if (joinedAt != null && e.createdAt.isBefore(joinedAt.subtract(const Duration(minutes: 5)))) {
                return false;
              }
              return true;
            })
            .toList()
          ..sort(expenseSortComparator);
        emit(ExpenseListLoaded(
          expenses: noSettlements,
          filteredExpenses: noSettlements,
        ));
      },
    );
  }

    void _onWatchExpenses(
    WatchExpensesEvent event,
    Emitter<ExpenseListState> emit,
  ) {
    if (event.householdId.isEmpty) {
      _currentWatchId = "";
      emit(const ExpenseListLoaded(expenses: [], filteredExpenses: []));
      return;
    }

    final bool isSwitchingSpace = _currentWatchId != event.householdId;
    _currentWatchId = event.householdId;

    // Check Hive expenses_box cache first to ensure memory cache is always fresh
    List<Expense>? hiveList;
    try {
      final box = Hive.box<dynamic>('expenses_box');
      final raw = box.get('cached_expenses_${event.householdId}');
      final List<Expense> list = [];
      if (raw is List && raw.isNotEmpty) {
        list.addAll(raw.map((item) => ExpenseModel.fromJson(Map<dynamic, dynamic>.from(item as Map))));
      }

      // Also merge pending offline outbox expenses
      final rawOffline = box.get('offline_expenses_queue');
      if (rawOffline is List && rawOffline.isNotEmpty) {
        final queued = rawOffline
            .map((item) => ExpenseModel.fromJson(Map<dynamic, dynamic>.from(item as Map)))
            .where((e) => e.householdId == event.householdId)
            .toList();
        for (final q in queued) {
          final idx = list.indexWhere((e) => e.id == q.id);
          if (idx != -1) {
            list[idx] = q;
          } else {
            list.insert(0, q);
          }
        }
      }

      final joinedAt = _getHouseholdJoinedAt(event.householdId);
      if (joinedAt != null) {
        final currentUserId = _safeCurrentUserId();
        list.removeWhere((e) =>
            (currentUserId == null || !e.paidBy.containsKey(currentUserId)) &&
            e.createdAt.isBefore(joinedAt.subtract(const Duration(minutes: 5))));
      }

      if (list.isNotEmpty) {
        list.sort(expenseSortComparator);
        _householdExpensesCache[event.householdId] = list;
        hiveList = list;
      }
    } catch (_) {}

    final currentCached = hiveList ?? _householdExpensesCache[event.householdId];

    if (currentCached != null) {
      final filtered = _applyFilters(
        currentCached,
        _pendingCategory,
        _pendingStartDate,
        _pendingEndDate,
      );
      emit(ExpenseListLoaded(
        expenses: currentCached,
        filteredExpenses: filtered,
        activeCategory: _pendingCategory,
        startDate: _pendingStartDate,
        endDate: _pendingEndDate,
      ));
      _pendingCategory = null;
      _pendingStartDate = null;
      _pendingEndDate = null;
    } else if (state is ExpenseListLoaded && !isSwitchingSpace) {
      // Retain current loaded state seamlessly without flashing loader
    } else {
      if (!NetworkInfoService.lastKnownOnline) {
        emit(const ExpenseListLoaded(expenses: [], filteredExpenses: []));
      } else {
        emit(ExpenseListLoading());
      }
    }

    _expensesSubscription?.cancel();
    _expensesSubscription = _watchExpenses(event.householdId).listen(
      (result) {
        result.fold(
          (failure) => add(ExpensesErrorEvent(failure.message)),
          (expenses) => add(ExpensesUpdated(expenses)),
        );
      },
      onError: (Object error) => add(ExpensesErrorEvent(error.toString())),
    );
  }

  void _onExpenseCreatedInternal(
    ExpenseCreatedInternalEvent event,
    Emitter<ExpenseListState> emit,
  ) {
    if (event.expense.householdId != _currentWatchId) return;

    final currentList = _householdExpensesCache[_currentWatchId] ??
        (state is ExpenseListLoaded ? (state as ExpenseListLoaded).expenses : <Expense>[]);

    final existingIdx = currentList.indexWhere((e) => e.id == event.expense.id);
    List<Expense> updated;
    if (existingIdx != -1) {
      updated = List<Expense>.from(currentList)..[existingIdx] = event.expense;
    } else {
      updated = [event.expense, ...currentList]..sort(expenseSortComparator);
    }

    _householdExpensesCache[_currentWatchId] = updated;

    if (state is ExpenseListLoaded) {
      final s = state as ExpenseListLoaded;
      final filtered = _applyFilters(updated, s.activeCategory, s.startDate, s.endDate);
      emit(s.copyWith(expenses: updated, filteredExpenses: filtered));
    } else {
      emit(ExpenseListLoaded(expenses: updated, filteredExpenses: updated));
    }
  }

  void _onExpensesError(ExpensesErrorEvent event, Emitter<ExpenseListState> emit) {
    emit(ExpenseListError(event.message));
  }

    void _onExpensesUpdated(
    ExpensesUpdated event,
    Emitter<ExpenseListState> emit,
  ) {
    final noSettlements = event.expenses
        .where((e) =>
            e.category.trim().toLowerCase() != 'settlement' &&
            e.title.trim().toLowerCase() != 'payment')
        .toList()
      ..sort(expenseSortComparator);
    if (_currentWatchId.isNotEmpty) {
      _householdExpensesCache[_currentWatchId] = noSettlements;
    }
    if (state is ExpenseListLoaded) {
      final currentState = state as ExpenseListLoaded;
      final filtered = _applyFilters(
        noSettlements,
        currentState.activeCategory,
        currentState.startDate,
        currentState.endDate,
      );
      emit(currentState.copyWith(
        expenses: noSettlements,
        filteredExpenses: filtered,
      ));
    } else {
      final filtered = _applyFilters(
        noSettlements,
        _pendingCategory,
        _pendingStartDate,
        _pendingEndDate,
      );
      emit(ExpenseListLoaded(
        expenses: noSettlements,
        filteredExpenses: filtered,
        activeCategory: _pendingCategory,
        startDate: _pendingStartDate,
        endDate: _pendingEndDate,
      ));
      _pendingCategory = null;
      _pendingStartDate = null;
      _pendingEndDate = null;
    }
  }


  Future<void> _onDeleteExpense(
    DeleteExpenseEvent event,
    Emitter<ExpenseListState> emit,
  ) async {
    // Optimistic UI update
    if (state is ExpenseListLoaded) {
      final currentState = state as ExpenseListLoaded;
      final deleted = currentState.expenses.where((e) => e.id == event.expenseId).firstOrNull;
      if (deleted != null) {
        BudgetService().removeOptimisticExpense(deleted.amount, deleted.category, event.householdId);
        AppEventBus.emit(ExpenseDeletedEvent(
          householdId: event.householdId,
          expenseId: event.expenseId,
          amount: deleted.amount,
          category: deleted.category,
        ));
      }

      final updatedExpenses = currentState.expenses.where((e) => e.id != event.expenseId).toList();
      final updatedFiltered = currentState.filteredExpenses.where((e) => e.id != event.expenseId).toList();
      
      emit(currentState.copyWith(
        expenses: updatedExpenses,
        filteredExpenses: updatedFiltered,
      ));
      if (updatedExpenses.isEmpty) {
        DashboardRepositoryImpl.clearCache(event.householdId);
        BudgetService.clearHouseholdCache(event.householdId);
      }
    }

    final result = await _deleteExpense(
      DeleteExpenseParams(
        householdId: event.householdId,
        expenseId: event.expenseId,
      ),
    );
    result.fold(
      (failure) {
        emit(ExpenseListError(failure.message));
        // Revert by emitting loaded state with original data or fetching again
        add(LoadExpenses(event.householdId));
      },
      (_) {
        // Success handled optimistically. The watch stream will eventually sync.
      },
    );
  }

    void _onFilterByCategory(
    FilterByCategory event,
    Emitter<ExpenseListState> emit,
  ) {
    if (state is ExpenseListLoaded) {
      final currentState = state as ExpenseListLoaded;
      final filtered = _applyFilters(
        currentState.expenses,
        event.category,
        currentState.startDate,
        currentState.endDate,
      );
      emit(currentState.copyWith(
        filteredExpenses: filtered,
        activeCategory: () => event.category,
      ));
    } else {
      _pendingCategory = event.category;
    }
  }


    void _onFilterByDateRange(
    FilterByDateRange event,
    Emitter<ExpenseListState> emit,
  ) {
    if (state is ExpenseListLoaded) {
      final currentState = state as ExpenseListLoaded;
      final filtered = _applyFilters(
        currentState.expenses,
        currentState.activeCategory,
        event.start,
        event.end,
      );
      emit(currentState.copyWith(
        filteredExpenses: filtered,
        startDate: () => event.start,
        endDate: () => event.end,
      ));
    } else {
      _pendingStartDate = event.start;
      _pendingEndDate = event.end;
    }
  }


  List<Expense> _applyFilters(
    List<Expense> expenses,
    String? category,
    DateTime? startDate,
    DateTime? endDate,
  ) {
    return expenses.where((expense) {
      if (expense.category.trim().toLowerCase() == 'settlement' ||
          expense.title.trim().toLowerCase() == 'payment') {
        return false;
      }
      final matchesCategory = category == null || expense.category == category;
      final matchesStart = startDate == null || expense.date.isAfter(startDate.subtract(const Duration(days: 1)));
      final matchesEnd = endDate == null || expense.date.isBefore(endDate.add(const Duration(days: 1)));
      return matchesCategory && matchesStart && matchesEnd;
    }).toList();
  }

  @override
  Future<void> close() {
    _expensesSubscription?.cancel();
    _connectivitySub?.cancel();
    _expensesSyncedSub?.cancel();
    _expenseCreatedSub?.cancel();
    return super.close();
  }
}

