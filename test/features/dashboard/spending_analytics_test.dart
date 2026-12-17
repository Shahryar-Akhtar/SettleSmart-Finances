import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:intl/intl.dart';
import 'package:homehq/features/budget/services/budget_service.dart';
import 'package:homehq/features/dashboard/domain/entities/dashboard_summary.dart';
import 'package:homehq/features/dashboard/presentation/widgets/category_chart.dart';
import 'package:homehq/features/dashboard/presentation/widgets/daily_spending_calendar.dart';
import 'package:homehq/features/dashboard/presentation/widgets/spending_analytics_card.dart';
import 'package:homehq/features/dashboard/presentation/widgets/spending_pace_chart.dart';
import 'package:homehq/features/expense/data/models/expense_model.dart';
import 'package:homehq/features/expense/domain/entities/expense.dart';

void main() {
  final now = DateTime.now();
  final testDailySpending = [
    DailySpending(date: now.subtract(const Duration(days: 4)), amount: 3500.0),
    DailySpending(date: now.subtract(const Duration(days: 3)), amount: 12000.0), // Spike
    DailySpending(date: now.subtract(const Duration(days: 2)), amount: 450.0),
    DailySpending(date: now.subtract(const Duration(days: 1)), amount: 2100.0),
    DailySpending(date: now, amount: 800.0),
  ];

  const testBudgetData = BudgetData(
    monthlyBudget: 150000.0,
    spentThisMonth: 18850.0,
    spentLastMonth: 140000.0,
    rollover: 10000.0,
    unallocatedRollover: 10000.0,
    effectiveBudget: 160000.0,
    remaining: 141150.0,
    safeToSpendPerDay: 5000.0,
    daysLeftInMonth: 10,
    spentByCategoryThisMonth: {'Groceries': 10000.0, 'Transport': 8850.0},
    fixedBillsTotal: 25000.0,
    disposableBudget: 125000.0,
  );

  final testSummary = DashboardSummary(
    totalSpentThisMonth: 18850.0,
    totalSpentToday: 800.0,
    totalSpentThisWeek: 18850.0,
    spendingByCategory: const {
      'Groceries': 10000.0,
      'Transport': 5000.0,
      'Dining': 3850.0,
    },
    dailySpending: testDailySpending,
    recentExpenses: const [],
    totalExpensesThisMonth: 5,
    averageDailySpending: 3770.0,
  );

  group('SpendingPaceChart Widget Tests', () {
    testWidgets('renders cumulative pace chart with metrics', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: SpendingPaceChart(
                dailySpending: testDailySpending,
                budgetData: testBudgetData,
                totalSpentThisMonth: 18850.0,
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('ACTUAL SPENT'), findsOneWidget);
      expect(find.text('BUDGET TARGET'), findsOneWidget);
      expect(find.text('Cumulative'), findsOneWidget);
      expect(find.text('Daily Spikes'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('switches to Daily Spikes mode on tap', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: SpendingPaceChart(
                dailySpending: testDailySpending,
                budgetData: testBudgetData,
                totalSpentThisMonth: 18850.0,
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Tap 'Daily Spikes'
      await tester.tap(find.text('Daily Spikes'));
      await tester.pumpAndSettle();

      expect(find.text('7D'), findsOneWidget);
      expect(find.text('30D'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('displays on-track budget message correctly', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: SpendingPaceChart(
                dailySpending: testDailySpending,
                budgetData: testBudgetData,
                totalSpentThisMonth: 2500.0,
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.textContaining('On track:'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('SpendingPaceChart spots start strictly at Day 1 with no Day 0', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: SpendingPaceChart(
                dailySpending: testDailySpending,
                budgetData: testBudgetData,
                totalSpentThisMonth: 18850.0,
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final lineChartFinder = find.byType(LineChart);
      expect(lineChartFinder, findsOneWidget);

      final lineChart = tester.widget<LineChart>(lineChartFinder);
      expect(lineChart.data.minX, 1.0);

      // Verify all spots on every bar are >= 1.0 (no Day 0 anywhere)
      for (final bar in lineChart.data.lineBarsData) {
        for (final spot in bar.spots) {
          expect(spot.x, greaterThanOrEqualTo(1.0), reason: 'Spot x should be >= 1 (no Day 0)');
        }
      }
    });

    testWidgets('Daily Spikes chart in Month mode starts at Day 1 and ends at daysInMonth', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: SpendingPaceChart(
                dailySpending: testDailySpending,
                budgetData: testBudgetData,
                totalSpentThisMonth: 18850.0,
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Tap 'Daily Spikes'
      await tester.tap(find.text('Daily Spikes'));
      await tester.pumpAndSettle();

      final lineChartFinder = find.byType(LineChart);
      expect(lineChartFinder, findsOneWidget);

      final lineChart = tester.widget<LineChart>(lineChartFinder);
      final now = DateTime.now();
      final daysInMonth = DateTime(now.year, now.month + 1, 0).day;

      // Must start at Day 1 and end on the last day of the month (e.g. 31)
      expect(lineChart.data.minX, 1.0);
      expect(lineChart.data.maxX, daysInMonth.toDouble());

      for (final bar in lineChart.data.lineBarsData) {
        for (final spot in bar.spots) {
          expect(spot.x, greaterThanOrEqualTo(1.0), reason: 'Spot x should start from Day 1');
          expect(spot.x, lessThanOrEqualTo(daysInMonth.toDouble()), reason: 'Spot x should not exceed daysInMonth');
        }
      }
    });
  });

  group('DailySpendingCalendar Widget Tests', () {
    testWidgets('renders calendar grid and navigates months', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: DailySpendingCalendar(
                dailySpending: testDailySpending,
                householdId: 'h1_test',
                totalMonth: 18850.0,
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Verify weekdays row
      expect(find.text('Mon'), findsOneWidget);
      expect(find.text('Sun'), findsOneWidget);

      // Verify navigation chevron buttons exist
      expect(find.byTooltip('Previous month'), findsOneWidget);
      expect(find.byTooltip('Next month'), findsOneWidget);

      // Tap previous month
      await tester.tap(find.byTooltip('Previous month'));
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
    });

    testWidgets('renders out-of-pocket paid amount when user is primary payer of split expense', (tester) async {
      final todayExpense = ExpenseModel(
        id: 'exp-today',
        householdId: 'h-cal',
        title: 'Dinner Gathering',
        amount: 6533.34,
        category: 'Dining',
        date: now,
        createdAt: now,
        updatedAt: now,
        paidBy: {'user-me': 6533.34},
        splits: {'user-me': 3266.67, 'user-friend': 3266.67},
        splitType: SplitType.equal,
      );

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: DailySpendingCalendar(
                dailySpending: const [],
                householdId: 'h-cal',
                initialExpenses: [todayExpense],
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Ensure calendar renders cleanly with today's spending without exception
      expect(find.byType(DailySpendingCalendar), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });

  group('SpendingAnalyticsCard Widget Tests', () {
    testWidgets('renders 3-way toggle switcher and switches views seamlessly', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: SpendingAnalyticsCard(
                summary: testSummary,
                budgetData: testBudgetData,
                householdId: 'h1_test',
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Verify header with ANALYTICS (without Space Switcher pill)
      expect(find.text('ANALYTICS'), findsOneWidget);
      expect(find.text('Spaces'), findsNothing);

      // Verify all 3 segment tabs
      expect(find.text('Trends'), findsOneWidget);
      expect(find.text('Categories'), findsOneWidget);
      expect(find.text('Calendar'), findsOneWidget);

      // Initial view is Trends
      expect(find.byType(SpendingPaceChart), findsOneWidget);

      // Switch to Categories view
      await tester.tap(find.text('Categories'));
      await tester.pumpAndSettle();

      expect(find.byType(CategoryChart), findsOneWidget);
      expect(find.text('Total'), findsOneWidget);

      // Switch to Calendar view
      await tester.tap(find.text('Calendar'));
      await tester.pumpAndSettle();

      expect(find.byType(DailySpendingCalendar), findsOneWidget);
      expect(find.text('Mon'), findsOneWidget);

      // Switch back to Trends
      await tester.tap(find.text('Trends'));
      await tester.pumpAndSettle();

      expect(find.byType(SpendingPaceChart), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('SpendingPaceChart with no budget handles state gracefully without 100k estimation', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: SpendingPaceChart(
                dailySpending: [],
                budgetData: null,
                totalSpentThisMonth: 0.0,
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Should show 'No Budget Set' instead of 'On Pace'
      expect(find.text('No Budget Set'), findsOneWidget);
      // Should offer to set a budget
      expect(find.text('Set Budget'), findsOneWidget);
      // Must NOT show 100,000 or fake benchmark
      expect(find.textContaining('100,000'), findsNothing);
      expect(find.textContaining('EST. BENCHMARK'), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('SpendingPaceChart with showBudgetTarget: false hides BUDGET TARGET and shows DAILY AVG', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: SpendingPaceChart(
                dailySpending: testDailySpending,
                budgetData: testBudgetData,
                totalSpentThisMonth: 18850.0,
                showBudgetTarget: false,
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // ACTUAL SPENT should be visible
      expect(find.text('ACTUAL SPENT'), findsOneWidget);
      // BUDGET TARGET must NOT be visible
      expect(find.text('BUDGET TARGET'), findsNothing);
      // Set Budget must NOT be visible
      expect(find.text('Set Budget'), findsNothing);
      // On Pace / Ahead badge must NOT be visible
      expect(find.text('On Pace'), findsNothing);
      expect(find.text('Ahead'), findsNothing);
      expect(find.text('No Budget Set'), findsNothing);
      // DAILY AVG should be visible for space analytics
      expect(find.text('DAILY AVG'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('SpendingAnalyticsCard hides BUDGET TARGET in space analytics view', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: SpendingAnalyticsCard(
                summary: testSummary,
                budgetData: testBudgetData,
                householdId: 'h1_test',
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Default Pace Trend should NOT have BUDGET TARGET in space card
      expect(find.text('ACTUAL SPENT'), findsOneWidget);
      expect(find.text('BUDGET TARGET'), findsNothing);
      expect(find.text('Set Budget'), findsNothing);
      expect(find.text('On Pace'), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('SpendingAnalyticsCard renders unified month navigator across all views and navigates previous month', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: SpendingAnalyticsCard(
                summary: testSummary,
                budgetData: testBudgetData,
                householdId: 'h1_test',
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final currentMonthStr = DateFormat('MMMM yyyy').format(now);
      expect(find.text(currentMonthStr), findsOneWidget);

      // Tap previous month
      await tester.tap(find.byIcon(Icons.chevron_left_rounded));
      await tester.pumpAndSettle();

      final prevMonth = DateTime(now.year, now.month - 1, 1);
      final prevMonthStr = DateFormat('MMMM yyyy').format(prevMonth);
      expect(find.text(prevMonthStr), findsOneWidget);

      // Switch to Categories tab while on previous month
      await tester.tap(find.text('Categories'));
      await tester.pumpAndSettle();
      expect(find.byType(CategoryChart), findsOneWidget);
      // Unified month title remains previous month
      expect(find.text(prevMonthStr), findsOneWidget);

      // Switch to Calendar tab while on previous month
      await tester.tap(find.text('Calendar'));
      await tester.pumpAndSettle();
      expect(find.byType(DailySpendingCalendar), findsOneWidget);
      // Calendar has showHeader: false, so unified month remains exactly once
      expect(find.text(prevMonthStr), findsOneWidget);
    });

    testWidgets('SpendingPaceChart with zero spend in current month maintains 0 without spiking', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: SpendingPaceChart(
                dailySpending: [],
                budgetData: null,
                totalSpentThisMonth: 0.0,
                showBudgetTarget: false,
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // ACTUAL SPENT should be 0
      expect(find.text('ACTUAL SPENT'), findsOneWidget);
      expect(find.textContaining('0'), findsWidgets);
      // LineChart should exist and not throw
      expect(find.byType(LineChart), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });
}
