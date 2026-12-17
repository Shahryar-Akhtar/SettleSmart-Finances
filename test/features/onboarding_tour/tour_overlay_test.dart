import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce_flutter/hive_flutter.dart';
import 'package:homehq/features/onboarding_tour/presentation/fx/fx_confetti.dart';
import 'package:homehq/features/onboarding_tour/presentation/fx/fx_scan_beam.dart';
import 'package:homehq/features/onboarding_tour/presentation/fx/fx_sparkle_burst.dart';
import 'package:homehq/features/onboarding_tour/presentation/onboarding_tour_overlay.dart';
import 'package:homehq/features/onboarding_tour/presentation/widgets/morphing_spotlight.dart';
import 'package:homehq/features/onboarding_tour/presentation/widgets/tour_bubble.dart';
import 'package:homehq/features/onboarding_tour/services/tour_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    TourService.mockCompleted = false;
  });

  tearDown(() {
    TourService.mockCompleted = null;
  });

  group('Onboarding Tour - End-to-End Test Suite', () {
    testWidgets('TourService persists completion in Hive', (tester) async {
      expect(TourService.isCompleted, isFalse);
      await TourService.markComplete();
      expect(TourService.isCompleted, isTrue);
      await TourService.reset();
      expect(TourService.isCompleted, isFalse);
    });

    testWidgets('TourBubble renders formatted description and badge', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: Center(
              child: TourBubble(
                badgeText: '✦ TEST BADGE',
                title: 'Test Headline',
                description: 'Hello this is **bold highlight** in copy.',
                isPointingDown: true,
              ),
            ),
          ),
        ),
      );

      expect(find.text('✦ TEST BADGE'), findsOneWidget);
      expect(find.text('Test Headline'), findsOneWidget);
      expect(find.text('bold highlight'), findsOneWidget);
    });

    testWidgets('MorphingSpotlight morphs between target RRects smoothly without assertion error', (tester) async {
      final initialRRect = RRect.fromRectAndRadius(
        const Rect.fromLTWH(20, 100, 300, 150),
        const Radius.circular(16),
      );

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: MorphingSpotlight(targetRRect: initialRRect),
          ),
        ),
      );

      expect(find.byType(MorphingSpotlight), findsOneWidget);
      await tester.pump(const Duration(milliseconds: 300));

      // Now pass null (brand screen) to ensure zero assertion crashes
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: MorphingSpotlight(targetRRect: null),
          ),
        ),
      );

      await tester.pump(const Duration(milliseconds: 300));
      expect(tester.takeException(), isNull);
    });

    testWidgets('Visual Effects render without errors', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: Stack(
              children: [
                FxConfetti(count: 20),
                FxSparkleBurst(origin: Offset(100, 100)),
                FxScanBeam(targetRect: Rect.fromLTWH(20, 100, 300, 150)),
              ],
            ),
          ),
        ),
      );

      expect(find.byType(FxConfetti), findsOneWidget);
      expect(find.byType(FxSparkleBurst), findsOneWidget);
      expect(find.byType(FxScanBeam), findsOneWidget);

      await tester.pump(const Duration(milliseconds: 500));
      await tester.pump(const Duration(milliseconds: 1500));

      expect(tester.takeException(), isNull);
    });

    testWidgets('OnboardingTourOverlay walks through multi-page chapters and completes', (tester) async {
      bool completed = false;
      final switchedTabs = <int>[];

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: OnboardingTourOverlay(
              onCompleted: () {
                completed = true;
              },
              onSwitchTab: (tabIndex) {
                switchedTabs.add(tabIndex);
              },
            ),
          ),
        ),
      );

      expect(find.byType(OnboardingTourOverlay), findsOneWidget);
      expect(find.text('Shared Expenses, Zero Stress'), findsOneWidget);

      // Step through all 8 chapters (7 Next taps)
      for (int i = 0; i < 7; i++) {
        await tester.tap(find.text('Next'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 400));
        await tester.pump(const Duration(milliseconds: 400));
      }

      // Final chapter shows clean "Let's Go!" CTA
      expect(find.text("Let's Go!"), findsOneWidget);
      await tester.tap(find.text("Let's Go!"));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));

      expect(completed, isTrue);
      expect(TourService.isCompleted, isTrue);
      // Verify tabs were actually switched during the tour
      expect(switchedTabs.contains(1), isTrue); // Expenses tab
      expect(switchedTabs.contains(2), isTrue); // Chores tab
      expect(switchedTabs.contains(3), isTrue); // Friends tab

      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('OnboardingTourOverlay skips when Skip Tour is pressed', (tester) async {
      bool completed = false;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: OnboardingTourOverlay(
              onCompleted: () {
                completed = true;
              },
            ),
          ),
        ),
      );

      final skipFinder = find.text('Skip Tour');
      expect(skipFinder, findsOneWidget);
      await tester.tap(skipFinder);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(completed, isTrue);
      expect(TourService.isCompleted, isTrue);

      await tester.pumpWidget(const SizedBox());
    });
  });
}
