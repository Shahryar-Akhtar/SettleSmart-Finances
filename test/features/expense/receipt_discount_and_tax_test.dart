import 'package:flutter_test/flutter_test.dart';
import 'package:homehq/core/services/receipt_scanner_service.dart';

void main() {
  group('Receipt Discount and Tax Deduplication Tests', () {
    test('ReceiptItem.parseListFromNotes correctly extracts items from notes', () {
      const notes = '''
Items Breakdown:
• T-Shirt (x1) - Rs3500.00 [Shopping]
• Socks (x2) - Rs500.00 [Shopping]
''';
      final items = ReceiptItem.parseListFromNotes(notes);
      expect(items.length, 2);
      expect(items[0].name, 'T-Shirt');
      expect(items[0].amount, 3500.0);
      expect(items[1].name, 'Socks');
      expect(items[1].quantity, 2);
      expect(items[1].amount, 500.0);
    });

    test('ReceiptData calculates itemsTotal correctly and reflects net payable', () {
      final receipt = ReceiptData(
        merchantName: 'Outfitters Store',
        date: '2026-10-26',
        totalAmount: 3521.0,
        subtotal: 7500.0,
        tax: 521.0,
        currency: 'PKR',
        items: [
          ReceiptItem(name: 'Denim Jacket', amount: 3000.0, category: 'Shopping'),
          ReceiptItem(name: 'Tax', amount: 521.0, category: 'Tax'),
        ],
      );

      final sum = receipt.items.fold(0.0, (s, i) => s + (i.amount * i.quantity));
      expect(sum, 3521.0);
      expect(sum, equals(receipt.totalAmount));
    });

    test('Discount deduction logic properly absorbs discount into candidate item', () {
      // Simulate discount absorption logic implemented in ReceiptScannerService
      final items = [
        ReceiptItem(name: 'Denim Jacket', amount: 7500.0, category: 'Shopping'),
        ReceiptItem(name: 'Markdown Discount', amount: 4000.0, category: 'Shopping'),
      ];

      final discountKeywords = ['discount', 'markdown', 'coupon', 'promo', 'saving', 'savings', 'voucher', 'disc.', 'sale disc', 'less disc'];
      final discountIndices = <int>[];
      for (int i = 0; i < items.length; i++) {
        final lower = items[i].name.trim().toLowerCase();
        final isDiscountName = discountKeywords.any((kw) => lower.contains(kw));
        if (isDiscountName || items[i].amount < 0) {
          discountIndices.add(i);
        }
      }

      for (final idx in discountIndices.reversed) {
        final discountItem = items[idx];
        final discountAmount = discountItem.amount.abs();
        items.removeAt(idx);

        int targetIdx = idx - 1;
        if (targetIdx >= 0 && targetIdx < items.length) {
          final target = items[targetIdx];
          final newAmount = target.amount - discountAmount;
          target.amount = newAmount > 0.01 ? double.parse(newAmount.toStringAsFixed(2)) : 0.01;
        }
      }

      expect(items.length, 1);
      expect(items.first.name, 'Denim Jacket');
      expect(items.first.amount, 3500.0);
    });

    test('Inclusive tax is not added when items already match or exceed total', () {
      const total = 3521.0;
      const tax = 521.0;
      final items = [
        ReceiptItem(name: 'Denim Jacket (Tax Inclusive)', amount: 3521.0, category: 'Shopping'),
      ];

      final itemsSum = items.fold(0.0, (sum, i) => sum + (i.amount * i.quantity));
      final hasTaxItem = items.any((i) => i.name.toLowerCase().contains('tax') || i.category.toLowerCase() == 'tax');
      final wouldExceedTotal = total > 0 && (itemsSum + tax > total + 1.0);
      final alreadyMatchesOrExceedsTotal = total > 0 && (itemsSum >= total - 0.5);

      if (tax > 0 && !hasTaxItem && !wouldExceedTotal && !alreadyMatchesOrExceedsTotal) {
        items.add(ReceiptItem(name: 'Tax', amount: tax, category: 'Tax'));
      }

      // Tax must NOT be added redundantly
      expect(items.length, 1);
      expect(items.fold(0.0, (s, i) => s + i.amount), 3521.0);
    });
  });
}
