import 'dart:async';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:injectable/injectable.dart';
import 'package:hive_ce_flutter/hive_flutter.dart';
import 'package:homehq/core/constants/category_constants.dart';
import 'package:homehq/core/error/exceptions.dart';
import 'package:homehq/core/services/network_info_service.dart';
import 'package:homehq/core/di/injection.dart';
import 'package:homehq/core/services/settlement_service.dart';
import 'package:homehq/features/dashboard/domain/entities/dashboard_summary.dart';
import 'package:homehq/features/expense/data/models/expense_model.dart';

abstract class DashboardRemoteDataSource {
  Future<DashboardSummary> getDashboardSummary(String householdId);
  Stream<DashboardSummary> watchDashboardSummary(String householdId);
}

@LazySingleton(as: DashboardRemoteDataSource)
class DashboardRemoteDataSourceImpl implements DashboardRemoteDataSource {
  final SupabaseClient _supabase;

  DashboardRemoteDataSourceImpl(this._supabase);

  DateTime? _getHouseholdJoinedAtFromCache(String householdId) {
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
                  final currentUserId = _supabase.auth.currentUser?.id;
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

  Future<DateTime?> _getUserJoinedAtFilter(String householdId) async {
    final cached = _getHouseholdJoinedAtFromCache(householdId);
    if (cached != null) return cached;

    try {
      final user = _supabase.auth.currentUser;
      if (user == null) return null;
      final m = await _supabase
          .from('household_members')
          .select('role, joined_at, households(created_by, name)')
          .eq('household_id', householdId)
          .eq('user_id', user.id)
          .maybeSingle();
      if (m != null && m['joined_at'] != null) {
        final hh = m['households'] as Map<String, dynamic>?;
        final name = (hh?['name'] as String? ?? '').toLowerCase();
        if (name == 'personal') return null;
        final createdBy = (hh?['created_by'] as String? ?? '').trim();
        final role = (m['role'] as String? ?? '').toLowerCase();
        if ((createdBy.isNotEmpty && createdBy == user.id) || role == 'admin') {
          return null;
        }
        return DateTime.tryParse(m['joined_at'].toString());
      }
    } catch (_) {}
    return null;
  }

  Future<DashboardSummary> _computeSummaryLocal(String householdId) async {
    try {
      unawaited(sl<SettlementService>().reconcileCompletedSettlements(householdId));
    } catch (_) {}

    final now = DateTime.now();
    final startOf30Days = now.subtract(const Duration(days: 30));
    final startOf7Days = now.subtract(const Duration(days: 7));
    final startOfToday = DateTime(now.year, now.month, now.day);
    final startOfMonth = DateTime(now.year, now.month, 1);
    final queryStartDate = startOf30Days.isBefore(startOfMonth) ? startOf30Days : startOfMonth;
    final joinedAt = await _getUserJoinedAtFilter(householdId);

    List<ExpenseModel> recentExpenses = [];
    List<ExpenseModel> monthlyExpenses = [];

    final isOnline = NetworkInfoService.lastKnownOnline;
    if (isOnline) {
      try {
        // Fetch recent 5 expenses (no date limit)
        final recentData = await _supabase
            .from('expenses').select().eq('household_id', householdId).order('date', ascending: false)
            .limit(5)
            .timeout(const Duration(milliseconds: 2500));

        // Fetch all expenses from last 30 days and current calendar month
        final monthlyData = await _supabase
            .from('expenses').select().eq('household_id', householdId).gte('date', queryStartDate.toIso8601String())
            .timeout(const Duration(milliseconds: 2500));

        recentExpenses = recentData.map((e) => ExpenseModel.fromSupabase(e)).toList();
        monthlyExpenses = monthlyData.map((e) => ExpenseModel.fromSupabase(e)).toList();
      } catch (_) {
        // Offline fallback: load from local Hive cache
        try {
          final box = Hive.box<dynamic>('expenses_box');
          final raw = box.get('cached_expenses_$householdId');
          if (raw is List) {
            final allCached = raw.map((item) => ExpenseModel.fromJson(Map<String, dynamic>.from(item as Map))).toList();
            allCached.sort((a, b) => b.date.compareTo(a.date));
            recentExpenses = allCached.take(5).toList();
            monthlyExpenses = allCached.where((e) => e.date.isAfter(queryStartDate) || e.date.isAtSameMomentAs(queryStartDate)).toList();
          }
        } catch (_) {}
      }
    } else {
      // Offline mode: load from local Hive cache immediately in 0ms
      try {
        final box = Hive.box<dynamic>('expenses_box');
        final raw = box.get('cached_expenses_$householdId');
        if (raw is List) {
          final allCached = raw.map((item) => ExpenseModel.fromJson(Map<String, dynamic>.from(item as Map))).toList();
          allCached.sort((a, b) => b.date.compareTo(a.date));
          recentExpenses = allCached.take(5).toList();
          monthlyExpenses = allCached.where((e) => e.date.isAfter(queryStartDate) || e.date.isAtSameMomentAs(queryStartDate)).toList();
        }
      } catch (_) {}
    }

    DateTime? effectiveJoinedAt = joinedAt;
    if (effectiveJoinedAt == null) {
      try {
        final user = _supabase.auth.currentUser;
        if (user != null && Hive.isBoxOpen('settings_box')) {
          final box = Hive.box<dynamic>('settings_box');
          final raw = box.get('cached_members_$householdId');
          if (raw is List) {
            for (final item in raw) {
              final map = Map<String, dynamic>.from(item as Map);
              if (map['uid'] == user.id || map['user_id'] == user.id) {
                final j = map['joined_at'] ?? map['joinedAt'];
                if (j != null) effectiveJoinedAt = DateTime.tryParse(j.toString());
                break;
              }
            }
          }
        }
      } catch (_) {}
    }

    if (effectiveJoinedAt != null) {
      final uid = _supabase.auth.currentUser?.id;
      recentExpenses.removeWhere((e) =>
          (uid == null || !e.paidBy.containsKey(uid)) &&
          e.createdAt.isBefore(effectiveJoinedAt!.subtract(const Duration(minutes: 5))));
      monthlyExpenses.removeWhere((e) =>
          (uid == null || !e.paidBy.containsKey(uid)) &&
          e.createdAt.isBefore(effectiveJoinedAt!.subtract(const Duration(minutes: 5))));
    }

    double totalMonth = 0;
    double totalToday = 0;
    double totalWeek = 0;
    int totalCountThisMonth = 0;
    final catMap = <String, double>{};
    final dailySpendingMap = <String, double>{};

    final daysInCurrentMonth = DateTime(now.year, now.month + 1, 0).day;
    for (int d = 1; d <= daysInCurrentMonth; d++) {
      final dateStr = '${now.year}-${now.month.toString().padLeft(2, '0')}-${d.toString().padLeft(2, '0')}';
      dailySpendingMap[dateStr] = 0.0;
    }

    for (var i = 0; i <= 29; i++) {
      final d = now.subtract(Duration(days: i));
      final dateStr = '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
      dailySpendingMap[dateStr] = 0.0;
    }

    final currentUserId = _supabase.auth.currentUser?.id;
    
    // Hide settlements from Recent Expenses entirely so they act purely as silent background balance transfers
    recentExpenses.removeWhere((e) =>
        e.category.trim().toLowerCase() == 'settlement' ||
        e.title.trim().toLowerCase() == 'payment');

    final genuineMonthly = monthlyExpenses.where((e) =>
        e.category.trim().toLowerCase() != 'settlement' &&
        e.title.trim().toLowerCase() != 'payment').toList();

    // If there are no genuine expenses in this space for the month, all spending metrics are strictly 0!
    if (genuineMonthly.isEmpty) {
      try {
        if (recentExpenses.isEmpty && Hive.isBoxOpen('settings_box')) {
          unawaited(Hive.box<dynamic>('settings_box').delete('cached_settlements_$householdId'));
        }
      } catch (_) {}

      final dailyList = dailySpendingMap.entries
          .map((e) => DailySpending(date: DateTime.parse(e.key), amount: 0.0))
          .toList()
        ..sort((a, b) => a.date.compareTo(b.date));

      return DashboardSummary(
        totalSpentThisMonth: 0.0,
        totalSpentToday: 0.0,
        totalSpentThisWeek: 0.0,
        spendingByCategory: const {},
        dailySpending: dailyList,
        recentExpenses: recentExpenses,
        totalExpensesThisMonth: 0,
        averageDailySpending: 0.0,
      );
    }

    List<Map<String, dynamic>> settlements = const [];
    try {
      settlements = sl<SettlementService>().getCachedCompletedSettlements(householdId);
    } catch (_) {}

    for (final expense in genuineMonthly) {
      double myContribution = 0.0;
      if (currentUserId != null) {
        final myShare = (expense.splits[currentUserId] as num?)?.toDouble() ?? 0.0;
        final myPaid = (expense.paidBy[currentUserId] as num?)?.toDouble() ?? 0.0;

        if (expense.isSettled) {
          // Settled expense: all dues have been paid back!
          // The user's actual spending is their own split share
          myContribution = myShare > 0 ? myShare : myPaid;
        } else if (expense.paidBy.containsKey(currentUserId)) {
          // Unsettled expense where user paid upfront:
          // User's out-of-pocket spending transitions from myPaid down towards myShare as reimbursements are received
          double reimbursements = 0.0;
          for (final s in settlements) {
            final status = s['status']?.toString();
            if (status != null && status != 'completed') continue;
            final paidTo = s['paid_to']?.toString();
            final paidBy = s['paid_by']?.toString();
            if (paidTo != currentUserId) continue;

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
          if (reimbursements > 0 && myPaid > myShare && myShare > 0) {
            myContribution = (myPaid - reimbursements).clamp(myShare, myPaid);
          } else {
            myContribution = myPaid;
          }
        } else if (expense.splits.containsKey(currentUserId)) {
          // User participated in split but someone else paid upfront.
          // User's spending on this expense is what they have repaid
          double mySettled = 0.0;
          for (final s in settlements) {
            final status = s['status']?.toString();
            if (status != null && status != 'completed') continue;
            if (s['paid_by'] != currentUserId) continue;
            final dateStr = s['updated_at'] ?? s['created_at'];
            final sDate = dateStr != null ? DateTime.tryParse(dateStr.toString())?.toUtc() : null;
            // Settlement must have occurred AFTER or at the time this expense was created!
            if (sDate != null && sDate.isBefore(expense.createdAt.toUtc().subtract(const Duration(seconds: 5)))) {
              continue;
            }
            mySettled += (s['amount'] as num?)?.toDouble() ?? 0.0;
          }
          myContribution = (mySettled).clamp(0.0, myShare);
        }
      } else {
        myContribution = expense.amount;
      }

      if (myContribution <= 0.0) continue;

      final bool isThisMonth = expense.date.year == now.year && expense.date.month == now.month;
      if (isThisMonth) {
        totalMonth += myContribution;
        totalCountThisMonth++;
        final effectiveCategory = ExpenseCategoryExtension.normalize(expense.category);
        catMap[effectiveCategory] = (catMap[effectiveCategory] ?? 0) + myContribution;
        if (catMap[effectiveCategory]! <= 0) {
          catMap.remove(effectiveCategory);
        }
      }
      
      if (expense.date.isAfter(startOfToday) || expense.date.isAtSameMomentAs(startOfToday)) {
        totalToday += myContribution;
      }
      if (expense.date.isAfter(startOf7Days)) {
        totalWeek += myContribution;
      }
      
      final dateStr = '${expense.date.year}-${expense.date.month.toString().padLeft(2, '0')}-${expense.date.day.toString().padLeft(2, '0')}';
      if (dailySpendingMap.containsKey(dateStr)) {
        dailySpendingMap[dateStr] = (dailySpendingMap[dateStr]! + myContribution);
        if (dailySpendingMap[dateStr]! < 0) dailySpendingMap[dateStr] = 0.0;
      }
    }

    // Safety: ensure Settlement and Payment are never present in catMap
    catMap.remove('Settlement');
    catMap.remove('settlement');
    catMap.remove('Payment');
    catMap.remove('payment');

    if (totalMonth < 0) totalMonth = 0;
    if (totalToday < 0) totalToday = 0;
    if (totalWeek < 0) totalWeek = 0;

    final dailyList = dailySpendingMap.entries
        .map((e) => DailySpending(date: DateTime.parse(e.key), amount: e.value))
        .toList()
      ..sort((a, b) => a.date.compareTo(b.date));

    // Daily average based on days passed this month, not total days in month.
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

  @override
  Future<DashboardSummary> getDashboardSummary(String householdId) async {
    try {
      return await _computeSummaryLocal(householdId);
    } catch (e) {
      throw ServerException(message: e.toString());
    }
  }

  @override
  Stream<DashboardSummary> watchDashboardSummary(String householdId) {
    try {
      final controller = StreamController<DashboardSummary>();
      Future<void> fetch() async {
        try {
          final summary = await _computeSummaryLocal(householdId);
          if (!controller.isClosed) controller.add(summary);
        } catch (e) {
          if (!controller.isClosed) controller.addError(ServerException(message: e.toString()));
        }
      }
      fetch();
      
      if (NetworkInfoService.lastKnownOnline) {
        try {
          Timer? debounceTimer;
          void debouncedFetch() {
            debounceTimer?.cancel();
            debounceTimer = Timer(const Duration(milliseconds: 400), () {
              fetch();
            });
          }

          final channel = _supabase.channel('dashboard-$householdId')
            .onPostgresChanges(
              event: PostgresChangeEvent.all,
              schema: 'public',
              table: 'expenses',
              filter: PostgresChangeFilter(
                type: PostgresChangeFilterType.eq,
                column: 'household_id',
                value: householdId,
              ),
              callback: (payload) {
                debouncedFetch();
              },
            )
            .onPostgresChanges(
              event: PostgresChangeEvent.all,
              schema: 'public',
              table: 'settlements',
              filter: PostgresChangeFilter(
                type: PostgresChangeFilterType.eq,
                column: 'household_id',
                value: householdId,
              ),
              callback: (payload) {
                debouncedFetch();
              },
            ).subscribe();
          controller.onCancel = () {
            debounceTimer?.cancel();
            _supabase.removeChannel(channel);
          };
        } catch (_) {}
      }
      return controller.stream;
    } catch (e) {
      throw ServerException(message: e.toString());
    }
  }
}
