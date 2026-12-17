import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:homehq/features/settings/presentation/pages/help_page.dart';

void main() {
  group('HelpPage Tests', () {
    testWidgets('renders HelpPage, scrolls smoothly through topics without assertion errors', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: HelpPage(),
        ),
      );

      // Verify header and initial elements exist
      expect(find.text('Help & Support'), findsOneWidget);
      expect(find.text('Knowledge Hub'), findsOneWidget);
      expect(find.byType(TextField), findsOneWidget);

      // Verify topics are rendered
      expect(find.byType(ExpansionTile), findsWidgets);

      // Scroll through topics to verify all 32 cards build with Material parent without errors
      await tester.scrollUntilVisible(
        find.text('Still have questions?'),
        500,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();

      // Verify bottom contact options exist
      expect(find.text('Still have questions?'), findsOneWidget);
      expect(find.text('Email Support'), findsOneWidget);

      // Scroll back to top
      await tester.scrollUntilVisible(
        find.text('Knowledge Hub'),
        -500,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();

      // Test search filter
      await tester.enterText(find.byType(TextField), 'Receipt');
      await tester.pumpAndSettle();

      expect(find.textContaining('Receipt'), findsWidgets);

      // Tap to expand an item
      final firstTile = find.byType(ExpansionTile).first;
      await tester.tap(firstTile);
      await tester.pumpAndSettle();

      // Verify clear button on search
      final clearBtn = find.byIcon(Icons.clear_rounded);
      expect(clearBtn, findsOneWidget);
      await tester.tap(clearBtn);
      await tester.pumpAndSettle();

      expect(find.byType(ExpansionTile), findsWidgets);
    });
  });
}
