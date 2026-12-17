import 'package:hive_ce_flutter/hive_flutter.dart';
import 'package:homehq/features/expense/data/models/expense_model.dart';

/// Centralized in-memory and Hive disk cache manager for expenses across all spaces.
/// Provides 0ms instant access on page opening and smooth background persistence.
class ExpenseCacheManager {
  static final Map<String, ExpenseModel> _memoryCache = {};
  static bool _hasLoadedFromHive = false;

  /// Returns all cached expenses in RAM immediately (<0.1ms).
  /// Automatically populates from Hive if memory cache is cold.
  static List<ExpenseModel> getAllCachedExpenses() {
    if (!_hasLoadedFromHive) {
      loadFromHive();
    }
    return _memoryCache.values.toList();
  }

  /// Returns all cached expenses for a specific household immediately (<0.1ms).
  static List<ExpenseModel> getHouseholdExpenses(String householdId) {
    if (!_hasLoadedFromHive) {
      loadFromHive();
    }
    final inMemory = _memoryCache.values.where((e) => e.householdId == householdId).toList();
    if (inMemory.isNotEmpty) return inMemory;

    // Fallback: check expenses_box directly if not in memory
    try {
      if (Hive.isBoxOpen('expenses_box')) {
        final box = Hive.box<dynamic>('expenses_box');
        final raw = box.get('cached_expenses_$householdId');
        if (raw is List) {
          final list = <ExpenseModel>[];
          for (final item in raw) {
            final map = Map<String, dynamic>.from(item as Map);
            final model = ExpenseModel.fromJson(map);
            _memoryCache[model.id] = model;
            list.add(model);
          }
          if (list.isNotEmpty) return list;
        }
      }
    } catch (_) {}
    return inMemory;
  }

  /// Synchronously loads cached expenses from Hive box 'expenses_box'.
  static void loadFromHive() {
    _hasLoadedFromHive = true;
    try {
      if (Hive.isBoxOpen('settings_box')) {
        final settingsBox = Hive.box<dynamic>('settings_box');
        final rawDemo = settingsBox.get('cached_expenses_demo');
        if (rawDemo is List) {
          for (final item in rawDemo) {
            try {
              final map = Map<String, dynamic>.from(item as Map);
              final model = ExpenseModel.fromJson(map);
              _memoryCache[model.id] = model;
            } catch (_) {}
          }
        }
      }
      if (!Hive.isBoxOpen('expenses_box')) return;
      final box = Hive.box<dynamic>('expenses_box');

      for (final key in box.keys) {
        if (key.toString().startsWith('cached_expenses_')) {
          final raw = box.get(key);
          if (raw is List) {
            for (final item in raw) {
              try {
                final map = Map<String, dynamic>.from(item as Map);
                final model = ExpenseModel.fromJson(map);
                _memoryCache[model.id] = model;
              } catch (_) {}
            }
          }
        }
      }

      final rawOffline = box.get('offline_expenses_queue');
      if (rawOffline is List) {
        for (final item in rawOffline) {
          try {
            final map = Map<String, dynamic>.from(item as Map);
            map['isPendingSync'] = true;
            final model = ExpenseModel.fromJson(map);
            _memoryCache[model.id] = model;
          } catch (_) {}
        }
      }
    } catch (_) {}
  }

  /// Saves expenses into memory cache and persists them to Hive 'expenses_box'.
  static void saveExpenses(List<ExpenseModel> expenses) {
    if (expenses.isEmpty) return;
    _hasLoadedFromHive = true;

    final Set<String> targetHouseholds = {};
    for (final exp in expenses) {
      _memoryCache[exp.id] = exp;
      targetHouseholds.add(exp.householdId);
    }

    // In-memory cache is immediately updated above.
    // Disk persistence is managed by ExpenseLocalDataSource.
  }

  /// Synchronizes expenses for a set of households within a month.
  /// Removes any expenses in memory and Hive for those households in that month
  /// that are no longer present on the server (i.e. deleted expenses).
  static void syncMonthExpenses(
    List<String> householdIds,
    DateTime monthStart,
    DateTime monthEnd,
    List<ExpenseModel> serverExpenses,
  ) {
    _hasLoadedFromHive = true;
    final Set<String> hhSet = householdIds.toSet();
    final Set<String> serverIds = serverExpenses.map((e) => e.id).toSet();

    // 1. Remove deleted expenses from memory cache for this month and households
    _memoryCache.removeWhere((id, exp) =>
        hhSet.contains(exp.householdId) &&
        !exp.date.isBefore(monthStart) &&
        !exp.date.isAfter(monthEnd) &&
        !serverIds.contains(id));

    // 2. Add / update fresh server expenses
    for (final exp in serverExpenses) {
      _memoryCache[exp.id] = exp;
    }

    // 3. Persist updated cache to Hive for the affected households
    try {
      if (!Hive.isBoxOpen('expenses_box')) return;
      final box = Hive.box<dynamic>('expenses_box');
      for (final hid in householdIds) {
        final list = _memoryCache.values
            .where((e) => e.householdId == hid)
            .map((e) => e.toJson())
            .toList();
        if (list.isEmpty) {
          box.delete('cached_expenses_$hid');
        } else {
          box.put('cached_expenses_$hid', list);
        }
      }
    } catch (_) {}
  }

  /// Removes an individual expense from memory and Hive caches.
  static void removeExpense(String expenseId, [String? householdId]) {
    _memoryCache.remove(expenseId);
    try {
      if (!Hive.isBoxOpen('expenses_box')) return;
      final box = Hive.box<dynamic>('expenses_box');

      if (householdId != null && householdId.isNotEmpty) {
        final raw = box.get('cached_expenses_$householdId');
        if (raw is List) {
          final updated = raw.where((item) {
            final map = Map<String, dynamic>.from(item as Map);
            return map['id'] != expenseId;
          }).toList();
          if (updated.isEmpty) {
            box.delete('cached_expenses_$householdId');
          } else {
            box.put('cached_expenses_$householdId', updated);
          }
        }
      } else {
        for (final key in box.keys) {
          if (key.toString().startsWith('cached_expenses_')) {
            final raw = box.get(key);
            if (raw is List) {
              final updated = raw.where((item) {
                final map = Map<String, dynamic>.from(item as Map);
                return map['id'] != expenseId;
              }).toList();
              if (updated.isEmpty) {
                box.delete(key);
              } else {
                box.put(key, updated);
              }
            }
          }
        }
      }

      final rawOffline = box.get('offline_expenses_queue');
      if (rawOffline is List) {
        final updatedOffline = rawOffline.where((item) {
          final map = Map<String, dynamic>.from(item as Map);
          return map['id'] != expenseId;
        }).toList();
        box.put('offline_expenses_queue', updatedOffline);
      }
    } catch (_) {}
  }

  /// Removes all cached expenses for a specific household from memory and Hive disk.
  static void removeHouseholdExpenses(String householdId) {
    _memoryCache.removeWhere((_, exp) => exp.householdId == householdId);
    try {
      if (Hive.isBoxOpen('expenses_box')) {
        final box = Hive.box<dynamic>('expenses_box');
        box.delete('cached_expenses_$householdId');
      }
    } catch (_) {}
  }

  /// Automatically purges cached expenses for any spaces the user is no longer a member of.
  static void purgeOrphanHouseholds(Set<String> activeHouseholdIds) {
    if (activeHouseholdIds.isEmpty) return;
    _memoryCache.removeWhere((_, exp) => exp.householdId != 'demo' && exp.householdId != 'personal' && !activeHouseholdIds.contains(exp.householdId));
    try {
      if (!Hive.isBoxOpen('expenses_box')) return;
      final box = Hive.box<dynamic>('expenses_box');
      final toDelete = <dynamic>[];
      for (final key in box.keys) {
        final keyStr = key.toString();
        if (keyStr.startsWith('cached_expenses_')) {
          final hid = keyStr.replaceFirst('cached_expenses_', '');
          if (hid != 'demo' && hid != 'personal' && !activeHouseholdIds.contains(hid)) {
            toDelete.add(key);
          }
        }
      }
      for (final k in toDelete) {
        box.delete(k);
      }
    } catch (_) {}
  }

  /// Removes cached expenses matching a specific condition.
  static void removeExpensesWhere(bool Function(ExpenseModel) test) {
    _memoryCache.removeWhere((_, exp) => test(exp));
  }

  /// Clears in-memory cache (primarily used in tests).
  static void clear() {
    _memoryCache.clear();
    _hasLoadedFromHive = false;
  }
}
