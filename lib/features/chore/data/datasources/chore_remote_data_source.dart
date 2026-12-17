import 'dart:async';
import 'package:supabase_flutter/supabase_flutter.dart' hide AuthException;
import 'package:injectable/injectable.dart';
import 'package:hive_ce_flutter/hive_flutter.dart';
import '../models/chore_model.dart';
import '../../domain/entities/chore.dart';
import 'package:homehq/core/services/network_info_service.dart';
import 'package:homehq/core/error/exceptions.dart';

abstract class ChoreRemoteDataSource {
  Future<void> createChore(ChoreModel chore);
  Future<void> updateChore(ChoreModel chore);
  Future<void> deleteChore(String householdId, String choreId);
  Future<List<ChoreModel>> getChores(String householdId);
  Stream<List<ChoreModel>> watchChores(String householdId);
  Future<void> toggleChore(String householdId, String choreId, bool completed);
}

@LazySingleton(as: ChoreRemoteDataSource)
class ChoreRemoteDataSourceImpl implements ChoreRemoteDataSource {
  final SupabaseClient _supabase;

  ChoreRemoteDataSourceImpl(this._supabase);

  @override
  Future<void> createChore(ChoreModel chore) async {
    try {
      final data = chore.toSupabase();
      // Remove 'id' to let Supabase auto-generate it, unless editing
      data.remove('id');
      await _supabase.from('chores').insert(data);

      try {
        await _supabase.functions.invoke('send-fcm', body: {
          'type': 'INSERT',
          'table': 'chores',
          'record': data,
        });
      } catch (_) {}
    } catch (e) {
      throw ServerException(message: 'Failed to create chore: $e');
    }
  }

  @override
  Future<void> updateChore(ChoreModel chore) async {
    try {
      final data = chore.toSupabase();
      data.remove('id'); // Don't try to update the primary key
      data.remove('created_at'); // Don't overwrite creation timestamp
      final updated = await _supabase.from('chores').update(data).eq('id', chore.id).select();
      if ((updated as List).isEmpty) {
        // Fallback for cross-household moves where update returns 0 affected rows
        final insertData = chore.toSupabase();
        await _supabase.from('chores').upsert(insertData);
      }

      try {
        await _supabase.functions.invoke('send-fcm', body: {
          'type': 'UPDATE',
          'table': 'chores',
          'record': data,
        });
      } catch (_) {}
    } catch (e) {
      throw ServerException(message: 'Failed to update chore: $e');
    }
  }

  @override
  Future<void> deleteChore(String householdId, String choreId) async {
    try {
      await _supabase.from('chores').delete().eq('id', choreId).eq('household_id', householdId);
    } catch (e) {
      throw const ServerException(message: 'Failed to delete chore');
    }
  }

  bool _isSameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  ChoreModel _checkAndRollOver(ChoreModel chore) {
    if (chore.frequency == ChoreFrequency.once || !chore.isCompleted) {
      return chore;
    }

    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final completedAt = chore.lastCompletedAt ?? chore.dueDate;
    final completedDate = DateTime(completedAt.year, completedAt.month, completedAt.day);
    final dueDay = DateTime(chore.dueDate.year, chore.dueDate.month, chore.dueDate.day);

    DateTime? nextDueDate;

    switch (chore.frequency) {
      case ChoreFrequency.daily:
        if (today.isAfter(completedDate) || today.isAfter(dueDay)) {
          nextDueDate = DateTime(
            today.year,
            today.month,
            today.day,
            chore.dueDate.hour,
            chore.dueDate.minute,
          );
        }
        break;

      case ChoreFrequency.weekly:
        var candidate = DateTime(
          chore.dueDate.year,
          chore.dueDate.month,
          chore.dueDate.day,
          chore.dueDate.hour,
          chore.dueDate.minute,
        );
        while (candidate.isBefore(today) || candidate.isBefore(completedAt) || _isSameDay(candidate, completedAt)) {
          candidate = candidate.add(const Duration(days: 7));
        }
        if (today.isAfter(dueDay) || now.difference(completedAt).inDays >= 7) {
          nextDueDate = candidate;
        }
        break;

      case ChoreFrequency.biweekly:
        var candidate = DateTime(
          chore.dueDate.year,
          chore.dueDate.month,
          chore.dueDate.day,
          chore.dueDate.hour,
          chore.dueDate.minute,
        );
        while (candidate.isBefore(today) || candidate.isBefore(completedAt) || _isSameDay(candidate, completedAt)) {
          candidate = candidate.add(const Duration(days: 14));
        }
        if (today.isAfter(dueDay) || now.difference(completedAt).inDays >= 14) {
          nextDueDate = candidate;
        }
        break;

      case ChoreFrequency.monthly:
        var candidate = DateTime(
          chore.dueDate.year,
          chore.dueDate.month,
          chore.dueDate.day,
          chore.dueDate.hour,
          chore.dueDate.minute,
        );
        while (candidate.isBefore(today) || candidate.isBefore(completedAt) || _isSameDay(candidate, completedAt)) {
          candidate = DateTime(candidate.year, candidate.month + 1, candidate.day, candidate.hour, candidate.minute);
        }
        if (today.isAfter(dueDay) || now.difference(completedAt).inDays >= 28) {
          nextDueDate = candidate;
        }
        break;

      case ChoreFrequency.once:
        break;
    }

    if (nextDueDate != null) {
      _supabase.from('chores').update({
        'is_completed': false,
        'due_date': nextDueDate.toIso8601String(),
        'updated_at': DateTime.now().toIso8601String(),
      }).eq('id', chore.id).eq('household_id', chore.householdId).then((_) {}, onError: (_) {});

      return chore.copyWithModel(
        isCompleted: false,
        dueDate: nextDueDate,
      );
    }

    return chore;
  }

  @override
  Future<List<ChoreModel>> getChores(String householdId) async {
    final isOnline = NetworkInfoService.lastKnownOnline;
    if (!isOnline) {
      try {
        final box = Hive.box('settings_box');
        final raw = box.get('cached_chores_$householdId');
        if (raw is List && raw.isNotEmpty) {
          return raw.map((item) => ChoreModel.fromJson(Map<String, dynamic>.from(item as Map))).toList();
        }
      } catch (_) {}
      return [];
    }

    try {
      final data = await _supabase
          .from('chores')
          .select()
          .eq('household_id', householdId)
          .order('due_date', ascending: true)
          .timeout(const Duration(milliseconds: 2500));
      final chores = data.map((c) => _checkAndRollOver(ChoreModel.fromSupabase(c))).toList();
      try {
        final box = Hive.box('settings_box');
        final jsonList = chores.map((c) => c.toJson()).toList();
        await box.put('cached_chores_$householdId', jsonList);
      } catch (_) {}
      return chores;
    } catch (e) {
      try {
        final box = Hive.box('settings_box');
        final raw = box.get('cached_chores_$householdId');
        if (raw is List && raw.isNotEmpty) {
          return raw.map((item) => ChoreModel.fromJson(Map<String, dynamic>.from(item as Map))).toList();
        }
      } catch (_) {}
      throw const ServerException(message: 'Failed to get chores');
    }
  }

  @override
  Stream<List<ChoreModel>> watchChores(String householdId) {
    try {
      final controller = StreamController<List<ChoreModel>>();
      Future<void> fetch() async {
        // 1. Immediately emit cached chores for instant offline rendering (0ms)
        try {
          final box = Hive.box('settings_box');
          final raw = box.get('cached_chores_$householdId');
          if (raw is List && raw.isNotEmpty) {
            final list = raw.map((item) => ChoreModel.fromJson(Map<String, dynamic>.from(item as Map))).toList();
            if (!controller.isClosed) {
              controller.add(list);
            }
          }
        } catch (_) {}

        final isOnline = NetworkInfoService.lastKnownOnline;
        if (!isOnline) return;

        // 2. Fetch fresh chores from Supabase if online
        try {
          final data = await _supabase
              .from('chores')
              .select()
              .eq('household_id', householdId)
              .order('due_date', ascending: true)
              .timeout(const Duration(milliseconds: 2500));
          final chores = data.map((c) => _checkAndRollOver(ChoreModel.fromSupabase(c))).toList();
          try {
            final box = Hive.box('settings_box');
            final jsonList = chores.map((c) => c.toJson()).toList();
            await box.put('cached_chores_$householdId', jsonList);
          } catch (_) {}
          if (!controller.isClosed) {
            controller.add(chores);
          }
        } catch (e) {
          try {
            final box = Hive.box('settings_box');
            final raw = box.get('cached_chores_$householdId');
            if (raw is List && raw.isNotEmpty) {
              final list = raw.map((item) => ChoreModel.fromJson(Map<String, dynamic>.from(item as Map))).toList();
              if (!controller.isClosed) {
                controller.add(list);
                return;
              }
            }
          } catch (_) {}
          if (!controller.isClosed) controller.addError(ServerException(message: e.toString()));
        }
      }
      fetch();
      if (NetworkInfoService.lastKnownOnline) {
        try {
          final channel = _supabase.channel('chores-$householdId')
            .onPostgresChanges(
              event: PostgresChangeEvent.all,
              schema: 'public', table: 'chores',
              filter: PostgresChangeFilter(type: PostgresChangeFilterType.eq, column: 'household_id', value: householdId),
              callback: (payload) => fetch(),
            ).subscribe();
          controller.onCancel = () => _supabase.removeChannel(channel);
        } catch (_) {}
      }
      return controller.stream;
    } catch (e) {
      throw const ServerException(message: 'Failed to watch chores');
    }
  }

  @override
  Future<void> toggleChore(String householdId, String choreId, bool completed) async {
    // 1. Immediately update local Hive cache for offline persistence
    try {
      final box = Hive.box('settings_box');
      final raw = box.get('cached_chores_$householdId');
      if (raw is List) {
        final updatedList = raw.map((item) {
          final map = Map<String, dynamic>.from(item as Map);
          if (map['id'] == choreId) {
            map['isCompleted'] = completed;
            map['is_completed'] = completed;
            map['lastCompletedAt'] = completed ? DateTime.now().toIso8601String() : null;
            map['last_completed_at'] = completed ? DateTime.now().toIso8601String() : null;
            map['updatedAt'] = DateTime.now().toIso8601String();
            map['updated_at'] = DateTime.now().toIso8601String();
          }
          return map;
        }).toList();
        await box.put('cached_chores_$householdId', updatedList);
      }
    } catch (_) {}

    // 2. Check if offline
    final isOnline = NetworkInfoService.lastKnownOnline;
    if (!isOnline) {
      await _enqueueOfflineChoreToggle(householdId, choreId, completed);
      return;
    }

    // 3. Online: attempt remote update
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
          .eq('household_id', householdId)
          .timeout(const Duration(milliseconds: 2500));
    } catch (e) {
      if (NetworkInfoService.isNetworkError(e)) {
        await _enqueueOfflineChoreToggle(householdId, choreId, completed);
        return;
      }
      throw const ServerException(message: 'Failed to toggle chore');
    }
  }

  Future<void> _enqueueOfflineChoreToggle(String householdId, String choreId, bool completed) async {
    try {
      final box = Hive.box('settings_box');
      final raw = box.get('offline_chore_toggles_queue');
      final list = (raw is List)
          ? List<Map<String, dynamic>>.from(raw.map((i) => Map<String, dynamic>.from(i as Map)))
          : <Map<String, dynamic>>[];

      // Deduplicate: replace existing entry for same chore
      list.removeWhere((item) => item['chore_id'] == choreId);
      list.add({
        'household_id': householdId,
        'chore_id': choreId,
        'completed': completed,
        'timestamp': DateTime.now().toIso8601String(),
      });
      await box.put('offline_chore_toggles_queue', list);
    } catch (_) {}
  }
}
