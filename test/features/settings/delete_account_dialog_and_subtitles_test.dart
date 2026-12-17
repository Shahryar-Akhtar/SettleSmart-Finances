import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:homehq/features/settings/presentation/pages/settings_page.dart';

void main() {
  group('DeleteAccountDialog Countdown & Safety Tests', () {
    testWidgets('Delete button starts disabled and counts down for 10 seconds before unlocking',
        (tester) async {
      bool deleteConfirmed = false;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: DeleteAccountDialog(
              onConfirm: () {
                deleteConfirmed = true;
              },
            ),
          ),
        ),
      );

      // Initial state (10s countdown)
      expect(find.text('Delete Account (10s)'), findsOneWidget);
      expect(find.text('Delete unlocks in 10s'), findsOneWidget);

      var deleteButton = tester.widget<ElevatedButton>(find.byType(ElevatedButton));
      expect(deleteButton.onPressed, isNull, reason: 'Delete button must be disabled initially');

      // Tapping while disabled does nothing
      await tester.tap(find.byType(ElevatedButton));
      await tester.pump();
      expect(deleteConfirmed, isFalse);

      // Advance by 3 seconds
      await tester.pump(const Duration(seconds: 3));
      expect(find.text('Delete Account (7s)'), findsOneWidget);
      expect(find.text('Delete unlocks in 7s'), findsOneWidget);

      deleteButton = tester.widget<ElevatedButton>(find.byType(ElevatedButton));
      expect(deleteButton.onPressed, isNull);

      // Advance remaining 7 seconds (total 10s reached)
      await tester.pump(const Duration(seconds: 7));
      expect(find.text('Delete Account'), findsOneWidget);
      expect(find.text('Unlocked: Account deletion is now available.'), findsOneWidget);

      deleteButton = tester.widget<ElevatedButton>(find.byType(ElevatedButton));
      expect(deleteButton.onPressed, isNotNull, reason: 'Delete button must unlock after 10 seconds');

      // Tapping now executes confirmation
      await tester.tap(find.byType(ElevatedButton));
      await tester.pump();
      expect(deleteConfirmed, isTrue);
    });

    testWidgets('Cancel button dismisses without executing onConfirm', (tester) async {
      bool deleteConfirmed = false;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: DeleteAccountDialog(
              onConfirm: () {
                deleteConfirmed = true;
              },
            ),
          ),
        ),
      );

      expect(find.text('Cancel'), findsOneWidget);
      await tester.tap(find.text('Cancel'));
      await tester.pump();

      expect(deleteConfirmed, isFalse);
    });
  });
}
