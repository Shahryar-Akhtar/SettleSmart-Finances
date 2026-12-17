import 'dart:async';
import 'dart:convert';
import 'package:hive_ce_flutter/hive_flutter.dart';
import 'package:supabase_flutter/supabase_flutter.dart' hide AuthException;
import 'package:injectable/injectable.dart';
import 'package:homehq/core/error/exceptions.dart';
import 'package:homehq/features/expense/data/models/expense_model.dart';

abstract class ExpenseRemoteDataSource {
  Future<List<ExpenseModel>> getExpenses(String householdId, {String? category, DateTime? startDate, DateTime? endDate});
  Stream<List<ExpenseModel>> watchExpenses(String householdId);
  Future<ExpenseModel> getExpenseById(String householdId, String expenseId);
  Future<void> createExpense(ExpenseModel expense);
  Future<void> updateExpense(ExpenseModel expense);
  Future<void> deleteExpense(String householdId, String expenseId);
}

@LazySingleton(as: ExpenseRemoteDataSource)
class ExpenseRemoteDataSourceImpl implements ExpenseRemoteDataSource {
  final SupabaseClient _supabase;

  ExpenseRemoteDataSourceImpl(this._supabase);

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

    // Fast-path for personal space: Personal spaces never filter by joined_at
    try {
      if (Hive.isBoxOpen('settings_box')) {
        final box = Hive.box<dynamic>('settings_box');
        final profileRaw = box.get('cached_user_profile');
        if (profileRaw != null) {
          Map<String, dynamic>? pMap;
          if (profileRaw is String) {
            pMap = jsonDecode(profileRaw) as Map<String, dynamic>?;
          } else if (profileRaw is Map) {
            pMap = Map<String, dynamic>.from(profileRaw);
          }
          final personalHid = (pMap?['personal_household_id'] ?? pMap?['personalHouseholdId'])?.toString();
          if (personalHid != null && personalHid == householdId) {
            return null;
          }
        }
      }
    } catch (_) {}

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

  @override
  Future<List<ExpenseModel>> getExpenses(
    String householdId, {
    String? category,
    DateTime? startDate,
    DateTime? endDate,
  }) async {
    try {
      final joinedAt = await _getUserJoinedAtFilter(householdId);
      var query = _supabase.from('expenses').select().eq('household_id', householdId);
      if (category != null) query = query.eq('category', category);
      if (startDate != null) query = query.gte('date', startDate.toIso8601String());
      if (endDate != null) query = query.lte('date', endDate.toIso8601String());
      final data = await query.order('date', ascending: false).order('created_at', ascending: false);
      return data
          .map((e) => ExpenseModel.fromSupabase(e))
          .where((e) =>
              e.category.trim().toLowerCase() != 'settlement' &&
              e.title.trim().toLowerCase() != 'payment')
          .where((e) {
            final currentUserId = _supabase.auth.currentUser?.id;
            if (currentUserId != null && e.paidBy.containsKey(currentUserId)) {
              return true;
            }
            if (joinedAt != null && e.createdAt.isBefore(joinedAt.subtract(const Duration(minutes: 5)))) {
              return false;
            }
            return true;
          })
          .toList();
    } catch (e) {
      throw ServerException(message: e.toString());
    }
  }

  @override
  Stream<List<ExpenseModel>> watchExpenses(String householdId) {
    try {
      final controller = StreamController<List<ExpenseModel>>();
      Future<void> fetch() async {
        try {
          final joinedAt = await _getUserJoinedAtFilter(householdId);
          final data = await _supabase
              .from('expenses')
              .select()
              .eq('household_id', householdId)
              .order('date', ascending: false)
              .order('created_at', ascending: false);
          if (!controller.isClosed) {
            final filtered = data
                .map((e) => ExpenseModel.fromSupabase(e))
                .where((e) =>
                    e.category.trim().toLowerCase() != 'settlement' &&
                    e.title.trim().toLowerCase() != 'payment')
                .where((e) {
                  final currentUserId = _supabase.auth.currentUser?.id;
                  if (currentUserId != null && e.paidBy.containsKey(currentUserId)) {
                    return true;
                  }
                  if (joinedAt != null && e.createdAt.isBefore(joinedAt.subtract(const Duration(minutes: 5)))) {
                    return false;
                  }
                  return true;
                })
                .toList();
            controller.add(filtered);
          }
        } catch (e) {
          if (!controller.isClosed) controller.addError(ServerException(message: e.toString()));
        }
      }
      fetch();
      Timer? debounceTimer;
      void debouncedFetch() {
        debounceTimer?.cancel();
        debounceTimer = Timer(const Duration(milliseconds: 400), () {
          fetch();
        });
      }

      final channel = _supabase.channel('expenses-$householdId')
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
        ).subscribe();
      controller.onCancel = () {
        debounceTimer?.cancel();
        _supabase.removeChannel(channel);
      };
      return controller.stream;
    } catch (e) {
      throw ServerException(message: e.toString());
    }
  }

  @override
  Future<ExpenseModel> getExpenseById(String householdId, String expenseId) async {
    try {
      final data = await _supabase.from('expenses').select().eq('id', expenseId).eq('household_id', householdId).single();
      return ExpenseModel.fromSupabase(data);
    } catch (e) {
      if (e is ServerException) rethrow;
      throw ServerException(message: e.toString());
    }
  }

  @override
  Future<void> createExpense(ExpenseModel expense) async {
    try {
      await _supabase.from('expenses').insert(expense.toSupabase());
    } catch (e) {
      throw ServerException(message: e.toString());
    }
  }

  @override
  Future<void> updateExpense(ExpenseModel expense) async {
    try {
      await _supabase.from('expenses').update(expense.toSupabase()).eq('id', expense.id);
    } catch (e) {
      throw ServerException(message: e.toString());
    }
  }

  @override
  Future<void> deleteExpense(String householdId, String expenseId) async {
    try {
      await _supabase.from('expenses').delete().eq('id', expenseId).eq('household_id', householdId);
    } catch (e) {
      throw ServerException(message: e.toString());
    }
  }
}
