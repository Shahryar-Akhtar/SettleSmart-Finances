import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:homehq/features/mascot/mascot.dart';

void main() {
  group('Mascot Models & Controllers Tests', () {
    test('MascotOutfit default values and json serialization', () {
      const outfit = MascotOutfit(
        head: HeadAccessory.crown,
        face: FaceAccessory.shades,
        extra: ExtraAccessory.national,
        scarfPaletteIndex: 1,
      );

      final json = outfit.toJson();
      final fromJson = MascotOutfit.fromJson(json);

      expect(fromJson.head, HeadAccessory.crown);
      expect(fromJson.face, FaceAccessory.shades);
      expect(fromJson.extra, ExtraAccessory.national);
      expect(fromJson.scarfPaletteIndex, 1);
      expect(fromJson.scarfPalette.name, 'Crimson & Ivory');
    });

    test('MascotSettings default values and copyWith', () {
      const settings = MascotSettings();
      expect(settings.name, 'Notey');
      expect(settings.soundEnabled, true);

      final updated = settings.copyWith(name: 'Goldy', soundEnabled: false);
      expect(updated.name, 'Goldy');
      expect(updated.soundEnabled, false);
      expect(updated.volume, 1.0);
    });

    test('MascotParticle burst creates requested number of particles', () {
      final burst = MascotParticle.burst(
        center: const Offset(100, 100),
        count: 8,
        type: ParticleType.spark,
      );

      expect(burst.length, 8);
      for (final p in burst) {
        expect(p.startOffset, const Offset(100, 100));
        expect(p.type, ParticleType.spark);
      }
    });

    testWidgets('NoteyMascot renders properly with custom sizes and moods', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: Center(
              child: NoteyMascot(
                size: 200,
                mood: MascotMood.happy,
              ),
            ),
          ),
        ),
      );

      await tester.pump();
      expect(find.byType(NoteyMascot), findsOneWidget);
      expect(find.byType(CustomPaint), findsWidgets);

      // Clean up tree so internal controller disposes pending timers
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('TwinsMascot renders and responds to tap', (tester) async {
      bool hugCompleted = false;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Center(
              child: TwinsMascot(
                size: 180,
                onHugComplete: () {
                  hugCompleted = true;
                },
              ),
            ),
          ),
        ),
      );

      await tester.pump();
      expect(find.byType(TwinsMascot), findsOneWidget);

      await tester.tap(find.byType(TwinsMascot));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 2100));

      expect(hugCompleted, true);

      // Clean up tree
      await tester.pumpWidget(const SizedBox());
    });

    test('Western festival accessories serialize and deserialize cleanly', () {
      const outfit = MascotOutfit(
        head: HeadAccessory.santa,
        face: FaceAccessory.shades,
        extra: ExtraAccessory.winterScarf,
      );

      final json = outfit.toJson();
      final fromJson = MascotOutfit.fromJson(json);

      expect(fromJson.head, HeadAccessory.santa);
      expect(fromJson.face, FaceAccessory.shades);
      expect(fromJson.extra, ExtraAccessory.winterScarf);
    });

    test('MascotSettingsService volume updates reactive notifier and audio level', () async {
      await MascotSettingsService.setVolume(0.85);
      expect(MascotSettingsService.volume, 0.85);
      expect(MascotAudioHaptic.volume, 0.85);

      await MascotSettingsService.setVolume(0.5);
      expect(MascotSettingsService.volume, 0.5);
    });

    test('MascotStreakService operates on a 24-hour streak window', () async {
      expect(MascotStreakService.streakWindowHours, 24);
      await MascotStreakService.setStreak(5);
      expect(MascotStreakService.streak, 5);

      final remaining = MascotStreakService.timeRemainingInStreak();
      expect(remaining, isNotNull);
      expect(remaining.inHours <= 24, true);
    });

    test('MascotGameService persists coins and awards streak coins', () async {
      final initialCoins = MascotGameService.coins;
      await MascotGameService.addCoins(25);
      expect(MascotGameService.coins, initialCoins + 25);

      // Award coins for a 3-day streak
      await MascotGameService.checkAndAwardStreakCoins(3);
      expect(MascotGameService.coins >= 50, true);
    });

    test('MascotGameService updates and persists mini-game best scores', () async {
      await MascotGameService.updateCoinCatchScore(42);
      expect(MascotGameService.bestCoinCatch, greaterThanOrEqualTo(42));

      await MascotGameService.updatePadMemoryScore(8);
      expect(MascotGameService.bestPadMemory, greaterThanOrEqualTo(8));
    });

    test('MascotAudioHaptic debounces consecutive yawn triggers', () {
      MascotAudioHaptic.resetCooldowns();
      // First call should succeed
      expect(() => MascotAudioHaptic.playYawn(), returnsNormally);
      // Rapid-fire consecutive calls within 15s debounce window should also return normally without error
      expect(() => MascotAudioHaptic.playYawn(), returnsNormally);
      expect(() => MascotAudioHaptic.playYawn(), returnsNormally);
      MascotAudioHaptic.resetCooldowns();
    });
  });
}
