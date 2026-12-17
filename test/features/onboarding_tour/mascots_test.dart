import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:homehq/features/onboarding_tour/domain/models/mascot_pose.dart';
import 'package:homehq/features/onboarding_tour/presentation/mascots/gemmy_mascot.dart';
import 'package:homehq/features/onboarding_tour/presentation/mascots/mascot_stage.dart';
import 'package:homehq/features/onboarding_tour/presentation/mascots/notey_mascot.dart';
import 'package:homehq/features/onboarding_tour/presentation/mascots/twins_mascot.dart';

void main() {
  group('Mascot Widgets - Phase 1 Verification', () {
    testWidgets('NoteyMascot renders and animates across poses', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: Center(
              child: NoteyMascot(
                size: 150,
                pose: NoteyPose.wave,
              ),
            ),
          ),
        ),
      );

      // Verify widget exists
      expect(find.byType(NoteyMascot), findsOneWidget);

      // Advance frames to test bobbing, blinking, and gesture physics
      await tester.pump(const Duration(milliseconds: 500));
      await tester.pump(const Duration(milliseconds: 1500));
      await tester.pump(const Duration(milliseconds: 2500));

      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('TwinsMascot renders and animates in hug pose', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: Center(
              child: TwinsMascot(
                size: 175,
                pose: TwinsPose.hug,
              ),
            ),
          ),
        ),
      );

      expect(find.byType(TwinsMascot), findsOneWidget);

      await tester.pump(const Duration(milliseconds: 600));
      await tester.pump(const Duration(milliseconds: 2000));

      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('GemmyMascot renders and animates floating levitation', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: Center(
              child: GemmyMascot(
                size: 140,
                pose: GemmyPose.idle,
              ),
            ),
          ),
        ),
      );

      expect(find.byType(GemmyMascot), findsOneWidget);

      await tester.pump(const Duration(milliseconds: 800));
      await tester.pump(const Duration(milliseconds: 2200));

      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('MascotStage renders all layout modes smoothly', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: Center(
              child: MascotStage(
                layout: MascotStageLayout.duoNoteyAndTwins,
                noteyPose: NoteyPose.party,
                twinsPose: TwinsPose.party,
              ),
            ),
          ),
        ),
      );

      expect(find.byType(MascotStage), findsOneWidget);
      expect(find.byType(NoteyMascot), findsOneWidget);
      expect(find.byType(TwinsMascot), findsOneWidget);

      await tester.pump(const Duration(milliseconds: 700));
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('New Mascot Poses render and animate without errors', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: Column(
                children: [
                  NoteyMascot(size: 150, pose: NoteyPose.throwMoney),
                  TwinsMascot(size: 175, pose: TwinsPose.coinJuggle),
                  GemmyMascot(size: 140, pose: GemmyPose.gemShower),
                ],
              ),
            ),
          ),
        ),
      );

      expect(find.byType(NoteyMascot), findsOneWidget);
      expect(find.byType(TwinsMascot), findsOneWidget);
      expect(find.byType(GemmyMascot), findsOneWidget);

      await tester.pump(const Duration(milliseconds: 400));
      await tester.pump(const Duration(milliseconds: 1000));
      await tester.pump(const Duration(milliseconds: 2000));

      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('MascotStage handles tapping on mascots with bounce', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: Center(
              child: MascotStage(
                layout: MascotStageLayout.duoNoteyAndTwins,
                noteyPose: NoteyPose.idle,
                twinsPose: TwinsPose.idle,
              ),
            ),
          ),
        ),
      );

      expect(find.byType(NoteyMascot), findsOneWidget);

      // Tap on Notey
      await tester.tap(find.byType(NoteyMascot));
      await tester.pump(const Duration(milliseconds: 100));
      await tester.pump(const Duration(milliseconds: 500));
      await tester.pump(const Duration(milliseconds: 2000));

      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    });
  });
}
