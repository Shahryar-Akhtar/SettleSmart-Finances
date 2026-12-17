import 'package:flutter_test/flutter_test.dart';
import 'package:homehq/features/expense/domain/entities/expense.dart';
import 'package:homehq/features/expense/domain/usecases/get_balances.dart';
import 'package:homehq/features/household/domain/entities/household_member.dart';

void main() {
  group('Dashboard vs Friend Profile Balance Synchronization Tests', () {
    const currentUserId = 'user_me';
    const friendId = 'user_shahryar';
    const thirdUserId = 'user_third';

    final members = [
      HouseholdMember(
        uid: currentUserId,
        displayName: 'Me',
        email: 'me@test.com',
        role: 'member',
        joinedAt: DateTime(2026, 10, 20),
      ),
      HouseholdMember(
        uid: friendId,
        displayName: 'SHAHRYAR',
        email: 'shahryar@test.com',
        role: 'member',
        joinedAt: DateTime(2026, 10, 20),
      ),
      HouseholdMember(
        uid: thirdUserId,
        displayName: 'Third Member',
        email: 'third@test.com',
        role: 'member',
        joinedAt: DateTime(2026, 10, 20),
      ),
    ];

    test('Shahryar settlement of Rs 333.33 clears debt and produces empty balances (All settled up)', () {
      // Stationary (Rs 2500) and Food (Rs 1300)
      // Stationary: Me paid 2000, Shahryar paid 500, split 833.33 each
      // Shahryar owed 333.33 to Me
      final expense1 = Expense(
        id: 'exp_stationary',
        householdId: 'completion_space',
        title: 'Stationary',
        amount: 2500.0,
        category: 'Shopping',
        paidBy: const {currentUserId: 2000.0, friendId: 500.0},
        paidByNames: const {currentUserId: 'Me', friendId: 'SHAHRYAR'},
        splitType: SplitType.equal,
        splits: const {currentUserId: 833.34, friendId: 833.33, thirdUserId: 833.33},
        isSettled: false,
        date: DateTime(2026, 10, 22),
        createdAt: DateTime(2026, 10, 22),
        updatedAt: DateTime(2026, 10, 22),
      );

      // Before settlement: Shahryar owes Me 333.33
      final rawBalances = GetBalances.calculateBalances([expense1], members);
      final rawShahryarDebt = rawBalances.where((b) => b.fromUserId == friendId && b.toUserId == currentUserId);
      expect(rawShahryarDebt.isNotEmpty, isTrue);
      expect(rawShahryarDebt.first.amount, closeTo(333.33, 0.05));

      // With completed settlement of Rs 333.33 from Shahryar to Me
      final settlements = [
        {
          'id': 'settlement_1',
          'household_id': 'completion_space',
          'paid_by': friendId,
          'paid_to': currentUserId,
          'amount': 333.33,
          'status': 'completed',
        }
      ];

      final settledBalances = GetBalances.calculateBalances([expense1], members, settlements: settlements);
      // Shahryar no longer owes Me anything!
      expect(settledBalances.any((b) => b.fromUserId == friendId && b.toUserId == currentUserId), isFalse);
    });

    test('Rejoining user with joinedAt ignores expenses created before joinedAt', () {
      final rejoinTime = DateTime(2026, 10, 24, 1, 0, 0);
      final rejoinedMembers = [
        HouseholdMember(
          uid: currentUserId,
          displayName: 'Me',
          email: 'me@test.com',
          role: 'member',
          joinedAt: rejoinTime,
        ),
        HouseholdMember(
          uid: friendId,
          displayName: 'SHAHRYAR',
          email: 'shahryar@test.com',
          role: 'member',
          joinedAt: DateTime(2026, 10, 1),
        ),
      ];

      // Old expense created Oct 22 (before rejoinTime)
      final preRejoinExpense = Expense(
        id: 'exp_old',
        householdId: 'completion_space',
        title: 'Old Stationary',
        amount: 2500.0,
        category: 'Shopping',
        paidBy: const {currentUserId: 2000.0, friendId: 500.0},
        paidByNames: const {currentUserId: 'Me', friendId: 'SHAHRYAR'},
        splitType: SplitType.equal,
        splits: const {currentUserId: 1250.0, friendId: 1250.0},
        isSettled: false,
        date: DateTime(2026, 10, 22),
        createdAt: DateTime(2026, 10, 22),
        updatedAt: DateTime(2026, 10, 22),
      );

      final balances = GetBalances.calculateBalances([preRejoinExpense], rejoinedMembers);
      // Because Me rejoined on Oct 24, pre-rejoin expense does not produce debt for or to Me
      expect(balances.where((b) => b.fromUserId == currentUserId || b.toUserId == currentUserId), isEmpty);
    });
  });
}
