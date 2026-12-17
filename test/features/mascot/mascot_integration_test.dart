import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:homehq/features/budget/services/budget_service.dart';
import 'package:homehq/features/mascot/mascot.dart';

void main() {
  group('Mascot Dialogue Engine & Mood Sync Tests', () {
    const greatDisciplineBudget = BudgetData(
      monthlyBudget: 75000.0,
      spentThisMonth: 10000.0,
      spentLastMonth: 70000.0,
      rollover: 0.0,
      unallocatedRollover: 0.0,
      effectiveBudget: 75000.0,
      remaining: 65000.0,
      safeToSpendPerDay: 4000.0,
      daysLeftInMonth: 10,
      spentByCategoryThisMonth: {},
      fixedBillsTotal: 0.0,
      disposableBudget: 75000.0,
    );

    const overBudget = BudgetData(
      monthlyBudget: 50000.0,
      spentThisMonth: 55000.0,
      spentLastMonth: 48000.0,
      rollover: 0.0,
      unallocatedRollover: 0.0,
      effectiveBudget: 50000.0,
      remaining: -5000.0,
      safeToSpendPerDay: 0.0,
      daysLeftInMonth: 5,
      spentByCategoryThisMonth: {},
      fixedBillsTotal: 0.0,
      disposableBudget: 50000.0,
    );

    test('Stellar savings discipline triggers celebrate mood and tailored praise', () {
      final mood = MascotDialogueEngine.determineMood(
        budgetData: greatDisciplineBudget,
        spentToday: 0.0,
        customHour: 14,
      );
      expect(mood, MascotMood.celebrate);

      final dialogues = MascotDialogueEngine.generateDialogues(
        budgetData: greatDisciplineBudget,
        currencySymbol: 'Rs',
        spentToday: 0.0,
        streakDays: 3,
        customHour: 14,
      );

      expect(dialogues.any((d) => d.contains('10,000 of Rs75,000')), isTrue);
      expect(dialogues.any((d) => d.contains('Zero spending logged today')), isTrue);
      expect(dialogues.any((d) => d.contains('Day 3 streak')), isTrue);
    });

    test('Over budget status triggers worried/depressed mood and recovery advice', () {
      final mood = MascotDialogueEngine.determineMood(
        budgetData: overBudget,
        spentToday: 1500.0,
        customHour: 15,
      );
      expect(mood, MascotMood.worried);

      final dialogues = MascotDialogueEngine.generateDialogues(
        budgetData: overBudget,
        currencySymbol: 'Rs',
        spentToday: 1500.0,
        streakDays: 4,
        customHour: 15,
      );

      expect(dialogues.any((d) => d.contains('Monthly limit reached')), isTrue);
    });

    test('Late night triggers sleepy mood and night greetings', () {
      final mood = MascotDialogueEngine.determineMood(
        budgetData: greatDisciplineBudget,
        customHour: 23,
      );
      expect(mood, MascotMood.sleepy);

      final dialogues = MascotDialogueEngine.generateDialogues(
        budgetData: greatDisciplineBudget,
        customHour: 23,
      );
      expect(dialogues.any((d) => d.contains('Rest well tonight')), isTrue);
    });
  });

  group('Mascot Streak Service & Feature Flag Tests', () {
    test('MascotFeatureFlag toggle and setEnabled updates notifier', () async {
      await MascotFeatureFlag.setEnabled(true);
      expect(MascotFeatureFlag.isEnabled, isTrue);
      expect(MascotFeatureFlag.notifier.value, isTrue);

      await MascotFeatureFlag.toggle();
      expect(MascotFeatureFlag.isEnabled, isFalse);
      expect(MascotFeatureFlag.notifier.value, isFalse);

      await MascotFeatureFlag.setEnabled(true);
      expect(MascotFeatureFlag.isEnabled, isTrue);
    });

    test('MascotStreakService manages streak reactive notifier', () async {
      await MascotStreakService.setStreak(5);
      expect(MascotStreakService.streakNotifier.value, 5);

      await MascotStreakService.setStreak(2);
      expect(MascotStreakService.streakNotifier.value, 2);
    });
  });

  group('Mascot Companion Interactive UI Tests', () {
    testWidgets('MascotCompanion renders living mascot with streak and no card frame', (tester) async {
      await MascotStreakService.setStreak(2);

      const budget = BudgetData(
        monthlyBudget: 75000.0,
        spentThisMonth: 10000.0,
        spentLastMonth: 50000.0,
        rollover: 0.0,
        unallocatedRollover: 0.0,
        effectiveBudget: 75000.0,
        remaining: 65000.0,
        safeToSpendPerDay: 3000.0,
        daysLeftInMonth: 15,
        spentByCategoryThisMonth: {},
        fixedBillsTotal: 0.0,
        disposableBudget: 75000.0,
      );

      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: MascotCompanion(
                budgetData: budget,
                spentToday: 0.0,
                currencySymbol: 'Rs',
              ),
            ),
          ),
        ),
      );

      await tester.pump();

      // Verify streak pill and living mascot exist
      expect(find.text('2-Day Streak'), findsOneWidget);
      expect(find.byType(NoteyMascot), findsOneWidget);

      // Verify NO old card container elements exist
      expect(find.text('COMPANION'), findsNothing);
      expect(find.text('Playground'), findsNothing);
      expect(find.text('Say Hi'), findsNothing);
      expect(find.text('Games & Outfits'), findsNothing);

      // Tap mascot to trigger hop and dialogue
      await tester.tap(find.byType(NoteyMascot));
      await tester.pump(const Duration(milliseconds: 100));

      // Quick pump for speech bubble
      await tester.pump(const Duration(milliseconds: 800));

      // Clean up widget tree
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('MascotCompanion conditionally renders when feature flag is enabled', (tester) async {
      await MascotFeatureFlag.setEnabled(false);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ValueListenableBuilder<bool>(
              valueListenable: MascotFeatureFlag.notifier,
              builder: (context, enabled, _) {
                if (!enabled) return const SizedBox.shrink();
                return const MascotCompanion();
              },
            ),
          ),
        ),
      );

      await tester.pump();
      expect(find.byType(MascotCompanion), findsNothing);

      // Enable feature flag
      await MascotFeatureFlag.setEnabled(true);
      await tester.pump();
      expect(find.byType(MascotCompanion), findsOneWidget);

      // Clean up widget tree
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('MascotMovableCompanion starts on card with floating mini-badge and handles drag and tap', (tester) async {
      await MascotStreakService.setStreak(2);

      const budget = BudgetData(
        monthlyBudget: 75000.0,
        spentThisMonth: 10000.0,
        spentLastMonth: 50000.0,
        rollover: 0.0,
        unallocatedRollover: 0.0,
        effectiveBudget: 75000.0,
        remaining: 65000.0,
        safeToSpendPerDay: 3000.0,
        daysLeftInMonth: 15,
        spentByCategoryThisMonth: {},
        fixedBillsTotal: 0.0,
        disposableBudget: 75000.0,
      );

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: MascotMovableCompanion(
              budgetData: budget,
              child: Container(
                width: 340,
                height: 200,
                color: Colors.green,
                child: const Text('Smart Budget Card'),
              ),
            ),
          ),
        ),
      );

      await tester.pump();

      // Verify Smart Budget card is rendered underneath
      expect(find.text('Smart Budget Card'), findsOneWidget);

      // Verify Notey Mascot is rendered on top of the card
      expect(find.byType(NoteyMascot), findsOneWidget);

      // Verify Option C: Mini streak badge "2" is attached directly to Notey
      expect(find.text('2'), findsOneWidget);

      // Tap Notey
      await tester.tap(find.byType(NoteyMascot));
      await tester.pump(const Duration(milliseconds: 100));

      // Drag Notey around
      await tester.drag(find.byType(NoteyMascot), const Offset(50, -40));
      await tester.pump(const Duration(milliseconds: 100));

      // Double tap Notey (Backflip)
      await tester.tap(find.byType(NoteyMascot));
      await tester.pump(const Duration(milliseconds: 50));
      await tester.tap(find.byType(NoteyMascot));
      await tester.pump(const Duration(milliseconds: 1500));

      // Clean up
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('MascotMovableCompanion clamps dragging so Notey cannot leave mobile screen boundaries', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: MascotMovableCompanion(
              child: SizedBox(width: 400, height: 800),
            ),
          ),
        ),
      );

      await tester.pump();

      // Drag aggressively to the right (+9999px)
      await tester.drag(find.byType(NoteyMascot), const Offset(9999, 0));
      await tester.pump(const Duration(milliseconds: 100));

      final rightEdgeRect = tester.getRect(find.byType(NoteyMascot));
      // Verify Notey does not leave right edge (screen width 800 in test environment)
      expect(rightEdgeRect.right, lessThanOrEqualTo(800.0));

      // Drag aggressively to the left (-9999px)
      await tester.drag(find.byType(NoteyMascot), const Offset(-9999, 0));
      await tester.pump(const Duration(milliseconds: 100));

      final leftEdgeRect = tester.getRect(find.byType(NoteyMascot));
      // Verify Notey does not leave left edge
      expect(leftEdgeRect.left, greaterThanOrEqualTo(8.0));

      // Clean up
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('MascotMovableCompanion anchors to the right middle of the Smart Budget card', (tester) async {
      final cardKey = GlobalKey();

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Stack(
              children: [
                Positioned(
                  top: 80,
                  left: 20,
                  child: Container(
                    key: cardKey,
                    width: 360,
                    height: 200,
                    color: Colors.teal,
                  ),
                ),
                MascotMovableCompanion(
                  anchorKey: cardKey,
                  mascotSize: 100,
                ),
              ],
            ),
          ),
        ),
      );

      // Allow post-frame alignment callback to execute
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      final mascotRect = tester.getRect(find.byType(NoteyMascot));
      // Card is left: 20, width: 360 => right is 380.
      // Notey width: 100, inset: 18 => targetX = 380 - 100 - 18 = 262.
      // Notey left should be on the right side of the card (> 200)
      expect(mascotRect.left, greaterThan(200.0));
      expect(mascotRect.left, lessThan(380.0));

      // Clean up
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('Streak badge and message are hidden during interaction and only shown when done interacting', (tester) async {
      await MascotStreakService.setStreak(3);

      const budget = BudgetData(
        monthlyBudget: 50000.0,
        spentThisMonth: 10000.0,
        spentLastMonth: 30000.0,
        rollover: 0.0,
        unallocatedRollover: 0.0,
        effectiveBudget: 50000.0,
        remaining: 40000.0,
        safeToSpendPerDay: 2000.0,
        daysLeftInMonth: 20,
        spentByCategoryThisMonth: {},
        fixedBillsTotal: 0.0,
        disposableBudget: 50000.0,
      );

      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: MascotMovableCompanion(
              budgetData: budget,
              child: SizedBox(width: 400, height: 600),
            ),
          ),
        ),
      );

      await tester.pump();
      // Allow initial settlement
      await tester.pump(const Duration(milliseconds: 100));

      // Before interaction: streak badge is visible (opacity 1.0)
      final streakOpacityFinder = find.ancestor(
        of: find.text('3'),
        matching: find.byType(AnimatedOpacity),
      );
      expect(streakOpacityFinder, findsOneWidget);
      AnimatedOpacity streakOpacity = tester.widget(streakOpacityFinder);
      expect(streakOpacity.opacity, 1.0);

      // Start drag interaction
      final gesture = await tester.startGesture(tester.getCenter(find.byType(NoteyMascot)));
      await gesture.moveBy(const Offset(30, 20));
      await tester.pump();

      // DURING interaction: streak badge opacity must be 0.0 (hidden)
      streakOpacity = tester.widget(streakOpacityFinder);
      expect(streakOpacity.opacity, 0.0);

      // Speech bubble must also be hidden during interaction
      final bubbleFinder = find.byType(MascotSpeechBubble);
      if (bubbleFinder.evaluate().isNotEmpty) {
        final MascotSpeechBubble bubble = tester.widget(bubbleFinder);
        expect(bubble.visible, false);
      }

      // Finish drag interaction (lift finger)
      await gesture.up();
      await tester.pump();

      // Wait for landing settle timer (400ms) and animation transition (200ms)
      await tester.pump(const Duration(milliseconds: 500));
      await tester.pump(const Duration(milliseconds: 200));

      // AFTER interaction ends: streak badge must be revealed (opacity 1.0)
      streakOpacity = tester.widget(streakOpacityFinder);
      expect(streakOpacity.opacity, 1.0);

      // And contextual message appears
      expect(find.byType(MascotSpeechBubble), findsOneWidget);
      final MascotSpeechBubble settledBubble = tester.widget(find.byType(MascotSpeechBubble));
      expect(settledBubble.visible, true);

      // Clean up
      await tester.pumpWidget(const SizedBox());
    });
  });

  group('Mascot Settings & Sheet Tests', () {
    test('MascotSettingsService updates and notifies values', () {
      expect(MascotSettingsService.name, 'Notey');
      MascotSettingsService.setName('Penny');
      expect(MascotSettingsService.name, 'Penny');
      expect(MascotSettingsService.nameNotifier.value, 'Penny');

      MascotSettingsService.setSoundEnabled(false);
      expect(MascotSettingsService.soundEnabled, false);

      MascotSettingsService.setHapticEnabled(false);
      expect(MascotSettingsService.hapticEnabled, false);

      MascotSettingsService.setMoodFollowsBudget(false);
      expect(MascotSettingsService.moodFollowsBudget, false);

      MascotSettingsService.setIdleAnticsEnabled(false);
      expect(MascotSettingsService.idleAnticsEnabled, false);

      MascotSettingsService.setCompanionEnabled(false);
      expect(MascotSettingsService.companionEnabled, false);
      expect(MascotSettingsService.companionNotifier.value, false);

      // Reset
      MascotSettingsService.setName('Notey');
      MascotSettingsService.setCompanionEnabled(true);
      MascotSettingsService.setSoundEnabled(true);
      MascotSettingsService.setHapticEnabled(true);
      MascotSettingsService.setMoodFollowsBudget(true);
      MascotSettingsService.setIdleAnticsEnabled(true);
    });

    testWidgets('MascotSettingsBottomSheet displays companion controls and header', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => ElevatedButton(
                onPressed: () => MascotSettingsBottomSheet.show(context),
                child: const Text('Open Settings'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Open Settings'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));

      expect(find.byType(MascotSettingsBottomSheet), findsOneWidget);
      expect(find.text('COMPANION CONTROLS'), findsOneWidget);
      expect(find.text('Active Companion'), findsOneWidget);
      expect(find.text('Sound Effects'), findsOneWidget);
      expect(find.text('Haptic Feedback'), findsOneWidget);
      expect(find.text('Mood Follows Budget'), findsOneWidget);
      expect(find.text('Idle Expressions'), findsOneWidget);
      expect(find.text('Outfits, Wardrobe & Mini-Games'), findsOneWidget);

      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('Static Notey in profile settings button opens MascotSettingsBottomSheet when tapped', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (ctx) => GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => MascotSettingsBottomSheet.show(ctx),
                child: const SizedBox(
                  width: 52,
                  height: 59,
                  child: NoteyMascot(
                    size: 52,
                    interactive: false,
                    animate: false,
                    showSpeechBubble: false,
                  ),
                ),
              ),
            ),
          ),
        ),
      );

      expect(find.byType(NoteyMascot), findsOneWidget);
      await tester.tap(find.byType(NoteyMascot));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));

      expect(find.byType(MascotSettingsBottomSheet), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('Turning off Active Companion hides companion from dashboard/budget but profile mascot remains visible', (tester) async {
      MascotSettingsService.setCompanionEnabled(false);

      Widget buildDashboardCompanion() {
        return ValueListenableBuilder<bool>(
          valueListenable: MascotSettingsService.companionNotifier,
          builder: (context, enabled, _) {
            if (!enabled) return const SizedBox.shrink();
            return const Text('Dashboard Companion Active');
          },
        );
      }

      Widget buildProfileMascot() {
        return const Text('Profile Mascot Button');
      }

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Column(
              children: [
                buildDashboardCompanion(),
                buildProfileMascot(),
              ],
            ),
          ),
        ),
      );

      // Dashboard companion is hidden
      expect(find.text('Dashboard Companion Active'), findsNothing);
      // Profile mascot button is ALWAYS visible
      expect(find.text('Profile Mascot Button'), findsOneWidget);

      // Re-enable companion
      MascotSettingsService.setCompanionEnabled(true);
      await tester.pump();
      expect(find.text('Dashboard Companion Active'), findsOneWidget);
      expect(find.text('Profile Mascot Button'), findsOneWidget);
    });
  });
}
