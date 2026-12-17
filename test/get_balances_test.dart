import 'package:flutter_test/flutter_test.dart';
import 'package:homehq/features/expense/domain/entities/expense.dart';
import 'package:homehq/features/expense/domain/usecases/get_balances.dart';
import 'package:homehq/features/household/domain/entities/household_member.dart';

void main() {
  group('GetBalances.calculateBalances unit tests', () {
    test('Calculates balance accurately when user pays for a friend', () {
      final members = <HouseholdMember>[
        const HouseholdMember(
          uid: 'user_1',
          displayName: 'Abdul',
          email: 'abdul@example.com',
          role: 'admin',
        ),
        const HouseholdMember(
          uid: 'user_2',
          displayName: 'Techno Gamer',
          email: 'techno@example.com',
          role: 'member',
        ),
      ];

      final expense = Expense(
        id: 'exp_1',
        householdId: 'h_1',
        title: 'Lunch',
        amount: 20.0,
        category: 'Food',
        paidBy: {'user_1': 20.0},
        paidByNames: {'user_1': 'Abdul', 'user_2': 'Techno Gamer'},
        splitType: SplitType.equal,
        splits: {'user_1': 10.0, 'user_2': 10.0},
        date: DateTime.now(),
        createdAt: DateTime.now(),
        updatedAt: DateTime.now(),
      );

      final balances = GetBalances.calculateBalances([expense], members);

      expect(balances.length, equals(1));
      final balance = balances.first;
      expect(balance.fromUserId, equals('user_2'));
      expect(balance.fromUserName, equals('Techno Gamer'));
      expect(balance.toUserId, equals('user_1'));
      expect(balance.toUserName, equals('Abdul'));
      expect(balance.amount, equals(10.0));
    });

    test('Ignores expenses with splitType == SplitType.none', () {
      final members = <HouseholdMember>[
        const HouseholdMember(
          uid: 'user_1',
          displayName: 'Abdul',
          email: 'abdul@example.com',
          role: 'admin',
        ),
      ];

      final expense = Expense(
        id: 'exp_2',
        householdId: 'h_1',
        title: 'Personal Snack',
        amount: 5.0,
        category: 'Food',
        paidBy: {'user_1': 5.0},
        splitType: SplitType.none,
        splits: const {},
        date: DateTime.now(),
        createdAt: DateTime.now(),
        updatedAt: DateTime.now(),
      );

      final balances = GetBalances.calculateBalances([expense], members);
      expect(balances, isEmpty);
    });

    test('Uses paidByNames when member lookup is not in members list', () {
      final members = <HouseholdMember>[];

      final expense = Expense(
        id: 'exp_3',
        householdId: 'h_1',
        title: 'Movie',
        amount: 30.0,
        category: 'Entertainment',
        paidBy: {'user_1': 30.0},
        paidByNames: {'user_1': 'Abdul', 'user_2': 'Techno Gamer'},
        splitType: SplitType.equal,
        splits: {'user_1': 15.0, 'user_2': 15.0},
        date: DateTime.now(),
        createdAt: DateTime.now(),
        updatedAt: DateTime.now(),
      );

      final balances = GetBalances.calculateBalances([expense], members);

      expect(balances.length, equals(1));
      expect(balances.first.fromUserName, equals('Techno Gamer'));
      expect(balances.first.toUserName, equals('Abdul'));
      expect(balances.first.amount, equals(15.0));
    });
  });
}
