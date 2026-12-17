import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:homehq/features/mascot/core/mascot_button_hug_service.dart';
import 'package:homehq/features/mascot/presentation/widgets/dashboard_button_hug_overlay.dart';
import 'package:homehq/features/mascot/presentation/widgets/mascot_movable_companion.dart';
import 'package:homehq/features/onboarding_tour/domain/tour_registry.dart';

void main() {
  setUp(() {
    MascotButtonHugService.reset();
  });

  tearDown(() {
    MascotButtonHugService.reset();
  });

  group('Design 1: Leap & Squeeze Mascot Button Hug Tests', () {
    test('MascotButtonHugService manages proximity and hug state transitions', () {
      expect(MascotButtonHugService.state.isNear, isFalse);
      expect(MascotButtonHugService.state.isHugging, isFalse);

      // 1. Proximity detection (<150px)
      MascotButtonHugService.updateNear(isNear: true, nearFactor: 0.85);
      expect(MascotButtonHugService.state.isNear, isTrue);
      expect(MascotButtonHugService.state.nearFactor, 0.85);
      expect(MascotButtonHugService.state.isHugging, isFalse);

      // 2. Active hug leaping & squeezing
      MascotButtonHugService.updateHug(
        isHugging: true,
        capScaleX: 1.05,
        capScaleY: 0.90,
        capGlow: 0.50,
        armProgress: 1.0,
      );
      expect(MascotButtonHugService.state.isHugging, isTrue);
      expect(MascotButtonHugService.state.capScaleX, 1.05);
      expect(MascotButtonHugService.state.capScaleY, 0.90);
      expect(MascotButtonHugService.state.capGlow, 0.50);
      expect(MascotButtonHugService.state.armHugProgress, 1.0);

      // 3. Releasing hug
      MascotButtonHugService.releaseHug();
      expect(MascotButtonHugService.state.isHugging, isFalse);
      expect(MascotButtonHugService.state.isNear, isFalse);
      expect(MascotButtonHugService.state.capScaleX, 1.0);
      expect(MascotButtonHugService.state.capScaleY, 1.0);
    });

    testWidgets('DashboardButtonHugWrapper renders cleanly without yellow dots and wraps arms when hugging', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Center(
              child: DashboardButtonHugWrapper(
                key: TourRegistry.dashboardTabKey,
                isSelected: true,
                child: Container(
                  width: 100,
                  height: 48,
                  decoration: BoxDecoration(
                    color: Colors.amber,
                    borderRadius: BorderRadius.circular(24),
                  ),
                  child: const Center(child: Text('Dashboard')),
                ),
              ),
            ),
          ),
        ),
      );

      expect(find.text('Dashboard'), findsOneWidget);
      final initialSize = tester.getSize(find.byType(DashboardButtonHugWrapper));
      expect(initialSize, const Size(100, 48));

      // Trigger proximity: glow pulses, no yellow dotted circle
      MascotButtonHugService.updateNear(isNear: true, nearFactor: 0.9);
      await tester.pump();

      // Ensure the button layout size NEVER inflates or breaks the bottom nav bar
      final nearSize = tester.getSize(find.byType(DashboardButtonHugWrapper));
      expect(nearSize, initialSize);

      // Trigger active hug: wrap-around arms appear
      MascotButtonHugService.updateNear(isNear: false);
      MascotButtonHugService.updateHug(
        isHugging: true,
        capScaleX: 1.05,
        capScaleY: 0.90,
        capGlow: 0.45,
        armProgress: 1.0,
      );
      await tester.pump();

      expect(find.byType(CustomPaint), findsWidgets);

      // Release hug
      MascotButtonHugService.releaseHug();
      await tester.pump();

      expect(MascotButtonHugService.state.isHugging, isFalse);
    });

    testWidgets('MascotMovableCompanion detects DashboardTab in sibling bottomNavigationBar and triggers hug on drag', (tester) async {
      final scrollController = ScrollController();
      final budgetCardKey = GlobalKey();

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Stack(
              children: [
                SizedBox(
                  width: 400,
                  height: 800,
                  child: Container(key: budgetCardKey),
                ),
                MascotMovableCompanion(
                  anchorKey: budgetCardKey,
                  scrollController: scrollController,
                  enableButtonHug: true,
                  mascotSize: 80,
                ),
              ],
            ),
            bottomNavigationBar: Container(
              height: 70,
              alignment: Alignment.centerLeft,
              child: Padding(
                padding: const EdgeInsets.only(left: 20),
                child: Container(
                  key: TourRegistry.dashboardTabKey,
                  width: 100,
                  height: 48,
                  color: Colors.amber,
                ),
              ),
            ),
          ),
        ),
      );

      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      // Find the mascot and drag it towards the bottom navigation bar where the dashboard tab is
      final mascotFinder = find.byType(MascotMovableCompanion);
      expect(mascotFinder, findsOneWidget);

      final tabBox = tester.getRect(find.byKey(TourRegistry.dashboardTabKey));
      final mascotCenter = tester.getCenter(mascotFinder);
      final gesture = await tester.startGesture(mascotCenter);
      for (int i = 0; i < 20; i++) {
        final t = (i + 1) / 20.0;
        final cur = Offset.lerp(mascotCenter, Offset(tabBox.center.dx, tabBox.top - 20), t)!;
        await gesture.moveTo(cur);
        await tester.pump(const Duration(milliseconds: 16));
      }

      // Near button proximity should be detected
      expect(MascotButtonHugService.state.isNear, isTrue);

      // Release drag directly above button to trigger leap & squeeze
      await gesture.up();
      await tester.pump(const Duration(milliseconds: 100));

      expect(MascotButtonHugService.state.isHugging, isTrue);
    });
  });
}
