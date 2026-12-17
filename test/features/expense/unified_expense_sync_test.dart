import 'package:flutter_test/flutter_test.dart';
import 'package:homehq/features/expense/domain/entities/expense.dart';
import 'package:homehq/features/expense/domain/usecases/get_balances.dart';
import 'package:homehq/features/household/domain/entities/household_member.dart';
import 'package:homehq/features/expense/data/models/expense_model.dart';
import 'package:homehq/features/expense/domain/utils/expense_cache_manager.dart';

void main() {
  group('Unified Expense & Shared Balance Sync Tests', () {
    test('Expense of \$360 paid by U1 and split equally among U1, U2, U3 correctly produces debts', () {
      final now = DateTime.now();
      final expense = Expense(
        id: 'exp-1',
        title: 'Dinner with 3 friends',
        amount: 360.0,
        paidBy: {'user-1': 360.0},
        paidByNames: {'user-1': 'Me', 'user-2': 'Alice', 'user-3': 'Bob'},
        splits: {
          'user-1': 120.0,
          'user-2': 120.0,
          'user-3': 120.0,
        },
        splitType: SplitType.equal,
        category: 'Food',
        date: now,
        createdAt: now,
        updatedAt: now,
        householdId: 'space-shared-1',
      );

      final members = [
        HouseholdMember(uid: 'user-1', displayName: 'Me', email: 'me@test.com', role: 'admin', joinedAt: now),
        HouseholdMember(uid: 'user-2', displayName: 'Alice', email: 'alice@test.com', role: 'member', joinedAt: now),
        HouseholdMember(uid: 'user-3', displayName: 'Bob', email: 'bob@test.com', role: 'member', joinedAt: now),
      ];

      final balances = GetBalances.calculateBalances([expense], members);

      expect(balances.length, equals(2));
      final aliceBalance = balances.firstWhere((b) => b.fromUserId == 'user-2');
      expect(aliceBalance.toUserId, equals('user-1'));
      expect(aliceBalance.amount, equals(120.0));

      final bobBalance = balances.firstWhere((b) => b.fromUserId == 'user-3');
      expect(bobBalance.toUserId, equals('user-1'));
      expect(bobBalance.amount, equals(120.0));
    });

    test('Recent space creation with member joinedAt within 24h does NOT drop debt', () {
      final now = DateTime.now();
      // Expense created 2 hours ago, members joined 1 hour ago
      final expenseTime = now.subtract(const Duration(hours: 2));
      final memberJoinTime = now.subtract(const Duration(hours: 1));

      final expense = Expense(
        id: 'exp-2',
        title: 'Groceries',
        amount: 300.0,
        paidBy: {'user-1': 300.0},
        paidByNames: {'user-1': 'Me', 'user-2': 'Alice'},
        splits: {
          'user-1': 150.0,
          'user-2': 150.0,
        },
        splitType: SplitType.equal,
        category: 'Groceries',
        date: expenseTime,
        createdAt: expenseTime,
        updatedAt: expenseTime,
        householdId: 'space-shared-2',
      );

      final members = [
        HouseholdMember(uid: 'user-1', displayName: 'Me', email: 'me@test.com', role: 'admin', joinedAt: memberJoinTime),
        HouseholdMember(uid: 'user-2', displayName: 'Alice', email: 'alice@test.com', role: 'member', joinedAt: memberJoinTime),
      ];

      final balances = GetBalances.calculateBalances([expense], members);

      expect(balances.length, equals(1));
      expect(balances.first.fromUserId, equals('user-2'));
      expect(balances.first.toUserId, equals('user-1'));
      expect(balances.first.amount, equals(150.0));
    });

    test('ExpenseCacheManager saves and retrieves household expenses synchronously in 0ms', () {
      final now = DateTime.now();
      final model = ExpenseModel(
        id: 'exp-cache-1',
        title: 'Lunch',
        amount: 60.0,
        paidBy: {'user-1': 60.0},
        paidByNames: {'user-1': 'Me'},
        splits: {'user-1': 30.0, 'user-2': 30.0},
        splitType: SplitType.equal,
        category: 'Food',
        date: now,
        createdAt: now,
        updatedAt: now,
        householdId: 'test-cache-hh',
      );

      ExpenseCacheManager.saveExpenses([model]);

      final cached = ExpenseCacheManager.getHouseholdExpenses('test-cache-hh');
      expect(cached.any((e) => e.id == 'exp-cache-1'), isTrue);
      expect(cached.firstWhere((e) => e.id == 'exp-cache-1').amount, equals(60.0));
    });

    test('Deleting all expenses results in 0 balances (All settled up) without ghost balance', () {
      const members = [
        HouseholdMember(uid: 'user-1', displayName: 'Me', email: 'me@test.com', role: 'admin'),
        HouseholdMember(uid: 'user-2', displayName: 'Liam', email: 'liam@test.com', role: 'member'),
      ];

      // When all expenses are deleted, expenses list is empty
      final balances = GetBalances.calculateBalances([], members);
      expect(balances, isEmpty);
    });
  });
}
