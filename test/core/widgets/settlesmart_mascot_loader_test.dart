import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:homehq/core/widgets/settlesmart_loader.dart';
import 'package:homehq/core/widgets/settlesmart_mascot_loader.dart';

void main() {
  group('SettleSmartMascotLoader Widget Tests', () {
    testWidgets('renders SettleSmartMascotLoader with default hop style and appGreen background', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: Center(
              child: SettleSmartMascotLoader(size: 140),
            ),
          ),
        ),
      );

      expect(find.byType(SettleSmartMascotLoader), findsOneWidget);
      expect(tester.takeException(), isNull);

      // Verify animation frames progress smoothly through hop loop
      await tester.pump(const Duration(milliseconds: 500));
      expect(tester.takeException(), isNull);

      await tester.pump(const Duration(milliseconds: 1500));
      expect(tester.takeException(), isNull);

      await tester.pump(const Duration(milliseconds: 2500));
      expect(tester.takeException(), isNull);
    });

    testWidgets('renders SettleSmartMascotLoader with poof style and dark/light backgrounds', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: Center(
              child: SettleSmartMascotLoader(
                size: 160,
                style: SettleSmartLoaderStyle.poof,
                background: SettleSmartLoaderBackground.dark,
              ),
            ),
          ),
        ),
      );

      expect(find.byType(SettleSmartMascotLoader), findsOneWidget);
      expect(tester.takeException(), isNull);

      // Progress through poof transition and hug animations
      await tester.pump(const Duration(milliseconds: 2500));
      expect(tester.takeException(), isNull);

      await tester.pump(const Duration(milliseconds: 4000));
      expect(tester.takeException(), isNull);
    });

    testWidgets('backward-compatible SettleSmartLoader alias renders mascot loader seamlessly', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Center(
              child: SettleSmartLoader(
                size: 140,
                background: SettleSmartLoaderBackground.light,
              ),
            ),
          ),
        ),
      );

      // SettleSmartLoader typedef references SettleSmartMascotLoader
      expect(find.byType(SettleSmartMascotLoader), findsOneWidget);
      expect(tester.takeException(), isNull);

      await tester.pump(const Duration(milliseconds: 1000));
      expect(tester.takeException(), isNull);
    });

    testWidgets('renders SettleSmartMascotLoader.button with scaled button dimensions cleanly', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: Center(
              child: SettleSmartMascotLoader.button(size: 38),
            ),
          ),
        ),
      );

      final loaderFinder = find.byType(SettleSmartMascotLoader);
      expect(loaderFinder, findsOneWidget);

      final size = tester.getSize(loaderFinder);
      expect(size.height, 38.0);
      expect(size.width, 38.0 * 1.5);
      expect(tester.takeException(), isNull);

      await tester.pump(const Duration(milliseconds: 500));
      expect(tester.takeException(), isNull);
    });
  });
}
