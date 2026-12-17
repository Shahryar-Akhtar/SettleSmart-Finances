import 'package:flutter_test/flutter_test.dart';
import 'package:homehq/features/expense/domain/entities/expense.dart';
import 'package:homehq/features/expense/domain/usecases/get_balances.dart';
import 'package:homehq/features/household/domain/entities/household_member.dart';

void main() {
  group('Settlement Application to Shared Expenses & Balances Tests', () {
    const userA = 'user_A';
    const userB = 'user_B';
    const userC = 'user_C';

    final members = [
      const HouseholdMember(
        uid: userA,
        displayName: 'User A',
        email: 'userA@test.com',
        role: 'admin',
      ),
      const HouseholdMember(
        uid: userB,
        displayName: 'User B',
        email: 'userB@test.com',
        role: 'member',
      ),
      const HouseholdMember(
        uid: userC,
        displayName: 'User C',
        email: 'userC@test.com',
        role: 'member',
      ),
    ];

    test('Initial 5000 PKR expense split 3 ways: User A paid 5000, B & C owe 1666.67', () {
      final expense = Expense(
        id: 'exp_5000',
        householdId: 'h1',
        title: 'Team Dinner',
        amount: 5000.0,
        category: 'Food',
        paidBy: const {userA: 5000.0},
        paidByNames: const {userA: 'User A'},
        splitType: SplitType.equal,
        splits: const {userA: 1666.67, userB: 1666.67, userC: 1666.66},
        isSettled: false,
        date: DateTime.now(),
        createdAt: DateTime.now(),
        updatedAt: DateTime.now(),
      );

      final balances = GetBalances.calculateBalances([expense], members);

      expect(balances.length, equals(2));
      final bOwesA = balances.firstWhere((b) => b.fromUserId == userB && b.toUserId == userA);
      final cOwesA = balances.firstWhere((b) => b.fromUserId == userC && b.toUserId == userA);

      expect(bOwesA.amount, closeTo(1666.67, 0.05));
      expect(cOwesA.amount, closeTo(1666.66, 0.05));
    });

    test('Applying settlement to expense minuses User A payment and increases User B payment', () {
      // 1. Initial state
      final initialExpense = Expense(
        id: 'exp_5000',
        householdId: 'h1',
        title: 'Team Dinner',
        amount: 5000.0,
        category: 'Food',
        paidBy: const {userA: 5000.0},
        paidByNames: const {userA: 'User A'},
        splitType: SplitType.equal,
        splits: const {userA: 1666.67, userB: 1666.67, userC: 1666.66},
        isSettled: false,
        date: DateTime.now(),
        createdAt: DateTime.now(),
        updatedAt: DateTime.now(),
      );

      const settlementAmount = 1666.67;

      // 2. Perform transfer from creditor (A) to debtor (B)
      final creditorPaid = initialExpense.paidBy[userA] ?? 0.0;
      final debtorOwed = initialExpense.splits[userB] ?? 0.0;
      final debtorAlreadyPaid = initialExpense.paidBy[userB] ?? 0.0;
      final debtorUnpaid = (debtorOwed - debtorAlreadyPaid).clamp(0.0, double.infinity);

      final transfer = [settlementAmount, debtorUnpaid, creditorPaid].reduce((a, b) => a < b ? a : b);

      final updatedPaidBy = Map<String, double>.from(initialExpense.paidBy);
      final updatedPaidByNames = Map<String, String>.from(initialExpense.paidByNames ?? {});

      updatedPaidBy[userA] = (creditorPaid - transfer).clamp(0.0, double.infinity);
      updatedPaidBy[userB] = debtorAlreadyPaid + transfer;
      updatedPaidByNames[userB] = 'User B';

      final allPaid = initialExpense.splits.entries.every((e) {
        final p = updatedPaidBy[e.key] ?? 0.0;
        return p >= (e.value - 0.01);
      });

      final updatedExpense = initialExpense.copyWith(
        paidBy: updatedPaidBy,
        paidByNames: updatedPaidByNames,
        isSettled: allPaid,
      );

      // Verify User A has 3333.33 and User B has 1666.67
      expect(updatedExpense.paidBy[userA], closeTo(3333.33, 0.05));
      expect(updatedExpense.paidBy[userB], closeTo(1666.67, 0.05));
      expect(updatedExpense.paidByNames![userB], equals('User B'));
      // User C has not paid yet, so expense is NOT settled yet
      expect(updatedExpense.isSettled, isFalse);

      // 3. Verify Balances with updated expense and completed settlements
      final settlements = [
        {
          'id': 's1',
          'household_id': 'h1',
          'paid_by': userB,
          'paid_to': userA,
          'amount': 1666.67,
          'status': 'completed',
        }
      ];

      final balances = GetBalances.calculateBalances([updatedExpense], members, settlements: settlements);

      // User B owes NOTHING! Only User C owes User A
      expect(balances.any((b) => b.fromUserId == userB), isFalse);
      expect(balances.length, equals(1));
      expect(balances.first.fromUserId, equals(userC));
      expect(balances.first.toUserId, equals(userA));
      expect(balances.first.amount, closeTo(1666.66, 0.05));
    });

    test('When User C also settles, all members paid split share and expense is fully settled', () {
      final twoSettledExpense = Expense(
        id: 'exp_5000',
        householdId: 'h1',
        title: 'Team Dinner',
        amount: 5000.0,
        category: 'Food',
        paidBy: const {userA: 3333.33, userB: 1666.67},
        paidByNames: const {userA: 'User A', userB: 'User B'},
        splitType: SplitType.equal,
        splits: const {userA: 1666.67, userB: 1666.67, userC: 1666.66},
        isSettled: false,
        date: DateTime.now(),
        createdAt: DateTime.now(),
        updatedAt: DateTime.now(),
      );

      const userCSettlement = 1666.66;
      final updatedPaidBy = Map<String, double>.from(twoSettledExpense.paidBy);
      final updatedPaidByNames = Map<String, String>.from(twoSettledExpense.paidByNames ?? {});

      updatedPaidBy[userA] = (updatedPaidBy[userA]! - userCSettlement).clamp(0.0, double.infinity);
      updatedPaidBy[userC] = userCSettlement;
      updatedPaidByNames[userC] = 'User C';

      final allPaid = twoSettledExpense.splits.entries.every((e) {
        final p = updatedPaidBy[e.key] ?? 0.0;
        return p >= (e.value - 0.01);
      });

      final finalExpense = twoSettledExpense.copyWith(
        paidBy: updatedPaidBy,
        paidByNames: updatedPaidByNames,
        isSettled: allPaid,
      );

      expect(finalExpense.isSettled, isTrue);
      expect(finalExpense.paidBy[userA], closeTo(1666.67, 0.05));
      expect(finalExpense.paidBy[userB], closeTo(1666.67, 0.05));
      expect(finalExpense.paidBy[userC], closeTo(1666.66, 0.05));

      final balances = GetBalances.calculateBalances([finalExpense], members);
      expect(balances.isEmpty, isTrue);
    });
  });
}
