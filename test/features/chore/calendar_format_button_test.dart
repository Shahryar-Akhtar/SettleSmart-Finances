import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:table_calendar/table_calendar.dart';

void main() {
  group('TableCalendar Format Button Display Tests', () {
    testWidgets('Header format button displays 2 Weeks when format is twoWeeks and formatButtonShowsNext is false', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: TableCalendar<dynamic>(
              firstDay: DateTime(2020),
              lastDay: DateTime(2030),
              focusedDay: DateTime(2026, 10, 21),
              calendarFormat: CalendarFormat.twoWeeks,
              availableCalendarFormats: const {
                CalendarFormat.month: 'Month',
                CalendarFormat.twoWeeks: '2 Weeks',
                CalendarFormat.week: 'Week',
              },
              headerStyle: const HeaderStyle(
                formatButtonShowsNext: false,
              ),
            ),
          ),
        ),
      );

      // Should display "2 Weeks" on the button because formatButtonShowsNext is false
      expect(find.text('2 Weeks'), findsOneWidget);
      expect(find.text('Week'), findsNothing);
    });

    testWidgets('Header format button displays Week when format is week and formatButtonShowsNext is false', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: TableCalendar<dynamic>(
              firstDay: DateTime(2020),
              lastDay: DateTime(2030),
              focusedDay: DateTime(2026, 10, 21),
              calendarFormat: CalendarFormat.week,
              availableCalendarFormats: const {
                CalendarFormat.month: 'Month',
                CalendarFormat.twoWeeks: '2 Weeks',
                CalendarFormat.week: 'Week',
              },
              headerStyle: const HeaderStyle(
                formatButtonShowsNext: false,
              ),
            ),
          ),
        ),
      );

      expect(find.text('Week'), findsOneWidget);
      expect(find.text('2 Weeks'), findsNothing);
    });

    testWidgets('Header format button displays Month when format is month and formatButtonShowsNext is false', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: TableCalendar<dynamic>(
              firstDay: DateTime(2020),
              lastDay: DateTime(2030),
              focusedDay: DateTime(2026, 10, 21),
              calendarFormat: CalendarFormat.month,
              availableCalendarFormats: const {
                CalendarFormat.month: 'Month',
                CalendarFormat.twoWeeks: '2 Weeks',
                CalendarFormat.week: 'Week',
              },
              headerStyle: const HeaderStyle(
                formatButtonShowsNext: false,
              ),
            ),
          ),
        ),
      );

      expect(find.text('Month'), findsOneWidget);
      expect(find.text('Week'), findsNothing);
    });
  });
}
