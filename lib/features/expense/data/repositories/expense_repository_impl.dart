import 'dart:async';
import 'package:fpdart/fpdart.dart';
import 'package:injectable/injectable.dart';
import 'package:hive_ce_flutter/hive_flutter.dart';
import 'package:homehq/core/di/injection.dart';
import 'package:homehq/core/error/exceptions.dart';
import 'package:homehq/core/error/failures.dart';
import 'package:homehq/core/events/app_events.dart';
import 'package:homehq/core/services/network_info_service.dart';
import 'package:homehq/core/services/settlement_service.dart';
import 'package:homehq/features/dashboard/data/repositories/dashboard_repository_impl.dart';
import 'package:homehq/features/budget/services/budget_service.dart';
import 'package:homehq/features/expense/data/datasources/expense_local_data_source.dart';
import 'package:homehq/features/expense/data/datasources/expense_remote_data_source.dart';
import 'package:homehq/features/expense/data/models/expense_model.dart';
import 'package:homehq/features/expense/domain/entities/expense.dart';
import 'package:homehq/features/expense/domain/repositories/expense_repository.dart';
import 'package:homehq/features/expense/domain/utils/expense_cache_manager.dart';
import 'package:homehq/features/expense/domain/utils/expense_sort_comparator.dart';

@LazySingleton(as: ExpenseRepository)
class ExpenseRepositoryImpl implements ExpenseRepository {
  final ExpenseRemoteDataSource remoteDataSource;
  final ExpenseLocalDataSource localDataSource;

  ExpenseRepositoryImpl({
    required this.remoteDataSource,
    required this.localDataSource,
  });

  List<Expense> _mergeExpenses(List<Expense> queued, List<Expense> server) {
    final Map<String, Expense> map = {};
    for (final exp in server) {
      map[exp.id] = exp;
    }
    // Queued offline items overwrite or prepend with isPendingSync = true
    for (final exp in queued) {
      map[exp.id] = exp.copyWith(isPendingSync: true);
    }
    final list = map.values.toList();
    list.sort(expenseSortComparator);
    return list;
  }

  @override
  Future<Either<Failure, List<Expense>>> getExpenses(
    String householdId, {
    String? category,
    DateTime? startDate,
    DateTime? endDate,
  }) async {
    if (householdId == 'demo') {
      try {
        var localExpenses = await localDataSource.getCachedExpenses(householdId);
        if (localExpenses.isEmpty && Hive.isBoxOpen('settings_box')) {
          final raw = Hive.box<dynamic>('settings_box').get('cached_expenses_demo');
          if (raw is List) {
            localExpenses = raw
                .map((item) => ExpenseModel.fromJson(Map<String, dynamic>.from(item as Map)))
                .toList();
            ExpenseCacheManager.saveExpenses(localExpenses);
            unawaited(localDataSource.cacheExpenses(householdId, localExpenses));
          }
        }
        var merged = localExpenses;
        if (category != null) {
          merged = merged.where((item) => item.category == category).toList();
        }
        if (startDate != null) {
          merged = merged.where((item) => item.date.isAfter(startDate) || item.date.isAtSameMomentAs(startDate)).toList();
        }
        if (endDate != null) {
          merged = merged.where((item) => item.date.isBefore(endDate) || item.date.isAtSameMomentAs(endDate)).toList();
        }
        return Right(merged);
      } catch (_) {
        return const Right([]);
      }
    }

    final isOnline = NetworkInfoService.lastKnownOnline;
    if (!isOnline) {
      try {
        final localExpenses = await localDataSource.getCachedExpenses(householdId);
        final queued = await localDataSource.getOfflineExpenses(householdId: householdId);
        var merged = _mergeExpenses(queued, localExpenses);

        if (category != null) {
          merged = merged.where((item) => item.category == category).toList();
        }
        if (startDate != null) {
          merged = merged.where((item) => item.date.isAfter(startDate) || item.date.isAtSameMomentAs(startDate)).toList();
        }
        if (endDate != null) {
          merged = merged.where((item) => item.date.isBefore(endDate) || item.date.isAtSameMomentAs(endDate)).toList();
        }

        return Right(merged);
      } catch (_) {
        return const Right([]);
      }
    }

    try {
      final remoteExpenses = await remoteDataSource.getExpenses(
        householdId,
        category: category,
        startDate: startDate,
        endDate: endDate,
      );
      // Cache if full list (no filters)
      if (category == null && startDate == null && endDate == null) {
        await localDataSource.cacheExpenses(householdId, remoteExpenses);
        ExpenseCacheManager.saveExpenses(remoteExpenses);
      }
      final queued = await localDataSource.getOfflineExpenses(householdId: householdId);
      final merged = _mergeExpenses(queued, remoteExpenses);
      return Right(merged);
    } catch (e) {
      try {
        final localExpenses = await localDataSource.getCachedExpenses(householdId);
        final queued = await localDataSource.getOfflineExpenses(householdId: householdId);
        var merged = _mergeExpenses(queued, localExpenses);

        if (category != null) {
          merged = merged.where((item) => item.category == category).toList();
        }
        if (startDate != null) {
          merged = merged.where((item) => item.date.isAfter(startDate) || item.date.isAtSameMomentAs(startDate)).toList();
        }
        if (endDate != null) {
          merged = merged.where((item) => item.date.isBefore(endDate) || item.date.isAtSameMomentAs(endDate)).toList();
        }

        return Right(merged);
      } catch (cacheError) {
        return Left(ServerFailure(message: e.toString()));
      }
    }
  }

  @override
  Future<List<Expense>> getCachedExpenses(String householdId) async {
    if (householdId.isEmpty) return const [];
    try {
      final fromMem = ExpenseCacheManager.getHouseholdExpenses(householdId);
      final cached = fromMem.isNotEmpty
          ? fromMem
          : await localDataSource.getCachedExpenses(householdId);
      final queued = await localDataSource.getOfflineExpenses(householdId: householdId);
      return _mergeExpenses(queued, cached);
    } catch (_) {
      return const [];
    }
  }

  @override
  Stream<Either<Failure, List<Expense>>> watchExpenses(String householdId) async* {
    if (householdId.isEmpty) {
      yield const Right([]);
      return;
    }

    if (householdId == 'demo') {
      try {
        var cached = await localDataSource.getCachedExpenses(householdId);
        if (cached.isEmpty && Hive.isBoxOpen('settings_box')) {
          final raw = Hive.box<dynamic>('settings_box').get('cached_expenses_demo');
          if (raw is List) {
            cached = raw
                .map((item) => ExpenseModel.fromJson(Map<String, dynamic>.from(item as Map)))
                .toList();
            ExpenseCacheManager.saveExpenses(cached);
            unawaited(localDataSource.cacheExpenses(householdId, cached));
          }
        }
        yield Right<Failure, List<Expense>>(cached);
      } catch (_) {
        yield const Right<Failure, List<Expense>>([]);
      }
      return;
    }

    // 1. Immediately yield cached + queued expenses for instant 0ms rendering
    try {
      final fromMem = ExpenseCacheManager.getHouseholdExpenses(householdId);
      final cached = fromMem.isNotEmpty
          ? fromMem
          : await localDataSource.getCachedExpenses(householdId);
      final queued = await localDataSource.getOfflineExpenses(householdId: householdId);
      yield Right<Failure, List<Expense>>(_mergeExpenses(queued, cached));
    } catch (_) {}

    // 2. If online, connect to realtime updates
    final isOnline = NetworkInfoService.lastKnownOnline;
    if (isOnline) {
      yield* remoteDataSource.watchExpenses(householdId).asyncMap((models) async {
        await localDataSource.cacheExpenses(householdId, models);
        ExpenseCacheManager.saveExpenses(models);
        final queued = await localDataSource.getOfflineExpenses(householdId: householdId);
        final merged = _mergeExpenses(queued, models);
        return Right<Failure, List<Expense>>(merged);
      }).handleError((Object error) async* {
        try {
          final cached = await localDataSource.getCachedExpenses(householdId);
          final queued = await localDataSource.getOfflineExpenses(householdId: householdId);
          final merged = _mergeExpenses(queued, cached);
          yield Right<Failure, List<Expense>>(merged);
        } catch (_) {
          yield Left<Failure, List<Expense>>(ServerFailure(message: error.toString()));
        }
      });
    }
  }

  @override
  Future<Either<Failure, Expense>> getExpenseById(String householdId, String expenseId) async {
    if (householdId == 'demo') {
      try {
        final cached = await localDataSource.getCachedExpenses(householdId);
        final expense = cached.firstWhere((e) => e.id == expenseId);
        return Right(expense);
      } catch (_) {
        return const Left(ServerFailure(message: 'Expense not found'));
      }
    }
    try {
      final expense = await remoteDataSource.getExpenseById(householdId, expenseId);
      return Right(expense);
    } on ServerException catch (e) {
      return Left(ServerFailure(message: e.toString()));
    } catch (e) {
      return Left(ServerFailure(message: e.toString()));
    }
  }

  @override
  Future<Either<Failure, void>> createExpense(Expense expense) async {
    var model = ExpenseModel.fromEntity(expense);
    if (model.householdId == 'demo') {
      ExpenseCacheManager.saveExpenses([model]);
      try {
        final currentCached = await localDataSource.getCachedExpenses(model.householdId);
        final updated = [model, ...currentCached.where((e) => e.id != model.id)];
        await localDataSource.cacheExpenses(model.householdId, updated);
        if (Hive.isBoxOpen('settings_box')) {
          await Hive.box<dynamic>('settings_box').put(
            'cached_expenses_demo',
            updated.map((e) => e.toJson()).toList(),
          );
        }
      } catch (_) {}
      DashboardRepositoryImpl.clearCache('demo');
      return const Right(null);
    }
    // Ensure householdId is never empty (fallback to personal or first cached space)
    if (model.householdId.isEmpty) {
      try {
        final box = Hive.box<dynamic>('settings_box');
        final raw = box.get('cached_households');
        if (raw is List && raw.isNotEmpty) {
          final personalMap = raw.firstWhere(
            (h) => (h is Map) && (h['is_personal'] == true || h['name'] == 'Personal'),
            orElse: () => raw.first,
          );
          if (personalMap is Map && personalMap['id'] != null) {
            model = model.copyWith(householdId: personalMap['id'] as String);
          }
        }
      } catch (_) {}
    }

    final isOnline = NetworkInfoService.lastKnownOnline;
    if (!isOnline) {
      // Offline mode: enqueue locally & update cache immediately
      await localDataSource.enqueueOfflineExpense(model);
      ExpenseCacheManager.saveExpenses([model.copyWith(isPendingSync: true)]);
      try {
        final currentCached = await localDataSource.getCachedExpenses(model.householdId);
        final updated = [model.copyWith(isPendingSync: true), ...currentCached.where((e) => e.id != model.id)];
        await localDataSource.cacheExpenses(model.householdId, updated);
      } catch (_) {}
      return const Right(null);
    }

    // Optimistically update local cache immediately so balances and UI compute in 0ms
    ExpenseCacheManager.saveExpenses([model]);
    try {
      final currentCached = await localDataSource.getCachedExpenses(model.householdId);
      final updated = [model, ...currentCached.where((e) => e.id != model.id)];
      await localDataSource.cacheExpenses(model.householdId, updated);
    } catch (_) {}

    try {
      await remoteDataSource.createExpense(model);
      return const Right(null);
    } catch (e) {
      if (NetworkInfoService.isNetworkError(e)) {
        await localDataSource.enqueueOfflineExpense(model);
        try {
          final currentCached = await localDataSource.getCachedExpenses(model.householdId);
          final updated = [model.copyWith(isPendingSync: true), ...currentCached.where((e) => e.id != model.id)];
          await localDataSource.cacheExpenses(model.householdId, updated);
        } catch (_) {}
        return const Right(null);
      }
      return Left(ServerFailure(message: e.toString()));
    }
  }

  @override
  Future<Either<Failure, void>> updateExpense(Expense expense) async {
    final model = ExpenseModel.fromEntity(expense);
    if (model.householdId == 'demo') {
      ExpenseCacheManager.saveExpenses([model]);
      try {
        final currentCached = await localDataSource.getCachedExpenses(model.householdId);
        final updated = [model, ...currentCached.where((e) => e.id != model.id)];
        await localDataSource.cacheExpenses(model.householdId, updated);
        if (Hive.isBoxOpen('settings_box')) {
          await Hive.box<dynamic>('settings_box').put(
            'cached_expenses_demo',
            updated.map((e) => e.toJson()).toList(),
          );
        }
      } catch (_) {}
      DashboardRepositoryImpl.clearCache('demo');
      return const Right(null);
    }
    final isOnline = NetworkInfoService.lastKnownOnline;
    if (!isOnline) {
      await localDataSource.enqueueOfflineExpense(model);
      ExpenseCacheManager.saveExpenses([model.copyWith(isPendingSync: true)]);
      try {
        final currentCached = await localDataSource.getCachedExpenses(model.householdId);
        final updated = [model.copyWith(isPendingSync: true), ...currentCached.where((e) => e.id != model.id)];
        await localDataSource.cacheExpenses(model.householdId, updated);
      } catch (_) {}
      return const Right(null);
    }

    // Optimistically update local cache immediately so balances and UI compute in 0ms
    ExpenseCacheManager.saveExpenses([model]);
    try {
      final currentCached = await localDataSource.getCachedExpenses(model.householdId);
      final updated = [model, ...currentCached.where((e) => e.id != model.id)];
      await localDataSource.cacheExpenses(model.householdId, updated);
    } catch (_) {}

    try {
      await remoteDataSource.updateExpense(model);
      return const Right(null);
    } catch (e) {
      if (NetworkInfoService.isNetworkError(e)) {
        await localDataSource.enqueueOfflineExpense(model);
        try {
          final currentCached = await localDataSource.getCachedExpenses(model.householdId);
          final updated = [model.copyWith(isPendingSync: true), ...currentCached.where((e) => e.id != model.id)];
          await localDataSource.cacheExpenses(model.householdId, updated);
        } catch (_) {}
        return const Right(null);
      }
      return Left(ServerFailure(message: e.toString()));
    }
  }

  @override
  Future<Either<Failure, void>> deleteExpense(String householdId, String expenseId) async {
    await localDataSource.removeOfflineExpense(expenseId);
    ExpenseCacheManager.removeExpense(expenseId, householdId);
    DashboardRepositoryImpl.clearCache(householdId);
    BudgetService.clearHouseholdCache(householdId);
    BudgetService.clearCache();

    double deletedAmount = 0.0;
    String deletedCategory = '';
    try {
      final currentCached = await localDataSource.getCachedExpenses(householdId);
      final match = currentCached.where((e) => e.id == expenseId).firstOrNull;
      if (match != null) {
        deletedAmount = match.amount;
        deletedCategory = match.category;
      }
      final updated = currentCached.where((e) => e.id != expenseId).toList();
      await localDataSource.cacheExpenses(householdId, updated);
      if (updated.isEmpty) {
        if (Hive.isBoxOpen('settings_box')) {
          await Hive.box<dynamic>('settings_box').delete('cached_settlements_$householdId');
        }
      }
    } catch (_) {}

    AppEventBus.emit(ExpenseDeletedEvent(
      householdId: householdId,
      expenseId: expenseId,
      amount: deletedAmount,
      category: deletedCategory,
    ));

    if (householdId == 'demo') {
      try {
        final currentCached = await localDataSource.getCachedExpenses(householdId);
        final updated = currentCached.where((e) => e.id != expenseId).toList();
        await localDataSource.cacheExpenses(householdId, updated);
        if (Hive.isBoxOpen('settings_box')) {
          await Hive.box<dynamic>('settings_box').put(
            'cached_expenses_demo',
            updated.map((e) => e.toJson()).toList(),
          );
        }
      } catch (_) {}
      DashboardRepositoryImpl.clearCache('demo');
      return const Right(null);
    }

    final isOnline = NetworkInfoService.lastKnownOnline;
    if (!isOnline) {
      return const Right(null);
    }

    try {
      await remoteDataSource.deleteExpense(householdId, expenseId);
      unawaited(sl<SettlementService>().reconcileCompletedSettlements(householdId));
      return const Right(null);
    } catch (e) {
      if (NetworkInfoService.isNetworkError(e)) {
        return const Right(null);
      }
      return Left(ServerFailure(message: e.toString()));
    }
  }
}
