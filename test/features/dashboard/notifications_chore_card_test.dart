import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:homehq/features/chore/domain/entities/chore.dart';
import 'package:homehq/features/dashboard/presentation/pages/notifications_page.dart';

void main() {
  group('NotificationChoreCard Widget Tests', () {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);

    final multiChore = Chore(
      id: 'c-multi',
      householdId: 'h-1',
      title: 'water plants and clean terrace',
      description: 'Water all plants',
      frequency: ChoreFrequency.daily,
      dueDate: today,
      assignedTo: 'user-creator',
      assignedToName: 'SHAHRYAR, SHERRY, SHAHRYAR AKHTAR',
      createdBy: 'user-creator',
      isCompleted: false,
      rotationList: const ['user-creator', 'user-2', 'user-3'],
      createdAt: now,
      updatedAt: now,
    );

    final anyoneChore = Chore(
      id: 'c-anyone',
      householdId: 'h-1',
      title: 'take out trash',
      description: 'Kitchen bin',
      frequency: ChoreFrequency.daily,
      dueDate: today,
      assignedTo: 'user-creator',
      assignedToName: 'Anyone',
      createdBy: 'user-creator',
      isCompleted: false,
      rotationList: const [],
      createdAt: now,
      updatedAt: now,
    );

    final personalChore = Chore(
      id: 'c-personal',
      householdId: 'h-personal',
      title: 'clean room',
      description: 'Personal chores',
      frequency: ChoreFrequency.daily,
      dueDate: today,
      assignedTo: 'user-creator',
      assignedToName: 'You',
      createdBy: 'user-creator',
      isCompleted: false,
      rotationList: const [],
      createdAt: now,
      updatedAt: now,
    );

    testWidgets('formats multiple assignees into +X others without overflow', (tester) async {
      // Set surface size to narrow mobile screen width (320px) to verify strict overflow checks
      tester.view.physicalSize = const Size(320, 640);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: NotificationChoreCard(
              chore: multiChore,
              householdName: 'Apartment',
              isOverdue: false,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Should display formatted assignee rather than leaking raw string or displaying "You"
      expect(find.text('SHAHRYAR, +2 others'), findsOneWidget);
      expect(find.text('You'), findsNothing);

      // Tooltip should contain full comma-separated list
      final tooltipFinder = find.byType(Tooltip);
      expect(tooltipFinder, findsOneWidget);
      final tooltip = tester.widget<Tooltip>(tooltipFinder);
      expect(tooltip.message, 'SHAHRYAR, SHERRY, SHAHRYAR AKHTAR');

      // No overflow exception thrown
      expect(tester.takeException(), isNull);
    });

    testWidgets('tapping assignee badge opens assigned members modal sheet', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: NotificationChoreCard(
              chore: multiChore,
              householdName: 'Apartment',
              isOverdue: false,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('SHAHRYAR, +2 others'));
      await tester.pumpAndSettle();

      expect(find.text('Assigned Members'), findsOneWidget);
      expect(find.text('water plants and clean terrace'), findsNWidgets(2));
      expect(find.text('SHERRY'), findsOneWidget);
      expect(find.text('SHAHRYAR AKHTAR'), findsOneWidget);
    });

    testWidgets('displays Anyone for Anyone chores even if assignedTo is creator user id', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: NotificationChoreCard(
              chore: anyoneChore,
              householdName: 'Apartment',
              isOverdue: false,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Anyone'), findsOneWidget);
      expect(find.text('You'), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('hides assignee badge in personal space', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: NotificationChoreCard(
              chore: personalChore,
              householdName: 'Personal',
              isOverdue: false,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byIcon(Icons.person_outline_rounded), findsNothing);
      expect(tester.takeException(), isNull);
    });
  });
}
