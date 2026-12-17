import 'package:flutter_test/flutter_test.dart';
import 'package:homehq/core/services/statement_parser_service.dart';

void main() {
  group('StatementTransaction & Parser Tests', () {
    test('StatementTransaction parses JSON with numbers, strings, and auto-categories', () {
      final tx = StatementTransaction.fromJson({
        'date': '2026-04-10',
        'description': 'Starbucks Coffee Mart',
        'amount': '15.50',
        'isDebit': true,
        'category': 'Dining',
      });

      expect(tx.date, '2026-04-10');
      expect(tx.description, 'Starbucks Coffee Mart');
      expect(tx.amount, 15.50);
      expect(tx.isDebit, isTrue);
      expect(tx.category, 'Dining');
    });

    test('StatementTransaction predicts category from description when category is missing', () {
      final groceryTx = StatementTransaction.fromJson({
        'date': '2026-04-11',
        'description': 'Metro Super Market',
        'amount': 85.0,
        'isDebit': true,
      });
      expect(groceryTx.category, 'Groceries');

      final diningTx = StatementTransaction.fromJson({
        'date': '2026-04-11',
        'description': 'McDonalds Burger Drive-Thru',
        'amount': 22.0,
        'isDebit': true,
      });
      expect(diningTx.category, 'Dining');

      final rentTx = StatementTransaction.fromJson({
        'date': '2026-04-01',
        'description': 'Apartment Monthly Rent Transfer',
        'amount': 1200.0,
        'isDebit': true,
      });
      expect(rentTx.category, 'Rent');
    });
  });
}
