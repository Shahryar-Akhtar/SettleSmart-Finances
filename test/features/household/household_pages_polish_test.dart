import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:homehq/core/widgets/premium_primary_button.dart';
import 'package:homehq/core/widgets/settlesmart_mascot_loader.dart';

void main() {
  group('PremiumPrimaryButton Tests', () {
    testWidgets('renders icon and label properly', (tester) async {
      var pressed = false;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: PremiumPrimaryButton(
              onPressed: () => pressed = true,
              icon: Icons.login_rounded,
              label: 'Join Space',
            ),
          ),
        ),
      );

      expect(find.text('Join Space'), findsOneWidget);
      expect(find.byIcon(Icons.login_rounded), findsOneWidget);

      await tester.tap(find.text('Join Space'));
      await tester.pumpAndSettle();
      expect(pressed, isTrue);
    });

    testWidgets('shows loading indicator when isLoading is true', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: PremiumPrimaryButton(
              onPressed: () {},
              icon: Icons.login_rounded,
              label: 'Join Space',
              isLoading: true,
            ),
          ),
        ),
      );

      expect(find.byType(SettleSmartMascotLoader), findsOneWidget);
      expect(find.text('Join Space'), findsNothing);
    });
  });
}
