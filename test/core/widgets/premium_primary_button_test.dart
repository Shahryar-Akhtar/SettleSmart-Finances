import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:homehq/core/widgets/premium_primary_button.dart';
import 'package:homehq/core/widgets/app_loading.dart';
import 'package:homehq/core/widgets/settlesmart_mascot_loader.dart';

void main() {
  group('PremiumPrimaryButton Widget Tests', () {
    testWidgets('renders icon and label correctly', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Center(
              child: PremiumPrimaryButton(
                onPressed: () {},
                icon: Icons.add_rounded,
                label: 'Set Your First Limit',
              ),
            ),
          ),
        ),
      );

      expect(find.text('Set Your First Limit'), findsOneWidget);
      expect(find.byIcon(Icons.add_rounded), findsOneWidget);
    });

    testWidgets('fires onPressed callback when clicked', (tester) async {
      bool tapped = false;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Center(
              child: PremiumPrimaryButton(
                onPressed: () => tapped = true,
                icon: Icons.add_rounded,
                label: 'Add Bill',
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.byType(PremiumPrimaryButton));
      await tester.pumpAndSettle();

      expect(tapped, isTrue);
    });

    testWidgets('displays emerald gradient and rounded decoration', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Center(
              child: PremiumPrimaryButton(
                onPressed: () {},
                icon: Icons.star_rounded,
                label: 'Create Goal',
              ),
            ),
          ),
        ),
      );

      final containerFinder = find.descendant(
        of: find.byType(PremiumPrimaryButton),
        matching: find.byType(Container),
      );
      expect(containerFinder, findsWidgets);

      final containerWidget = tester.firstWidget<Container>(containerFinder);
      final decoration = containerWidget.decoration as BoxDecoration?;
      expect(decoration, isNotNull);
      expect(decoration!.gradient, isA<LinearGradient>());
      final gradient = decoration.gradient as LinearGradient;
      expect(gradient.colors, containsAllInOrder([const Color(0xFF1B4332), const Color(0xFF2D6A4F)]));
    });

    testWidgets('shows mascot button loader when isLoading is true without breaking 52px height', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Center(
              child: PremiumPrimaryButton(
                onPressed: () {},
                label: 'Save Changes',
                isLoading: true,
              ),
            ),
          ),
        ),
      );

      expect(find.byType(CustomLoadingIndicator), findsOneWidget);
      expect(find.byType(SettleSmartMascotLoader), findsOneWidget);
      expect(find.text('Save Changes'), findsNothing);

      final buttonSize = tester.getSize(find.byType(PremiumPrimaryButton));
      expect(buttonSize.height, 52.0);
      expect(tester.takeException(), isNull);
    });
  });
}
