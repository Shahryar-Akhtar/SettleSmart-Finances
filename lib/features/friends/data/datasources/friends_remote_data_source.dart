import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:homehq/core/error/exceptions.dart';
import 'package:homehq/core/services/network_info_service.dart';
import 'package:injectable/injectable.dart';
import 'package:supabase_flutter/supabase_flutter.dart' hide AuthException;
import 'package:hive_ce_flutter/hive_flutter.dart';
import 'package:homehq/features/friends/data/models/friend_model.dart';
import '../services/friend_mascot_stats_service.dart';

abstract class FriendsRemoteDataSource {
  Future<void> sendFriendRequest(String currentUserId, String targetIdentifier);
  Future<void> sendFriendRequestByUid(String currentUserId, String targetUid);
  Future<void> acceptFriendRequest(String currentUserId, String friendId);
  Future<void> removeFriend(String currentUserId, String friendId);
  Future<String?> autoAcceptFriend({
    required String currentUserId,
    String? targetTag,
    String? targetUid,
  });
  Stream<List<FriendModel>> watchFriends(String userId);
}

@LazySingleton(as: FriendsRemoteDataSource)
class FriendsRemoteDataSourceImpl implements FriendsRemoteDataSource {
  final SupabaseClient _supabase;

  FriendsRemoteDataSourceImpl(this._supabase);

  @override
  Future<void> sendFriendRequestByUid(String currentUserId, String targetUid) async {
    if (currentUserId == targetUid) {
      throw const ServerException(message: 'Cannot send friend request to yourself');
    }

    try {
      final target = await _supabase.from('profiles').select('id').eq('id', targetUid).maybeSingle();
      if (target == null) throw const ServerException(message: 'User not found');

      await _supabase.from('friendships').insert({
        'user_id': currentUserId,
        'friend_id': targetUid,
        'status': 'pending',
      });
    } catch (e) {
      throw ServerException(message: e.toString());
    }
  }

  @override
  Future<void> sendFriendRequest(String currentUserId, String targetIdentifier) async {
    try {
      List<dynamic> results;
      final identifier = targetIdentifier.trim();
      
      if (identifier.contains('@')) {
        results = await _supabase.from('profiles').select().eq('email', identifier.toLowerCase()).limit(1);
      } else {
        // Assume it's a 6-digit tag. Uppercase it for searching.
        results = await _supabase.from('profiles').select().ilike('username', identifier).limit(1);
      }

      if (results.isEmpty) {
        throw const ServerException(message: 'No account found with that email or Tag. Make sure they have registered first!');
      }

      final targetUserId = results.first['id'] as String;

      if (currentUserId == targetUserId) {
        throw const ServerException(message: 'Cannot send friend request to yourself');
      }

      await _supabase.from('friendships').insert({
        'user_id': currentUserId,
        'friend_id': targetUserId,
        'status': 'pending',
      });
    } catch (e) {
      if (e is ServerException) rethrow;
      throw ServerException(message: e.toString());
    }
  }

  @override
  Future<void> acceptFriendRequest(String currentUserId, String friendId) async {
    try {
      await _supabase.from('friendships')
          .update({'status': 'accepted'})
          .eq('user_id', friendId)
          .eq('friend_id', currentUserId);
    } catch (e) {
      throw ServerException(message: e.toString());
    }
  }

  @override
  Future<void> removeFriend(String currentUserId, String friendId) async {
    try {
      await _supabase.from('friendships')
          .delete()
          .or('and(user_id.eq.$currentUserId,friend_id.eq.$friendId),and(user_id.eq.$friendId,friend_id.eq.$currentUserId)');
    } catch (e) {
      throw ServerException(message: e.toString());
    }
  }

  @override
  Future<String?> autoAcceptFriend({
    required String currentUserId,
    String? targetTag,
    String? targetUid,
  }) async {
    try {
      String? targetId = targetUid;
      String? targetName;

      if (targetId == null && targetTag != null && targetTag.trim().isNotEmpty) {
        final cleanTag = targetTag.replaceAll('#', '').replaceAll('@', '').trim();
        
        // 1. Try finding by username (case-insensitive)
        var res = await _supabase
            .from('profiles')
            .select('id, display_name, username')
            .ilike('username', cleanTag)
            .maybeSingle();

        // 2. Fallback: check if username has leading @
        res ??= await _supabase
            .from('profiles')
            .select('id, display_name, username')
            .ilike('username', '@$cleanTag')
            .maybeSingle();

        // 3. Fallback: check if cleanTag is a profile UID
        res ??= await _supabase
            .from('profiles')
            .select('id, display_name, username')
            .eq('id', cleanTag)
            .maybeSingle();

        if (res != null) {
          targetId = res['id'] as String;
          targetName = res['display_name'] as String? ?? res['username'] as String?;
        }
      } else if (targetId != null) {
        final res = await _supabase
            .from('profiles')
            .select('id, display_name, username')
            .eq('id', targetId)
            .maybeSingle();
        if (res != null) {
          targetName = res['display_name'] as String? ?? res['username'] as String?;
        }
      }

      if (targetId == null) return null;
      if (targetId == currentUserId) return '__SELF__';

      // Check if a friendship record already exists between them
      // NOTE: Table 'friendships' has composite primary key (user_id, friend_id) and NO 'id' column.
      var existing = await _supabase
          .from('friendships')
          .select('user_id, friend_id, status')
          .eq('user_id', currentUserId)
          .eq('friend_id', targetId)
          .maybeSingle();

      existing ??= await _supabase
          .from('friendships')
          .select('user_id, friend_id, status')
          .eq('user_id', targetId)
          .eq('friend_id', currentUserId)
          .maybeSingle();

      if (existing != null) {
        if (existing['status'] != 'accepted') {
          await _supabase
              .from('friendships')
              .update({'status': 'accepted'})
              .eq('user_id', existing['user_id'] as Object)
              .eq('friend_id', existing['friend_id'] as Object);
        }
      } else {
        // ALWAYS use currentUserId as user_id to satisfy Supabase RLS policy:
        // CREATE POLICY "Friendships: self create" ON public.friendships FOR INSERT WITH CHECK (auth.uid() = user_id);
        await _supabase.from('friendships').insert({
          'user_id': currentUserId,
          'friend_id': targetId,
          'status': 'accepted',
        });
      }

      final resolvedName = (targetName != null && targetName.trim().isNotEmpty)
          ? targetName.trim()
          : (targetTag != null && targetTag.trim().isNotEmpty ? targetTag.trim().toUpperCase() : 'Friend');

      return resolvedName;
    } catch (e) {
      debugPrint('[autoAcceptFriend] Error auto-connecting friendship: $e');
      return null;
    }
  }

  Future<List<FriendModel>> _fetchFriends(String userId) async {
    final rows = await _supabase.from('friendships')
        .select('*, sender:profiles!friendships_user_id_fkey(id, email, display_name, photo_url, username, fcm_tokens), receiver:profiles!friendships_friend_id_fkey(id, email, display_name, photo_url, username, fcm_tokens)')
        .or('user_id.eq.$userId,friend_id.eq.$userId');
        
    return rows.map((row) {
      final isSender = row['user_id'] == userId;
      final otherProfile = (isSender ? row['receiver'] : row['sender']) as Map<String, dynamic>? ?? {};
      final dbStatus = row['status'] as String;
      
      // Auto-extract friend mascot & streak stats from cloud profile
      FriendMascotStatsService.extractMascotStatsFromProfile(otherProfile);

      String friendStatus;
      if (dbStatus == 'accepted') {
        friendStatus = 'accepted';
      } else {
        friendStatus = isSender ? 'pending_sent' : 'pending_received';
      }
      
      return FriendModel(
        uid: otherProfile['id'] as String? ?? '',
        email: otherProfile['email'] as String? ?? '',
        displayName: otherProfile['display_name'] as String? ?? '',
        photoUrl: otherProfile['photo_url'] as String? ?? '',
        status: friendStatus,
        username: otherProfile['username'] as String?,
      );
    }).toList();
  }

  @override
  Stream<List<FriendModel>> watchFriends(String userId) {
    final controller = StreamController<List<FriendModel>>();
    
    // 1. Immediately emit cached friends (0ms latency, works fully offline)
    bool hasCached = false;
    try {
      if (Hive.isBoxOpen('settings_box')) {
        final box = Hive.box<dynamic>('settings_box');
        if (box.containsKey('cached_friends_$userId')) {
          final raw = box.get('cached_friends_$userId');
          if (raw is List) {
            final list = raw.map((item) => FriendModel.fromJson(Map<String, dynamic>.from(item as Map))).toList();
            controller.add(list);
            hasCached = true;
          }
        }
      }
    } catch (_) {}

    // If offline and no cache existed, emit empty list immediately to prevent hang
    if (!NetworkInfoService.lastKnownOnline && !hasCached) {
      controller.add(const []);
    }

    Future<void> fetch() async {
      // If offline, skip network query that hangs
      if (!NetworkInfoService.lastKnownOnline) {
        if (!hasCached && !controller.isClosed) {
          controller.add(const []);
        }
        return;
      }

      try {
        final friends = await _fetchFriends(userId);
        try {
          if (Hive.isBoxOpen('settings_box')) {
            final box = Hive.box<dynamic>('settings_box');
            final jsonList = friends.map((m) => m.toJson()).toList();
            await box.put('cached_friends_$userId', jsonList);
          }
        } catch (_) {}
        if (!controller.isClosed) controller.add(friends);
      } catch (e) {
        try {
          if (Hive.isBoxOpen('settings_box')) {
            final box = Hive.box<dynamic>('settings_box');
            final raw = box.get('cached_friends_$userId');
            if (raw is List) {
              final list = raw.map((item) => FriendModel.fromJson(Map<String, dynamic>.from(item as Map))).toList();
              if (!controller.isClosed) controller.add(list);
              return;
            }
          }
        } catch (_) {}
        if (!controller.isClosed) {
          if (!NetworkInfoService.lastKnownOnline || NetworkInfoService.isNetworkError(e)) {
            controller.add(const []);
          } else {
            controller.addError(ServerException(message: e.toString()));
          }
        }
      }
    }
    
    fetch();
    
    try {
      final channel = _supabase.channel('friends-$userId')
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'friendships',
          callback: (payload) => fetch(),
        ).subscribe();
        
      controller.onCancel = () => _supabase.removeChannel(channel);
    } catch (_) {}
    
    return controller.stream;
  }
}



