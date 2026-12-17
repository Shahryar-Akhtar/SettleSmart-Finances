import 'package:flutter_test/flutter_test.dart';
import 'package:homehq/features/expense/domain/entities/expense.dart';
import 'package:homehq/features/expense/domain/utils/expense_sort_comparator.dart';

void main() {
  group('expenseSortComparator Tests', () {
    final sameDay = DateTime(2026, 10, 21);
    final now = DateTime(2026, 10, 21, 14, 30);

    test('correctly orders itemized items: item 1 at top, item 2, item 3, tax at bottom', () {
      final item3 = Expense(
        id: '3',
        householdId: 'h1',
        title: 'Item 3 (walmart)',
        amount: 5.0,
        category: 'Groceries',
        paidBy: const {'u1': 5.0},
        date: sameDay,
        createdAt: now,
        updatedAt: now,
      );

      final item1 = Expense(
        id: '1',
        householdId: 'h1',
        title: 'item1 (walmart)',
        amount: 9.0,
        category: 'Groceries',
        paidBy: const {'u1': 9.0},
        date: sameDay,
        createdAt: now,
        updatedAt: now,
      );

      final item2 = Expense(
        id: '2',
        householdId: 'h1',
        title: 'Item 2 (walmart)',
        amount: 8.0,
        category: 'Groceries',
        paidBy: const {'u1': 8.0},
        date: sameDay,
        createdAt: now,
        updatedAt: now,
      );

      final tax = Expense(
        id: '4',
        householdId: 'h1',
        title: 'Tax / Surcharge (walmart)',
        amount: 3.0,
        category: 'Other',
        paidBy: const {'u1': 3.0},
        date: sameDay,
        createdAt: now,
        updatedAt: now,
      );

      // Scrambled input order matching the user's screenshot
      final list = [item3, item1, item2, tax];
      list.sort(expenseSortComparator);

      expect(list[0].title, equals('item1 (walmart)'));
      expect(list[1].title, equals('Item 2 (walmart)'));
      expect(list[2].title, equals('Item 3 (walmart)'));
      expect(list[3].title, equals('Tax / Surcharge (walmart)'));
    });

    test('preserves surrounding independent expenses around the itemized receipt group', () {
      final earlierExpense = Expense(
        id: 'early',
        householdId: 'h1',
        title: 'qwertyuiio',
        amount: 500.0,
        category: 'Groceries',
        paidBy: const {'u1': 500.0},
        date: sameDay,
        createdAt: now.subtract(const Duration(minutes: 30)),
        updatedAt: now.subtract(const Duration(minutes: 30)),
      );

      final laterExpense = Expense(
        id: 'late',
        householdId: 'h1',
        title: 'target',
        amount: 1000.0,
        category: 'Shopping',
        paidBy: const {'u1': 1000.0},
        date: sameDay,
        createdAt: now.add(const Duration(minutes: 30)),
        updatedAt: now.add(const Duration(minutes: 30)),
      );

      final item1 = Expense(
        id: '1',
        householdId: 'h1',
        title: 'item1 (walmart)',
        amount: 9.0,
        category: 'Groceries',
        paidBy: const {'u1': 9.0},
        date: sameDay,
        createdAt: now,
        updatedAt: now,
      );

      final item2 = Expense(
        id: '2',
        householdId: 'h1',
        title: 'Item 2 (walmart)',
        amount: 8.0,
        category: 'Groceries',
        paidBy: const {'u1': 8.0},
        date: sameDay,
        createdAt: now,
        updatedAt: now,
      );

      final tax = Expense(
        id: '4',
        householdId: 'h1',
        title: 'Tax / Surcharge (walmart)',
        amount: 3.0,
        category: 'Other',
        paidBy: const {'u1': 3.0},
        date: sameDay,
        createdAt: now,
        updatedAt: now,
      );

      final list = [earlierExpense, item2, laterExpense, tax, item1];
      list.sort(expenseSortComparator);

      expect(list[0].title, equals('target'));
      expect(list[1].title, equals('item1 (walmart)'));
      expect(list[2].title, equals('Item 2 (walmart)'));
      expect(list[3].title, equals('Tax / Surcharge (walmart)'));
      expect(list[4].title, equals('qwertyuiio'));
    });

    test('orders items by Item #X in notes when names do not contain numbers', () {
      final milk = Expense(
        id: 'm',
        householdId: 'h1',
        title: 'Fresh Milk (walmart)',
        amount: 4.0,
        category: 'Groceries',
        paidBy: const {'u1': 4.0},
        notes: 'From walmart • Item #1 • Qty: 1',
        date: sameDay,
        createdAt: now,
        updatedAt: now,
      );

      final bread = Expense(
        id: 'b',
        householdId: 'h1',
        title: 'Wheat Bread (walmart)',
        amount: 3.0,
        category: 'Groceries',
        paidBy: const {'u1': 3.0},
        notes: 'From walmart • Item #2 • Qty: 1',
        date: sameDay,
        createdAt: now,
        updatedAt: now,
      );

      final tax = Expense(
        id: 't',
        householdId: 'h1',
        title: 'Sales Tax (walmart)',
        amount: 1.0,
        category: 'Other',
        paidBy: const {'u1': 1.0},
        notes: 'From walmart • Item #3 • Qty: 1',
        date: sameDay,
        createdAt: now,
        updatedAt: now,
      );

      final list = [tax, bread, milk];
      list.sort(expenseSortComparator);

      expect(list[0].title, equals('Fresh Milk (walmart)'));
      expect(list[1].title, equals('Wheat Bread (walmart)'));
      expect(list[2].title, equals('Sales Tax (walmart)'));
    });
  });
}
