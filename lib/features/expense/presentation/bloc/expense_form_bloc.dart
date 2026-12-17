import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:injectable/injectable.dart';
import 'package:homehq/features/expense/domain/entities/expense.dart';
import 'package:homehq/features/expense/domain/usecases/create_expense.dart';
import 'package:homehq/core/events/app_events.dart';
import 'package:homehq/features/expense/domain/usecases/update_expense.dart';

// Events
sealed class ExpenseFormEvent extends Equatable {
  const ExpenseFormEvent();

  @override
  List<Object?> get props => [];
}

class SubmitExpense extends ExpenseFormEvent {
  final Expense expense;

  const SubmitExpense(this.expense);

  @override
  List<Object?> get props => [expense];
}

class UpdateExpenseSubmitted extends ExpenseFormEvent {
  final Expense expense;

  const UpdateExpenseSubmitted(this.expense);

  @override
  List<Object?> get props => [expense];
}

// States
sealed class ExpenseFormState extends Equatable {
  const ExpenseFormState();

  @override
  List<Object?> get props => [];
}

class ExpenseFormInitial extends ExpenseFormState {}

class ExpenseFormSubmitting extends ExpenseFormState {}

class ExpenseFormSuccess extends ExpenseFormState {
  final String message;

  const ExpenseFormSuccess(this.message);

  @override
  List<Object?> get props => [message];
}

class ExpenseFormError extends ExpenseFormState {
  final String message;

  const ExpenseFormError(this.message);

  @override
  List<Object?> get props => [message];
}

// Bloc
@injectable
class ExpenseFormBloc extends Bloc<ExpenseFormEvent, ExpenseFormState> {
  final CreateExpense _createExpense;
  final UpdateExpense _updateExpense;

  ExpenseFormBloc(
    this._createExpense,
    this._updateExpense,
  ) : super(ExpenseFormInitial()) {
    on<SubmitExpense>(_onSubmitExpense);
    on<UpdateExpenseSubmitted>(_onUpdateExpenseSubmitted);
  }

  Future<void> _onSubmitExpense(
    SubmitExpense event,
    Emitter<ExpenseFormState> emit,
  ) async {
    if (event.expense.amount <= 0) {
      emit(const ExpenseFormError('Expense amount must be greater than 0.'));
      return;
    }
    emit(ExpenseFormSubmitting());
    final result = await _createExpense(event.expense);
    result.fold(
      (failure) => emit(ExpenseFormError(failure.message)),
      (_) {
        AppEventBus.emit(ExpenseCreatedEvent(
          householdId: event.expense.householdId,
          amount: event.expense.amount,
          category: event.expense.category,
          expense: event.expense,
        ));
        emit(const ExpenseFormSuccess('Expense created successfully'));
      },
    );
  }

  Future<void> _onUpdateExpenseSubmitted(
    UpdateExpenseSubmitted event,
    Emitter<ExpenseFormState> emit,
  ) async {
    if (event.expense.amount <= 0) {
      emit(const ExpenseFormError('Expense amount must be greater than 0.'));
      return;
    }
    emit(ExpenseFormSubmitting());
    final result = await _updateExpense(event.expense);
    result.fold(
      (failure) => emit(ExpenseFormError(failure.message)),
      (_) {
        AppEventBus.emit(ExpenseCreatedEvent(
          householdId: event.expense.householdId,
          amount: event.expense.amount,
          category: event.expense.category,
          expense: event.expense,
        ));
        emit(const ExpenseFormSuccess('Expense updated successfully'));
      },
    );
  }
}
