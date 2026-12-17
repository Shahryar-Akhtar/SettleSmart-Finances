import 'package:fpdart/fpdart.dart';
import 'package:homehq/core/error/failures.dart';
import 'package:homehq/features/expense/domain/entities/expense.dart';

abstract class ExpenseRepository {
  Future<Either<Failure, List<Expense>>> getExpenses(
    String householdId, {
    String? category,
    DateTime? startDate,
    DateTime? endDate,
  });

  Future<List<Expense>> getCachedExpenses(String householdId);

  Stream<Either<Failure, List<Expense>>> watchExpenses(String householdId);

  Future<Either<Failure, Expense>> getExpenseById(
    String householdId,
    String expenseId,
  );

  Future<Either<Failure, void>> createExpense(Expense expense);

  Future<Either<Failure, void>> updateExpense(Expense expense);

  Future<Either<Failure, void>> deleteExpense(
    String householdId,
    String expenseId,
  );
}
