import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:homehq/features/onboarding_tour/data/budget_tour_chapters.dart';
import 'package:homehq/features/onboarding_tour/domain/tour_registry.dart';
import 'package:homehq/features/onboarding_tour/presentation/budget_tour_overlay.dart';
import 'package:homehq/features/onboarding_tour/presentation/mascots/mascot_stage.dart';
import 'package:homehq/features/onboarding_tour/presentation/widgets/morphing_spotlight.dart';
import 'package:homehq/features/onboarding_tour/presentation/widgets/tour_bubble.dart';
import 'package:homehq/features/onboarding_tour/services/tour_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    TourService.mockBudgetTourCompleted = false;
  });

  tearDown(() {
    TourService.mockBudgetTourCompleted = null;
  });

  group('Smart Budget Tour Chapters & Overlay Test Suite', () {
    test('Chapters are well-formed and separate Main Card and Safe-to-Spend', () {
      final chapters = BudgetTourChapters.getChapters();
      expect(chapters.length, equals(10));

      // Chapter 1: AI Insights
      expect(chapters[0].targetWidgetKey, equals(TourRegistry.budgetInsightsKey));
      expect(chapters[0].badgeText, contains('AI SPENDING INSIGHTS'));

      // Chapter 2: Main Monthly Budget Card
      expect(chapters[1].targetWidgetKey, equals(TourRegistry.budgetMainCardKey));
      expect(chapters[1].badgeText, contains('MONTHLY BUDGET GAUGE'));
      expect(chapters[1].title, equals('Total Spent & Progress Tracking'));

      // Chapter 3: Safe-to-Spend Card
      expect(chapters[2].targetWidgetKey, equals(TourRegistry.budgetSafeToSpendKey));
      expect(chapters[2].badgeText, contains('SAFE-TO-SPEND'));
      expect(chapters[2].title, equals('Your Daily Spending Compass'));

      // Ensure keys are distinct
      expect(chapters[1].targetWidgetKey, isNot(equals(chapters[2].targetWidgetKey)));

      // Final celebration screen
      expect(chapters[9].isBrandScreen, isTrue);
      expect(chapters[9].isFinal, isTrue);
    });

    testWidgets('MascotStage supports custom size scaling', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: Center(
              child: MascotStage(
                size: 80,
                layout: MascotStageLayout.noteyOnly,
              ),
            ),
          ),
        ),
      );

      expect(find.byType(MascotStage), findsOneWidget);
      await tester.pump(const Duration(milliseconds: 300));
      expect(tester.takeException(), isNull);
    });

    testWidgets('BudgetTourOverlay steps through chapters and marks complete', (tester) async {
      bool completed = false;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: BudgetTourOverlay(
              onCompleted: () {
                completed = true;
              },
            ),
          ),
        ),
      );

      expect(find.byType(BudgetTourOverlay), findsOneWidget);
      expect(find.byType(MorphingSpotlight), findsOneWidget);
      expect(find.byType(TourBubble), findsOneWidget);
      expect(find.text('Intelligent Financial Forecasts'), findsOneWidget);

      // Step forward to Chapter 2 (Monthly Budget Gauge)
      await tester.tap(find.text('Next'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.text('Total Spent & Progress Tracking'), findsOneWidget);

      // Step forward to Chapter 3 (Safe-to-Spend)
      await tester.tap(find.text('Next'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.text('Your Daily Spending Compass'), findsOneWidget);

      // Skip the rest of the tour
      final skipFinder = find.text('Skip Tour');
      expect(skipFinder, findsOneWidget);
      await tester.tap(skipFinder);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(completed, isTrue);
      expect(TourService.isBudgetTourCompleted, isTrue);
    });
  });
}
