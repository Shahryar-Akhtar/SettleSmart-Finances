import 'package:hive_ce/hive.dart';
import 'package:injectable/injectable.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:homehq/core/error/exceptions.dart';
import 'package:homehq/features/expense/data/models/expense_model.dart';

abstract class ExpenseLocalDataSource {
  Future<void> cacheExpenses(String householdId, List<ExpenseModel> expenses);
  Future<List<ExpenseModel>> getCachedExpenses(String householdId);
  Future<void> clearCache(String householdId);
  Future<void> enqueueOfflineExpense(ExpenseModel expense);
  Future<List<ExpenseModel>> getOfflineExpenses({String? householdId});
  Future<void> removeOfflineExpense(String id);
  Future<bool> hasOfflineExpenses();
}

@LazySingleton(as: ExpenseLocalDataSource)
class ExpenseLocalDataSourceImpl implements ExpenseLocalDataSource {
  final Box<dynamic> _box;

  ExpenseLocalDataSourceImpl(this._box);

  String _getCacheKey(String householdId) => 'cached_expenses_$householdId';
  static const String _offlineQueueKey = 'offline_expenses_queue';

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
  Future<void> cacheExpenses(String householdId, List<ExpenseModel> expenses) async {
    try {
      final jsonList = expenses
          .where((e) =>
              e.category.trim().toLowerCase() != 'settlement' &&
              e.title.trim().toLowerCase() != 'payment')
          .map((e) => e.toJson())
          .toList();
      await _box.put(_getCacheKey(householdId), jsonList);
    } catch (e) {
      throw CacheException(message: e.toString());
    }
  }

  @override
  Future<List<ExpenseModel>> getCachedExpenses(String householdId) async {
    try {
      final raw = _box.get(_getCacheKey(householdId));
      if (raw != null && raw is List) {
        final joinedAt = _getHouseholdJoinedAt(householdId);
        return raw
            .map((item) {
              final map = Map<String, dynamic>.from(item as Map);
              return ExpenseModel.fromJson(map);
            })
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
      }
      return [];
    } catch (e) {
      throw CacheException(message: e.toString());
    }
  }

  @override
  Future<void> clearCache(String householdId) async {
    try {
      await _box.delete(_getCacheKey(householdId));
    } catch (e) {
      throw CacheException(message: e.toString());
    }
  }

  @override
  Future<void> enqueueOfflineExpense(ExpenseModel expense) async {
    try {
      final raw = _box.get(_offlineQueueKey);
      final List<dynamic> list = raw is List ? List<dynamic>.from(raw) : <dynamic>[];
      final expenseToSave = expense.copyWith(isPendingSync: true);
      // Remove any duplicate if exists
      list.removeWhere((item) => (item is Map) && (item['id'] == expense.id));
      list.add(ExpenseModel.fromEntity(expenseToSave).toJson());
      await _box.put(_offlineQueueKey, list);
    } catch (e) {
      throw CacheException(message: e.toString());
    }
  }

  @override
  Future<List<ExpenseModel>> getOfflineExpenses({String? householdId}) async {
    try {
      final raw = _box.get(_offlineQueueKey);
      if (raw is List) {
        final models = raw.map((item) {
          final map = Map<String, dynamic>.from(item as Map);
          map['isPendingSync'] = true;
          return ExpenseModel.fromJson(map);
        }).toList();

        if (householdId != null && householdId.isNotEmpty) {
          return models.where((e) => e.householdId == householdId).toList();
        }
        return models;
      }
      return [];
    } catch (e) {
      return [];
    }
  }

  @override
  Future<void> removeOfflineExpense(String id) async {
    try {
      final raw = _box.get(_offlineQueueKey);
      if (raw is List) {
        final list = List<dynamic>.from(raw);
        list.removeWhere((item) => (item is Map) && (item['id'] == id));
        await _box.put(_offlineQueueKey, list);
      }
    } catch (e) {
      throw CacheException(message: e.toString());
    }
  }

  @override
  Future<bool> hasOfflineExpenses() async {
    try {
      final raw = _box.get(_offlineQueueKey);
      return raw is List && raw.isNotEmpty;
    } catch (_) {
      return false;
    }
  }
}
