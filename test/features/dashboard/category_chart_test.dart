import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:homehq/core/constants/category_constants.dart';
import 'package:homehq/core/theme/app_colors.dart';
import 'package:homehq/features/dashboard/presentation/widgets/category_chart.dart';

void main() {
  testWidgets('CategoryChart renders and fits standard amount without overflow', (tester) async {
    final spending = {
      'General': 3920.0,
      'Groceries': 3500.0,
      'Utilities': 1500.0,
      'Transport': 650.0,
      'Entertainment': 16.88,
    };

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Center(
            child: CategoryChart(spendingByCategory: spending),
          ),
        ),
      ),
    );

    expect(find.text('Total'), findsOneWidget);
    expect(find.byType(CategoryChart), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('CategoryChart renders large amount and scales down without overflow', (tester) async {
    final spending = {
      'Rent': 50000000.0,
      'Business': 49999999.0,
    };

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Center(
            child: CategoryChart(spendingByCategory: spending),
          ),
        ),
      ),
    );

    expect(find.text('Total'), findsOneWidget);
    expect(find.byType(CategoryChart), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('CategoryChart handles empty map gracefully', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: Center(
            child: CategoryChart(spendingByCategory: {}),
          ),
        ),
      ),
    );

    expect(find.text('No data for categories'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('CategoryChart maintains uniform 372px height matching Pace Trend and Calendar', (tester) async {
    final twoCategories = {
      'Dining': 14555.0,
      'Transport': 1655.0,
    };

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Center(
            child: CategoryChart(spendingByCategory: twoCategories),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final size = tester.getSize(find.byType(CategoryChart));
    expect(size.height, 372.0);
    expect(find.text('Dining'), findsOneWidget);
    expect(find.text('Transport'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('CategoryChart binds pie slices and breakdown icons to unified AppColors', (tester) async {
    final spending = {
      'Entertainment': 4000.0,
      'Dining': 3000.0,
      'Groceries': 2000.0,
    };

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Center(
            child: CategoryChart(spendingByCategory: spending),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final pieChartFinder = find.byType(PieChart);
    expect(pieChartFinder, findsOneWidget);

    final pieChart = tester.widget<PieChart>(pieChartFinder);
    final sections = pieChart.data.sections;
    expect(sections.length, 3);

    // Sorted descending by value: Entertainment (4000), Dining (3000), Groceries (2000)
    expect(sections[0].color, AppColors.categoryEntertainment);
    expect(sections[1].color, AppColors.categoryDining);
    expect(sections[2].color, AppColors.categoryGroceries);

    // Verify icons match AppColors
    expect(find.byIcon(Icons.movie_rounded), findsOneWidget);
    expect(find.byIcon(Icons.restaurant_rounded), findsOneWidget);
    expect(find.byIcon(Icons.shopping_cart_rounded), findsOneWidget);
  });

  test('ExpenseCategory enum delegates directly to AppColors', () {
    expect(ExpenseCategory.entertainment.color, AppColors.categoryEntertainment);
    expect(ExpenseCategory.entertainment.icon, Icons.movie_rounded);

    expect(ExpenseCategory.groceries.color, AppColors.categoryGroceries);
    expect(ExpenseCategory.groceries.icon, Icons.shopping_cart_rounded);

    expect(ExpenseCategory.dining.color, AppColors.categoryDining);
    expect(ExpenseCategory.dining.icon, Icons.restaurant_rounded);

    expect(ExpenseCategory.utilities.color, AppColors.categoryUtilities);
    expect(ExpenseCategory.utilities.icon, Icons.bolt_rounded);

    expect(ExpenseCategory.rent.color, AppColors.categoryRent);
    expect(ExpenseCategory.rent.icon, Icons.home_rounded);

    expect(ExpenseCategory.transport.color, AppColors.categoryTransportation);
    expect(ExpenseCategory.transport.icon, Icons.directions_car_rounded);

    expect(ExpenseCategory.shopping.color, AppColors.categoryShopping);
    expect(ExpenseCategory.shopping.icon, Icons.shopping_bag_rounded);

    expect(ExpenseCategory.tax.color, AppColors.categoryTax);
    expect(ExpenseCategory.tax.icon, Icons.receipt_long_rounded);

    expect(ExpenseCategory.health.color, AppColors.categoryHealthcare);
    expect(ExpenseCategory.health.icon, Icons.favorite_rounded);
  });
}
