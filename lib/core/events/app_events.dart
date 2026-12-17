import 'dart:async';
import 'package:homehq/features/expense/domain/entities/expense.dart';

class ExpenseDeletedEvent {
  final String householdId;
  final String expenseId;
  final double amount;
  final String category;

  const ExpenseDeletedEvent({
    required this.householdId,
    required this.expenseId,
    required this.amount,
    required this.category,
  });
}

class ExpenseCreatedEvent {
  final String householdId;
  final double amount;
  final String category;
  final Expense? expense;

  const ExpenseCreatedEvent({
    required this.householdId,
    required this.amount,
    required this.category,
    this.expense,
  });
}

class ExpensesSyncedEvent {
  final int count;
  const ExpensesSyncedEvent({this.count = 1});
}

class ConnectivityRestoredEvent {
  const ConnectivityRestoredEvent();
}

class ConnectivityLostEvent {
  const ConnectivityLostEvent();
}

class AvatarUpdatedEvent {
  const AvatarUpdatedEvent();
}

class ChoreSpaceMovedEvent {
  final String oldHouseholdId;
  final String newHouseholdId;
  final String choreId;

  const ChoreSpaceMovedEvent({
    required this.oldHouseholdId,
    required this.newHouseholdId,
    required this.choreId,
  });
}

class MainTabChangedEvent {
  final int index;
  const MainTabChangedEvent({required this.index});
}

class ChoresUpdatedEvent {
  final String householdId;
  const ChoresUpdatedEvent({required this.householdId});
}

class AppEventBus {
  static final StreamController<dynamic> _controller =
      StreamController<dynamic>.broadcast();

  static Stream<T> on<T>() {
    return _controller.stream.where((event) => event is T).cast<T>();
  }

  static void emit(dynamic event) {
    if (!_controller.isClosed) {
      _controller.add(event);
    }
  }
}
