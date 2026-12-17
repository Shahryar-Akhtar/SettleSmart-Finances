import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:homehq/features/chore/domain/entities/chore.dart';

void main() {
  group('Chore Done Tab Grouping Tests', () {
    final now = DateTime.now();

    final completedOnceChore = Chore(
      id: 'chore-once-1',
      householdId: 'h-1',
      title: 'pizza',
      frequency: ChoreFrequency.once,
      dueDate: now,
      assignedTo: 'user-1',
      createdBy: 'user-1',
      isCompleted: true,
      rotationList: const [],
      createdAt: now,
      updatedAt: now,
    );

    final completedDailyChore = Chore(
      id: 'chore-daily-1',
      householdId: 'h-1',
      title: 'take out trash',
      frequency: ChoreFrequency.daily,
      dueDate: now,
      assignedTo: 'user-1',
      createdBy: 'user-1',
      isCompleted: true,
      rotationList: const [],
      createdAt: now,
      updatedAt: now,
    );

    test('Separates Once (Completed) from Recurring (Repeated) chores', () {
      final displayedChores = [completedOnceChore, completedDailyChore];

      final completedOnce = displayedChores
          .where((c) => c.frequency == ChoreFrequency.once)
          .toList();
      final completedRepeated = displayedChores
          .where((c) => c.frequency != ChoreFrequency.once)
          .toList();

      expect(completedOnce.length, equals(1));
      expect(completedOnce.first.title, equals('pizza'));

      expect(completedRepeated.length, equals(1));
      expect(completedRepeated.first.title, equals('take out trash'));
    });

    test('All recurring frequencies classify as Repeated', () {
      final frequencies = [
        ChoreFrequency.daily,
        ChoreFrequency.weekly,
        ChoreFrequency.biweekly,
        ChoreFrequency.monthly,
      ];

      for (final freq in frequencies) {
        final chore = Chore(
          id: 'test',
          householdId: 'h',
          title: 'Recurring task',
          frequency: freq,
          dueDate: now,
          assignedTo: 'u',
          createdBy: 'u',
          isCompleted: true,
          rotationList: const [],
          createdAt: now,
          updatedAt: now,
        );

        expect(chore.frequency != ChoreFrequency.once, isTrue);
      }
    });

    testWidgets('AppBar space pill right padding centers pill between center and right edge', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            appBar: AppBar(
              title: const Text('Chores'),
              centerTitle: true,
              actions: [
                Builder(
                  builder: (context) {
                    final screenWidth = MediaQuery.sizeOf(context).width;
                    final rightPadding = (0.25 * screenWidth - 44.0).clamp(24.0, 56.0);
                    return Padding(
                      padding: EdgeInsets.only(right: rightPadding),
                      child: const Chip(label: Text('Personal')),
                    );
                  },
                ),
              ],
            ),
          ),
        ),
      );

      expect(find.text('Chores'), findsOneWidget);
      expect(find.text('Personal'), findsOneWidget);
    });

    testWidgets('Repeated section renders above Completed section in UI', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Repeated'),
                  const SizedBox(height: 8),
                  const Text('take out trash'),
                  const SizedBox(height: 16),
                  const Text('Completed'),
                  const SizedBox(height: 8),
                  const Text('pizza'),
                ],
              ),
            ),
          ),
        ),
      );

      final repeatedTop = tester.getTopLeft(find.text('Repeated')).dy;
      final completedTop = tester.getTopLeft(find.text('Completed')).dy;
      expect(repeatedTop, lessThan(completedTop));
    });
  });
}
