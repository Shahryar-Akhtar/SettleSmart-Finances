import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:homehq/core/constants/app_constants.dart';

void main() {
  group('Space Name Limit & Constraints Tests', () {
    test('AppConstants.maxSpaceNameLength is 25', () {
      expect(AppConstants.maxSpaceNameLength, equals(25));
    });

    testWidgets('LengthLimitingTextInputFormatter restricts space name to 25 characters', (tester) async {
      final controller = TextEditingController();

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: TextField(
              controller: controller,
              maxLength: AppConstants.maxSpaceNameLength,
              inputFormatters: [
                LengthLimitingTextInputFormatter(AppConstants.maxSpaceNameLength),
              ],
            ),
          ),
        ),
      );

      const longInput = 'This is an extremely long space name that exceeds the limit by a lot';
      await tester.enterText(find.byType(TextField), longInput);
      await tester.pump();

      expect(controller.text.length, equals(AppConstants.maxSpaceNameLength));
      expect(controller.text, equals('This is an extremely long'));
    });

    testWidgets('ConstrainedBox and ellipsis prevents RenderFlex overflow on long space name', (tester) async {
      const longName = 'My Awesome Beach House 2026';

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            appBar: AppBar(
              title: const Text('Dashboard'),
              actions: [
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 110),
                  child: const Text(
                    longName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
          ),
        ),
      );

      expect(tester.takeException(), isNull);
      expect(find.text(longName), findsOneWidget);
    });
  });
}
