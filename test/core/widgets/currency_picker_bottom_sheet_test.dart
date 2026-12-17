import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:homehq/core/widgets/currency_picker_bottom_sheet.dart';

void main() {
  group('CurrencyPickerBottomSheet Tests', () {
    testWidgets('renders CurrencyPickerBottomSheet and allows selecting a currency', (tester) async {
      String? selectedCurrency;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) {
                return ElevatedButton(
                  onPressed: () async {
                    selectedCurrency = await CurrencyPickerBottomSheet.show(context, 'USD');
                  },
                  child: const Text('Open Picker'),
                );
              },
            ),
          ),
        ),
      );

      // Tap to open sheet
      await tester.tap(find.text('Open Picker'));
      await tester.pumpAndSettle();

      // Ensure sheet title and search box are displayed
      expect(find.text('Select Currency'), findsOneWidget);
      expect(find.byType(TextField), findsOneWidget);

      // Verify that currencies are shown
      expect(find.byType(ListTile), findsWidgets);

      // Verify search filtering works
      await tester.enterText(find.byType(TextField), 'EUR');
      await tester.pumpAndSettle();

      expect(find.textContaining('EUR'), findsWidgets);

      // Tap on the filtered currency ListTile to select and close
      await tester.tap(find.byType(ListTile).first);
      await tester.pumpAndSettle();

      // Ensure bottom sheet is closed and result returned
      expect(find.text('Select Currency'), findsNothing);
      expect(selectedCurrency, equals('EUR'));
    });
  });
}
