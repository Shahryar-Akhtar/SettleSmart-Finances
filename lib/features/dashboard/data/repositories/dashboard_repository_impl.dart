import 'package:fpdart/fpdart.dart';
import 'package:hive_ce_flutter/hive_flutter.dart';
import 'package:injectable/injectable.dart';
import 'package:homehq/core/error/exceptions.dart';
import 'package:homehq/core/error/failures.dart';
import 'package:homehq/features/dashboard/data/datasources/dashboard_remote_data_source.dart';
import 'package:homehq/features/dashboard/domain/entities/dashboard_summary.dart';
import 'package:homehq/features/dashboard/domain/repositories/dashboard_repository.dart';
import 'package:homehq/features/expense/data/models/expense_model.dart';
import 'package:homehq/features/expense/domain/entities/expense.dart';
import 'package:homehq/features/expense/domain/utils/expense_cache_manager.dart';

@LazySingleton(as: DashboardRepository)
class DashboardRepositoryImpl implements DashboardRepository {
  final DashboardRemoteDataSource remoteDataSource;
  static final Map<String, DashboardSummary> _summaryCache = {};

  static void clearCache([String? householdId]) {
    if (householdId != null && householdId.isNotEmpty) {
      _summaryCache.remove(householdId);
    } else {
      _summaryCache.clear();
    }
  }

  static DashboardSummary _computeDemoSummary() {
    final now = DateTime.now();
    final startOf30Days = now.subtract(const Duration(days: 30));
    final startOf7Days = now.subtract(const Duration(days: 7));
    final startOfToday = DateTime(now.year, now.month, now.day);

    List<Expense> allDemoExpenses = [];
    try {
      allDemoExpenses = List<Expense>.from(ExpenseCacheManager.getHouseholdExpenses('demo'));
      if (allDemoExpenses.isEmpty) {
        dynamic raw;
        if (Hive.isBoxOpen('settings_box')) {
          raw = Hive.box<dynamic>('settings_box').get('cached_expenses_demo');
        }
        if (raw == null && Hive.isBoxOpen('expenses_box')) {
          raw = Hive.box<dynamic>('expenses_box').get('cached_expenses_demo');
        }
        if (raw is List) {
          allDemoExpenses = raw
              .map((item) => ExpenseModel.fromJson(Map<String, dynamic>.from(item as Map)))
              .toList();
        }
      }
    } catch (_) {}

    allDemoExpenses.sort((a, b) => b.date.compareTo(a.date));
    final recentExpenses = allDemoExpenses.take(5).toList();

    double totalMonth = 0;
    double totalToday = 0;
    double totalWeek = 0;
    int totalCountThisMonth = 0;
    final catMap = <String, double>{};
    final dailySpendingMap = <String, double>{};

    final daysInCurrentMonth = DateTime(now.year, now.month + 1, 0).day;
    for (int d = 1; d <= daysInCurrentMonth; d++) {
      final dateStr =
          '${now.year}-${now.month.toString().padLeft(2, '0')}-${d.toString().padLeft(2, '0')}';
      dailySpendingMap[dateStr] = 0.0;
    }

    for (var i = 0; i <= 29; i++) {
      final d = now.subtract(Duration(days: i));
      final dateStr =
          '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
      dailySpendingMap[dateStr] = 0.0;
    }

    final startOfMonth = DateTime(now.year, now.month, 1);
    final queryStartDate = startOf30Days.isBefore(startOfMonth) ? startOf30Days : startOfMonth;
    final monthlyExpenses =
        allDemoExpenses.where((e) => e.date.isAfter(queryStartDate) || e.date.isAtSameMomentAs(queryStartDate)).toList();

    for (final exp in monthlyExpenses) {
      final amount = exp.amount;
      final bool isThisMonth = exp.date.year == now.year && exp.date.month == now.month;
      if (isThisMonth) {
        totalMonth += amount;
        totalCountThisMonth++;
        catMap[exp.category] = (catMap[exp.category] ?? 0.0) + amount;
      }

      if (!exp.date.isBefore(startOfToday)) {
        totalToday += amount;
      }
      if (exp.date.isAfter(startOf7Days)) {
        totalWeek += amount;
      }

      final dateStr =
          '${exp.date.year}-${exp.date.month.toString().padLeft(2, '0')}-${exp.date.day.toString().padLeft(2, '0')}';
      if (dailySpendingMap.containsKey(dateStr)) {
        dailySpendingMap[dateStr] = (dailySpendingMap[dateStr] ?? 0.0) + amount;
      }
    }

    final dailyList = dailySpendingMap.entries
        .map((entry) => DailySpending(date: DateTime.parse(entry.key), amount: entry.value))
        .toList()
      ..sort((a, b) => a.date.compareTo(b.date));

    final int daysPassed = now.day;
    final avgDaily = (daysPassed > 0 && totalMonth > 0) ? (totalMonth / daysPassed) : 0.0;

    return DashboardSummary(
      totalSpentThisMonth: totalMonth,
      totalSpentToday: totalToday,
      totalSpentThisWeek: totalWeek,
      spendingByCategory: catMap,
      dailySpending: dailyList,
      recentExpenses: recentExpenses,
      totalExpensesThisMonth: totalCountThisMonth,
      averageDailySpending: avgDaily,
    );
  }

  DashboardRepositoryImpl(this.remoteDataSource);

  @override
  Future<Either<Failure, DashboardSummary>> getDashboardSummary(String householdId) async {
    if (householdId == 'demo') {
      final summary = _computeDemoSummary();
      _summaryCache[householdId] = summary;
      return Right(summary);
    }

    try {
      final summary = await remoteDataSource.getDashboardSummary(householdId);
      _summaryCache[householdId] = summary;
      return Right(summary);
    } on ServerException catch (e) {
      if (_summaryCache.containsKey(householdId)) {
        return Right(_summaryCache[householdId]!);
      }
      return Left(ServerFailure(message: e.message));
    } catch (e) {
      if (_summaryCache.containsKey(householdId)) {
        return Right(_summaryCache[householdId]!);
      }
      return Left(ServerFailure(message: e.toString()));
    }
  }

  @override
  Stream<Either<Failure, DashboardSummary>> watchDashboardSummary(String householdId) {
    if (householdId == 'demo') {
      final summary = _computeDemoSummary();
      _summaryCache[householdId] = summary;
      return Stream.value(Right(summary));
    }

    return remoteDataSource.watchDashboardSummary(householdId).map(
      (summary) {
        _summaryCache[householdId] = summary;
        return Right<Failure, DashboardSummary>(summary);
      },
    ).handleError((Object e) async* {
      if (_summaryCache.containsKey(householdId)) {
        yield Right<Failure, DashboardSummary>(_summaryCache[householdId]!);
      } else {
        yield Left<Failure, DashboardSummary>(ServerFailure(message: e.toString()));
      }
    });
  }
}
