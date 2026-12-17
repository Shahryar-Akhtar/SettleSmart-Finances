import 'package:flutter_test/flutter_test.dart';
import 'package:homehq/features/expense/domain/entities/expense.dart';
import 'package:homehq/features/expense/domain/usecases/get_balances.dart';
import 'package:homehq/features/household/domain/entities/household_member.dart';

void main() {
  group('Settlement No-Record Architecture Tests', () {
    final members = [
      const HouseholdMember(
        uid: 'u1',
        displayName: 'User One',
        email: 'u1@test.com',
        role: 'admin',
      ),
      const HouseholdMember(
        uid: 'u2',
        displayName: 'Friend Two',
        email: 'u2@test.com',
        role: 'member',
      ),
    ];

    test('Unsettled expense generates debt between members', () {
      final expenses = [
        Expense(
          id: 'e1',
          householdId: 'h1',
          title: 'Grocery',
          amount: 1000.0,
          category: 'Groceries',
          paidBy: const {'u1': 1000.0},
          splits: const {'u1': 500.0, 'u2': 500.0},
          splitType: SplitType.equal,
          isSettled: false,
          date: DateTime.now(),
          createdAt: DateTime.now(),
          updatedAt: DateTime.now(),
        ),
      ];

      final balances = GetBalances.calculateBalances(expenses, members);
      expect(balances.length, equals(1));
      expect(balances.first.fromUserId, equals('u2'));
      expect(balances.first.toUserId, equals('u1'));
      expect(balances.first.amount, equals(500.0));
    });

    test('Settled expense (isSettled: true) does NOT generate debt/balance (All settled up)', () {
      final expenses = [
        Expense(
          id: 'e1',
          householdId: 'h1',
          title: 'Grocery',
          amount: 1000.0,
          category: 'Groceries',
          paidBy: const {'u1': 1000.0},
          splits: const {'u1': 500.0, 'u2': 500.0},
          splitType: SplitType.equal,
          isSettled: true, // Marked as settled!
          date: DateTime.now(),
          createdAt: DateTime.now(),
          updatedAt: DateTime.now(),
        ),
      ];

      final balances = GetBalances.calculateBalances(expenses, members);
      expect(balances, isEmpty);
    });

    test('Legacy Payment or Settlement expenses are ignored and never generate balance', () {
      final expenses = [
        Expense(
          id: 's1',
          householdId: 'h1',
          title: 'Payment',
          amount: 500.0,
          category: 'Settlement',
          paidBy: const {'u2': 500.0},
          splits: const {'u1': 500.0},
          splitType: SplitType.exact,
          isSettled: false,
          date: DateTime.now(),
          createdAt: DateTime.now(),
          updatedAt: DateTime.now(),
        ),
      ];

      final balances = GetBalances.calculateBalances(expenses, members);
      expect(balances, isEmpty);
    });

    test('When Friend A settles with User, Friend B debt is completely preserved', () {
      final threeMembers = [
        const HouseholdMember(uid: 'u1', displayName: 'User One', email: 'u1@test.com', role: 'admin'),
        const HouseholdMember(uid: 'u2', displayName: 'Friend Two (A)', email: 'u2@test.com', role: 'member'),
        const HouseholdMember(uid: 'u3', displayName: 'Friend Three (B)', email: 'u3@test.com', role: 'member'),
      ];

      final expenses = [
        Expense(
          id: 'e1',
          householdId: 'h1',
          title: 'Group Dinner',
          amount: 3000.0,
          category: 'Food',
          paidBy: const {'u1': 3000.0},
          splits: const {'u1': 1000.0, 'u2': 1000.0, 'u3': 1000.0},
          splitType: SplitType.equal,
          isSettled: false,
          date: DateTime.now(),
          createdAt: DateTime.now(),
          updatedAt: DateTime.now(),
        ),
      ];

      // Before settlement: both u2 and u3 owe u1 1000 each
      final initialBalances = GetBalances.calculateBalances(expenses, threeMembers);
      expect(initialBalances.length, equals(2));
      expect(initialBalances.any((b) => b.fromUserId == 'u2' && b.amount == 1000.0), isTrue);
      expect(initialBalances.any((b) => b.fromUserId == 'u3' && b.amount == 1000.0), isTrue);

      // Friend A (u2) pays User (u1) 1000 PKR
      final completedSettlements = [
        {
          'id': 's1',
          'household_id': 'h1',
          'paid_by': 'u2',
          'paid_to': 'u1',
          'amount': 1000.0,
          'status': 'completed',
        },
      ];

      final updatedBalances = GetBalances.calculateBalances(
        expenses,
        threeMembers,
        settlements: completedSettlements,
      );

      // Friend A (u2) is now settled up!
      // Friend B (u3) MUST STILL OWE 1000.0!
      expect(updatedBalances.length, equals(1));
      expect(updatedBalances.first.fromUserId, equals('u3'));
      expect(updatedBalances.first.toUserId, equals('u1'));
      expect(updatedBalances.first.amount, equals(1000.0));
    });
  });
}
