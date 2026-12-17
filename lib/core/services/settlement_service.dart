import 'package:hive_ce/hive.dart';
import 'package:injectable/injectable.dart';
import 'dart:async';
import 'package:homehq/core/error/exceptions.dart';
import 'package:homehq/core/events/app_events.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

@lazySingleton
class SettlementService {
  static bool ignoreNextRealtimeNotification = false;
  final SupabaseClient _supabase;

  SettlementService(this._supabase) {
    // Automatically purge legacy fake settlement expenses in the background
    unawaited(cleanupLegacySettlementRecords());
    // Reconcile completed settlements with shared expenses
    unawaited(reconcileCompletedSettlements());
  }

  /// Self-healing: restores expenses where paid_by was erroneously
  /// overwritten with equal split shares back to the original single payer.
  Future<void> restoreUnsettledExpenses([String? householdId]) async {
    final user = _supabase.auth.currentUser;
    final currentUserId = user?.id;

    // 1. Fetch expenses from Supabase to repair corrupted paid_by where paid_by == splits
    if (currentUserId != null) {
      try {
        var query = _supabase
            .from('expenses')
            .select()
            .not('category', 'ilike', 'settlement')
            .not('title', 'ilike', 'payment');
        if (householdId != null && householdId.isNotEmpty) {
          query = query.eq('household_id', householdId);
        }
        final rawExpenses = await query;
        for (final exp in rawExpenses) {
          final expId = exp['id']?.toString() ?? '';
          final amount = (exp['amount'] as num?)?.toDouble() ?? 0.0;
          final splits = Map<String, dynamic>.from((exp['splits'] as Map?) ?? {});
          final paidBy = Map<String, dynamic>.from((exp['paid_by'] as Map?) ?? {});

          // An expense corrupted by applySettlementToExpenses has paid_by identical to splits
          if (splits.length > 1 && paidBy.length > 1 && splits.length == paidBy.length) {
            bool isCorrupted = true;
            for (final entry in splits.entries) {
              final splitVal = (entry.value as num?)?.toDouble() ?? 0.0;
              final paidVal = (paidBy[entry.key] as num?)?.toDouble() ?? 0.0;
              if ((splitVal - paidVal).abs() > 0.1) {
                isCorrupted = false;
                break;
              }
            }
            if (isCorrupted && splits.containsKey(currentUserId)) {
              // Restore paid_by to the single payer (currentUserId)
              final restoredPaidBy = {currentUserId: amount};
              final restoredPaidByNames = {currentUserId: 'You'};
              await _supabase.from('expenses').update({
                'paid_by': restoredPaidBy,
                'paid_by_names': restoredPaidByNames,
                'is_settled': false,
                'updated_at': DateTime.now().toIso8601String(),
              }).eq('id', expId);
            }
          }
        }
      } catch (_) {}
    }

    // 3. Fix local Hive cache in expenses_box
    try {
      if (Hive.isBoxOpen('expenses_box')) {
        final box = Hive.box<dynamic>('expenses_box');
        for (final key in box.keys) {
          if (key.toString().startsWith('cached_expenses_')) {
            final raw = box.get(key);
            if (raw is List) {
              final updated = <Map<String, dynamic>>[];
              bool modified = false;
              for (final item in raw) {
                final map = Map<String, dynamic>.from(item as Map);
                final cat = (map['category'] as String? ?? '').toLowerCase();
                final title = (map['title'] as String? ?? '').toLowerCase();
                if (cat == 'settlement' || title == 'payment') continue;

                // Check for corrupted paid_by == splits
                final rawSplits = map['splits'];
                final splits = rawSplits is Map ? Map<String, dynamic>.from(rawSplits) : <String, dynamic>{};
                final rawPaidBy = map['paid_by'] ?? map['paidBy'];
                final paidBy = rawPaidBy is Map ? Map<String, dynamic>.from(rawPaidBy) : <String, dynamic>{};
                final amount = (map['amount'] as num?)?.toDouble() ?? 0.0;

                if (currentUserId != null &&
                    splits.length > 1 &&
                    paidBy.length > 1 &&
                    splits.length == paidBy.length) {
                  bool isCorrupted = true;
                  for (final entry in splits.entries) {
                    final splitVal = (entry.value as num?)?.toDouble() ?? 0.0;
                    final paidVal = (paidBy[entry.key] as num?)?.toDouble() ?? 0.0;
                    if ((splitVal - paidVal).abs() > 0.1) {
                      isCorrupted = false;
                      break;
                    }
                  }
                  if (isCorrupted && splits.containsKey(currentUserId)) {
                    final restored = {currentUserId: amount};
                    map['paid_by'] = restored;
                    map['paidBy'] = restored;
                    map['paid_by_names'] = {currentUserId: 'You'};
                    map['paidByNames'] = {currentUserId: 'You'};
                    map['is_settled'] = false;
                    map['isSettled'] = false;
                    modified = true;
                  }
                }

                updated.add(map);
              }
              if (modified) {
                await box.put(key, updated);
              }
            }
          }
        }
      }
    } catch (_) {}
  }

  /// Permanently removes any legacy fake 'Payment' / 'Settlement' records
  /// from the expenses table and local cache.
  Future<void> cleanupLegacySettlementRecords([String? householdId]) async {
    try {
      var query = _supabase.from('expenses').delete().or('category.ilike.settlement,title.ilike.payment');
      if (householdId != null && householdId.isNotEmpty) {
        query = query.eq('household_id', householdId);
      }
      await query;
    } catch (_) {}
  }

  /// Cleans local Hive caches so all fake records are removed.
  Future<void> cleanLocalExpenseCaches(String householdId) async {
    try {
      if (Hive.isBoxOpen('expenses_box')) {
        final box = Hive.box<dynamic>('expenses_box');
        final raw = box.get('cached_expenses_$householdId');
        if (raw is List) {
          final updated = <Map<String, dynamic>>[];
          for (final item in raw) {
            final map = Map<String, dynamic>.from(item as Map);
            final cat = (map['category'] as String? ?? '').toLowerCase();
            final title = (map['title'] as String? ?? '').toLowerCase();
            if (cat == 'settlement' || title == 'payment') continue;
            updated.add(map);
          }
          await box.put('cached_expenses_$householdId', updated);
        }
      }
    } catch (_) {}
  }

  /// Retrieves completed settlement records from cloud and caches to Hive.
  Future<List<Map<String, dynamic>>> getCompletedSettlements(String householdId) async {
    try {
      final res = await _supabase.from('settlements')
          .select('id, household_id, paid_by, paid_to, amount, status, created_at, updated_at')
          .eq('household_id', householdId)
          .eq('status', 'completed');
      final list = List<Map<String, dynamic>>.from(res);
      if (Hive.isBoxOpen('settings_box')) {
        await Hive.box<dynamic>('settings_box').put('cached_settlements_$householdId', list);
      }
      return list;
    } catch (_) {
      return getCachedCompletedSettlements(householdId);
    }
  }

  /// Synchronously returns cached completed settlements in 0ms.
  List<Map<String, dynamic>> getCachedCompletedSettlements(String householdId) {
    try {
      if (Hive.isBoxOpen('settings_box')) {
        final raw = Hive.box<dynamic>('settings_box').get('cached_settlements_$householdId');
        if (raw is List) {
          return raw.map((e) => Map<String, dynamic>.from(e as Map)).toList();
        }
      }
    } catch (_) {}
    return [];
  }

  Future<Set<String>> getPendingSettlementRecipients(String householdId) async {
    final user = _supabase.auth.currentUser;
    if (user == null || householdId.isEmpty) return {};
    
    try {
      final data = await _supabase.from('settlements')
          .select('paid_to')
          .eq('household_id', householdId)
          .eq('paid_by', user.id)
          .eq('status', 'pending');
      final result = <String>{};
      for (final row in data) {
        final to = row['paid_to']?.toString();
        if (to != null && to.isNotEmpty) result.add(to);
      }
      return result;
    } catch (_) {
      return {};
    }
  }

  Future<bool> hasPendingRequest(String householdId, String paidTo) async {
    final user = _supabase.auth.currentUser;
    if (user == null) return false;
    
    try {
      final data = await _supabase.from('settlements')
          .select('id')
          .eq('household_id', householdId)
          .eq('paid_by', user.id)
          .eq('paid_to', paidTo)
          .eq('status', 'pending');
      return data.isNotEmpty;
    } catch (_) {
      return false;
    }
  }

  Future<void> requestSettlement({
    required String householdId,
    required String paidTo,
    required double amount,
  }) async {
    final user = _supabase.auth.currentUser;
    if (user == null) throw const ServerException(message: 'Not logged in');

    final existing = await _supabase.from('settlements')
        .select('id')
        .eq('household_id', householdId)
        .eq('paid_by', user.id)
        .eq('paid_to', paidTo)
        .eq('status', 'pending');
        
    if (existing.isNotEmpty) {
      throw const ServerException(message: 'A settlement request is already pending.');
    }

    final insertData = {
      'household_id': householdId,
      'paid_by': user.id,
      'paid_to': paidTo,
      'amount': amount,
      'status': 'pending',
    };
    await _supabase.from('settlements').insert(insertData);
    try {
      await _supabase.functions.invoke('send-fcm', body: {
        'type': 'INSERT',
        'table': 'settlements',
        'record': insertData,
      });
    } catch (_) {}
  }

  Future<void> markAsPaid({
    required String householdId,
    required String paidBy,
    required double amount,
  }) async {
    final user = _supabase.auth.currentUser;
    if (user == null) throw const ServerException(message: 'Not logged in');

    // 1. Mark existing pending settlement between these two users as completed
    // OR create a new completed settlement record if none was pending!
    // NOTE: We NEVER touch or mutate other friends' expenses!
    try {
      final pending = await _supabase.from('settlements')
          .select('id')
          .eq('household_id', householdId)
          .eq('paid_by', paidBy)
          .eq('paid_to', user.id)
          .eq('status', 'pending');

      final nowUtcStr = DateTime.now().toUtc().toIso8601String();
      if (pending.isNotEmpty) {
        await _supabase.from('settlements')
            .update({'status': 'completed', 'updated_at': nowUtcStr})
            .eq('household_id', householdId)
            .eq('paid_by', paidBy)
            .eq('paid_to', user.id)
            .eq('status', 'pending');
      } else {
        await _supabase.from('settlements').insert({
          'household_id': householdId,
          'paid_by': paidBy,
          'paid_to': user.id,
          'amount': amount,
          'status': 'completed',
          'created_at': nowUtcStr,
          'updated_at': nowUtcStr,
        });
      }
    } catch (_) {}

    // 2. Update local cached settlements for householdId
    try {
      final cached = getCachedCompletedSettlements(householdId);
      final nowUtcStr = DateTime.now().toUtc().toIso8601String();
      final newRecord = {
        'id': 'settlement_${DateTime.now().millisecondsSinceEpoch}',
        'household_id': householdId,
        'paid_by': paidBy,
        'paid_to': user.id,
        'amount': amount,
        'status': 'completed',
        'created_at': nowUtcStr,
        'updated_at': nowUtcStr,
      };
      cached.add(newRecord);
      if (Hive.isBoxOpen('settings_box')) {
        await Hive.box<dynamic>('settings_box').put('cached_settlements_$householdId', cached);
      }
    } catch (_) {}

    // 3. Purge any legacy fake settlement/payment expenses in this household
    await cleanupLegacySettlementRecords(householdId);
    await cleanLocalExpenseCaches(householdId);

    AppEventBus.emit(const ExpensesSyncedEvent(count: 0));
  }

  Future<void> acceptSettlement(String settlementId) async {
    String? householdId;
    String? paidBy;
    String? paidTo;
    double? amount;

    try {
      final s = await _supabase.from('settlements')
          .select('household_id, paid_by, paid_to, amount')
          .eq('id', settlementId)
          .maybeSingle();
      if (s != null) {
        householdId = s['household_id'] as String?;
        paidBy = s['paid_by'] as String?;
        paidTo = s['paid_to'] as String?;
        amount = (s['amount'] as num?)?.toDouble();
      }
    } catch (_) {}

    // Update status to completed for THIS settlement only
    final nowUtcStr = DateTime.now().toUtc().toIso8601String();
    try {
      await _supabase.from('settlements')
          .update({'status': 'completed', 'updated_at': nowUtcStr})
          .eq('id', settlementId);
    } catch (_) {}

    if (householdId != null && paidBy != null && paidTo != null && amount != null) {
      // Update local cached settlements for this household
      try {
        final cached = getCachedCompletedSettlements(householdId);
        final newRecord = {
          'id': settlementId,
          'household_id': householdId,
          'paid_by': paidBy,
          'paid_to': paidTo,
          'amount': amount,
          'status': 'completed',
          'created_at': nowUtcStr,
          'updated_at': nowUtcStr,
        };
        cached.removeWhere((item) => item['id'] == settlementId);
        cached.add(newRecord);
        if (Hive.isBoxOpen('settings_box')) {
          await Hive.box<dynamic>('settings_box').put('cached_settlements_$householdId', cached);
        }
      } catch (_) {}

      AppEventBus.emit(const ExpensesSyncedEvent(count: 0));
    }
  }

  /// No-op: Raw expenses must NEVER have their paid_by, splits, or is_settled mutated
  /// by settlements. Debts are computed dynamically from expenses and the settlements table.
  Future<void> applySettlementToExpenses({
    required String householdId,
    required String paidBy,
    required String paidTo,
    required double amount,
  }) async {
    return;
  }

  /// Refreshes and caches completed settlements from Supabase into local Hive cache.
  /// Automatically purges orphan settlements from deleted past expenses.
  Future<void> reconcileCompletedSettlements([String? householdId]) async {
    try {
      var query = _supabase
          .from('settlements')
          .select('id, household_id, paid_by, paid_to, amount, status, created_at, updated_at')
          .eq('status', 'completed');
      if (householdId != null && householdId.isNotEmpty) {
        query = query.eq('household_id', householdId);
      }
      final settlementsData = await query;
      final settlements = List<Map<String, dynamic>>.from(settlementsData);

      if (householdId != null && householdId.isNotEmpty) {
        if (Hive.isBoxOpen('settings_box')) {
          await Hive.box<dynamic>('settings_box').put('cached_settlements_$householdId', settlements);
        }
      } else {
        // Group by household_id and cache each
        final Map<String, List<Map<String, dynamic>>> grouped = {};
        for (final s in settlements) {
          final hhId = s['household_id']?.toString() ?? '';
          if (hhId.isNotEmpty) {
            grouped.putIfAbsent(hhId, () => []).add(s);
          }
        }

        for (final entry in grouped.entries) {
          final hhId = entry.key;
          final hhSettlements = entry.value;
          if (Hive.isBoxOpen('settings_box')) {
            await Hive.box<dynamic>('settings_box').put('cached_settlements_$hhId', hhSettlements);
          }
        }
      }
    } catch (_) {}
  }

  Future<void> rejectSettlement(String settlementId) async {
    await _supabase.from('settlements')
        .update({'status': 'rejected', 'updated_at': DateTime.now().toIso8601String()})
        .eq('id', settlementId);
  }

  Stream<List<Map<String, dynamic>>> watchPendingSettlements(String householdId) {
    final user = _supabase.auth.currentUser;
    if (user == null) return const Stream.empty();

    final controller = StreamController<List<Map<String, dynamic>>>();

    Future<void> fetch() async {
      final data = await _supabase.from('settlements')
          .select('*, sender:profiles!settlements_paid_by_fkey(display_name, photo_url)')
          .eq('household_id', householdId)
          .eq('paid_to', user.id)
          .eq('status', 'pending');
      if (!controller.isClosed) controller.add(List<Map<String, dynamic>>.from(data));
    }

    fetch();

    final channel = _supabase.channel('settlements-$householdId')
      .onPostgresChanges(
        event: PostgresChangeEvent.all,
        schema: 'public',
        table: 'settlements',
        filter: PostgresChangeFilter(type: PostgresChangeFilterType.eq, column: 'household_id', value: householdId),
        callback: (payload) => fetch(),
      ).subscribe();

    controller.onCancel = () => _supabase.removeChannel(channel);

    return controller.stream;
  }
}


