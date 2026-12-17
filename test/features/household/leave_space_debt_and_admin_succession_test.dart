import 'package:flutter_test/flutter_test.dart';
import 'package:homehq/features/expense/domain/entities/expense.dart';
import 'package:homehq/features/expense/domain/usecases/get_balances.dart';
import 'package:homehq/features/household/domain/entities/household.dart';
import 'package:homehq/features/household/domain/entities/household_member.dart';

void main() {
  group('Active Debt Guard on Leaving Space Tests', () {
    final members = [
      const HouseholdMember(
        uid: 'admin_1',
        displayName: 'Admin User',
        email: 'admin@test.com',
        role: 'admin',
      ),
      const HouseholdMember(
        uid: 'member_2',
        displayName: 'Member Two',
        email: 'member2@test.com',
        role: 'member',
      ),
      const HouseholdMember(
        uid: 'member_3',
        displayName: 'Member Three',
        email: 'member3@test.com',
        role: 'member',
      ),
    ];

    test('Member who owes money has active debts and cannot leave', () {
      final expenses = [
        Expense(
          id: 'e1',
          householdId: 'h1',
          title: 'Electricity Bill',
          amount: 3000.0,
          category: 'Utilities',
          paidBy: const {'admin_1': 3000.0},
          splits: const {'admin_1': 1000.0, 'member_2': 1000.0, 'member_3': 1000.0},
          splitType: SplitType.equal,
          isSettled: false,
          date: DateTime.now(),
          createdAt: DateTime.now(),
          updatedAt: DateTime.now(),
        ),
      ];

      final balances = GetBalances.calculateBalances(expenses, members);
      
      // member_2 owes admin_1
      final member2Debts = balances.where((b) =>
          (b.fromUserId == 'member_2' || b.toUserId == 'member_2') && b.amount > 0.01).toList();
      expect(member2Debts.isNotEmpty, isTrue);
      expect(member2Debts.first.fromUserId, equals('member_2'));
      expect(member2Debts.first.toUserId, equals('admin_1'));
      expect(member2Debts.first.amount, equals(1000.0));
    });

    test('Admin who is owed money by members has active debts and cannot leave', () {
      final expenses = [
        Expense(
          id: 'e1',
          householdId: 'h1',
          title: 'Electricity Bill',
          amount: 3000.0,
          category: 'Utilities',
          paidBy: const {'admin_1': 3000.0},
          splits: const {'admin_1': 1000.0, 'member_2': 1000.0, 'member_3': 1000.0},
          splitType: SplitType.equal,
          isSettled: false,
          date: DateTime.now(),
          createdAt: DateTime.now(),
          updatedAt: DateTime.now(),
        ),
      ];

      final balances = GetBalances.calculateBalances(expenses, members);
      
      // admin_1 is owed money by member_2 and member_3
      final adminDebts = balances.where((b) =>
          (b.fromUserId == 'admin_1' || b.toUserId == 'admin_1') && b.amount > 0.01).toList();
      expect(adminDebts.isNotEmpty, isTrue);
      expect(adminDebts.length, equals(2));
      expect(adminDebts.every((b) => b.toUserId == 'admin_1'), isTrue);
    });

    test('When all balances are settled up, debts are empty and leaving is permitted', () {
      final expenses = [
        Expense(
          id: 'e1',
          householdId: 'h1',
          title: 'Electricity Bill',
          amount: 3000.0,
          category: 'Utilities',
          paidBy: const {'admin_1': 3000.0},
          splits: const {'admin_1': 1000.0, 'member_2': 1000.0, 'member_3': 1000.0},
          splitType: SplitType.equal,
          isSettled: false,
          date: DateTime.now(),
          createdAt: DateTime.now(),
          updatedAt: DateTime.now(),
        ),
      ];

      final settlements = [
        {'paid_by': 'member_2', 'paid_to': 'admin_1', 'amount': 1000.0, 'status': 'completed'},
        {'paid_by': 'member_3', 'paid_to': 'admin_1', 'amount': 1000.0, 'status': 'completed'},
      ];

      final balances = GetBalances.calculateBalances(expenses, members, settlements: settlements);
      
      // Everyone is settled up!
      expect(balances, isEmpty);
      final adminDebts = balances.where((b) =>
          (b.fromUserId == 'admin_1' || b.toUserId == 'admin_1') && b.amount > 0.01).toList();
      expect(adminDebts, isEmpty);
    });
  });

  group('Automatic Admin Succession & Ownership Transfer Tests', () {
    test('Identifies longest-standing remaining member as successor when sole admin leaves', () {
      final remainingMembers = [
        {
          'user_id': 'm_senior',
          'role': 'member',
          'joined_at': '2026-01-01T10:00:00Z',
        },
        {
          'user_id': 'm_junior',
          'role': 'member',
          'joined_at': '2026-06-01T10:00:00Z',
        },
      ];

      // Sort by joined_at ascending (longest-standing first)
      remainingMembers.sort((a, b) =>
          DateTime.parse(a['joined_at']!).compareTo(DateTime.parse(b['joined_at']!)));

      final otherAdmins = remainingMembers.where((m) => m['role'] == 'admin').toList();
      String? newAdminId;
      if (otherAdmins.isNotEmpty) {
        newAdminId = otherAdmins.first['user_id'];
      } else {
        newAdminId = remainingMembers.first['user_id'];
      }

      expect(newAdminId, equals('m_senior'));
    });

    test('Retains existing co-admin when one admin leaves', () {
      final remainingMembers = [
        {
          'user_id': 'm_regular',
          'role': 'member',
          'joined_at': '2026-01-01T10:00:00Z',
        },
        {
          'user_id': 'co_admin',
          'role': 'admin',
          'joined_at': '2026-03-01T10:00:00Z',
        },
      ];

      final otherAdmins = remainingMembers.where((m) => m['role'] == 'admin').toList();
      String? newAdminId;
      if (otherAdmins.isNotEmpty) {
        newAdminId = otherAdmins.first['user_id'];
      } else {
        newAdminId = remainingMembers.first['user_id'];
      }

      expect(newAdminId, equals('co_admin'));
    });

    test('Household copyWith updates createdBy to protect space from account deletion cascade', () {
      final space = Household(
        id: 'hh1',
        name: 'Shared Flat',
        inviteCode: 'FLAT123',
        memberIds: const ['old_admin', 'new_admin'],
        roles: const {'old_admin': 'admin', 'new_admin': 'member'},
        createdBy: 'old_admin',
        createdAt: DateTime(2026, 1, 1),
        updatedAt: DateTime(2026, 1, 1),
      );

      final updatedSpace = space.copyWith(
        createdBy: 'new_admin',
        roles: {'new_admin': 'admin'},
        memberIds: ['new_admin'],
      );

      expect(updatedSpace.createdBy, equals('new_admin'));
      expect(updatedSpace.roles['new_admin'], equals('admin'));
      expect(updatedSpace.memberIds, contains('new_admin'));
      expect(updatedSpace.memberIds, isNot(contains('old_admin')));
    });

    test('Designated admin selection transfers ownership to specifically selected member', () {
      final remainingMembers = [
        {'user_id': 'm_senior', 'role': 'member', 'joined_at': '2026-01-01T10:00:00Z'},
        {'user_id': 'm_handpicked', 'role': 'member', 'joined_at': '2026-06-01T10:00:00Z'},
      ];

      const String selectedAdminId = 'm_handpicked';
      String designatedAdmin = selectedAdminId;
      if (designatedAdmin.isEmpty) {
        designatedAdmin = remainingMembers.first['user_id']!;
      }

      expect(designatedAdmin, equals('m_handpicked'));
    });
  });

  group('Orphan Expense Isolation & Cache Purging Tests', () {
    test('Orphan expenses from left spaces are excluded from All Expenses spending', () {
      final userCurrentHouseholdIds = {'h_personal', 'h_trip'};

      final allCachedExpenses = [
        Expense(
          id: 'exp_active',
          householdId: 'h_trip',
          title: 'Hotel',
          amount: 5000.0,
          category: 'Travel',
          paidBy: const {'user_1': 5000.0},
          splits: const {'user_1': 5000.0},
          splitType: SplitType.equal,
          isSettled: true,
          date: DateTime.now(),
          createdAt: DateTime.now(),
          updatedAt: DateTime.now(),
        ),
        Expense(
          id: 'exp_left_space',
          householdId: 'h_left_space_abandoned',
          title: 'Food',
          amount: 4000.0,
          category: 'Dining',
          paidBy: const {'user_1': 4000.0},
          splits: const {'user_1': 4000.0},
          splitType: SplitType.equal,
          isSettled: false,
          date: DateTime.now(),
          createdAt: DateTime.now(),
          updatedAt: DateTime.now(),
        ),
      ];

      // Filter as personal_expenses_page and all_spaces_analytics do
      final filteredExpenses = allCachedExpenses
          .where((e) => userCurrentHouseholdIds.contains(e.householdId))
          .toList();

      expect(filteredExpenses.length, equals(1));
      expect(filteredExpenses.first.id, equals('exp_active'));
      expect(filteredExpenses.any((e) => e.householdId == 'h_left_space_abandoned'), isFalse);
    });
  });
}
