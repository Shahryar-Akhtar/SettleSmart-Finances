import 'package:fpdart/fpdart.dart';
import 'package:injectable/injectable.dart';
import 'package:homehq/core/error/failures.dart';
import 'package:homehq/core/usecases/usecase.dart';
import 'package:homehq/features/expense/domain/entities/expense.dart';
import 'package:homehq/features/expense/domain/repositories/expense_repository.dart';

@injectable
class UpdateExpense implements UseCase<void, Expense> {
  final ExpenseRepository repository;

  UpdateExpense(this.repository);

  @override
  Future<Either<Failure, void>> call(Expense expense) async {
    // Validation rules (same as create)
    if (expense.amount < 0) {
      return const Left(ValidationFailure(message: 'Amount cannot be negative'));
    }
    if (expense.title.trim().isEmpty) {
      return const Left(ValidationFailure(message: 'Title cannot be empty'));
    }
    if (expense.category.trim().isEmpty) {
      return const Left(ValidationFailure(message: 'Category cannot be empty'));
    }

    if (expense.splitType == SplitType.exact) {
      final sum = expense.splits.values.fold(0.0, (a, b) => a + b);
      if ((sum - expense.amount).abs() > 0.01) {
        return const Left(ValidationFailure(message: 'Exact splits must sum to the total amount'));
      }
    } else if (expense.splitType == SplitType.percentage) {
      final sum = expense.splits.values.fold(0.0, (a, b) => a + b);
      if ((sum - 100.0).abs() > 0.01) {
        return const Left(ValidationFailure(message: 'Percentage splits must sum to 100'));
      }
    }

    return repository.updateExpense(expense);
  }
}
