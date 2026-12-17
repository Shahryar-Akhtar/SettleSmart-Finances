import 'package:equatable/equatable.dart';
import 'package:fpdart/fpdart.dart';
import 'package:injectable/injectable.dart';
import 'package:homehq/core/error/failures.dart';
import 'package:homehq/core/usecases/usecase.dart';
import 'package:homehq/features/expense/domain/repositories/expense_repository.dart';

@injectable
class DeleteExpense implements UseCase<void, DeleteExpenseParams> {
  final ExpenseRepository repository;

  DeleteExpense(this.repository);

  @override
  Future<Either<Failure, void>> call(DeleteExpenseParams params) {
    return repository.deleteExpense(params.householdId, params.expenseId);
  }
}

class DeleteExpenseParams extends Equatable {
  final String householdId;
  final String expenseId;

  const DeleteExpenseParams({
    required this.householdId,
    required this.expenseId,
  });

  @override
  List<Object?> get props => [householdId, expenseId];
}
