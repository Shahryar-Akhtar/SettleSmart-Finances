import 'package:flutter_test/flutter_test.dart';
import 'package:homehq/core/services/receipt_scanner_service.dart';
import 'package:homehq/core/constants/category_constants.dart';
import 'package:homehq/core/theme/app_colors.dart';

void main() {
  group('ReceiptScanner Models Tests', () {
    test('ReceiptItem parses correctly from JSON and normalizes categories', () {
      final json1 = {
        'name': 'Chocolate Rolls 80g',
        'amount': 85.5,
        'category': 'supermarket snacks',
        'quantity': 2,
      };
      final item1 = ReceiptItem.fromJson(json1);
      expect(item1.name, 'Chocolate Rolls 80g');
      expect(item1.amount, 85.5);
      expect(item1.category, 'Groceries');
      expect(item1.quantity, 2);

      final json2 = {
        'name': 'Burger & Fries',
        'amount': '450',
        'category': 'dining out / cafe',
      };
      final item2 = ReceiptItem.fromJson(json2);
      expect(item2.name, 'Burger & Fries');
      expect(item2.amount, 450.0);
      expect(item2.category, 'Dining');
      expect(item2.quantity, 1);

      final jsonTax = {
        'name': 'GST / Service Surcharge',
        'amount': '150',
        'category': 'Tax / Surcharge',
      };
      final itemTax = ReceiptItem.fromJson(jsonTax);
      expect(itemTax.name, 'GST / Service Surcharge');
      expect(itemTax.amount, 150.0);
      expect(itemTax.category, 'Tax');
    });

    test('Tax category normalization and visual tokens resolve correctly', () {
      expect(ExpenseCategoryExtension.normalize('tax'), 'Tax');
      expect(ExpenseCategoryExtension.normalize('Tax'), 'Tax');
      expect(ExpenseCategoryExtension.normalize('taxes'), 'Tax');
      expect(ExpenseCategoryExtension.normalize('surcharge'), 'Tax');
      expect(ExpenseCategoryExtension.normalize('Tax / Surcharge'), 'Tax');
      expect(ExpenseCategoryExtension.normalize('extra charges'), 'Tax');

      expect(AppColors.getCategoryColor('Tax'), AppColors.categoryTax);
      expect(AppColors.getCategoryColor('tax / surcharge'), AppColors.categoryTax);
      expect(AppColors.getCategoryIcon('Tax'), isNotNull);
    });

    test('ReceiptData holds aggregated line items and calculates properties', () {
      final items = [
        ReceiptItem(name: 'Bread', amount: 120.0, category: 'Groceries', quantity: 2),
        ReceiptItem(name: 'Shampoo', amount: 350.0, category: 'Shopping', quantity: 1),
      ];

      final receipt = ReceiptData(
        totalAmount: 590.0,
        merchantName: 'Metro Mart',
        date: '2026-10-21',
        items: items,
      );

      expect(receipt.merchantName, 'Metro Mart');
      expect(receipt.totalAmount, 590.0);
      expect(receipt.items.length, 2);
      final sum = receipt.items.fold(0.0, (acc, i) => acc + (i.amount * i.quantity));
      expect(sum, 590.0);
    });

    test('ReceiptItem.parseListFromNotes correctly extracts items and ignores headers', () {
      const notes = '''
Items breakdown:
• Denim Jeans (x1) - \$49.99 [Shopping]
• Cotton T-Shirt (x2) - Rs1,500.00 (≈ \$5.35) [Shopping]
• Apples (x3) - 250.00
''';

      final items = ReceiptItem.parseListFromNotes(notes, defaultCategory: 'Groceries');
      expect(items.length, 3);

      expect(items[0].name, 'Denim Jeans');
      expect(items[0].quantity, 1);
      expect(items[0].amount, 49.99);
      expect(items[0].category, 'Shopping');

      expect(items[1].name, 'Cotton T-Shirt');
      expect(items[1].quantity, 2);
      expect(items[1].amount, 1500.0);
      expect(items[1].category, 'Shopping');

      expect(items[2].name, 'Apples');
      expect(items[2].quantity, 3);
      expect(items[2].amount, 250.0);
      expect(items[2].category, 'Groceries');
    });
  });
}
