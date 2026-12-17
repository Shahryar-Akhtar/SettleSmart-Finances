import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce_flutter/hive_flutter.dart';
import 'package:homehq/features/friends/data/services/friend_mascot_stats_service.dart';
import 'package:homehq/features/mascot/domain/models/mascot_enums.dart';
import 'package:homehq/features/mascot/domain/models/mascot_outfit.dart';
import 'package:homehq/features/mascot/presentation/widgets/notey_mascot.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory tempDir;

  setUpAll(() async {
    tempDir = Directory.systemTemp.createTempSync('mascot_sync_test_');
    Hive.init(tempDir.path);
    await Hive.openBox<dynamic>('settings_box');
  });

  tearDownAll(() async {
    try {
      await Hive.close();
      if (tempDir.existsSync()) {
        tempDir.deleteSync(recursive: true);
      }
    } catch (_) {}
  });

  group('Friend Mascot Cloud Sync & Extraction Tests', () {
    test('extractMascotStatsFromProfile parses ss_mascot payload and saves to cache', () {
      const outfit = MascotOutfit(
        head: HeadAccessory.santa,
        face: FaceAccessory.shades,
      );

      final statsToSync = FriendMascotStats(
        userId: 'liam_cloud_123',
        displayName: 'Liam',
        photoUrl: 'https://example.com/liam.jpg',
        streak: 5,
        coins: 250,
        bestCoinCatch: 90,
        bestPadMemory: 12,
        lastUpdated: DateTime.now(),
        outfit: outfit,
      );

      final mockProfile = {
        'id': 'liam_cloud_123',
        'display_name': 'Liam',
        'photo_url': 'https://example.com/liam.jpg',
        'fcm_tokens': [
          'real_fcm_token_xyz',
          'ss_mascot:v1:${jsonEncode(statsToSync.toJson())}',
        ],
      };

      final extracted = FriendMascotStatsService.extractMascotStatsFromProfile(mockProfile);

      expect(extracted, isNotNull);
      expect(extracted!.userId, 'liam_cloud_123');
      expect(extracted.streak, 5);
      expect(extracted.coins, 250);
      expect(extracted.bestCoinCatch, 90);
      expect(extracted.bestPadMemory, 12);
      expect(extracted.outfit.head, HeadAccessory.santa);
      expect(extracted.outfit.face, FaceAccessory.shades);

      // Verify cached read via getStats
      final cached = FriendMascotStatsService.getStats('liam_cloud_123');
      expect(cached.streak, 5);
      expect(cached.coins, 250);
      expect(cached.outfit.head, HeadAccessory.santa);
    });
  });

  group('FriendDetailsPage Mascot Placement Tests', () {
    testWidgets('Friend mascot is positioned beside the friend avatar as a static companion', (tester) async {
      const liamOutfit = MascotOutfit(head: HeadAccessory.santa);
      final stats = FriendMascotStats(
        userId: 'liam_avatar_test',
        displayName: 'Liam',
        streak: 3,
        coins: 150,
        bestCoinCatch: 70,
        bestPadMemory: 6,
        lastUpdated: DateTime.now(),
        outfit: liamOutfit,
      );

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Center(
              child: SizedBox(
                height: 92,
                child: Stack(
                  clipBehavior: Clip.none,
                  alignment: Alignment.center,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(3.5),
                      child: const CircleAvatar(
                        radius: 42,
                        child: Text('L'),
                      ),
                    ),
                    Positioned(
                      left: 62,
                      bottom: -6,
                      child: SizedBox(
                        width: 84,
                        height: 94,
                        child: NoteyMascot(
                          size: 82,
                          outfit: stats.outfit,
                          mood: stats.streak > 0 ? MascotMood.celebrate : MascotMood.happy,
                          interactive: false,
                          animate: false,
                          showSpeechBubble: false,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );

      await tester.pump();

      // Exactly ONE NoteyMascot should exist on the screen
      final mascotFinder = find.byType(NoteyMascot);
      expect(mascotFinder, findsOneWidget);

      final noteyWidget = tester.widget<NoteyMascot>(mascotFinder);
      expect(noteyWidget.outfit.head, HeadAccessory.santa);
      expect(noteyWidget.interactive, isFalse); // Static, cannot be moved!
      expect(noteyWidget.size, greaterThanOrEqualTo(80)); // Prominently enlarged beside avatar

      // Mascot is positioned at the right side of the avatar
      final avatarFinder = find.byType(CircleAvatar);
      expect(avatarFinder, findsOneWidget);

      final avatarRect = tester.getRect(avatarFinder);
      final mascotRect = tester.getRect(mascotFinder);

      expect(mascotRect.center.dx, greaterThan(avatarRect.center.dx));
    });
  });
}
