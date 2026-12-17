import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:homehq/features/mascot/core/mascot_streak_service.dart';
import 'package:homehq/features/mascot/presentation/controllers/notey_animation_controller.dart';
import 'package:homehq/features/mascot/presentation/pages/notey_playground_page.dart';
import 'package:homehq/features/mascot/presentation/widgets/games/daily_streak_card.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await MascotStreakService.setStreak(2);
  });

  group('Daily Streak Card & Locked Toast Tests', () {
    testWidgets('DailyStreakCard displays streak count and time, but NO redundant reward rows', (tester) async {
      final controller = NoteyAnimationController(vsync: const TestVSync());

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: DailyStreakCard(
              noteyController: controller,
            ),
          ),
        ),
      );
      await tester.pump();

      // Card displays daily streak header, streak days, and countdown
      expect(find.text('Daily streak'), findsOneWidget);
      expect(find.text('2'), findsOneWidget);
      expect(find.text('day streak'), findsOneWidget);

      // Redundant item milestone rows are completely removed
      expect(find.text('Party hat'), findsNothing);
      expect(find.text('Sunglasses'), findsNothing);
      expect(find.text('Gold crown'), findsNothing);
      expect(find.text('Savings Goal'), findsNothing);
      expect(find.text('Unlocked'), findsNothing);

      controller.dispose();
    });

    testWidgets('Tapping locked item in NoteyPlaygroundPage displays floating toast in center of bottom half', (tester) async {
      await tester.binding.setSurfaceSize(const Size(400, 1000));

      await tester.pumpWidget(
        const MaterialApp(
          home: NoteyPlaygroundPage(),
        ),
      );
      await tester.pump();

      // Find Top Hat and ensure visible
      final topHatFinder = find.text('Top Hat');
      await tester.ensureVisible(topHatFinder);
      await tester.pump();

      // Tap on Top Hat
      await tester.tap(topHatFinder);
      await tester.pump(const Duration(milliseconds: 250));

      // Verify the floating toast appears
      final lockIconFinder = find.byIcon(Icons.lock_rounded);
      expect(lockIconFinder, findsOneWidget);

      // Find RichText containing the lock message
      final richTextFinder = find.byWidgetPredicate((widget) {
        if (widget is RichText) {
          final plain = widget.text.toPlainText();
          return plain.contains('Reach a 14-day streak to unlock Top Hat!');
        }
        return false;
      });
      expect(richTextFinder, findsOneWidget);

      // Verify alignment is in the center of the bottom half (alignment.y ~ 0.52)
      final alignFinder = find.byWidgetPredicate((widget) {
        if (widget is Align) {
          return widget.alignment == const Alignment(0, 0.52);
        }
        return false;
      });
      expect(alignFinder, findsOneWidget);

      // Verify no SnackBar is placed at the bottom
      expect(find.byType(SnackBar), findsNothing);

      // Settle any remaining timers
      await tester.pump(const Duration(seconds: 3));

      await tester.binding.setSurfaceSize(null);
    });
  });
}
