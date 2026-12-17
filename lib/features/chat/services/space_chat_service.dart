import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:injectable/injectable.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:hive_ce_flutter/hive_flutter.dart';
import 'package:homehq/core/events/app_events.dart';
import 'package:homehq/core/services/network_info_service.dart';
import '../data/models/space_message_model.dart';

/// Service managing WhatsApp-style group chats for each Space / Household.
@lazySingleton
class SpaceChatService {
  final SupabaseClient? _supabase;
  final Map<String, StreamController<List<SpaceMessageModel>>> _spaceControllers = {};
  final Map<String, StreamController<SpaceMessageModel?>> _lastMessageControllers = {};
  final Map<String, RealtimeChannel> _spaceChannels = {};
  final Map<String, RealtimeChannel> _lastMessageChannels = {};
  final Map<String, List<SpaceMessageModel>> _inMemoryCache = {};
  final Map<String, SpaceMessageModel?> _lastMessageCache = {};
  final Map<String, String> _memberNamesCache = {};
  final Map<String, String> _memberPhotosCache = {};
  StreamSubscription<ConnectivityRestoredEvent>? _connectivitySub;

  SupabaseClient? get _client {
    if (_supabase != null) return _supabase;
    try {
      return Supabase.instance.client;
    } catch (_) {
      return null;
    }
  }

  Future<void> _primeHouseholdMemberNames(String householdId) async {
    final client = _client;
    if (client == null) return;
    try {
      final membersData = await client
          .from('household_members')
          .select('user_id, profiles(display_name, photo_url)')
          .eq('household_id', householdId);

      for (final m in (membersData as List)) {
        final uid = m['user_id']?.toString() ?? '';
        final profile = m['profiles'] as Map<String, dynamic>? ?? {};
        final name = profile['display_name']?.toString().trim();
        final photo = profile['photo_url']?.toString();
        if (uid.isNotEmpty && name != null && name.isNotEmpty) {
          _memberNamesCache['${householdId}_$uid'] = name;
          if (photo != null) _memberPhotosCache['${householdId}_$uid'] = photo;
        }
      }
    } catch (_) {}
  }

  SpaceChatService([this._supabase]) {
    _connectivitySub = AppEventBus.on<ConnectivityRestoredEvent>().listen((_) {
      _syncAllPendingMessages();
    });
  }

  static SpaceChatService? _instance;
  static SpaceChatService get instance {
    if (_instance != null) return _instance!;
    try {
      final supa = Supabase.instance.client;
      return _instance = SpaceChatService(supa);
    } catch (_) {
      return _instance ??= SpaceChatService(null);
    }
  }

  @visibleForTesting
  static void setMockInstance(SpaceChatService mock) {
    _instance = mock;
  }

  /// Ingests an incoming space message received via FCM or global postgres realtime,
  /// updating the cache and active stream controllers immediately.
  void handleIncomingRemoteMessage(Map<String, dynamic> raw) {
    try {
      final msg = SpaceMessageModel.fromJson(raw);
      if (msg.householdId.isEmpty || msg.content.trim().isEmpty) return;

      final current = getCachedSpaceMessages(msg.householdId);
      if (!current.any((m) => m.id == msg.id)) {
        final updated = List<SpaceMessageModel>.from(current)..add(msg);
        _saveSpaceMessagesToCache(msg.householdId, updated);

        final sc = _spaceControllers[msg.householdId];
        if (sc != null && !sc.isClosed) {
          sc.add(updated);
        }

        final lc = _lastMessageControllers[msg.householdId];
        if (lc != null && !lc.isClosed) {
          lc.add(msg);
        }
      }
    } catch (_) {}
  }

  /// Deduplicates messages by ID, and merges duplicates where the same sender
  /// sent identical content within 5 seconds (preferring server-confirmed records).
  static List<SpaceMessageModel> deduplicateSpaceMessages(List<SpaceMessageModel> list) {
    if (list.isEmpty) return const [];
    final result = <SpaceMessageModel>[];
    for (final msg in list) {
      if (msg.content.trim().isEmpty) continue;

      // 1. Exact ID check
      final existingById = result.indexWhere((m) => m.id == msg.id);
      if (existingById != -1) {
        if (result[existingById].isPending && !msg.isPending) {
          result[existingById] = msg;
        }
        continue;
      }

      // 2. Duplicate detection: same sender and same content within 5 seconds
      final duplicateIdx = result.indexWhere((m) =>
          m.senderId == msg.senderId &&
          m.content.trim() == msg.content.trim() &&
          m.createdAt.difference(msg.createdAt).inSeconds.abs() <= 5);

      if (duplicateIdx != -1) {
        if (result[duplicateIdx].isPending && !msg.isPending) {
          result[duplicateIdx] = msg;
        }
        continue;
      }

      result.add(msg);
    }
    return result;
  }

  /// Get cached messages from Hive instantly (0ms latency, like WhatsApp)
  List<SpaceMessageModel> getCachedSpaceMessages(String householdId) {
    try {
      if (Hive.isBoxOpen('settings_box')) {
        final box = Hive.box<dynamic>('settings_box');
        final raw = box.get('cached_space_messages_$householdId');
        if (raw is List && raw.isNotEmpty) {
          bool needsCacheUpdate = false;
          final messages = raw.map((e) {
            final model = SpaceMessageModel.fromJson(Map<String, dynamic>.from(e as Map));
            // Auto-migrate legacy or unconfirmed local_ messages so they transition from clock to tick
            if (model.id.startsWith('local_')) {
              needsCacheUpdate = true;
              return model.copyWith(id: model.id.replaceFirst('local_', 'msg_'));
            }
            return model;
          }).where((m) => m.content.trim().isNotEmpty).toList();

          final deduped = deduplicateSpaceMessages(messages);
          if (deduped.length != raw.length || needsCacheUpdate) {
            unawaited(_saveSpaceMessagesToCache(householdId, deduped));
          }

          _inMemoryCache[householdId] = List.from(deduped);
          return deduped;
        }
      }
    } catch (_) {}
    final mem = _inMemoryCache[householdId] ?? const [];
    return deduplicateSpaceMessages(mem);
  }

  /// Get cached last message for Space Group preview cards
  SpaceMessageModel? getCachedLastSpaceMessage(String householdId) {
    if (_lastMessageCache.containsKey(householdId) && _lastMessageCache[householdId] != null) {
      return _lastMessageCache[householdId];
    }
    final list = getCachedSpaceMessages(householdId);
    if (list.isNotEmpty) {
      _lastMessageCache[householdId] = list.last;
      return list.last;
    }
    return null;
  }

  /// Clears in-memory and local cache for this household when a user leaves the space.
  void clearHouseholdChatCache(String householdId) {
    _inMemoryCache.remove(householdId);
    _lastMessageCache.remove(householdId);
    try {
      if (Hive.isBoxOpen('settings_box')) {
        final box = Hive.box<dynamic>('settings_box');
        box.delete('cached_space_messages_$householdId');
        box.delete('cached_deleted_space_messages_$householdId');
      }
    } catch (_) {}
  }

  /// Clears all local chat caches across all households (e.g. on account deletion).
  void clearAllChatCache() {
    _inMemoryCache.clear();
    _lastMessageCache.clear();
    try {
      if (Hive.isBoxOpen('settings_box')) {
        final box = Hive.box<dynamic>('settings_box');
        final keysToDelete = box.keys
            .where((k) {
              final str = k.toString();
              return str.startsWith('cached_space_messages_') ||
                  str.startsWith('cached_deleted_space_messages_') ||
                  str.startsWith('space_last_read_');
            })
            .toList();
        for (final k in keysToDelete) {
          box.delete(k);
        }
      }
    } catch (_) {}
  }

  Future<void> _saveSpaceMessagesToCache(String householdId, List<SpaceMessageModel> messages) async {
    final deduped = deduplicateSpaceMessages(messages);
    _inMemoryCache[householdId] = List.from(deduped);
    try {
      if (Hive.isBoxOpen('settings_box')) {
        final box = Hive.box<dynamic>('settings_box');
        final data = deduped.map((m) => m.toCacheJson()).toList();
        await box.put('cached_space_messages_$householdId', data);
      }
    } catch (_) {}
  }

  /// Retrieves the latest read timestamp for a specific user in this space.
  DateTime? getLastReadTimestamp(String householdId, String userId) {
    try {
      if (Hive.isBoxOpen('settings_box')) {
        final box = Hive.box<dynamic>('settings_box');
        final raw = box.get('space_last_read_${householdId}_$userId');
        if (raw is String) {
          return DateTime.tryParse(raw);
        }
      }
    } catch (_) {}
    return null;
  }

  /// Marks all current messages in the Space as read by [userId].
  /// Broadcasts this read receipt so other space members see blue double ticks instantly.
  Future<void> markSpaceMessagesAsRead({
    required String householdId,
    required String userId,
  }) async {
    final now = DateTime.now();

    try {
      if (Hive.isBoxOpen('settings_box')) {
        final box = Hive.box<dynamic>('settings_box');
        await box.put('space_last_read_${householdId}_$userId', now.toIso8601String());
      }
    } catch (_) {}

    final currentCached = getCachedSpaceMessages(householdId);
    bool changed = false;
    final updated = currentCached.map((m) {
      if (m.senderId != userId && !m.readBy.contains(userId)) {
        changed = true;
        return m.copyWith(readBy: [...m.readBy, userId]);
      }
      return m;
    }).toList();

    if (changed) {
      await _saveSpaceMessagesToCache(householdId, updated);
      final activeController = _spaceControllers[householdId];
      if (activeController != null && !activeController.isClosed) {
        activeController.add(updated);
      }
    }

    final client = _supabase;
    if (client != null && NetworkInfoService.lastKnownOnline) {
      try {
        final channel = client.channel('space_chat_$householdId');
        await channel.sendBroadcastMessage(
          event: 'read_receipt',
          payload: {
            'user_id': userId,
            'household_id': householdId,
            'read_at': now.toIso8601String(),
          },
        );
      } catch (_) {}
    }
  }

  void _handleReadReceipt(String householdId, String readerId, String? readAtStr) {
    final readAt = readAtStr != null ? DateTime.tryParse(readAtStr) : DateTime.now();

    try {
      if (Hive.isBoxOpen('settings_box')) {
        final box = Hive.box<dynamic>('settings_box');
        box.put('space_last_read_${householdId}_$readerId', (readAt ?? DateTime.now()).toIso8601String());
      }
    } catch (_) {}

    final currentCached = getCachedSpaceMessages(householdId);
    bool changed = false;
    final updated = currentCached.map((m) {
      if (m.senderId != readerId && !m.readBy.contains(readerId)) {
        if (readAt == null || !m.createdAt.isAfter(readAt)) {
          changed = true;
          return m.copyWith(readBy: [...m.readBy, readerId]);
        }
      }
      return m;
    }).toList();

    if (changed) {
      _saveSpaceMessagesToCache(householdId, updated);
      final activeController = _spaceControllers[householdId];
      if (activeController != null && !activeController.isClosed) {
        activeController.add(updated);
      }
    }
  }

  String _resolveCurrentUserId() {
    final client = _supabase;
    final authUser = client?.auth.currentUser;
    if (authUser != null && authUser.id.isNotEmpty) {
      return authUser.id;
    }
    try {
      if (Hive.isBoxOpen('settings_box')) {
        final cached = Hive.box<dynamic>('settings_box').get('current_user_id')?.toString();
        if (cached != null && cached.isNotEmpty) {
          return cached;
        }
      }
    } catch (_) {}
    return '';
  }

  String _resolveSenderName(User? user) {
    if (user != null) {
      final name = user.userMetadata?['display_name'] ??
          user.userMetadata?['full_name'] ??
          user.userMetadata?['name'];
      if (name is String && name.trim().isNotEmpty) {
        return name.trim();
      }
    }
    try {
      if (Hive.isBoxOpen('settings_box')) {
        final cached = Hive.box<dynamic>('settings_box').get('current_user_name')?.toString();
        if (cached != null && cached.isNotEmpty) {
          return cached;
        }
      }
    } catch (_) {}
    return 'You';
  }

  String? _resolveSenderPhotoUrl(User? user) {
    if (user != null) {
      final photo = user.userMetadata?['photo_url'] ?? user.userMetadata?['avatar_url'];
      if (photo is String && photo.isNotEmpty) return photo;
    }
    try {
      if (Hive.isBoxOpen('settings_box')) {
        final cached = Hive.box<dynamic>('settings_box').get('current_user_photo_url')?.toString();
        if (cached != null && cached.isNotEmpty) {
          return cached;
        }
      }
    } catch (_) {}
    return null;
  }

  List<String> _getPendingDeletedMessageIds(String householdId) {
    try {
      if (Hive.isBoxOpen('settings_box')) {
        final box = Hive.box<dynamic>('settings_box');
        final raw = box.get('cached_deleted_space_messages_$householdId');
        if (raw is List) {
          return raw.map((e) => e.toString()).toList();
        }
      }
    } catch (_) {}
    return const [];
  }

  Future<void> _savePendingDeletedMessageIds(String householdId, List<String> ids) async {
    try {
      if (Hive.isBoxOpen('settings_box')) {
        final box = Hive.box<dynamic>('settings_box');
        await box.put('cached_deleted_space_messages_$householdId', ids);
      }
    } catch (_) {}
  }

  /// Sends a new message to the Space group chat.
  Future<void> sendSpaceMessage({
    required String householdId,
    required String content,
  }) async {
    final client = _supabase;
    final user = client?.auth.currentUser;
    final currentUserId = _resolveCurrentUserId();
    final senderId = currentUserId.isNotEmpty ? currentUserId : (user?.id ?? 'me');

    final trimmed = content.trim();
    if (trimmed.isEmpty) return;

    final senderName = _resolveSenderName(user);
    final senderPhotoUrl = _resolveSenderPhotoUrl(user);

    // 1. Optimistically create local message with pending clock icon for instant perceived feedback
    final localId = 'local_${DateTime.now().millisecondsSinceEpoch}';
    final localMsg = SpaceMessageModel(
      id: localId,
      householdId: householdId,
      senderId: senderId,
      content: trimmed,
      createdAt: DateTime.now(),
      senderName: senderName,
      senderPhotoUrl: senderPhotoUrl,
      readBy: [senderId],
    );

    final currentCached = getCachedSpaceMessages(householdId);
    final updated = deduplicateSpaceMessages([...currentCached, localMsg]);
    await _saveSpaceMessagesToCache(householdId, updated);

    // Notify the active stream controller immediately so the UI adds the message right now!
    final activeController = _spaceControllers[householdId];
    if (activeController != null && !activeController.isClosed) {
      activeController.add(updated);
    }

    final activeLastController = _lastMessageControllers[householdId];
    if (activeLastController != null && !activeLastController.isClosed) {
      activeLastController.add(localMsg);
    }

    // 2. Dispatch asynchronously so UI send is 0ms non-blocking
    unawaited(_dispatchMessage(
      householdId: householdId,
      localMsg: localMsg,
      senderName: senderName,
      senderPhotoUrl: senderPhotoUrl,
    ));
  }

  Future<void> _dispatchMessage({
    required String householdId,
    required SpaceMessageModel localMsg,
    required String senderName,
    required String? senderPhotoUrl,
  }) async {
    final client = _client;
    final user = client?.auth.currentUser;
    final currentUserId = _resolveCurrentUserId();
    final effectiveUserId = user?.id ?? (currentUserId.isNotEmpty && currentUserId != 'me' ? currentUserId : null);

    Future<void> confirm(SpaceMessageModel confirmed) async {
      final current = getCachedSpaceMessages(householdId);
      final replaced = deduplicateSpaceMessages(
        current.map((m) => m.id == localMsg.id ? confirmed : m).toList(),
      );
      await _saveSpaceMessagesToCache(householdId, replaced);
      _lastMessageCache[householdId] = confirmed;
      final activeController = _spaceControllers[householdId];
      if (activeController != null && !activeController.isClosed) {
        activeController.add(replaced);
      }
      final activeLastController = _lastMessageControllers[householdId];
      if (activeLastController != null && !activeLastController.isClosed) {
        activeLastController.add(confirmed);
      }
    }

    // Remote sync with Supabase
    if (client != null && effectiveUserId != null && effectiveUserId.isNotEmpty) {
      final insertData = {
        'household_id': householdId,
        'sender_id': effectiveUserId,
        'content': localMsg.content,
      };

      try {
        Map<String, dynamic>? serverRow;
        try {
          final inserted = await client
              .from('space_messages')
              .insert(insertData)
              .select()
              .timeout(const Duration(seconds: 10));

          if (inserted.isNotEmpty) {
            serverRow = Map<String, dynamic>.from(inserted.first);
          }
        } catch (e) {
          debugPrint('[SpaceChatService] Supabase insert with select failed: $e, trying plain insert');
          try {
            await client
                .from('space_messages')
                .insert(insertData)
                .timeout(const Duration(seconds: 10));
            serverRow = {
              'id': 'msg_${DateTime.now().millisecondsSinceEpoch}',
              ...insertData,
              'created_at': DateTime.now().toIso8601String(),
            };
          } catch (e2) {
            debugPrint('[SpaceChatService] Plain insert also failed: $e2');
          }
        }

        if (serverRow != null) {
          serverRow['sender_name'] = senderName;
          serverRow['sender_photo_url'] = senderPhotoUrl;
          final serverMsg = SpaceMessageModel.fromJson(serverRow);

          await confirm(serverMsg);

          // Broadcast server-confirmed message ONCE over Realtime WebSocket to all active peers
          try {
            final channel = _spaceChannels[householdId] ?? client.channel('space_chat_$householdId');
            await channel.sendBroadcastMessage(
              event: 'new_message',
              payload: {
                ...serverMsg.toCacheJson(),
                'sender_name': senderName,
                'sender_photo_url': senderPhotoUrl,
              },
            );
          } catch (_) {}
          try {
            final lastCh = _lastMessageChannels[householdId] ?? client.channel('last_msg_$householdId');
            await lastCh.sendBroadcastMessage(
              event: 'new_message',
              payload: {
                ...serverMsg.toCacheJson(),
                'sender_name': senderName,
                'sender_photo_url': senderPhotoUrl,
              },
            );
          } catch (_) {}

          try {
            await client.functions.invoke('send-fcm', body: {
              'type': 'INSERT',
              'table': 'space_messages',
              'record': insertData,
            });
          } catch (_) {}

          unawaited(syncPendingSpaceMessages(householdId));
          return;
        }
      } catch (e) {
        debugPrint('[SpaceChatService] Remote sync failed: $e');
      }
    }

    // In guest mode (unauthenticated), transition local optimistic message to confirmed tick:
    if (effectiveUserId == null || effectiveUserId == 'me') {
      await Future<void>.delayed(const Duration(milliseconds: 350));
      final confirmed = localMsg.copyWith(
        id: 'msg_${DateTime.now().millisecondsSinceEpoch}',
      );
      await confirm(confirmed);
    }
  }

  /// Automatically syncs queued messages that were sent offline when connectivity is restored.
  Future<void> syncPendingSpaceMessages(String householdId) async {
    final client = _client;
    if (client == null) return;

    final user = client.auth.currentUser;
    final currentUserId = _resolveCurrentUserId();
    final effectiveUserId = user?.id ?? (currentUserId.isNotEmpty ? currentUserId : null);
    if (effectiveUserId == null || effectiveUserId.isEmpty) return;

    // 1. Process any pending deletions that were queued while offline
    final pendingDeletions = _getPendingDeletedMessageIds(householdId);
    if (pendingDeletions.isNotEmpty) {
      final remainingDeletions = List<String>.from(pendingDeletions);
      for (final delId in pendingDeletions) {
        try {
          await client.from('space_messages').delete().eq('id', delId);
          remainingDeletions.remove(delId);
        } catch (_) {
          break;
        }
      }
      await _savePendingDeletedMessageIds(householdId, remainingDeletions);
    }

    // 2. Process pending offline messages for the current user only
    final cached = getCachedSpaceMessages(householdId);
    final pending = cached.where((m) =>
        m.isPending &&
        (m.senderId == effectiveUserId || m.senderId == 'me' || m.senderId.isEmpty)
    ).toList();

    if (pending.isEmpty) return;

    bool anySynced = false;
    List<SpaceMessageModel> workingList = List<SpaceMessageModel>.from(cached);

    for (final msg in pending) {
      try {
        final insertData = {
          'household_id': householdId,
          'sender_id': effectiveUserId,
          'content': msg.content,
        };

        // Check if an identical message from this sender was already recorded on the server
        try {
          final existing = await client
              .from('space_messages')
              .select('id, household_id, sender_id, content, created_at')
              .eq('household_id', householdId)
              .eq('sender_id', effectiveUserId)
              .eq('content', msg.content)
              .order('created_at', ascending: false)
              .limit(1);

          if (existing is List && existing.isNotEmpty) {
            final row = Map<String, dynamic>.from(existing.first as Map);
            row['sender_name'] = msg.senderName;
            row['sender_photo_url'] = msg.senderPhotoUrl;
            final serverMsg = SpaceMessageModel.fromJson(row);
            workingList = workingList.map((m) => m.id == msg.id ? serverMsg : m).toList();
            anySynced = true;
            continue;
          }
        } catch (_) {}

        Map<String, dynamic>? serverRow;
        try {
          final inserted = await client
              .from('space_messages')
              .insert(insertData)
              .select()
              .timeout(const Duration(seconds: 8));

          if (inserted.isNotEmpty) {
            serverRow = Map<String, dynamic>.from(inserted.first);
          }
        } catch (_) {
          try {
            await client
                .from('space_messages')
                .insert(insertData)
                .timeout(const Duration(seconds: 8));
          } catch (_) {}
        }

        if (serverRow != null) {
          serverRow['sender_name'] = msg.senderName;
          serverRow['sender_photo_url'] = msg.senderPhotoUrl;
          final serverMsg = SpaceMessageModel.fromJson(serverRow);
          workingList = workingList.map((m) => m.id == msg.id ? serverMsg : m).toList();
          anySynced = true;
        }
      } catch (e) {
        debugPrint('[SpaceChatService] Sync pending message ${msg.id} failed: $e');
        break;
      }
    }

    if (anySynced) {
      final dedupedWorking = deduplicateSpaceMessages(workingList);
      await _saveSpaceMessagesToCache(householdId, dedupedWorking);
      final activeController = _spaceControllers[householdId];
      if (activeController != null && !activeController.isClosed) {
        activeController.add(dedupedWorking);
      }
      final activeLastController = _lastMessageControllers[householdId];
      if (activeLastController != null && !activeLastController.isClosed && dedupedWorking.isNotEmpty) {
        _lastMessageCache[householdId] = dedupedWorking.last;
        activeLastController.add(dedupedWorking.last);
      }
    }
  }

  void _syncAllPendingMessages() {
    final ids = <String>{..._spaceControllers.keys, ..._lastMessageControllers.keys};
    for (final householdId in ids) {
      syncPendingSpaceMessages(householdId);
    }
  }

  Future<dynamic> _fetchRawSpaceMessages({
    required SupabaseClient client,
    required String householdId,
    required bool ascending,
    int? limit,
  }) async {
    const fkeyQuery = '*, profiles!space_messages_sender_id_fkey(id, display_name, photo_url)';
    const senderIdQuery = '*, profiles!sender_id(id, display_name, photo_url)';
    const profilesQuery = '*, profiles(id, display_name, photo_url)';

    for (final selectPattern in [fkeyQuery, senderIdQuery, profilesQuery, '*']) {
      try {
        var query = client
            .from('space_messages')
            .select(selectPattern)
            .eq('household_id', householdId)
            .order('created_at', ascending: ascending);
        if (limit != null) {
          query = query.limit(limit);
        }
        return await query;
      } catch (_) {
        continue;
      }
    }
    return [];
  }

  List<SpaceMessageModel> _mapToMessages(String householdId, dynamic data) {
    if (data is! List) return [];
    return data.map((e) {
      final map = Map<String, dynamic>.from(e as Map);
      final senderId = map['sender_id']?.toString() ?? '';
      if ((map['sender_name'] == null || map['sender_name'] == 'Member') &&
          map['sender'] == null &&
          map['profiles'] == null) {
        final cachedName = _memberNamesCache['${householdId}_$senderId'];
        if (cachedName != null && cachedName.isNotEmpty) {
          map['sender_name'] = cachedName;
        }
        final cachedPhoto = _memberPhotosCache['${householdId}_$senderId'];
        if (cachedPhoto != null && cachedPhoto.isNotEmpty) {
          map['sender_photo_url'] = cachedPhoto;
        }
      }
      return SpaceMessageModel.fromJson(map);
    }).where((m) => m.content.trim().isNotEmpty).toList();
  }

  /// Realtime stream of messages in a Space, ordered chronologically.
  Stream<List<SpaceMessageModel>> watchSpaceMessages(String householdId) {
    if (_spaceControllers.containsKey(householdId) && !_spaceControllers[householdId]!.isClosed) {
      unawaited(refreshSpaceMessages(householdId));
      return _spaceControllers[householdId]!.stream;
    }

    final controller = StreamController<List<SpaceMessageModel>>.broadcast();
    _spaceControllers[householdId] = controller;

    // 1. Immediately emit cached messages (0ms latency, like WhatsApp)
    final initialCached = getCachedSpaceMessages(householdId);
    if (initialCached.isNotEmpty) {
      controller.add(initialCached);
    }

    final client = _client;
    final user = client?.auth.currentUser;
    if (client == null || user == null) {
      if (initialCached.isEmpty) {
        controller.add(const []);
      }
      return controller.stream;
    }

    Future<void> fetch() async {
      try {
        await _primeHouseholdMemberNames(householdId);
        final data = await _fetchRawSpaceMessages(
          client: client,
          householdId: householdId,
          ascending: true,
        );

        final list = _mapToMessages(householdId, data);

        // Preserve any pending local messages for CURRENT USER only that aren't yet on server
        final effectiveUserId = _resolveCurrentUserId();
        final existingCached = getCachedSpaceMessages(householdId);
        final pendingLocal = existingCached.where((m) {
          if (!m.isPending) return false;
          if (effectiveUserId.isNotEmpty && m.senderId != effectiveUserId && m.senderId != 'me') {
            return false;
          }
          final alreadyOnServer = list.any((serverMsg) =>
              serverMsg.senderId == m.senderId &&
              serverMsg.content.trim() == m.content.trim() &&
              serverMsg.createdAt.difference(m.createdAt).inSeconds.abs() <= 5);
          return !alreadyOnServer;
        }).toList();

        final combined = deduplicateSpaceMessages([...list, ...pendingLocal]);

        await _saveSpaceMessagesToCache(householdId, combined);

        if (!controller.isClosed) {
          controller.add(combined);
        }

        // If there were pending local messages and server fetch succeeded, sync them now!
        if (pendingLocal.isNotEmpty) {
          unawaited(syncPendingSpaceMessages(householdId));
        }
      } catch (e) {
        // When offline or network fails, if we already had cached messages, do not overwrite with error
        if (!controller.isClosed && getCachedSpaceMessages(householdId).isEmpty) {
          controller.add(const []);
        }
      }
    }

    fetch();

    try {
      final existingCh = _spaceChannels.remove(householdId);
      if (existingCh != null) {
        try {
          unawaited(client.removeChannel(existingCh));
        } catch (_) {}
      }

      final channel = client
          .channel('space_chat_$householdId')
          .onPostgresChanges(
            event: PostgresChangeEvent.all,
            schema: 'public',
            table: 'space_messages',
            callback: (_) => fetch(),
          )
          .onBroadcast(
            event: 'new_message',
            callback: (payload) {
              try {
                final Map<String, dynamic> raw = (payload['payload'] is Map)
                    ? Map<String, dynamic>.from(payload['payload'] as Map)
                    : Map<String, dynamic>.from(payload);
                var newMsg = SpaceMessageModel.fromJson(raw);
                if (newMsg.content.trim().isEmpty) return;

                if (newMsg.senderName == 'Member' || newMsg.senderName.isEmpty) {
                  final cachedName = _memberNamesCache['${householdId}_${newMsg.senderId}'];
                  if (cachedName != null && cachedName.isNotEmpty) {
                    newMsg = newMsg.copyWith(senderName: cachedName);
                  }
                }
                if (newMsg.senderPhotoUrl == null) {
                  final cachedPhoto = _memberPhotosCache['${householdId}_${newMsg.senderId}'];
                  if (cachedPhoto != null && cachedPhoto.isNotEmpty) {
                    newMsg = newMsg.copyWith(senderPhotoUrl: cachedPhoto);
                  }
                }

                if (newMsg.senderId != user.id) {
                  final current = getCachedSpaceMessages(householdId);
                  final updated = deduplicateSpaceMessages([...current, newMsg]);
                  if (updated.length > current.length) {
                    _saveSpaceMessagesToCache(householdId, updated);
                    if (!controller.isClosed) {
                      controller.add(updated);
                    }
                    final lastCtrl = _lastMessageControllers[householdId];
                    if (lastCtrl != null && !lastCtrl.isClosed) {
                      lastCtrl.add(newMsg);
                    }
                  }
                }
              } catch (_) {}
              fetch();
            },
          )
          .onBroadcast(
            event: 'read_receipt',
            callback: (payload) {
              final Map<String, dynamic> raw = (payload['payload'] is Map)
                  ? Map<String, dynamic>.from(payload['payload'] as Map)
                  : Map<String, dynamic>.from(payload);
              final readerId = raw['user_id'] as String?;
              final readAtStr = raw['read_at'] as String?;
              if (readerId != null && readerId != user.id) {
                _handleReadReceipt(householdId, readerId, readAtStr);
              }
            },
          )
          .subscribe();

      _spaceChannels[householdId] = channel;

      controller.onCancel = () {
        if (!controller.hasListener) {
          final ch = _spaceChannels.remove(householdId);
          if (ch != null) {
            try {
              unawaited(client.removeChannel(ch));
            } catch (_) {}
          }
          _spaceControllers.remove(householdId);
        }
      };
    } catch (_) {}

    return controller.stream;
  }

  /// Manually or periodically refreshes space messages from Supabase.
  Future<void> refreshSpaceMessages(String householdId) async {
    final client = _client;
    if (client == null) return;
    try {
      await _primeHouseholdMemberNames(householdId);
      final data = await _fetchRawSpaceMessages(
        client: client,
        householdId: householdId,
        ascending: true,
      );

      final list = _mapToMessages(householdId, data);

      final effectiveUserId = _resolveCurrentUserId();
      final existingCached = getCachedSpaceMessages(householdId);
      final pendingLocal = existingCached.where((m) {
        if (!m.isPending) return false;
        if (effectiveUserId.isNotEmpty && m.senderId != effectiveUserId && m.senderId != 'me') {
          return false;
        }
        final alreadyOnServer = list.any((serverMsg) =>
            serverMsg.senderId == m.senderId &&
            serverMsg.content.trim() == m.content.trim() &&
            serverMsg.createdAt.difference(m.createdAt).inSeconds.abs() <= 5);
        return !alreadyOnServer;
      }).toList();

      final combined = deduplicateSpaceMessages([...list, ...pendingLocal]);

      await _saveSpaceMessagesToCache(householdId, combined);

      final controller = _spaceControllers[householdId];
      if (controller != null && !controller.isClosed) {
        controller.add(combined);
      }
      if (combined.isNotEmpty) {
        _lastMessageCache[householdId] = combined.last;
        final lastCtrl = _lastMessageControllers[householdId];
        if (lastCtrl != null && !lastCtrl.isClosed) {
          lastCtrl.add(combined.last);
        }
      }
    } catch (_) {}
  }

  /// Stream of the most recent message in a Space (for group preview cards).
  Stream<SpaceMessageModel?> watchLastSpaceMessage(String householdId) {
    StreamController<SpaceMessageModel?> controller;
    if (_lastMessageControllers.containsKey(householdId) && !_lastMessageControllers[householdId]!.isClosed) {
      controller = _lastMessageControllers[householdId]!;
      final cached = _lastMessageCache[householdId] ?? getCachedLastSpaceMessage(householdId);
      if (cached != null) {
        Timer.run(() {
          if (!controller.isClosed) controller.add(cached);
        });
      }
    } else {
      controller = StreamController<SpaceMessageModel?>.broadcast();
      _lastMessageControllers[householdId] = controller;
      final cachedLast = _lastMessageCache[householdId] ?? getCachedLastSpaceMessage(householdId);
      if (cachedLast != null) {
        _lastMessageCache[householdId] = cachedLast;
        Timer.run(() {
          if (!controller.isClosed) controller.add(cachedLast);
        });
      }
    }

    final client = _client;
    if (client == null) {
      return controller.stream;
    }

    Future<void> fetchLast() async {
      try {
        await _primeHouseholdMemberNames(householdId);
        final data = await _fetchRawSpaceMessages(
          client: client,
          householdId: householdId,
          ascending: false,
          limit: 1,
        );

        if (!controller.isClosed) {
          final list = _mapToMessages(householdId, data);

          if (list.isNotEmpty) {
            final latest = list.first;
            _lastMessageCache[householdId] = latest;
            controller.add(latest);
            final currentCached = getCachedSpaceMessages(householdId);
            if (currentCached.isEmpty) {
              _saveSpaceMessagesToCache(householdId, [latest]);
            }
          } else {
            if (_lastMessageCache[householdId] == null) {
              controller.add(null);
            }
          }
        }
      } catch (_) {
        // Offline: do not clear controller, leave cached last message
      }
    }

    fetchLast();

    try {
      if (!_lastMessageChannels.containsKey(householdId)) {
        final channel = client
            .channel('last_msg_$householdId')
            .onPostgresChanges(
              event: PostgresChangeEvent.all,
              schema: 'public',
              table: 'space_messages',
              callback: (_) => fetchLast(),
            )
            .onBroadcast(
              event: 'new_message',
              callback: (payload) {
                try {
                  final Map<String, dynamic> raw = (payload['payload'] is Map)
                      ? Map<String, dynamic>.from(payload['payload'] as Map)
                      : Map<String, dynamic>.from(payload);
                  final newMsg = SpaceMessageModel.fromJson(raw);
                  if (newMsg.content.trim().isNotEmpty && !controller.isClosed) {
                    _lastMessageCache[householdId] = newMsg;
                    controller.add(newMsg);
                  }
                } catch (_) {
                  fetchLast();
                }
              },
            )
            .subscribe();

        _lastMessageChannels[householdId] = channel;
      }

      controller.onCancel = () {
        if (!controller.hasListener) {
          final ch = _lastMessageChannels.remove(householdId);
          if (ch != null) {
            try {
              unawaited(client.removeChannel(ch));
            } catch (_) {}
          }
          _lastMessageControllers.remove(householdId);
        }
      };
    } catch (_) {}

    return controller.stream;
  }

  /// Deletes a message locally with 0ms latency, and from Supabase if online.
  Future<void> deleteSpaceMessage({
    required String householdId,
    required String messageId,
  }) async {
    // 1. Instantly remove from local Hive cache
    final currentCached = getCachedSpaceMessages(householdId);
    final updated = currentCached.where((m) => m.id != messageId).toList();
    await _saveSpaceMessagesToCache(householdId, updated);
    _lastMessageCache[householdId] = updated.isNotEmpty ? updated.last : null;

    // 2. Immediately update active stream controllers
    final activeController = _spaceControllers[householdId];
    if (activeController != null && !activeController.isClosed) {
      activeController.add(updated);
    }

    final activeLastController = _lastMessageControllers[householdId];
    if (activeLastController != null && !activeLastController.isClosed) {
      activeLastController.add(updated.isNotEmpty ? updated.last : null);
    }

    // 3. If it's a pending or local message, it never reached server
    if (messageId.startsWith('local_') || (messageId.startsWith('msg_') && !messageId.contains('-'))) return;

    // 4. Remote deletion
    final client = _client;
    if (client != null) {
      try {
        await client.from('space_messages').delete().eq('id', messageId);
      } catch (e) {
        debugPrint('[SpaceChatService] deleteSpaceMessage offline error (queueing): $e');
        final pendingDeletions = _getPendingDeletedMessageIds(householdId);
        if (!pendingDeletions.contains(messageId)) {
          await _savePendingDeletedMessageIds(householdId, [...pendingDeletions, messageId]);
        }
      }
    }
  }

  /// Deletes a message (senders or space admins).
  Future<void> deleteMessage(String messageId, [String? householdId]) async {
    if (householdId != null && householdId.isNotEmpty) {
      await deleteSpaceMessage(householdId: householdId, messageId: messageId);
    } else {
      final client = _client;
      if (client != null) {
        try {
          await client.from('space_messages').delete().eq('id', messageId);
        } catch (_) {}
      }
    }
  }

  void dispose() {
    _connectivitySub?.cancel();
    final client = _client;
    if (client != null) {
      for (final ch in _spaceChannels.values) {
        try {
          unawaited(client.removeChannel(ch));
        } catch (_) {}
      }
      for (final ch in _lastMessageChannels.values) {
        try {
          unawaited(client.removeChannel(ch));
        } catch (_) {}
      }
    }
    _spaceChannels.clear();
    _lastMessageChannels.clear();
    for (final c in _spaceControllers.values) {
      c.close();
    }
    _spaceControllers.clear();
    for (final c in _lastMessageControllers.values) {
      c.close();
    }
    _lastMessageControllers.clear();
  }
}
