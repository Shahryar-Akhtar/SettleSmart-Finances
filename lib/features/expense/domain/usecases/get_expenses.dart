import 'package:equatable/equatable.dart';
import 'package:fpdart/fpdart.dart';
import 'package:injectable/injectable.dart';
import 'package:homehq/core/error/failures.dart';
import 'package:homehq/core/usecases/usecase.dart';
import 'package:homehq/features/expense/domain/entities/expense.dart';
import 'package:homehq/features/expense/domain/repositories/expense_repository.dart';

@injectable
class GetExpenses implements UseCase<List<Expense>, GetExpensesParams> {
  final ExpenseRepository repository;

  GetExpenses(this.repository);

  @override
  Future<Either<Failure, List<Expense>>> call(GetExpensesParams params) {
    return repository.getExpenses(
      params.householdId,
      category: params.category,
      startDate: params.startDate,
      endDate: params.endDate,
    );
  }
}

class GetExpensesParams extends Equatable {
  final String householdId;
  final String? category;
  final DateTime? startDate;
  final DateTime? endDate;

  const GetExpensesParams({
    required this.householdId,
    this.category,
    this.startDate,
    this.endDate,
  });

  @override
  List<Object?> get props => [householdId, category, startDate, endDate];
}
