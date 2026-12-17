import 'package:flutter_test/flutter_test.dart';
import 'package:homehq/features/expense/data/models/expense_model.dart';
import 'package:homehq/features/expense/domain/entities/expense.dart';

void main() {
  group('Unsettled Debt Exclusion Tests', () {
    const userId = 'user_123';
    const friendId = 'friend_456';

    test('When someone else paid and expense is unsettled, user contribution is 0.0', () {
      final expense = ExpenseModel(
        id: 'exp_1',
        householdId: 'hh_trip',
        title: 'Food',
        amount: 4000.0,
        category: 'Dining',
        paidBy: {friendId: 4000.0},
        paidByNames: {friendId: 'Friend'},
        date: DateTime.now(),
        createdAt: DateTime.now(),
        updatedAt: DateTime.now(),
        splitType: SplitType.equal,
        splits: {friendId: 2666.67, userId: 1333.33},
        isSettled: false,
      );

      double personalAmount = 0.0;
      if (expense.isSettled) {
        personalAmount = expense.splits[userId] ??
            ((expense.paidBy[userId] as num?)?.toDouble() ?? 0.0);
      } else if (expense.paidBy.containsKey(userId)) {
        personalAmount = (expense.paidBy[userId] as num?)?.toDouble() ?? 0.0;
      } else if (expense.paidBy.isEmpty && expense.splits.containsKey(userId)) {
        personalAmount = expense.splits[userId]!;
      }

      expect(personalAmount, 0.0,
          reason: 'User has not paid yet; unsettled debt must not count as out-of-pocket spending');
    });

    test('When user paid upfront and expense is unsettled, user contribution is what they paid', () {
      final expense = ExpenseModel(
        id: 'exp_2',
        householdId: 'hh_trip',
        title: 'Hotel',
        amount: 6000.0,
        category: 'Travel',
        paidBy: {userId: 6000.0},
        paidByNames: {userId: 'You'},
        date: DateTime.now(),
        createdAt: DateTime.now(),
        updatedAt: DateTime.now(),
        splitType: SplitType.equal,
        splits: {userId: 3000.0, friendId: 3000.0},
        isSettled: false,
      );

      double personalAmount = 0.0;
      if (expense.isSettled) {
        personalAmount = expense.splits[userId] ??
            ((expense.paidBy[userId] as num?)?.toDouble() ?? 0.0);
      } else if (expense.paidBy.containsKey(userId)) {
        personalAmount = (expense.paidBy[userId] as num?)?.toDouble() ?? 0.0;
      } else if (expense.paidBy.isEmpty && expense.splits.containsKey(userId)) {
        personalAmount = expense.splits[userId]!;
      }

      expect(personalAmount, 6000.0,
          reason: 'User paid upfront out-of-pocket; before settlement full paid amount is tracked');
    });

    test('When expense is settled, user contribution is their split share', () {
      final expense = ExpenseModel(
        id: 'exp_3',
        householdId: 'hh_trip',
        title: 'Food',
        amount: 4000.0,
        category: 'Dining',
        paidBy: {friendId: 4000.0},
        paidByNames: {friendId: 'Friend'},
        date: DateTime.now(),
        createdAt: DateTime.now(),
        updatedAt: DateTime.now(),
        splitType: SplitType.equal,
        splits: {friendId: 2666.67, userId: 1333.33},
        isSettled: true,
      );

      double personalAmount = 0.0;
      if (expense.isSettled) {
        personalAmount = expense.splits[userId] ??
            ((expense.paidBy[userId] as num?)?.toDouble() ?? 0.0);
      } else if (expense.paidBy.containsKey(userId)) {
        personalAmount = (expense.paidBy[userId] as num?)?.toDouble() ?? 0.0;
      } else if (expense.paidBy.isEmpty && expense.splits.containsKey(userId)) {
        personalAmount = expense.splits[userId]!;
      }

      expect(personalAmount, 1333.33,
          reason: 'Once settled, the debt has been paid back so user split share counts as spending');
    });

    test('Settlement records are excluded completely from expenses', () {
      final settlement = ExpenseModel(
        id: 'exp_set',
        householdId: 'hh_trip',
        title: 'Payment Settlement',
        amount: 1333.33,
        category: 'Settlement',
        paidBy: {userId: 1333.33},
        date: DateTime.now(),
        createdAt: DateTime.now(),
        updatedAt: DateTime.now(),
      );

      final isSettlement = settlement.category.trim().toLowerCase() == 'settlement' ||
          settlement.title.trim().toLowerCase() == 'payment';

      expect(isSettlement, isTrue);
    });
  });
}
