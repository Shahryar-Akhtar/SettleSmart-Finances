import 'dart:async';
import 'package:flutter_test/flutter_test.dart';
import 'package:homehq/core/events/app_events.dart';
import 'package:homehq/features/expense/data/models/expense_model.dart';

void main() {
  group('Friends Tab Switch & Balance Update Tests', () {
    test('MainTabChangedEvent emits and delivers index 3 instantly', () async {
      final completer = Completer<int>();
      final sub = AppEventBus.on<MainTabChangedEvent>().listen((event) {
        completer.complete(event.index);
      });

      AppEventBus.emit(const MainTabChangedEvent(index: 3));

      final receivedIndex = await completer.future.timeout(const Duration(seconds: 1));
      expect(receivedIndex, equals(3));
      await sub.cancel();
    });

    test('ExpensesSyncedEvent and ExpenseCreatedEvent fire on event bus', () async {
      bool createdFired = false;
      bool syncedFired = false;

      final sub1 = AppEventBus.on<ExpenseCreatedEvent>().listen((_) {
        createdFired = true;
      });
      final sub2 = AppEventBus.on<ExpensesSyncedEvent>().listen((_) {
        syncedFired = true;
      });

      AppEventBus.emit(const ExpenseCreatedEvent(
        householdId: 'house_1',
        amount: 500.0,
        category: 'Food',
      ));
      AppEventBus.emit(const ExpensesSyncedEvent());

      await Future<void>.delayed(const Duration(milliseconds: 10));
      expect(createdFired, isTrue);
      expect(syncedFired, isTrue);

      await sub1.cancel();
      await sub2.cancel();
    });

    test('ExpenseModel preserves single payer and does not corrupt into multiple payers', () {
      final expenseJson = {
        'id': 'exp_1',
        'title': 'Dinner',
        'amount': 500.0,
        'paid_by': {'user_123': 500.0},
        'splits': {'user_123': 166.67, 'friend_456': 166.67, 'friend_789': 166.66},
        'household_id': 'house_1',
        'category': 'Food',
        'date': DateTime.now().toIso8601String(),
        'created_at': DateTime.now().toIso8601String(),
        'is_settled': false,
      };

      final expense = ExpenseModel.fromJson(expenseJson);
      expect(expense.paidBy.length, equals(1));
      expect(expense.paidBy['user_123'], equals(500.0));
      expect(expense.splits.length, equals(3));
      expect(expense.isSettled, isFalse);
    });
  });
}
