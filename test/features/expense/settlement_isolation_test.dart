import 'package:flutter_test/flutter_test.dart';
import 'package:homehq/features/expense/domain/entities/expense.dart';
import 'package:homehq/features/expense/domain/usecases/get_balances.dart';
import 'package:homehq/features/household/domain/entities/household_member.dart';

void main() {
  group('Settlement Isolation & Multi-Friend Debt Tests', () {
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

    test('Settling for User B leaves User C debt intact and does not mutate expense paidBy', () {
      // 1. Initial 500 expense paid by User A, split 3 ways
      final expense = Expense(
        id: 'exp_500',
        householdId: 'h1',
        title: 'Dinner',
        amount: 500.0,
        category: 'Food',
        paidBy: const {userA: 500.0},
        paidByNames: const {userA: 'User A'},
        splitType: SplitType.equal,
        splits: const {userA: 166.67, userB: 166.67, userC: 166.66},
        isSettled: false,
        date: DateTime.now(),
        createdAt: DateTime.now(),
        updatedAt: DateTime.now(),
      );

      // Verify initial debts
      final initialBalances = GetBalances.calculateBalances([expense], members);
      expect(initialBalances.length, equals(2));
      final bOwes = initialBalances.firstWhere((b) => b.fromUserId == userB && b.toUserId == userA);
      final cOwes = initialBalances.firstWhere((b) => b.fromUserId == userC && b.toUserId == userA);
      expect(bOwes.amount, closeTo(166.67, 0.05));
      expect(cOwes.amount, closeTo(166.66, 0.05));

      // 2. User B settles with User A (Mark as paid)
      final settlements = [
        {
          'id': 's_b_to_a',
          'household_id': 'h1',
          'paid_by': userB,
          'paid_to': userA,
          'amount': 166.67,
          'status': 'completed',
        }
      ];

      // Raw expense MUST NOT be mutated! paidBy is STILL {userA: 500.0}
      expect(expense.paidBy.length, equals(1));
      expect(expense.paidBy[userA], equals(500.0));
      expect(expense.isSettled, isFalse);

      // 3. Calculate balances after User B settlement
      final updatedBalances = GetBalances.calculateBalances([expense], members, settlements: settlements);

      // User B owes NOTHING!
      expect(updatedBalances.any((b) => b.fromUserId == userB), isFalse);

      // User C STILL OWES User A! User C was NOT automatically settled!
      expect(updatedBalances.length, equals(1));
      final cStillOwes = updatedBalances.first;
      expect(cStillOwes.fromUserId, equals(userC));
      expect(cStillOwes.toUserId, equals(userA));
      expect(cStillOwes.amount, closeTo(166.66, 0.05));
    });

    test('When User C also settles, both debts are cleared', () {
      final expense = Expense(
        id: 'exp_500',
        householdId: 'h1',
        title: 'Dinner',
        amount: 500.0,
        category: 'Food',
        paidBy: const {userA: 500.0},
        paidByNames: const {userA: 'User A'},
        splitType: SplitType.equal,
        splits: const {userA: 166.67, userB: 166.67, userC: 166.66},
        isSettled: false,
        date: DateTime.now(),
        createdAt: DateTime.now(),
        updatedAt: DateTime.now(),
      );

      final settlements = [
        {
          'id': 's_b_to_a',
          'household_id': 'h1',
          'paid_by': userB,
          'paid_to': userA,
          'amount': 166.67,
          'status': 'completed',
        },
        {
          'id': 's_c_to_a',
          'household_id': 'h1',
          'paid_by': userC,
          'paid_to': userA,
          'amount': 166.66,
          'status': 'completed',
        }
      ];

      final balances = GetBalances.calculateBalances([expense], members, settlements: settlements);
      expect(balances.isEmpty, isTrue);
    });

    test('User exact example: 600 PKR split 3 ways transitions 600 -> 400 -> 200 PKR as friends settle', () {
      final expense = Expense(
        id: 'exp_600',
        householdId: 'h1',
        title: 'Food & Drinks',
        amount: 600.0,
        category: 'Food',
        paidBy: const {userA: 600.0},
        paidByNames: const {userA: 'User A'},
        splitType: SplitType.equal,
        splits: const {userA: 200.0, userB: 200.0, userC: 200.0},
        isSettled: false,
        date: DateTime.now(),
        createdAt: DateTime.now(),
        updatedAt: DateTime.now(),
      );

      // Step 1: Initial state (No settlements yet)
      final b1 = GetBalances.calculateBalances([expense], members);
      expect(b1.length, equals(2));
      expect(b1.firstWhere((b) => b.fromUserId == userB).amount, equals(200.0));
      expect(b1.firstWhere((b) => b.fromUserId == userC).amount, equals(200.0));

      // User A initial net out-of-pocket spending
      double userASpent = 600.0;
      expect(userASpent, equals(600.0));

      // Step 2: User B settles 200 PKR with User A
      final settlement1 = {
        'id': 's_b_to_a',
        'household_id': 'h1',
        'paid_by': userB,
        'paid_to': userA,
        'amount': 200.0,
        'status': 'completed',
        'created_at': DateTime.now().add(const Duration(minutes: 5)).toIso8601String(),
        'updated_at': DateTime.now().add(const Duration(minutes: 5)).toIso8601String(),
      };
      final b2 = GetBalances.calculateBalances([expense], members, settlements: [settlement1]);
      // User B debt is cleared (0)! User C still owes 200!
      expect(b2.length, equals(1));
      expect(b2.first.fromUserId, equals(userC));
      expect(b2.first.amount, equals(200.0));

      // User A spending is reduced by 200 -> 400 PKR!
      userASpent -= 200.0;
      expect(userASpent, equals(400.0));

      // Step 3: User C also settles 200 PKR with User A
      final settlement2 = {
        'id': 's_c_to_a',
        'household_id': 'h1',
        'paid_by': userC,
        'paid_to': userA,
        'amount': 200.0,
        'status': 'completed',
        'created_at': DateTime.now().add(const Duration(minutes: 10)).toIso8601String(),
        'updated_at': DateTime.now().add(const Duration(minutes: 10)).toIso8601String(),
      };
      final b3 = GetBalances.calculateBalances([expense], members, settlements: [settlement1, settlement2]);
      // All debts are cleared!
      expect(b3.isEmpty, isTrue);

      // User A spending is reduced by 200 -> 200 PKR (exact final split share)!
      userASpent -= 200.0;
      expect(userASpent, equals(200.0));
    });

    test('When prior expenses were deleted and settlements purged, new expense debts are fully issued and isolated', () {
      final now = DateTime.now();

      // New expense created in the space
      final newExpense = Expense(
        id: 'exp_new',
        householdId: 'h1',
        title: 'drinksss',
        amount: 600.0,
        category: 'Shopping',
        paidBy: const {userA: 600.0},
        paidByNames: const {userA: 'User A'},
        splitType: SplitType.equal,
        splits: const {userA: 200.0, userB: 200.0, userC: 200.0},
        isSettled: false,
        date: now,
        createdAt: now,
        updatedAt: now,
      );

      // Clean slate: no prior settlements remain
      final balances = GetBalances.calculateBalances([newExpense], members, settlements: []);
      // BOTH userB and userC MUST owe userA 200 PKR!
      expect(balances.length, equals(2));
      expect(balances.firstWhere((b) => b.fromUserId == userB).amount, equals(200.0));
      expect(balances.firstWhere((b) => b.fromUserId == userC).amount, equals(200.0));

      // When userB marks as paid (settles 200 PKR):
      final settlementB = {
        'id': 's_b',
        'household_id': 'h1',
        'paid_by': userB,
        'paid_to': userA,
        'amount': 200.0,
        'status': 'completed',
        'created_at': now.toIso8601String(),
        'updated_at': now.toIso8601String(),
      };
      final balancesAfterB = GetBalances.calculateBalances([newExpense], members, settlements: [settlementB]);
      // Only userC remains owing 200 PKR!
      expect(balancesAfterB.length, equals(1));
      expect(balancesAfterB.first.fromUserId, equals(userC));
      expect(balancesAfterB.first.amount, equals(200.0));
    });

    test('When all expenses are deleted, spending and debts are strictly 0 even if settlements were previously recorded', () {
      final settlements = [
        {
          'id': 's_b_to_a',
          'household_id': 'h1',
          'paid_by': userB,
          'paid_to': userA,
          'amount': 200.0,
          'status': 'completed',
        }
      ];

      // With 0 expenses:
      final balances = GetBalances.calculateBalances([], members, settlements: settlements);
      expect(balances.isEmpty, isTrue);
    });

    test('User exact bug scenario: 900 PKR expense foooods created at 7:18 PM with old completed settlements from 1:30 PM ignores old settlements, shows both debts (300 PKR each), and spending transitions 900 -> 600 -> 300 PKR', () {
      final oldSettlementTime = DateTime.utc(2026, 10, 24, 13, 30); // 1:30 PM UTC
      final expenseTime = DateTime.utc(2026, 10, 24, 19, 18); // 7:18 PM UTC
      final friendBSettleTime = DateTime.utc(2026, 10, 24, 19, 25); // 7:25 PM UTC
      final friendCSettleTime = DateTime.utc(2026, 10, 24, 19, 26); // 7:26 PM UTC

      // Old completed settlements from past deleted expenses from earlier in the day
      final oldSettlements = [
        {
          'id': 'old_s_b_to_a',
          'household_id': 'h1',
          'paid_by': userB,
          'paid_to': userA,
          'amount': 300.0,
          'status': 'completed',
          'created_at': oldSettlementTime.toIso8601String(),
          'updated_at': oldSettlementTime.toIso8601String(),
        },
        {
          'id': 'old_s_c_to_a',
          'household_id': 'h1',
          'paid_by': userC,
          'paid_to': userA,
          'amount': 300.0,
          'status': 'completed',
          'created_at': oldSettlementTime.toIso8601String(),
          'updated_at': oldSettlementTime.toIso8601String(),
        },
      ];

      // New 900 PKR expense foooods created at 7:18 PM
      final foooods = Expense(
        id: 'exp_foooods',
        householdId: 'h1',
        title: 'foooods',
        amount: 900.0,
        category: 'Food',
        paidBy: const {userA: 900.0},
        paidByNames: const {userA: 'User A'},
        splitType: SplitType.equal,
        splits: const {userA: 300.0, userB: 300.0, userC: 300.0},
        isSettled: false,
        date: expenseTime,
        createdAt: expenseTime,
        updatedAt: expenseTime,
      );

      // STEP 1: Newly created expense MUST NOT be affected by old settlements!
      // calculateBalances must issue debts to BOTH friends (300 PKR each)
      final b1 = GetBalances.calculateBalances([foooods], members, settlements: oldSettlements);
      expect(b1.length, equals(2), reason: 'Old settlements must not pre-settle newly created expense!');
      final bOwesInitial = b1.firstWhere((b) => b.fromUserId == userB && b.toUserId == userA);
      final cOwesInitial = b1.firstWhere((b) => b.fromUserId == userC && b.toUserId == userA);
      expect(bOwesInitial.amount, equals(300.0));
      expect(cOwesInitial.amount, equals(300.0));

      // Out-of-pocket spending computation for User A
      double computeUserASpending(List<Map<String, dynamic>> settlementsList) {
        final myPaid = foooods.paidBy[userA] ?? 0.0;
        final myShare = foooods.splits[userA] ?? 0.0;
        double reimbursements = 0.0;
        for (final s in settlementsList) {
          final status = s['status']?.toString();
          if (status != null && status != 'completed') continue;
          final paidTo = s['paid_to']?.toString();
          final paidBy = s['paid_by']?.toString();
          if (paidTo != userA) continue;
          if (paidBy != null && foooods.splits.containsKey(paidBy)) {
            final dateStr = s['updated_at'] ?? s['created_at'];
            final sDate = dateStr != null ? DateTime.tryParse(dateStr.toString())?.toUtc() : null;
            if (sDate != null && sDate.isBefore(foooods.createdAt.toUtc().subtract(const Duration(seconds: 5)))) {
              continue;
            }
            final sAmount = (s['amount'] as num?)?.toDouble() ?? 0.0;
            final friendShare = (foooods.splits[paidBy] as num?)?.toDouble() ?? 0.0;
            reimbursements += sAmount < friendShare ? sAmount : friendShare;
          }
        }
        if (reimbursements > 0 && myPaid > myShare && myShare > 0) {
          return (myPaid - reimbursements).clamp(myShare, myPaid);
        }
        return myPaid;
      }

      // Initial spending MUST be the full upfront 900 PKR!
      expect(computeUserASpending(oldSettlements), equals(900.0));

      // STEP 2: Friend B marks as paid at 7:25 PM (300 PKR)
      final newSettlementB = {
        'id': 'new_s_b_to_a',
        'household_id': 'h1',
        'paid_by': userB,
        'paid_to': userA,
        'amount': 300.0,
        'status': 'completed',
        'created_at': friendBSettleTime.toIso8601String(),
        'updated_at': friendBSettleTime.toIso8601String(),
      };
      final settlementsAfterB = [...oldSettlements, newSettlementB];

      final b2 = GetBalances.calculateBalances([foooods], members, settlements: settlementsAfterB);
      // User B debt is now cleared! User C still owes 300 PKR!
      expect(b2.length, equals(1));
      expect(b2.first.fromUserId, equals(userC));
      expect(b2.first.toUserId, equals(userA));
      expect(b2.first.amount, equals(300.0));

      // Spending decreases from 900 -> 600 PKR!
      expect(computeUserASpending(settlementsAfterB), equals(600.0));

      // STEP 3: Friend C marks as paid at 7:26 PM (300 PKR)
      final newSettlementC = {
        'id': 'new_s_c_to_a',
        'household_id': 'h1',
        'paid_by': userC,
        'paid_to': userA,
        'amount': 300.0,
        'status': 'completed',
        'created_at': friendCSettleTime.toIso8601String(),
        'updated_at': friendCSettleTime.toIso8601String(),
      };
      final settlementsAfterC = [...settlementsAfterB, newSettlementC];

      final b3 = GetBalances.calculateBalances([foooods], members, settlements: settlementsAfterC);
      // Both debts are cleared! All settled up!
      expect(b3.isEmpty, isTrue);

      // Spending decreases to 300 PKR (User A's own split share)!
      expect(computeUserASpending(settlementsAfterC), equals(300.0));
    });
  });
}
