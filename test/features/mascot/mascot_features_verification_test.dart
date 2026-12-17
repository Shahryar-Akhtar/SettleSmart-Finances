import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:homehq/features/mascot/core/mascot_game_service.dart';
import 'package:homehq/features/mascot/domain/models/mascot_enums.dart';
import 'package:homehq/features/mascot/domain/models/mascot_outfit.dart';
import 'package:homehq/features/mascot/presentation/widgets/empty_chores_mascot.dart';
import 'package:homehq/features/mascot/presentation/widgets/mascot_celebration_dialog.dart';
import 'package:homehq/features/mascot/presentation/widgets/notey_mascot.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Mascot 5 Core In-App Features Verification Tests', () {
    testWidgets('1. Settling a Bill: dialog shows celebration with friend name and Notey', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => ElevatedButton(
                onPressed: () => MascotCelebrationDialog.showBillSettled(
                  context,
                  friendName: 'Sarah',
                  amount: 1500,
                ),
                child: const Text('Settle Bill'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Settle Bill'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.text('ALL SETTLED UP'), findsOneWidget);
      expect(find.text('Bill Settled!'), findsOneWidget);
      expect(find.textContaining('Sarah'), findsOneWidget);
      expect(find.byType(NoteyMascot), findsOneWidget);

      await tester.tap(find.text('Awesome!'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('Bill Settled!'), findsNothing);
    });

    testWidgets('2. Reaching a Savings Goal: celebrates 100% and unlocks Gold Crown', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => ElevatedButton(
                onPressed: () => MascotCelebrationDialog.showGoalReached(
                  context,
                  goalName: 'Japan Trip',
                  targetAmount: 50000,
                ),
                child: const Text('Goal Complete'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Goal Complete'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.text('100% GOAL ACHIEVED 👑'), findsOneWidget);
      expect(find.text('Savings Goal Reached!'), findsOneWidget);
      expect(find.textContaining('Japan Trip'), findsOneWidget);
      expect(find.textContaining('Gold Crown'), findsOneWidget);

      // Verify Gold Crown is unlocked in MascotGameService
      expect(MascotGameService.isItemUnlocked('crown'), isTrue);

      await tester.tap(find.text('Celebrate!'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('Savings Goal Reached!'), findsNothing);
    });

    testWidgets('3. Scanning a Receipt: shows digitized reaction and Notey chomp', (tester) async {
      bool completed = false;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => ElevatedButton(
                onPressed: () => MascotCelebrationDialog.showReceiptScanReaction(
                  context,
                  merchantName: 'Trader Joe\'s',
                  amount: 45.20,
                  onComplete: () => completed = true,
                ),
                child: const Text('Scan Complete'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Scan Complete'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.text('AI RECEIPT DIGITIZED ✨'), findsOneWidget);
      expect(find.text('Receipt Scanned!'), findsOneWidget);
      expect(find.textContaining('Trader Joe\'s'), findsOneWidget);
      expect(find.byType(NoteyMascot), findsOneWidget);

      // Fast-forward through chomp & burp animation
      await tester.pump(const Duration(milliseconds: 2500));
      expect(completed, isTrue);

      await tester.tap(find.text('Continue to Expense'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('Receipt Scanned!'), findsNothing);
    });

    testWidgets('4. Empty Chores State: renders EmptyChoresMascot looking around', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: Center(
              child: EmptyChoresMascot(size: 110),
            ),
          ),
        ),
      );

      await tester.pump();
      await tester.pump(const Duration(milliseconds: 700));

      expect(find.byType(EmptyChoresMascot), findsOneWidget);
      expect(find.byType(NoteyMascot), findsOneWidget);
    });

    testWidgets('5. Day vs Night Demeanor: custom wardrobe is preserved day and night', (tester) async {
      // User equipped Santa hat
      const customOutfit = MascotOutfit(head: HeadAccessory.santa);

      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: Column(
              children: [
                NoteyMascot(
                  mood: MascotMood.happy,
                  outfit: customOutfit,
                  size: 100,
                ),
                NoteyMascot(
                  mood: MascotMood.sleepy,
                  outfit: customOutfit,
                  size: 100,
                ),
              ],
            ),
          ),
        ),
      );

      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));

      final mascots = tester.widgetList<NoteyMascot>(find.byType(NoteyMascot)).toList();
      expect(mascots.length, 2);
      // Both daytime and nighttime retain the user's custom Santa hat
      expect(mascots[0].outfit.head, HeadAccessory.santa);
      expect(mascots[1].outfit.head, HeadAccessory.santa);
      // Moods differ by demeanor
      expect(mascots[0].mood, MascotMood.happy);
      expect(mascots[1].mood, MascotMood.sleepy);
    });
  });
}
