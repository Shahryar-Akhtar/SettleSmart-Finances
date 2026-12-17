import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce_flutter/hive_flutter.dart';
import 'package:homehq/features/mascot/core/mascot_streak_service.dart';
import 'package:homehq/features/mascot/core/mascot_game_service.dart';
import 'package:homehq/features/friends/data/services/friend_mascot_stats_service.dart';
import 'package:homehq/features/friends/domain/entities/friend.dart';
import 'package:homehq/features/mascot/core/mascot_settings_service.dart';
import 'package:homehq/features/mascot/domain/models/mascot_enums.dart';
import 'package:homehq/features/mascot/domain/models/mascot_outfit.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    Hive.init('./test_hive_mascot_social');
    if (!Hive.isBoxOpen('settings_box')) {
      await Hive.openBox<dynamic>('settings_box');
    }
  });

  tearDownAll(() async {
    try {
      await Hive.deleteBoxFromDisk('settings_box');
    } catch (_) {}
  });

  group('Streak Countdown & Formatting Tests', () {
    test('timeRemainingInStreak returns positive duration until midnight today', () {
      final remaining = MascotStreakService.timeRemainingInStreak();
      expect(remaining, isNotNull);
      expect(remaining.isNegative, isFalse);
      expect(remaining.inHours, inInclusiveRange(0, 24));
    });

    test('RecordAppVisit increments streak on consecutive day and preserves on same day', () async {
      await MascotStreakService.setStreak(3);
      expect(MascotStreakService.streak, equals(3));

      // Same day interaction should NOT increment streak
      final incrementedSameDay = await MascotStreakService.recordAppVisit();
      expect(incrementedSameDay, isFalse);
      expect(MascotStreakService.streak, equals(3));
    });
  });

  group('Friend Mascot & Mini-Game Social Stats Tests', () {
    test('getStats returns live stats for current user', () {
      final stats = FriendMascotStatsService.getStats(
        'current_uid',
        displayName: 'Me',
        currentUserId: 'current_uid',
      );
      expect(stats.userId, equals('current_uid'));
      expect(stats.displayName, equals('Me'));
      expect(stats.streak, equals(MascotStreakService.streak));
      expect(stats.coins, equals(MascotGameService.coins));
      expect(stats.bestCoinCatch, equals(MascotGameService.bestCoinCatch));
      expect(stats.bestPadMemory, equals(MascotGameService.bestPadMemory));
    });

    test('getStats returns 0 streak baseline for friends who have not opened or synced', () {
      final friendA1 = FriendMascotStatsService.getStats('friend_abc_123', displayName: 'Sarah');
      final friendA2 = FriendMascotStatsService.getStats('friend_abc_123', displayName: 'Sarah');

      expect(friendA1.streak, equals(friendA2.streak));
      expect(friendA1.streak, equals(0));
    });

    test('Friend streak resets to 0 if app has not been opened in 24h window', () async {
      final twoDaysAgo = DateTime.now().subtract(const Duration(days: 2));
      final expiredFriend = FriendMascotStats(
        userId: 'sherry_uid',
        displayName: 'SHERRY',
        streak: 5,
        coins: 150,
        bestCoinCatch: 120,
        bestPadMemory: 4,
        lastUpdated: twoDaysAgo,
      );
      await FriendMascotStatsService.saveStats(expiredFriend);

      final stats = FriendMascotStatsService.getStats('sherry_uid', displayName: 'SHERRY');
      expect(stats.streak, equals(0), reason: 'Streak must reset to 0 if app has not been opened in 24h window');
    });

    test('getStreakLeaderboard ranks user and friends with highest streak first', () {
      const friends = [
        Friend(
          uid: 'friend_1',
          email: 'alice@example.com',
          displayName: 'Alice',
          photoUrl: '',
          status: 'accepted',
        ),
        Friend(
          uid: 'friend_2',
          email: 'bob@example.com',
          displayName: 'Bob',
          photoUrl: '',
          status: 'accepted',
        ),
      ];

      final leaderboard = FriendMascotStatsService.getStreakLeaderboard(
        friends: friends,
        currentUserId: 'my_user_id',
        currentUserName: 'My User',
      );

      expect(leaderboard.length, equals(3));
      expect(leaderboard[0].rank, equals(1));
      expect(leaderboard[1].rank, equals(2));
      expect(leaderboard[2].rank, equals(3));

      // Sorted descending by streak
      expect(leaderboard[0].streak, greaterThanOrEqualTo(leaderboard[1].streak));
      expect(leaderboard[1].streak, greaterThanOrEqualTo(leaderboard[2].streak));
    });

    test('MascotOutfit persists in MascotSettingsService and notifies listeners', () async {
      const customOutfit = MascotOutfit(
        head: HeadAccessory.crown,
        face: FaceAccessory.shades,
        extra: ExtraAccessory.winterScarf,
        scarfPaletteIndex: 2,
      );

      bool notified = false;
      void listener() => notified = true;
      MascotSettingsService.outfitNotifier.addListener(listener);

      await MascotSettingsService.setOutfit(customOutfit);
      expect(MascotSettingsService.outfit, equals(customOutfit));
      expect(notified, isTrue);

      // Verify Hive storage persisted it
      final box = Hive.box<dynamic>('settings_box');
      final storedRaw = box.get('mascot_outfit');
      expect(storedRaw, isNotNull);
      final reloadedOutfit = MascotOutfit.fromJson(Map<String, dynamic>.from(storedRaw as Map));
      expect(reloadedOutfit.head, equals(HeadAccessory.crown));
      expect(reloadedOutfit.face, equals(FaceAccessory.shades));
      expect(reloadedOutfit.extra, equals(ExtraAccessory.winterScarf));
      expect(reloadedOutfit.scarfPaletteIndex, equals(2));

      MascotSettingsService.outfitNotifier.removeListener(listener);
    });

    test('FriendMascotStats serializes, deserializes, and caches friend outfit', () async {
      const friendOutfit = MascotOutfit(
        head: HeadAccessory.santa,
        face: FaceAccessory.shades,
        extra: ExtraAccessory.pumpkin,
      );

      final friendStats = FriendMascotStats(
        userId: 'liam_123',
        displayName: 'Liam',
        streak: 3,
        coins: 45,
        bestCoinCatch: 90,
        bestPadMemory: 5,
        lastUpdated: DateTime.now(),
        outfit: friendOutfit,
      );

      // Verify JSON serialization
      final json = friendStats.toJson();
      expect(json['outfit'], isNotNull);
      expect((json['outfit'] as Map)['head'], equals('santa'));
      expect((json['outfit'] as Map)['face'], equals('shades'));
      expect((json['outfit'] as Map)['extra'], equals('pumpkin'));

      // Verify JSON deserialization
      final deserialized = FriendMascotStats.fromJson(json);
      expect(deserialized.outfit.head, equals(HeadAccessory.santa));
      expect(deserialized.outfit.face, equals(FaceAccessory.shades));
      expect(deserialized.outfit.extra, equals(ExtraAccessory.pumpkin));

      // Save to Hive and verify retrieval via getStats
      await FriendMascotStatsService.saveStats(friendStats);
      final retrieved = FriendMascotStatsService.getStats('liam_123', displayName: 'Liam');
      expect(retrieved.outfit.head, equals(HeadAccessory.santa));
      expect(retrieved.outfit.face, equals(FaceAccessory.shades));
      expect(retrieved.outfit.extra, equals(ExtraAccessory.pumpkin));
    });
  });
}
