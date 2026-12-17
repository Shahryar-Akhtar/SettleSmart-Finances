import 'package:fpdart/fpdart.dart';
import 'package:injectable/injectable.dart';
import 'package:homehq/core/error/failures.dart';
import 'package:homehq/core/usecases/usecase.dart';
import 'package:homehq/features/expense/domain/entities/expense.dart';
import 'package:homehq/features/expense/domain/repositories/expense_repository.dart';

@injectable
class WatchExpenses implements StreamUseCase<List<Expense>, String> {
  final ExpenseRepository repository;

  WatchExpenses(this.repository);

  @override
  Stream<Either<Failure, List<Expense>>> call(String householdId) {
    return repository.watchExpenses(householdId);
  }
}
