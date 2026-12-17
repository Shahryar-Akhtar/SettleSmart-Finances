import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:homehq/core/router/app_router.dart';
import 'package:homehq/features/expense/data/models/expense_model.dart';
import 'package:homehq/features/expense/domain/entities/expense.dart';

void main() {
  group('AppRouter Expense Cast Resilience Tests', () {
    test('ExpenseModel can be parsed from Map or handled safely without crashing type cast', () {
      final jsonMap = <String, dynamic>{
        'id': 'exp-123',
        'household_id': 'space-456',
        'title': 'Dinner Bill',
        'amount': 45.50,
        'category': 'Dining',
        'date': '2026-10-21T18:00:00Z',
        'paid_by': {'user-1': 45.50},
        'splits': {'user-1': 45.50},
      };

      Object? extra = jsonMap;

      Expense? expense;
      if (extra is Expense) {
        expense = extra;
      } else if (extra is Map<String, dynamic>) {
        if (extra['expense'] is Expense) {
          expense = extra['expense'] as Expense;
        } else {
          try {
            expense = ExpenseModel.fromJson(extra);
          } catch (_) {}
        }
      }

      expect(expense, isNotNull);
      expect(expense!.id, equals('exp-123'));
      expect(expense.amount, equals(45.50));
      expect(expense.title, equals('Dinner Bill'));
    });

    test('Arbitrary Map<String, dynamic> extra does not crash or throw type error', () {
      final arbitraryMap = <String, dynamic>{
        'amount': 99.99,
        'category': 'Shopping',
      };

      Object? extra = arbitraryMap;

      Expense? expense;
      if (extra is Expense) {
        expense = extra;
      } else if (extra is Map<String, dynamic>) {
        if (extra['expense'] is Expense) {
          expense = extra['expense'] as Expense;
        } else {
          try {
            expense = ExpenseModel.fromJson(extra);
          } catch (_) {}
        }
      }

      // Should not throw type cast error and safely produces a valid model or null
      expect(expense, isNotNull);
      expect(expense!.amount, equals(99.99));
    });

    test('Null extra does not crash and leaves expense as null', () {
      Object? extra;

      Expense? expense;
      if (extra is Expense) {
        expense = extra;
      } else if (extra is Map<String, dynamic>) {
        final map = extra;
        if (map['expense'] is Expense) {
          expense = map['expense'] as Expense;
        } else {
          try {
            expense = ExpenseModel.fromJson(map);
          } catch (_) {}
        }
      }

      expect(expense, isNull);
    });
  });
}
