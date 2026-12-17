import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:homehq/features/chore/domain/entities/chore.dart';
import 'package:homehq/features/chore/presentation/widgets/chore_card.dart';

void main() {
  group('ChoreCard Widget Tests', () {
    final now = DateTime.now();
    final tomorrow = DateTime(now.year, now.month, now.day).add(const Duration(days: 1));

    final testChore = Chore(
      id: 'chore-1',
      householdId: 'h-1',
      title: 'broom',
      description: 'Sweep the living room floor',
      frequency: ChoreFrequency.daily,
      dueDate: tomorrow,
      assignedTo: 'user-1',
      assignedToName: 'John',
      createdBy: 'user-1',
      isCompleted: false,
      rotationList: const [],
      createdAt: now,
      updatedAt: now,
    );

    testWidgets('renders chore title, description, and metadata', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ChoreCard(
              chore: testChore,
              onToggle: () {},
              onTap: () {},
              onDelete: () {},
            ),
          ),
        ),
      );

      expect(find.text('broom'), findsOneWidget);
      expect(find.text('Sweep the living room floor'), findsOneWidget);
      expect(find.text('Daily'), findsOneWidget);
      expect(find.text('Tomorrow'), findsOneWidget);
      expect(find.text('John'), findsOneWidget);
    });

    testWidgets('tapping leading checkbox invokes onToggle', (tester) async {
      var toggled = false;
      var cardTapped = false;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ChoreCard(
              chore: testChore,
              onToggle: () {
                toggled = true;
              },
              onTap: () {
                cardTapped = true;
              },
              onDelete: () {},
            ),
          ),
        ),
      );

      final checkboxContainer = find.byType(AnimatedContainer);
      expect(checkboxContainer, findsOneWidget);

      await tester.tap(checkboxContainer);
      await tester.pumpAndSettle();

      expect(toggled, isTrue);
      expect(cardTapped, isFalse);
    });

    testWidgets('tapping card body invokes onTap', (tester) async {
      var toggled = false;
      var cardTapped = false;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ChoreCard(
              chore: testChore,
              onToggle: () {
                toggled = true;
              },
              onTap: () {
                cardTapped = true;
              },
              onDelete: () {},
            ),
          ),
        ),
      );

      await tester.tap(find.text('broom'));
      await tester.pumpAndSettle();

      expect(cardTapped, isTrue);
      expect(toggled, isFalse);
    });

    testWidgets('renders check icon when completed', (tester) async {
      final completedChore = testChore.copyWith(isCompleted: true);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ChoreCard(
              chore: completedChore,
              onToggle: () {},
              onTap: () {},
              onDelete: () {},
            ),
          ),
        ),
      );

      expect(find.byIcon(Icons.check_rounded), findsOneWidget);
    });

    testWidgets('formats multiple assignees with ellipsis and tooltip for 3+ members', (tester) async {
      final multiAssigneeChore = testChore.copyWith(
        assignedToName: 'SHAHRYAR, SHERRY, SHAHRYAR AKHTAR',
      );

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ChoreCard(
              chore: multiAssigneeChore,
              onToggle: () {},
              onTap: () {},
              onDelete: () {},
            ),
          ),
        ),
      );

      // Expect formatted text for 3 members: "SHAHRYAR, +2 others"
      expect(find.text('SHAHRYAR, +2 others'), findsOneWidget);

      // Tooltip should have the full comma-separated list
      final tooltipFinder = find.byType(Tooltip);
      expect(tooltipFinder, findsOneWidget);
      final tooltip = tester.widget<Tooltip>(tooltipFinder);
      expect(tooltip.message, 'SHAHRYAR, SHERRY, SHAHRYAR AKHTAR');
    });

    testWidgets('formats 2 assignees as comma-separated list', (tester) async {
      final twoAssigneeChore = testChore.copyWith(
        assignedToName: 'Alice, Bob',
      );

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ChoreCard(
              chore: twoAssigneeChore,
              onToggle: () {},
              onTap: () {},
              onDelete: () {},
            ),
          ),
        ),
      );

      expect(find.text('Alice, Bob'), findsOneWidget);
    });

    testWidgets('when canDelete is false, long press does NOT show Delete Chore sheet', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ChoreCard(
              chore: testChore,
              canDelete: false,
              onToggle: () {},
              onTap: () {},
              onDelete: () {},
            ),
          ),
        ),
      );

      await tester.longPress(find.text('broom'));
      await tester.pumpAndSettle();

      expect(find.text('Delete Chore'), findsNothing);
    });

    testWidgets('when canDelete is true, long press DOES show Delete Chore sheet', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ChoreCard(
              chore: testChore,
              canDelete: true,
              onToggle: () {},
              onTap: () {},
              onDelete: () {},
            ),
          ),
        ),
      );

      await tester.longPress(find.text('broom'));
      await tester.pumpAndSettle();

      expect(find.text('Delete Chore'), findsOneWidget);
    });
  });
}
