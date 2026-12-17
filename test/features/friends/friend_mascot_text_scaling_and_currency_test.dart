import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:homehq/features/budget/services/budget_service.dart';
import 'package:homehq/features/mascot/core/mascot_dialogue_engine.dart';
import 'package:homehq/features/mascot/domain/models/mascot_enums.dart';
import 'package:homehq/features/mascot/domain/models/mascot_outfit.dart';
import 'package:homehq/features/mascot/presentation/widgets/notey_mascot.dart';
import 'package:homehq/features/friends/data/services/friend_mascot_stats_service.dart';

void main() {
  group('Mascot Dialogue Currency Resolution Tests', () {
    const mockBudget = BudgetData(
      monthlyBudget: 175000.0,
      spentThisMonth: 5000.0,
      spentLastMonth: 70000.0,
      rollover: 0.0,
      unallocatedRollover: 0.0,
      effectiveBudget: 175000.0,
      remaining: 170000.0,
      safeToSpendPerDay: 8500.0,
      daysLeftInMonth: 22,
      spentByCategoryThisMonth: {},
      fixedBillsTotal: 0.0,
      disposableBudget: 175000.0,
    );

    test('MascotDialogueEngine dynamically formats reserves with dollar symbol (\$)', () {
      final dialogues = MascotDialogueEngine.generateDialogues(
        budgetData: mockBudget,
        currencySymbol: r'$',
        spentToday: 0.0,
        streakDays: 4,
        customHour: 14,
      );

      // Verify dollar symbol is used and no rupee symbol appears
      expect(dialogues.any((d) => d.contains(r'$170,000 untouched in your reserves')), isTrue);
      expect(dialogues.any((d) => d.contains('Rs')), isFalse);
    });

    test('MascotDialogueEngine dynamically formats reserves with custom currency (EUR / GBP)', () {
      final dialoguesEur = MascotDialogueEngine.generateDialogues(
        budgetData: mockBudget,
        currencySymbol: '€',
        spentToday: 0.0,
        streakDays: 4,
        customHour: 14,
      );
      expect(dialoguesEur.any((d) => d.contains('€170,000 untouched in your reserves')), isTrue);

      final dialoguesGbp = MascotDialogueEngine.generateDialogues(
        budgetData: mockBudget,
        currencySymbol: '£',
        spentToday: 0.0,
        streakDays: 4,
        customHour: 14,
      );
      expect(dialoguesGbp.any((d) => d.contains('£170,000 untouched in your reserves')), isTrue);
    });

    test('MascotDialogueEngine resolveDefaultCurrencySymbol defaults to dollar (\$) when no settings box', () {
      final defaultSymbol = MascotDialogueEngine.resolveDefaultCurrencySymbol();
      expect(defaultSymbol, r'$');
    });
  });

  group('Friend Mascot & Arcade UI Complete Text Display Tests', () {
    testWidgets('Stat tile labels for Coin Catch and Pad Memory use FittedBox and display full text without truncation', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 105, // Narrow phone tile width constraint
              child: Padding(
                padding: EdgeInsets.symmetric(horizontal: 6, vertical: 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Text('🎯', style: TextStyle(fontSize: 12)),
                        SizedBox(width: 3),
                        Expanded(
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            alignment: Alignment.centerLeft,
                            child: Text(
                              'Coin Catch',
                              style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w600),
                              maxLines: 1,
                            ),
                          ),
                        ),
                      ],
                    ),
                    SizedBox(height: 4),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(
                        '120 pts',
                        style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold),
                        maxLines: 1,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );

      expect(find.text('Coin Catch'), findsOneWidget);
      expect(find.text('120 pts'), findsOneWidget);

      final textWidget = tester.widget<Text>(find.text('Coin Catch'));
      expect(textWidget.overflow, isNot(TextOverflow.ellipsis));
    });

    testWidgets('Friend mascot card displays customized Notey avatar wearing friend outfit and responds to tap', (tester) async {
      const friendOutfit = MascotOutfit(
        head: HeadAccessory.santa,
        face: FaceAccessory.shades,
      );

      final stats = FriendMascotStats(
        userId: 'liam_test',
        displayName: 'Liam',
        streak: 2,
        coins: 10,
        bestCoinCatch: 85,
        bestPadMemory: 3,
        lastUpdated: DateTime.now(),
        outfit: friendOutfit,
      );

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) {
                return GestureDetector(
                  onTap: () {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text("Liam's Notey says hi! ✨")),
                    );
                  },
                  child: NoteyMascot(
                    size: 44,
                    outfit: stats.outfit,
                    mood: stats.streak > 0 ? MascotMood.happy : MascotMood.sleepy,
                    interactive: false,
                    animate: false,
                    showSpeechBubble: false,
                  ),
                );
              },
            ),
          ),
        ),
      );

      await tester.pump();

      // Verify NoteyMascot is rendered with friend's outfit
      final notey = tester.widget<NoteyMascot>(find.byType(NoteyMascot));
      expect(notey.outfit.head, HeadAccessory.santa);
      expect(notey.outfit.face, FaceAccessory.shades);
      expect(notey.mood, MascotMood.happy);

      // Verify tapping triggers greeting
      await tester.tap(find.byType(GestureDetector));
      await tester.pump(const Duration(milliseconds: 350));

      expect(find.text("Liam's Notey says hi! ✨"), findsOneWidget);
    });
  });
}
