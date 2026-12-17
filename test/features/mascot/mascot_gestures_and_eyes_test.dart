import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:homehq/features/mascot/core/mascot_game_service.dart';
import 'package:homehq/features/mascot/core/mascot_settings_service.dart';
import 'package:homehq/features/mascot/domain/models/mascot_enums.dart';
import 'package:homehq/features/mascot/presentation/controllers/notey_animation_controller.dart';
import 'package:homehq/features/mascot/presentation/widgets/notey_mascot.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    MascotSettingsService.setSoundEnabled(false);
    MascotSettingsService.setHapticEnabled(false);
  });

  group('Mascot Eyes and Face State Tests', () {
    testWidgets('Mascot resting eyes are open (EyeVariant.normal) in daytime happy/celebrate mood',
        (tester) async {
      final controller = NoteyAnimationController(vsync: const TestVSync(), animate: false);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: NoteyMascot(
              controller: controller,
              size: 140,
              interactive: false,
              mood: MascotMood.happy,
            ),
          ),
        ),
      );

      // Resting eye variant must be normal (open eyes)
      expect(controller.eyeVariant, equals(EyeVariant.normal));

      // In celebrate mood, resting eyes must also remain open (normal)
      controller.setMood(MascotMood.celebrate);
      await tester.pump();
      expect(controller.eyeVariant, equals(EyeVariant.normal));
      expect(controller.mouthVariant, equals(MouthVariant.big));

      controller.dispose();
    });
  });

  group('Mascot Gesture & Animation Interaction Tests', () {
    testWidgets('Single tap triggers rotating tap animation and awards a coin', (tester) async {
      final initialCoins = MascotGameService.coins;
      final controller = NoteyAnimationController(vsync: const TestVSync(), animate: false);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Center(
              child: NoteyMascot(
                controller: controller,
                size: 140,
                interactive: true,
              ),
            ),
          ),
        ),
      );

      // Tap Notey
      await tester.tap(find.byType(NoteyMascot));
      await tester.pump();

      // Action should be one of the tap reactions, NOT backflip!
      expect(controller.currentAnimation, isNot(equals(MascotAnimationType.backflip)));
      expect(controller.isActing, isTrue);
      expect(MascotGameService.coins, equals(initialCoins + 1));

      controller.dispose();
    });

    testWidgets('Double tap triggers 360-degree Backflip', (tester) async {
      final controller = NoteyAnimationController(vsync: const TestVSync(), animate: false);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Center(
              child: NoteyMascot(
                controller: controller,
                size: 140,
                interactive: true,
              ),
            ),
          ),
        ),
      );

      // Tap twice quickly (within 200ms)
      await tester.tap(find.byType(NoteyMascot));
      await tester.pump(const Duration(milliseconds: 100));
      await tester.tap(find.byType(NoteyMascot));
      await tester.pump();

      expect(controller.currentAnimation, equals(MascotAnimationType.backflip));
      expect(controller.isActing, isTrue);

      controller.dispose();
    });

    testWidgets('Belly tap triggers Belly Coin animation', (tester) async {
      final controller = NoteyAnimationController(vsync: const TestVSync(), animate: false);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Center(
              child: NoteyMascot(
                controller: controller,
                size: 240,
                interactive: true,
              ),
            ),
          ),
        ),
      );

      // Belly in 240x270 coordinates: center is x=120, y=160
      final mascotTopLeft = tester.getTopLeft(find.byType(NoteyMascot));
      final bellyTarget = mascotTopLeft + const Offset(120, 160);

      await tester.tapAt(bellyTarget);
      await tester.pump();

      expect(controller.currentAnimation, equals(MascotAnimationType.bellyCoin));
      expect(controller.bubbleText, equals('Ting!'));

      controller.dispose();
    });

    testWidgets('Five quick taps triggers Dizzy spell', (tester) async {
      final controller = NoteyAnimationController(vsync: const TestVSync(), animate: false);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Center(
              child: NoteyMascot(
                controller: controller,
                size: 240,
                interactive: true,
              ),
            ),
          ),
        ),
      );

      final mascotCenter = tester.getCenter(find.byType(NoteyMascot));

      // 5 rapid taps
      for (int i = 0; i < 5; i++) {
        await tester.tapAt(mascotCenter);
        await tester.pump(const Duration(milliseconds: 80));
      }

      expect(controller.currentAnimation, equals(MascotAnimationType.dizzy));
      expect(controller.eyeVariant, equals(EyeVariant.dizzy));

      controller.dispose();
    });

    testWidgets('Long press (press and hold) triggers Hug', (tester) async {
      final controller = NoteyAnimationController(vsync: const TestVSync(), animate: false);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Center(
              child: NoteyMascot(
                controller: controller,
                size: 240,
                interactive: true,
              ),
            ),
          ),
        ),
      );

      final mascotCenter = tester.getCenter(find.byType(NoteyMascot));

      // Press and hold
      final gesture = await tester.startGesture(mascotCenter);
      await tester.pump(const Duration(milliseconds: 550));

      expect(controller.currentAnimation, equals(MascotAnimationType.hug));
      expect(controller.bubbleText, equals('Ahh… hugs.'));

      // Release hold
      await gesture.up();
      await tester.pump(const Duration(milliseconds: 100));

      expect(controller.bubbleText, equals('Thanks, I needed that.'));

      controller.dispose();
    });

    testWidgets('Dragging Notey (>8px) enters drag mode and does NOT backflip on release',
        (tester) async {
      final controller = NoteyAnimationController(vsync: const TestVSync(), animate: false);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Center(
              child: NoteyMascot(
                controller: controller,
                size: 240,
                interactive: true,
              ),
            ),
          ),
        ),
      );

      final mascotCenter = tester.getCenter(find.byType(NoteyMascot));

      final gesture = await tester.startGesture(mascotCenter);
      await tester.pump(const Duration(milliseconds: 50));

      // Move > 8px
      await gesture.moveBy(const Offset(30, 40));
      await tester.pump();

      expect(controller.currentAnimation, equals(MascotAnimationType.drag));

      // Release finger
      await gesture.up();
      await tester.pump();

      // On release after drag, must NOT trigger backflip!
      expect(controller.currentAnimation, isNot(equals(MascotAnimationType.backflip)));

      controller.dispose();
    });
  });
}
