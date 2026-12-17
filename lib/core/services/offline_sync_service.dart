import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:hive_ce_flutter/hive_flutter.dart';
import 'package:homehq/core/events/app_events.dart';
import 'package:homehq/core/services/network_info_service.dart';
import 'package:homehq/features/expense/data/datasources/expense_local_data_source.dart';
import 'package:homehq/core/di/injection.dart';

class OfflineExpenseSyncService {
  static OfflineExpenseSyncService? _instance;
  static OfflineExpenseSyncService get instance =>
      _instance ??= OfflineExpenseSyncService._();

  final SupabaseClient _supabase;
  ExpenseLocalDataSource? _localDataSource;
  bool _isSyncing = false;
  Timer? _periodicTimer;

  OfflineExpenseSyncService._({
    SupabaseClient? supabase,
    ExpenseLocalDataSource? localDataSource,
  })  : _supabase = supabase ?? Supabase.instance.client,
        _localDataSource = localDataSource;

  ExpenseLocalDataSource get _local {
    _localDataSource ??= sl<ExpenseLocalDataSource>();
    return _localDataSource!;
  }

  /// Initializes the sync service on app launch.
  static void initialize() {
    instance._startPeriodicSync();
  }

  void _startPeriodicSync() {
    _periodicTimer?.cancel();
    // Immediate check after short startup grace period
    Future.delayed(const Duration(seconds: 3), () {
      syncAll();
    });

    // Background interval check every 30 seconds
    _periodicTimer = Timer.periodic(const Duration(seconds: 30), (_) {
      syncAll();
    });
  }

  void dispose() {
    _periodicTimer?.cancel();
  }

  /// Triggers an immediate outbox sync for both expenses and chores.
  static Future<int> syncNow() {
    return instance.syncAll();
  }

  /// Syncs all queued expenses and chores.
  Future<int> syncAll() async {
    final expCount = await syncPendingExpenses();
    final choreCount = await syncPendingChores();
    return expCount + choreCount;
  }

  static const String offlineChoreTogglesKey = 'offline_chore_toggles_queue';

  /// Attempts to sync all queued offline chore toggles to Supabase.
  Future<int> syncPendingChores() async {
    final user = _supabase.auth.currentUser;
    if (user == null) return 0;

    final isOnline = await NetworkInfoService.isOnline();
    if (!isOnline) return 0;

    try {
      final box = Hive.box<dynamic>('settings_box');
      final rawQueue = box.get(offlineChoreTogglesKey);
      if (rawQueue is! List || rawQueue.isEmpty) return 0;

      final queue = List<Map<String, dynamic>>.from(
        rawQueue.map((item) => Map<String, dynamic>.from(item as Map)),
      );

      debugPrint('OfflineSync: Found ${queue.length} pending chore toggle(s) to sync.');
      int syncedCount = 0;
      final List<Map<String, dynamic>> remaining = [];

      for (final item in queue) {
        final householdId = item['household_id'] as String?;
        final choreId = item['chore_id'] as String?;
        final completed = item['completed'] as bool? ?? false;

        if (householdId == null || choreId == null) continue;

        try {
          final updates = <String, dynamic>{
            'is_completed': completed,
            'updated_at': DateTime.now().toIso8601String(),
            'last_completed_at': completed ? DateTime.now().toIso8601String() : null,
          };
          await _supabase
              .from('chores')
              .update(updates)
              .eq('id', choreId)
              .eq('household_id', householdId);

          syncedCount++;
          debugPrint('OfflineSync: Successfully synced chore $choreId ($completed)');
        } catch (e) {
          if (NetworkInfoService.isNetworkError(e)) {
            debugPrint('OfflineSync: Network dropped during chore sync. Will retry later.');
            remaining.add(item);
            break;
          } else {
            debugPrint('OfflineSync: Non-network error on chore $choreId: $e');
            // Drop unrecoverable error to avoid wedged queue
          }
        }
      }

      await box.put(offlineChoreTogglesKey, remaining);
      return syncedCount;
    } catch (e) {
      debugPrint('OfflineSync: Exception during chore sync: $e');
      return 0;
    }
  }

  /// Attempts to sync all queued offline expenses to Supabase.
  Future<int> syncPendingExpenses() async {
    if (_isSyncing) return 0;

    final user = _supabase.auth.currentUser;
    if (user == null) return 0;

    final isOnline = await NetworkInfoService.isOnline();
    if (!isOnline) return 0;

    _isSyncing = true;
    int syncedCount = 0;

    try {
      final queued = await _local.getOfflineExpenses();
      if (queued.isEmpty) {
        _isSyncing = false;
        return 0;
      }

      debugPrint('OfflineSync: Found ${queued.length} pending expense(s) to sync.');

      for (final expense in queued) {
        try {
          var expenseToSync = expense;
          if (expenseToSync.householdId.isEmpty) {
            final box = Hive.box<dynamic>('settings_box');
            final cachedHh = box.get('cached_households');
            if (cachedHh is List && cachedHh.isNotEmpty) {
              final personal = cachedHh.firstWhere(
                (h) => (h is Map) && (h['is_personal'] == true || h['name'] == 'Personal'),
                orElse: () => cachedHh.first,
              );
              if (personal is Map && personal['id'] != null) {
                expenseToSync = expenseToSync.copyWith(householdId: personal['id'] as String);
              }
            }
          }

          if (expenseToSync.householdId.isEmpty) {
            final curUser = _supabase.auth.currentUser;
            if (curUser != null) {
              final profile = await _supabase
                  .from('profiles')
                  .select('active_household_id, personal_household_id')
                  .eq('id', curUser.id)
                  .maybeSingle();
              final hid = (profile?['active_household_id'] ?? profile?['personal_household_id']) as String?;
              if (hid != null && hid.isNotEmpty) {
                expenseToSync = expenseToSync.copyWith(householdId: hid);
              }
            }
          }

          if (expenseToSync.householdId.isNotEmpty) {
            await _supabase.from('expenses').upsert(expenseToSync.toSupabase());
            await _local.removeOfflineExpense(expense.id);
            syncedCount++;
            debugPrint('OfflineSync: Successfully synced expense ${expense.id} (${expense.title})');
          }
        } catch (e) {
          if (NetworkInfoService.isNetworkError(e)) {
            debugPrint('OfflineSync: Network dropped during sync. Will retry later.');
            break;
          } else {
            debugPrint('OfflineSync: Non-network error on expense ${expense.id}: $e');
            final errStr = e.toString().toLowerCase();
            // If the parent household was removed or constraint violated, remove to prevent blocking queue
            if (errStr.contains('foreign key') ||
                errStr.contains('not-null constraint') ||
                errStr.contains('violates')) {
              await _local.removeOfflineExpense(expense.id);
            }
          }
        }
      }

      if (syncedCount > 0) {
        AppEventBus.emit(ExpensesSyncedEvent(count: syncedCount));
      }
    } catch (e) {
      debugPrint('OfflineSync: Error in sync loop: $e');
    } finally {
      _isSyncing = false;
    }

    return syncedCount;
  }
}
