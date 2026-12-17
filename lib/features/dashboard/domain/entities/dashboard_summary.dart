import 'package:equatable/equatable.dart';
import 'package:homehq/features/expense/domain/entities/expense.dart';

class DailySpending extends Equatable {
  final DateTime date;
  final double amount;

  const DailySpending({required this.date, required this.amount});

  @override
  List<Object?> get props => [date, amount];
}

class DashboardSummary extends Equatable {
  final double totalSpentThisMonth;
  final double totalSpentToday;
  final double totalSpentThisWeek;
  final Map<String, double> spendingByCategory;
  final List<DailySpending> dailySpending;
  final List<Expense> recentExpenses;
  final int totalExpensesThisMonth;
  final double averageDailySpending;

  const DashboardSummary({
    required this.totalSpentThisMonth,
    required this.totalSpentToday,
    required this.totalSpentThisWeek,
    required this.spendingByCategory,
    required this.dailySpending,
    required this.recentExpenses,
    required this.totalExpensesThisMonth,
    required this.averageDailySpending,
  });

  @override
  List<Object?> get props => [
        totalSpentThisMonth,
        totalSpentToday,
        totalSpentThisWeek,
        spendingByCategory,
        dailySpending,
        recentExpenses,
        totalExpensesThisMonth,
        averageDailySpending,
      ];
}
