import 'package:flutter_test/flutter_test.dart';
import 'package:homehq/core/utils/settlement_category_resolver.dart';
import 'package:homehq/features/expense/data/models/expense_model.dart';
import 'package:homehq/features/expense/domain/entities/expense.dart';

void main() {
  group('SettlementCategoryResolver Tests', () {
    final now = DateTime.now();

    final expense1 = ExpenseModel(
      id: 'exp1',
      householdId: 'hh1',
      title: 'Supermarket Groceries',
      amount: 6533.34,
      category: 'Groceries',
      date: now.subtract(const Duration(days: 2)),
      createdAt: now.subtract(const Duration(days: 2)),
      updatedAt: now.subtract(const Duration(days: 2)),
      paidBy: {'user_a': 6533.34},
      splits: {'user_a': 3266.67, 'user_b': 3266.67},
      splitType: SplitType.equal,
    );

    final expense2 = ExpenseModel(
      id: 'exp2',
      householdId: 'hh1',
      title: 'Electricity Bill',
      amount: 1500.0,
      category: 'Utilities',
      date: now.subtract(const Duration(days: 5)),
      createdAt: now.subtract(const Duration(days: 5)),
      updatedAt: now.subtract(const Duration(days: 5)),
      paidBy: {'user_a': 1500.0},
      splits: {'user_a': 750.0, 'user_b': 750.0},
      splitType: SplitType.equal,
    );

    test('resolves exact match when debtor split amount matches settlement amount', () {
      final category = SettlementCategoryResolver.resolveCategory(
        paidBy: {'user_b': 3266.67},
        splits: {'user_a': 3266.67},
        householdId: 'hh1',
        candidateExpenses: [expense2, expense1],
      );

      expect(category, 'Groceries');
    });

    test('resolves most recent expense when settlement amount is partial/custom', () {
      final category = SettlementCategoryResolver.resolveCategory(
        paidBy: {'user_b': 1000.0},
        splits: {'user_a': 1000.0},
        householdId: 'hh1',
        candidateExpenses: [expense2, expense1],
      );

      // expense1 is more recent than expense2
      expect(category, 'Groceries');
    });

    test('falls back to space top category when no direct match between users', () {
      final category = SettlementCategoryResolver.resolveCategory(
        paidBy: {'user_c': 500.0},
        splits: {'user_d': 500.0},
        householdId: 'hh1',
        candidateExpenses: [expense1, expense2],
      );

      expect(category, isIn(['Groceries', 'Utilities']));
    });

    test('falls back to Other when candidate list has only settlements or is empty', () {
      final category = SettlementCategoryResolver.resolveCategory(
        paidBy: {'user_b': 500.0},
        splits: {'user_a': 500.0},
        householdId: 'hh1',
        candidateExpenses: [],
      );

      expect(category, 'Other');
    });
  });
}
