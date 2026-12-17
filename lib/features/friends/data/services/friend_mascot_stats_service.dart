import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:hive_ce_flutter/hive_flutter.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../../mascot/core/mascot_streak_service.dart';
import '../../../mascot/core/mascot_game_service.dart';
import '../../../mascot/core/mascot_settings_service.dart';
import '../../../mascot/domain/models/mascot_outfit.dart';
import '../../domain/entities/friend.dart';

class FriendMascotStats {
  final String userId;
  final String displayName;
  final String? photoUrl;
  final int streak;
  final int coins;
  final int bestCoinCatch;
  final int bestPadMemory;
  final DateTime lastUpdated;
  final MascotOutfit outfit;

  const FriendMascotStats({
    required this.userId,
    required this.displayName,
    this.photoUrl,
    required this.streak,
    required this.coins,
    required this.bestCoinCatch,
    required this.bestPadMemory,
    required this.lastUpdated,
    this.outfit = const MascotOutfit(),
  });

  Map<String, dynamic> toJson() => {
        'userId': userId,
        'displayName': displayName,
        'photoUrl': photoUrl,
        'streak': streak,
        'coins': coins,
        'bestCoinCatch': bestCoinCatch,
        'bestPadMemory': bestPadMemory,
        'lastUpdated': lastUpdated.toIso8601String(),
        'outfit': outfit.toJson(),
      };

  factory FriendMascotStats.fromJson(Map<String, dynamic> json) {
    return FriendMascotStats(
      userId: json['userId'] as String? ?? '',
      displayName: json['displayName'] as String? ?? 'Friend',
      photoUrl: json['photoUrl'] as String?,
      streak: (json['streak'] as num?)?.toInt() ?? 1,
      coins: (json['coins'] as num?)?.toInt() ?? 0,
      bestCoinCatch: (json['bestCoinCatch'] as num?)?.toInt() ?? 0,
      bestPadMemory: (json['bestPadMemory'] as num?)?.toInt() ?? 0,
      lastUpdated: DateTime.tryParse(json['lastUpdated'] as String? ?? '') ?? DateTime.now(),
      outfit: json['outfit'] is Map
          ? MascotOutfit.fromJson(Map<String, dynamic>.from(json['outfit'] as Map))
          : const MascotOutfit(),
    );
  }
}

class LeaderboardEntry {
  final int rank;
  final String userId;
  final String name;
  final String? photoUrl;
  final int streak;
  final int coins;
  final int bestCoinCatch;
  final int bestPadMemory;
  final bool isCurrentUser;

  const LeaderboardEntry({
    required this.rank,
    required this.userId,
    required this.name,
    this.photoUrl,
    required this.streak,
    required this.coins,
    required this.bestCoinCatch,
    required this.bestPadMemory,
    required this.isCurrentUser,
  });
}

/// Central service managing friends' mascot streaks and mini-game high scores.
/// Enables friends to track who's got the highest streak, see each other's mini-game scores,
/// and share updates in real-time across devices.
class FriendMascotStatsService {
  FriendMascotStatsService._();

  static const String _boxKey = 'settings_box';
  static const String _mascotTokenPrefix = 'ss_mascot:v1:';
  static RealtimeChannel? _statsChannel;
  static final ValueNotifier<int> _statsSyncRevision = ValueNotifier<int>(0);
  static bool _listenersBound = false;
  static Timer? _debounceSyncTimer;

  static ValueListenable<int> get revisionNotifier => _statsSyncRevision;

  /// Baseline stats for any friend who has not opened or synced the app yet.
  /// If the user has not opened the app, their streak is strictly 0.
  static FriendMascotStats _generateBaseline(String userId, String displayName, String? photoUrl) {
    return FriendMascotStats(
      userId: userId,
      displayName: displayName,
      photoUrl: photoUrl,
      streak: 0,
      coins: 0,
      bestCoinCatch: 0,
      bestPadMemory: 0,
      lastUpdated: DateTime.fromMillisecondsSinceEpoch(0),
      outfit: const MascotOutfit(),
    );
  }

  /// Gets the Mascot & Mini-Game stats for a friend or current user.
  static FriendMascotStats getStats(
    String userId, {
    String displayName = 'Friend',
    String? photoUrl,
    String? currentUserId,
  }) {
    String? myUid = currentUserId;
    if (myUid == null) {
      try {
        myUid = Supabase.instance.client.auth.currentUser?.id;
      } catch (_) {}
    }

    if (myUid != null && userId == myUid) {
      return FriendMascotStats(
        userId: userId,
        displayName: displayName,
        photoUrl: photoUrl,
        streak: MascotStreakService.streak,
        coins: MascotGameService.coins,
        bestCoinCatch: MascotGameService.bestCoinCatch,
        bestPadMemory: MascotGameService.bestPadMemory,
        lastUpdated: DateTime.now(),
        outfit: MascotSettingsService.outfit,
      );
    }

    try {
      if (Hive.isBoxOpen(_boxKey)) {
        final box = Hive.box<dynamic>(_boxKey);
        final raw = box.get('friend_mascot_stats_$userId');
        if (raw is Map) {
          final cached = FriendMascotStats.fromJson(Map<String, dynamic>.from(raw));

          // Check if the streak has expired:
          // A streak requires opening the app within consecutive 24h / calendar day cycles.
          // If more than 1 day has passed without opening the app, the streak resets to 0.
          final now = DateTime.now();
          final today = DateTime(now.year, now.month, now.day);
          final lastCalDate = DateTime(cached.lastUpdated.year, cached.lastUpdated.month, cached.lastUpdated.day);
          final diffDays = today.difference(lastCalDate).inDays;
          final isStreakValid = diffDays <= 1 && cached.streak > 0;
          final effectiveStreak = isStreakValid ? cached.streak : 0;

          return FriendMascotStats(
            userId: cached.userId,
            displayName: displayName.isNotEmpty ? displayName : cached.displayName,
            photoUrl: photoUrl ?? cached.photoUrl,
            streak: effectiveStreak,
            coins: cached.coins,
            bestCoinCatch: cached.bestCoinCatch,
            bestPadMemory: cached.bestPadMemory,
            lastUpdated: cached.lastUpdated,
            outfit: cached.outfit,
          );
        }
      }
    } catch (_) {}

    return _generateBaseline(userId, displayName, photoUrl);
  }

  /// Saves updated stats to local Hive cache.
  static Future<void> saveStats(FriendMascotStats stats) async {
    try {
      if (Hive.isBoxOpen(_boxKey)) {
        final box = Hive.box<dynamic>(_boxKey);
        await box.put('friend_mascot_stats_${stats.userId}', stats.toJson());
        _statsSyncRevision.value++;
      }
    } catch (_) {}
  }

  /// Computes the full streak leaderboard including the user and all friends.
  static List<LeaderboardEntry> getStreakLeaderboard({
    required List<Friend> friends,
    required String currentUserId,
    required String currentUserName,
    String? currentUserPhotoUrl,
  }) {
    final entries = <LeaderboardEntry>[];

    // Current user
    entries.add(LeaderboardEntry(
      rank: 1,
      userId: currentUserId,
      name: currentUserName.isNotEmpty ? currentUserName : 'You',
      photoUrl: currentUserPhotoUrl,
      streak: MascotStreakService.streak,
      coins: MascotGameService.coins,
      bestCoinCatch: MascotGameService.bestCoinCatch,
      bestPadMemory: MascotGameService.bestPadMemory,
      isCurrentUser: true,
    ));

    // Accepted friends
    for (final friend in friends) {
      if (friend.status != 'accepted') continue;
      final stats = getStats(
        friend.uid,
        displayName: friend.displayName.isNotEmpty ? friend.displayName : (friend.username ?? friend.email),
        photoUrl: friend.photoUrl,
        currentUserId: currentUserId,
      );

      entries.add(LeaderboardEntry(
        rank: 1,
        userId: friend.uid,
        name: friend.displayName.isNotEmpty ? friend.displayName : (friend.username ?? friend.email),
        photoUrl: friend.photoUrl,
        streak: stats.streak,
        coins: stats.coins,
        bestCoinCatch: stats.bestCoinCatch,
        bestPadMemory: stats.bestPadMemory,
        isCurrentUser: false,
      ));
    }

    // Sort descending by streak, tie-breaker: best Coin Catch, then best Pad Memory
    entries.sort((a, b) {
      final cmp = b.streak.compareTo(a.streak);
      if (cmp != 0) return cmp;
      final coinCmp = b.bestCoinCatch.compareTo(a.bestCoinCatch);
      if (coinCmp != 0) return coinCmp;
      return b.bestPadMemory.compareTo(a.bestPadMemory);
    });

    // Assign 1-indexed ranks
    return List.generate(entries.length, (i) {
      final e = entries[i];
      return LeaderboardEntry(
        rank: i + 1,
        userId: e.userId,
        name: e.name,
        photoUrl: e.photoUrl,
        streak: e.streak,
        coins: e.coins,
        bestCoinCatch: e.bestCoinCatch,
        bestPadMemory: e.bestPadMemory,
        isCurrentUser: e.isCurrentUser,
      );
    });
  }

  /// Binds reactive change listeners to local streak, outfit, and coins so cloud stays in sync.
  static void _bindLocalChangeListeners() {
    if (_listenersBound) return;
    _listenersBound = true;

    void onLocalChanged() {
      _debounceSyncTimer?.cancel();
      _debounceSyncTimer = Timer(const Duration(milliseconds: 600), () {
        unawaited(syncMyStatsToCloud());
      });
    }

    try {
      MascotStreakService.streakNotifier.addListener(onLocalChanged);
      MascotSettingsService.outfitNotifier.addListener(onLocalChanged);
      MascotGameService.coinsNotifier.addListener(onLocalChanged);
    } catch (_) {}
  }

  /// Extracts FriendMascotStats from a Supabase profile record if present.
  static FriendMascotStats? extractMascotStatsFromProfile(Map<String, dynamic> profileMap) {
    try {
      final rawTokens = profileMap['fcm_tokens'];
      if (rawTokens is Iterable) {
        for (final token in rawTokens) {
          if (token is String && token.startsWith(_mascotTokenPrefix)) {
            final jsonStr = token.substring(_mascotTokenPrefix.length);
            final json = jsonDecode(jsonStr) as Map<String, dynamic>;
            final stats = FriendMascotStats.fromJson(json);
            if (stats.userId.isNotEmpty) {
              saveStats(stats);
              return stats;
            }
          }
        }
      }
    } catch (e) {
      debugPrint('[FriendMascotStatsService] extract error: $e');
    }
    return null;
  }

  /// Fetches a specific friend's mascot stats from their Supabase profile.
  static Future<FriendMascotStats?> fetchFriendStats(String friendId) async {
    try {
      final client = Supabase.instance.client;
      if (client.auth.currentUser == null) return null;

      final res = await client
          .from('profiles')
          .select('id, display_name, photo_url, fcm_tokens')
          .eq('id', friendId)
          .maybeSingle();

      if (res != null) {
        final stats = extractMascotStatsFromProfile(Map<String, dynamic>.from(res));
        if (stats != null) {
          _statsSyncRevision.value++;
          return stats;
        }
      }
    } catch (e) {
      debugPrint('[FriendMascotStatsService] fetchFriendStats error: $e');
    }
    return null;
  }

  /// Batch-fetches all friends' mascot stats in one fast query.
  static Future<void> fetchAllFriendsStats(List<String> friendIds) async {
    if (friendIds.isEmpty) return;
    try {
      final client = Supabase.instance.client;
      if (client.auth.currentUser == null) return;

      final rows = await client
          .from('profiles')
          .select('id, display_name, photo_url, fcm_tokens')
          .inFilter('id', friendIds);

      bool updated = false;
      for (final row in rows) {
        final stats = extractMascotStatsFromProfile(Map<String, dynamic>.from(row as Map));
        if (stats != null) updated = true;
      }
      if (updated) {
        _statsSyncRevision.value++;
      }
    } catch (e) {
      debugPrint('[FriendMascotStatsService] fetchAllFriendsStats error: $e');
    }
  }

  /// Persists current user's streak, coins, game scores, and wardrobe outfit
  /// directly to their cloud profile in Supabase and notifies peers via Realtime.
  static Future<void> syncMyStatsToCloud() async {
    try {
      final client = Supabase.instance.client;
      final user = client.auth.currentUser;
      if (user == null) return;

      final myStats = FriendMascotStats(
        userId: user.id,
        displayName: (user.userMetadata?['display_name'] ?? user.userMetadata?['full_name'] ?? 'Friend').toString(),
        photoUrl: user.userMetadata?['avatar_url'] as String?,
        streak: MascotStreakService.streak,
        coins: MascotGameService.coins,
        bestCoinCatch: MascotGameService.bestCoinCatch,
        bestPadMemory: MascotGameService.bestPadMemory,
        lastUpdated: DateTime.now(),
        outfit: MascotSettingsService.outfit,
      );

      // 1. Immediately cache locally
      await saveStats(myStats);

      // 2. Persist to cloud profile row in Supabase
      final profile = await client
          .from('profiles')
          .select('fcm_tokens')
          .eq('id', user.id)
          .maybeSingle();

      final existingTokens = List<String>.from((profile?['fcm_tokens'] as Iterable?) ?? []);
      existingTokens.removeWhere((t) => t.startsWith(_mascotTokenPrefix));
      existingTokens.add('$_mascotTokenPrefix${jsonEncode(myStats.toJson())}');

      await client.from('profiles').update({
        'fcm_tokens': existingTokens,
        'updated_at': DateTime.now().toIso8601String(),
      }).eq('id', user.id);

      // 3. Broadcast real-time ping to any online friends
      await broadcastMyStats();
    } catch (e) {
      debugPrint('[FriendMascotStatsService] syncMyStatsToCloud error: $e');
    }
  }

  /// Initializes realtime social sync with Supabase Realtime Broadcast & Cloud Persistence.
  static void initializeRealtimeSync() {
    _bindLocalChangeListeners();

    try {
      final client = Supabase.instance.client;
      if (client.auth.currentUser == null) return;

      unawaited(syncMyStatsToCloud());

      if (_statsChannel != null) return;

      final channel = client.channel('mascot_social_sync');
      _statsChannel = channel;

      channel.onBroadcast(event: 'mascot_stats_ping', callback: (payload) {
        try {
          final stats = FriendMascotStats.fromJson(payload);
          if (stats.userId.isNotEmpty && stats.userId != client.auth.currentUser?.id) {
            saveStats(stats);
          }
        } catch (_) {}
      });

      channel.subscribe((status, error) {
        if (status == RealtimeSubscribeStatus.subscribed) {
          unawaited(broadcastMyStats());
        }
      });
    } catch (_) {}
  }

  /// Broadcasts current user's mascot stats to all friends listening.
  static Future<void> broadcastMyStats() async {
    try {
      final client = Supabase.instance.client;
      final user = client.auth.currentUser;
      if (user == null || _statsChannel == null) return;

      final myStats = FriendMascotStats(
        userId: user.id,
        displayName: (user.userMetadata?['display_name'] ?? user.userMetadata?['full_name'] ?? 'Friend').toString(),
        photoUrl: user.userMetadata?['avatar_url'] as String?,
        streak: MascotStreakService.streak,
        coins: MascotGameService.coins,
        bestCoinCatch: MascotGameService.bestCoinCatch,
        bestPadMemory: MascotGameService.bestPadMemory,
        lastUpdated: DateTime.now(),
        outfit: MascotSettingsService.outfit,
      );

      await _statsChannel?.sendBroadcastMessage(
        event: 'mascot_stats_ping',
        payload: myStats.toJson(),
      );
    } catch (_) {}
  }
}
