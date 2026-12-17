import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:homehq/features/chat/data/models/message_model.dart';
import 'package:injectable/injectable.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';
import 'package:hive_ce_flutter/hive_flutter.dart';
import 'dart:async';

@lazySingleton
class ChatService {
  final SupabaseClient _supabase;
  RealtimeChannel? _presenceChannel;
  final ValueNotifier<Set<String>> _onlineUsers = ValueNotifier<Set<String>>({});
  final Map<String, StreamController<List<MessageModel>>> _chatControllers = {};
  final Map<String, RealtimeChannel> _chatChannels = {};
  Timer? _heartbeatTimer;
  Timer? _presenceReconnectTimer;
  int _presenceReconnectAttempts = 0;
  DateTime? _lastProfileTouch;
  String? _trackedUserId;

  ValueNotifier<Set<String>> get onlineUsers => _onlineUsers;

  ChatService(this._supabase);

  // Initialize and track live user presence
  void initPresence([String? userId]) {
    final currentUid = userId ?? _supabase.auth.currentUser?.id;
    if (currentUid == null || currentUid.isEmpty) return;

    _trackedUserId = currentUid;

    // Start background presence heartbeat
    _startHeartbeat(currentUid);

    // If channel exists and is subscribed, immediately re-track and refresh
    if (_presenceChannel != null) {
      _trackPresence(currentUid);
      _updatePresences();
      return;
    }

    _setupPresenceChannel(currentUid);
  }

  void _setupPresenceChannel(String currentUid) {
    _presenceReconnectTimer?.cancel();
    final oldChannel = _presenceChannel;
    _presenceChannel = null;
    if (oldChannel != null) {
      try {
        unawaited(_supabase.removeChannel(oldChannel));
      } catch (_) {}
    }

    try {
      final channel = _supabase.channel(
        'global_user_presence',
        opts: RealtimeChannelConfig(
          key: currentUid,
        ),
      );
      _presenceChannel = channel;

      channel
          .onPresenceSync((_) => _updatePresences())
          .onPresenceJoin((_) => _updatePresences())
          .onPresenceLeave((_) => _updatePresences())
          .subscribe((status, error) async {
        if (status == RealtimeSubscribeStatus.subscribed) {
          _presenceReconnectAttempts = 0;
          await _trackPresence(currentUid);
          _updatePresences();
        } else if (status == RealtimeSubscribeStatus.closed ||
            status == RealtimeSubscribeStatus.timedOut ||
            status == RealtimeSubscribeStatus.channelError) {
          if (_presenceChannel == channel) {
            _presenceChannel = null;
            if (status != RealtimeSubscribeStatus.closed) {
              try {
                unawaited(_supabase.removeChannel(channel));
              } catch (_) {}
            }
            _schedulePresenceReconnect();
          }
        }
      });
    } catch (_) {
      _schedulePresenceReconnect();
    }
  }

  void _schedulePresenceReconnect() {
    _presenceReconnectTimer?.cancel();
    _presenceReconnectAttempts++;
    final delaySeconds = (_presenceReconnectAttempts * 3).clamp(3, 30);
    _presenceReconnectTimer = Timer(Duration(seconds: delaySeconds), () {
      final uid = _trackedUserId ?? _supabase.auth.currentUser?.id;
      if (uid != null && uid.isNotEmpty) {
        _setupPresenceChannel(uid);
      }
    });
  }

  Future<void> _trackPresence(String currentUid) async {
    if (_presenceChannel == null) return;
    try {
      await _presenceChannel?.track({
        'user_id': currentUid,
        'online_at': DateTime.now().toIso8601String(),
      });
    } catch (_) {}
  }

  void _startHeartbeat(String currentUid) {
    unawaited(_touchProfileActivity(currentUid));
    if (_heartbeatTimer != null && _heartbeatTimer!.isActive) return;

    _heartbeatTimer = Timer.periodic(const Duration(seconds: 25), (_) async {
      final uid = _trackedUserId ?? _supabase.auth.currentUser?.id;
      if (uid != null && uid.isNotEmpty) {
        await _trackPresence(uid);
        await _touchProfileActivity(uid);
      }
    });
  }

  Future<void> _touchProfileActivity(String uid) async {
    final now = DateTime.now();
    if (_lastProfileTouch != null && now.difference(_lastProfileTouch!).inSeconds < 40) {
      return;
    }
    _lastProfileTouch = now;
    try {
      await _supabase.from('profiles').update({
        'updated_at': now.toIso8601String(),
      }).eq('id', uid);
    } catch (_) {}
  }

  void _safeSetOnlineUsers(Set<String> ids) {
    if (setEquals(_onlineUsers.value, ids)) return;

    void apply() {
      if (!setEquals(_onlineUsers.value, ids)) {
        _onlineUsers.value = ids;
      }
    }

    try {
      final binding = WidgetsBinding.instance;
      if (binding.schedulerPhase != SchedulerPhase.idle) {
        binding.addPostFrameCallback((_) => apply());
      } else {
        apply();
      }
    } catch (_) {
      apply();
    }
  }

  void _updatePresences() {
    if (_presenceChannel == null) return;
    try {
      final states = _presenceChannel!.presenceState();
      final ids = <String>{};
      for (final state in states) {
        if (state.key.isNotEmpty && state.key != 'global_user_presence') {
          ids.add(state.key);
        }
        for (final p in state.presences) {
          final uid = (p.payload['user_id'] ?? p.payload['userId']) as String?;
          if (uid != null && uid.isNotEmpty) ids.add(uid);
        }
      }
      _safeSetOnlineUsers(ids);
    } catch (_) {}
  }

  /// Mark a user online locally (e.g. when recent message received)
  void markUserOnlineLocally(String userId) {
    if (userId.isEmpty) return;
    if (!_onlineUsers.value.contains(userId)) {
      final updated = Set<String>.from(_onlineUsers.value)..add(userId);
      _safeSetOnlineUsers(updated);
    }
  }

  /// Check whether a user is online via realtime presence or active database heartbeat
  Future<bool> checkIsUserOnline(String userId) async {
    if (userId.isEmpty) return false;
    if (_onlineUsers.value.contains(userId)) return true;

    try {
      final res = await _supabase
          .from('profiles')
          .select('updated_at')
          .eq('id', userId)
          .maybeSingle();

      if (res != null && res['updated_at'] != null) {
        final updatedAt = DateTime.tryParse(res['updated_at'].toString());
        if (updatedAt != null) {
          final diff = DateTime.now().toUtc().difference(updatedAt.toUtc()).inSeconds;
          // Active within 75 seconds means user is currently online in the app
          if (diff <= 75) {
            markUserOnlineLocally(userId);
            return true;
          }
        }
      }
    } catch (_) {}

    return _onlineUsers.value.contains(userId);
  }

  // Stream live online status for a specific user
  Stream<bool> watchUserPresence(String userId, [String? currentUserId]) {
    initPresence(currentUserId);
    final controller = StreamController<bool>.broadcast();

    void check() {
      if (!controller.isClosed) {
        controller.add(_onlineUsers.value.contains(userId));
      }
    }

    check();
    _onlineUsers.addListener(check);

    controller.onCancel = () {
      _onlineUsers.removeListener(check);
    };

    return controller.stream;
  }

  /// Get cached messages from Hive instantly (0ms latency, like WhatsApp)
  List<MessageModel> getCachedMessages(String friendId) {
    try {
      final user = _supabase.auth.currentUser;
      if (user != null && Hive.isBoxOpen('settings_box')) {
        final box = Hive.box<dynamic>('settings_box');
        final raw = box.get('cached_chat_messages_${user.id}_$friendId');
        if (raw is List && raw.isNotEmpty) {
          return raw
              .map((e) => MessageModel.fromJson(Map<String, dynamic>.from(e as Map)))
              .toList();
        }
      }
    } catch (_) {}
    return const [];
  }

  Future<void> _saveMessagesToCache(String friendId, List<MessageModel> messages) async {
    try {
      final user = _supabase.auth.currentUser;
      if (user != null && Hive.isBoxOpen('settings_box')) {
        final box = Hive.box<dynamic>('settings_box');
        final data = messages.map((m) => m.toCacheJson()).toList();
        await box.put('cached_chat_messages_${user.id}_$friendId', data);
      }
    } catch (_) {}
  }

  // Send a message
  Future<void> sendMessage({
    required String receiverId,
    required String content,
  }) async {
    final user = _supabase.auth.currentUser;
    if (user == null) throw Exception('Not logged in');

    final trimmed = content.trim();
    if (trimmed.isEmpty) return;

    // Optimistically update local cache
    final localMsg = MessageModel(
      id: 'local_${DateTime.now().millisecondsSinceEpoch}',
      senderId: user.id,
      receiverId: receiverId,
      content: trimmed,
      createdAt: DateTime.now(),
      isRead: false,
    );
    final currentCached = getCachedMessages(receiverId);
    final updated = List<MessageModel>.from(currentCached)..add(localMsg);
    await _saveMessagesToCache(receiverId, updated);

    // Notify active stream controller so message appears immediately on screen
    final activeController = _chatControllers[receiverId];
    if (activeController != null && !activeController.isClosed) {
      activeController.add(updated);
    }

    final insertData = {
      'sender_id': user.id,
      'receiver_id': receiverId,
      'content': trimmed,
    };

    try {
      await _supabase.from('messages').insert(insertData);

      try {
        // Trigger push notification
        await _supabase.functions.invoke('send-fcm', body: {
          'type': 'INSERT',
          'table': 'messages',
          'record': insertData,
        });
      } catch (_) {}
    } catch (_) {
      // Offline fallback: message remains preserved in local cache
    }
  }

  // Mark messages as read
  Future<void> markAsRead(String senderId) async {
    final user = _supabase.auth.currentUser;
    if (user == null) return;

    try {
      await _supabase.from('messages')
          .update({'is_read': true})
          .eq('receiver_id', user.id)
          .eq('sender_id', senderId)
          .eq('is_read', false);
    } catch (_) {}
  }

  // Stream messages between current user and friend
  Stream<List<MessageModel>> watchMessages(String friendId) {
    if (_chatControllers.containsKey(friendId) && !_chatControllers[friendId]!.isClosed) {
      return _chatControllers[friendId]!.stream;
    }

    final controller = StreamController<List<MessageModel>>.broadcast();
    _chatControllers[friendId] = controller;

    // 1. Instantly emit cached messages
    final cached = getCachedMessages(friendId);
    if (cached.isNotEmpty) {
      controller.add(cached);
    }

    final user = _supabase.auth.currentUser;
    if (user == null) {
      if (cached.isEmpty) controller.add(const []);
      return controller.stream;
    }

    Future<void> fetch() async {
      try {
        final data = await _supabase
            .from('messages')
            .select()
            .or('and(sender_id.eq.${user.id},receiver_id.eq.$friendId),and(sender_id.eq.$friendId,receiver_id.eq.${user.id})')
            .order('created_at', ascending: true);

        final list = (data as List)
            .map((e) => MessageModel.fromJson(e as Map<String, dynamic>))
            .toList();

        await _saveMessagesToCache(friendId, list);

        if (!controller.isClosed) {
          controller.add(list);
        }
      } catch (e) {
        if (!controller.isClosed && getCachedMessages(friendId).isEmpty) {
          controller.add(const []);
        }
      }
    }

    fetch();

    try {
      final channel = _supabase.channel('messages-${user.id}-$friendId')
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'messages',
          callback: (payload) => fetch(),
        ).subscribe();

      _chatChannels[friendId] = channel;

      controller.onCancel = () {
        if (!controller.hasListener) {
          final ch = _chatChannels.remove(friendId);
          if (ch != null) {
            try {
              unawaited(_supabase.removeChannel(ch));
            } catch (_) {}
          }
          _chatControllers.remove(friendId);
        }
      };
    } catch (_) {}

    return controller.stream;
  }

  void dispose() {
    _heartbeatTimer?.cancel();
    _presenceReconnectTimer?.cancel();
    final oldChannel = _presenceChannel;
    _presenceChannel = null;
    if (oldChannel != null) {
      try {
        unawaited(_supabase.removeChannel(oldChannel));
      } catch (_) {}
    }
    for (final ch in _chatChannels.values) {
      try {
        unawaited(_supabase.removeChannel(ch));
      } catch (_) {}
    }
    _chatChannels.clear();
    for (final c in _chatControllers.values) {
      c.close();
    }
    _chatControllers.clear();
  }
}
