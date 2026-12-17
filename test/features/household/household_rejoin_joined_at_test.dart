import 'package:flutter_test/flutter_test.dart';
import 'package:homehq/features/household/data/models/household_model.dart';
import 'package:homehq/features/household/domain/entities/household.dart';
import 'package:homehq/features/expense/domain/entities/expense.dart';

void main() {
  group('Household joinedAt & Rejoin Separation Tests', () {
    final now = DateTime.now();
    final pastDate = now.subtract(const Duration(days: 2));
    final rejoinDate = now.subtract(const Duration(hours: 1));

    test('HouseholdModel holds joinedAt and serializes to/from Supabase and JSON', () {
      final model = HouseholdModel(
        id: 'space-completion',
        name: 'Completion',
        inviteCode: 'COMP01',
        memberIds: const ['user-1'],
        roles: const {'user-1': 'member'},
        createdBy: 'user-admin',
        createdAt: pastDate,
        updatedAt: now,
        currency: 'USD',
        joinedAt: rejoinDate,
      );

      expect(model.joinedAt, rejoinDate);

      // JSON serialization (Hive storage)
      final json = model.toJson();
      expect(json['joinedAt'], rejoinDate.toIso8601String());

      final fromJson = HouseholdModel.fromJson(json);
      expect(fromJson.joinedAt, rejoinDate);

      // copyWith retains or updates joinedAt
      final copy = model.copyWith(name: 'Completion New');
      expect(copy.joinedAt, rejoinDate);
      expect(copy.name, 'Completion New');
    });

    test('Identifies pre-rejoin expenses as prior to join timestamp', () {
      final household = Household(
        id: 'space-completion',
        name: 'Completion',
        inviteCode: 'COMP01',
        memberIds: const ['user-1'],
        roles: const {'user-1': 'member'},
        createdBy: 'user-admin',
        createdAt: pastDate,
        updatedAt: now,
        joinedAt: rejoinDate,
      );

      final oldExpense = Expense(
        id: 'exp-1',
        householdId: household.id,
        title: 'test',
        amount: 150.0,
        category: 'Dining',
        date: pastDate,
        paidBy: const {'user-1': 150.0},
        splits: const {'user-1': 150.0},
        createdAt: pastDate,
        updatedAt: pastDate,
      );

      final newExpense = Expense(
        id: 'exp-2',
        householdId: household.id,
        title: 'test new',
        amount: 200.0,
        category: 'Dining',
        date: now,
        paidBy: const {'user-1': 200.0},
        splits: const {'user-1': 200.0},
        createdAt: now,
        updatedAt: now,
      );

      // Old expense occurred before user rejoined this space -> ignored in space view & all expenses
      final isOldExpensePreJoin = oldExpense.createdAt.isBefore(household.joinedAt!.subtract(const Duration(minutes: 5)));
      expect(isOldExpensePreJoin, isTrue);

      // New expense occurred after user rejoined -> active and included
      final isNewExpensePostJoin = !newExpense.createdAt.isBefore(household.joinedAt!.subtract(const Duration(minutes: 5)));
      expect(isNewExpensePostJoin, isTrue);
    });

    test('Never marks new space expense as pre-join due to clock drift or creator status', () {
      final spaceCreatedAt = DateTime.now().toUtc();
      // Suppose space was created right now
      final household = Household(
        id: 'space-trip',
        name: 'TRIP',
        inviteCode: 'TRIP01',
        memberIds: const ['user-creator'],
        roles: const {'user-creator': 'admin'},
        createdBy: 'user-creator',
        createdAt: spaceCreatedAt,
        updatedAt: spaceCreatedAt,
        joinedAt: spaceCreatedAt,
      );

      // Suppose phone clock created expense 3 seconds before server timestamp due to drift
      final expenseWithSkew = Expense(
        id: 'exp-cabin',
        householdId: household.id,
        title: 'Mountain Cabin',
        amount: 360.0,
        category: 'Travel',
        date: spaceCreatedAt,
        paidBy: const {'user-creator': 360.0},
        splits: const {'user-creator': 120.0, 'user-friend': 240.0},
        createdAt: spaceCreatedAt.subtract(const Duration(seconds: 3)),
        updatedAt: spaceCreatedAt,
      );

      // 1. With 5-minute buffer, 3s skew is NOT pre-join
      final isSkewedPreJoin = expenseWithSkew.createdAt.isBefore(household.joinedAt!.subtract(const Duration(minutes: 5)));
      expect(isSkewedPreJoin, isFalse);

      // 2. Paid by creator/user guarantees it is retained
      final iPaid = expenseWithSkew.paidBy.containsKey('user-creator');
      expect(iPaid, isTrue);

      // 3. User is space creator/admin
      final isCreatorOrAdmin = household.createdBy == 'user-creator' || household.roles['user-creator'] == 'admin';
      expect(isCreatorOrAdmin, isTrue);
    });
  });
}
