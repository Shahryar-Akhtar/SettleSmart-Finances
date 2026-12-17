import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:homehq/core/services/gemini_service.dart';
import 'package:image_picker/image_picker.dart';

/// An individual line item parsed from a receipt.
class ReceiptItem {
  String name;
  double amount;
  String category;
  int quantity;
  String? currencySymbol;
  String? secondaryText;

  ReceiptItem({
    required this.name,
    required this.amount,
    required this.category,
    this.quantity = 1,
    this.currencySymbol,
    this.secondaryText,
  });

  ReceiptItem copyWith({
    String? name,
    double? amount,
    String? category,
    int? quantity,
    String? currencySymbol,
    String? secondaryText,
  }) {
    return ReceiptItem(
      name: name ?? this.name,
      amount: amount ?? this.amount,
      category: category ?? this.category,
      quantity: quantity ?? this.quantity,
      currencySymbol: currencySymbol ?? this.currencySymbol,
      secondaryText: secondaryText ?? this.secondaryText,
    );
  }

  Map<String, dynamic> toJson() => {
    'name': name,
    'amount': amount,
    'category': category,
    'quantity': quantity,
    if (currencySymbol != null) 'currencySymbol': currencySymbol,
    if (secondaryText != null) 'secondaryText': secondaryText,
  };

  factory ReceiptItem.fromJson(Map<String, dynamic> json) {
    return ReceiptItem(
      name: json['name']?.toString().trim() ?? 'Item',
      amount: double.tryParse(json['amount']?.toString() ?? '0') ?? 0.0,
      category: _normalizeCategory(json['category']?.toString()),
      quantity: int.tryParse(json['quantity']?.toString() ?? '1') ?? 1,
      currencySymbol: json['currencySymbol']?.toString(),
      secondaryText: json['secondaryText']?.toString(),
    );
  }

  static String _normalizeCategory(String? raw) {
    if (raw == null || raw.trim().isEmpty) return 'Groceries';
    final lower = raw.trim().toLowerCase();
    if (lower.contains('grocer') || lower.contains('food') || lower.contains('supermarket')) return 'Groceries';
    if (lower.contains('dine') || lower.contains('dining') || lower.contains('restaurant') || lower.contains('cafe')) return 'Dining';
    if (lower.contains('trans') || lower.contains('fuel') || lower.contains('gas') || lower.contains('uber') || lower.contains('taxi')) return 'Transport';
    if ((lower.contains('tax') && !lower.contains('taxi')) ||
        lower.contains('surcharge') ||
        lower.contains('vat') ||
        lower.contains('gst') ||
        lower.contains('duty') ||
        lower.contains('extra charge')) {
      return 'Tax';
    }
    if (lower.contains('util') || lower.contains('bill') || lower.contains('electric') || lower.contains('water') || lower.contains('internet')) return 'Utilities';
    if (lower.contains('entertain') || lower.contains('movie') || lower.contains('game')) return 'Entertainment';
    if (lower.contains('shop') || lower.contains('cloth') || lower.contains('retail')) return 'Shopping';
    if (lower.contains('health') || lower.contains('med') || lower.contains('pharmacy') || lower.contains('doctor')) return 'Health';
    if (lower.contains('rent')) return 'Rent';
    return 'Other';
  }

  /// Parses line items stored in expense notes.
  /// Format example:
  /// • qwert1 (x1) - Rs500.00 [Shopping]
  /// • qwert1 (x1) - $500.00 (≈ Rs139,250.00) [Shopping]
  static List<ReceiptItem> parseListFromNotes(String notes, {String defaultCategory = 'Groceries'}) {
    final items = <ReceiptItem>[];
    if (notes.trim().isEmpty) return items;

    final lines = notes.split('\n');
    final lineRegex = RegExp(
      r'^[•\-\*]?\s*(.*?)(?:\s*\(x(\d+)\))?\s*-\s*(?:([^\d\s\-\.]+)\s*)?(\d[\d,]*(?:\.\d+)?)(?:\s*\((≈?[^\)]+)\))?(?:\s*\[([^\]]+)\])?\s*$',
      caseSensitive: false,
    );

    for (final rawLine in lines) {
      final line = rawLine.trim();
      if (line.isEmpty) continue;
      if (line.toLowerCase().startsWith('items breakdown') || line.toLowerCase().startsWith('item breakdown')) {
        continue;
      }

      final match = lineRegex.firstMatch(line);
      if (match != null) {
        final name = match.group(1)?.trim() ?? '';
        final qty = int.tryParse(match.group(2) ?? '1') ?? 1;
        final sym = match.group(3)?.trim();
        final amount = double.tryParse(match.group(4)?.replaceAll(',', '') ?? '0') ?? 0.0;
        final secondary = match.group(5)?.trim();
        final category = match.group(6)?.trim();

        if (name.isNotEmpty || amount > 0) {
          items.add(ReceiptItem(
            name: name.isNotEmpty ? name : 'Item ${items.length + 1}',
            amount: amount,
            quantity: qty > 0 ? qty : 1,
            currencySymbol: sym,
            secondaryText: secondary,
            category: (category != null && category.isNotEmpty) ? _normalizeCategory(category) : defaultCategory,
          ));
        }
      }
    }

    return items;
  }

  /// Extracts non-itemized freeform user remarks from notes.
  static String extractFreeformNotes(String notes) {
    if (notes.trim().isEmpty) return '';

    final lines = notes.split('\n');
    final lineRegex = RegExp(
      r'^[•\-\*]?\s*(.*?)(?:\s*\(x(\d+)\))?\s*-\s*(?:([^\d\s\-\.]+)\s*)?(\d[\d,]*(?:\.\d+)?)(?:\s*\((≈?[^\)]+)\))?(?:\s*\[([^\]]+)\])?\s*$',
      caseSensitive: false,
    );

    final freeformLines = <String>[];
    for (final rawLine in lines) {
      final line = rawLine.trim();
      if (line.isEmpty) continue;
      if (line.toLowerCase().startsWith('items breakdown') || line.toLowerCase().startsWith('item breakdown')) {
        continue;
      }
      if (!lineRegex.hasMatch(line)) {
        freeformLines.add(line);
      }
    }

    return freeformLines.join('\n').trim();
  }
}

/// Aggregated receipt data including merchant, date, total, and itemized lines.
class ReceiptData {
  final double totalAmount;
  final double subtotal;
  final double tax;
  final String currency;
  final String merchantName;
  final String date;
  final List<ReceiptItem> items;
  final Uint8List? imageBytes;

  ReceiptData({
    required this.totalAmount,
    this.subtotal = 0.0,
    this.tax = 0.0,
    this.currency = 'USD',
    required this.merchantName,
    required this.date,
    this.items = const [],
    this.imageBytes,
  });
}

class ReceiptScannerService {
  final ImagePicker _picker = ImagePicker();

  static String _normalizeCurrency(String? raw) {
    if (raw == null || raw.trim().isEmpty) return 'USD';
    final s = raw.trim().toUpperCase();
    if (s == r'$' || s.contains('USD') || s.contains('DOLLAR')) return 'USD';
    if (s == 'RS' || s == 'PKR' || s.contains('RUPEE')) return 'PKR';
    if (s == '€' || s.contains('EUR')) return 'EUR';
    if (s == '£' || s.contains('GBP') || s.contains('POUND')) return 'GBP';
    if (s.contains('CAD') || s == r'C$') return 'CAD';
    if (s.contains('AUD') || s == r'A$') return 'AUD';
    if (s == '₹' || s.contains('INR')) return 'INR';
    if (s.contains('AED') || s.contains('DIRHAM')) return 'AED';
    if (s.contains('SAR') || s.contains('RIYAL')) return 'SAR';
    final cleaned = s.replaceAll(RegExp(r'[^A-Z]'), '');
    return cleaned.isEmpty ? 'USD' : cleaned;
  }

  Future<XFile?> pickImageOnly() async {
    try {
      return await _picker.pickImage(
        source: ImageSource.camera,
        imageQuality: 75,
        maxWidth: 1200,
        maxHeight: 1800,
      );
    } on PlatformException catch (e) {
      debugPrint('[ReceiptScannerService] Camera permission/platform error: ${e.code} - ${e.message}');
      return null;
    } catch (e) {
      debugPrint('[ReceiptScannerService] Unexpected error picking image from camera: $e');
      return null;
    }
  }

  Future<ReceiptData?> processImageOnly(XFile image) async {
    Uint8List? imageBytes;
    try {
      imageBytes = await image.readAsBytes();
      final base64Image = base64Encode(imageBytes);

      final parts = [
        {
          'text': 'You are an expert AI receipt auditor for SettleSmart. '
              'Analyze this receipt image thoroughly and extract all purchased details. '
              '1. "merchantName": The business, store, or vendor name. '
              '2. "date": Date in YYYY-MM-DD format (or leave empty if unreadable). '
              '3. "currency": Currency code (e.g. "USD", "PKR", "EUR", "GBP", "CAD") detected from symbols (\$ is USD, Rs or PKR is PKR, € is EUR, £ is GBP) or text on receipt. '
              '4. "subtotal": Subtotal before tax/tip/discount. '
              '5. "tax": Tax amount (e.g. sales tax, VAT, GST). '
              '6. "totalAmount": The final net/grand total charged to the customer after all discounts, markdowns, savings, and taxes. Extract the exact final payable number without performing manual math. '
              '7. "items": A list of all individual purchased line items and extra fees charged (e.g. "FBR POS Service Fee", "Bag Charge", "Service Fee"). For each item: '
              '   - "name": Clean item or fee description (e.g. "Cotton T-Shirt", "CRAFT Bag", "FBR POS Service Fee"). '
              '   - "amount": Exact net price paid for this item or fee after any discount (as a decimal number, e.g. 39.98). '
              '   - "category": Choose the single best category from: ["Groceries", "Dining", "Transport", "Utilities", "Entertainment", "Shopping", "Health", "Rent", "Tax", "Other"]. Assign "Tax" to statutory fees and POS surcharges. '
              '   - "quantity": Number of units (default 1). '
              'CRITICAL INSTRUCTIONS ON DISCOUNTS AND TOTALS: '
              '- If an item has an original price and a discount or markdown (e.g. Price: 7500, Discount: 4000, Net: 3500), the item amount MUST be the net discounted price paid (3500), NOT the pre-discount price. '
              '- NEVER list discounts, coupons, promos, savings, markdowns, or vouchers as positive items. Discounts reduce expenses, they are not purchases! '
              '- DO NOT include payment tenders like "Cash", "Change", "Change Due", "Balance Due", "Paid", "Visa", "Mastercard", "Subtotal", or "Total" as items. '
              '- If taxes (GST/VAT) are already included in the item prices (tax-inclusive), do not add tax as a separate line item. '
              '- DO NOT round any prices. Keep exact numbers with all decimal places (e.g. 39.98, 49.99, 7.65). '
              '- Return ONLY a valid JSON object with no markdown formatting, no code fences. '
              'Format: {"merchantName": "string", "date": "YYYY-MM-DD", "currency": "USD", "subtotal": number, "tax": number, "totalAmount": number, "items": [{"name": "string", "amount": number, "category": "string", "quantity": number}]}'
        },
        {
          'inlineData': {
            'mimeType': 'image/jpeg',
            'data': base64Image,
          }
        }
      ];

      final text = await GeminiService.generateJson(parts: parts);

      if (text.isEmpty) {
        throw Exception('AI returned an empty response. Try a clearer photo.');
      }

      // Clean and parse the JSON response
      final cleaned = text.replaceAll('```json', '').replaceAll('```', '').trim();
      final data = jsonDecode(cleaned) as Map<String, dynamic>;

      double total = 0.0;
      if (data['totalAmount'] != null) {
        total = double.tryParse(data['totalAmount'].toString()) ?? 0.0;
      }
      double subtotal = 0.0;
      if (data['subtotal'] != null) {
        subtotal = double.tryParse(data['subtotal'].toString()) ?? 0.0;
      }
      double tax = 0.0;
      if (data['tax'] != null) {
        tax = double.tryParse(data['tax'].toString()) ?? 0.0;
      }
      final currency = _normalizeCurrency(data['currency']?.toString());

      final rawItems = data['items'];
      final List<ReceiptItem> items = [];
      if (rawItems is List) {
        for (final item in rawItems) {
          if (item is Map) {
            items.add(ReceiptItem.fromJson(Map<String, dynamic>.from(item)));
          }
        }
      }

      // 1. Remove payment tenders / summary lines if mistakenly included in items
      final paymentKeywords = [
        'cash', 'change', 'change given', 'change due', 'balance due', 'tender',
        'credit card', 'debit card', 'visa', 'mastercard', 'amex', 'subtotal',
        'sub total', 'grand total', 'net payable', 'gross total', 'total amount',
        'amount paid', 'paid', 'total bill'
      ];
      items.removeWhere((item) {
        final lower = item.name.trim().toLowerCase();
        return paymentKeywords.contains(lower) || lower == 'total';
      });

      // 2. Process discount/markdown items:
      // If any item is named "Discount", "Markdown", "Coupon", "Promo", "Savings", "Voucher", etc.,
      // or has a negative amount, absorb it into the preceding or largest item.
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

        // Find candidate item to absorb discount (prefer the item immediately preceding the discount line)
        int targetIdx = idx - 1;
        if (targetIdx < 0 || targetIdx >= items.length) {
          int highestIdx = -1;
          double maxPrice = 0;
          for (int j = 0; j < items.length; j++) {
            if (items[j].amount > maxPrice) {
              maxPrice = items[j].amount;
              highestIdx = j;
            }
          }
          targetIdx = highestIdx;
        }

        if (targetIdx >= 0 && targetIdx < items.length) {
          final target = items[targetIdx];
          final newAmount = target.amount - discountAmount;
          target.amount = newAmount > 0.01 ? double.parse(newAmount.toStringAsFixed(2)) : 0.01;
        }
      }

      // 3. Tax reconciliation: Only add synthetic tax item if:
      // a) tax is charged on receipt (> 0)
      // b) items do not already contain a tax line
      // c) tax is not already inclusive in line items (i.e. itemsSum + tax <= total + 1.0)
      final itemsSum = items.fold(0.0, (sum, i) => sum + (i.amount * i.quantity));
      final hasTaxItem = items.any((i) => i.name.toLowerCase().contains('tax') || i.category.toLowerCase() == 'tax');
      if (tax > 0 && !hasTaxItem) {
        final wouldExceedTotal = total > 0 && (itemsSum + tax > total + 1.0);
        final alreadyMatchesOrExceedsTotal = total > 0 && (itemsSum >= total - 0.5);
        if (!wouldExceedTotal && !alreadyMatchesOrExceedsTotal) {
          items.add(ReceiptItem(
            name: 'Tax',
            amount: tax,
            category: 'Tax',
            quantity: 1,
          ));
        }
      }

      // 4. Statutory Fee / POS Fee reconciliation:
      // If items total is slightly less than total payable by a statutory fee (e.g., Rs 1 FBR POS Service Fee or small surcharge),
      // add it as a fee item so itemized subtotal matches the bill payable exactly.
      final currentSum = items.fold(0.0, (sum, i) => sum + (i.amount * i.quantity));
      if (total > 0 && (total - currentSum > 0.05) && (total - currentSum <= 5.0)) {
        final fee = double.parse((total - currentSum).toStringAsFixed(2));
        items.add(ReceiptItem(
          name: 'FBR POS / Service Fee',
          amount: fee,
          category: 'Tax',
          quantity: 1,
        ));
      }

      // 5. If single line item extracted and its price exceeds receipt total (e.g. pre-discount was extracted)
      if (total > 0 && items.length == 1 && items.first.amount > total + 0.5) {
        items.first.amount = total;
      }

      // Fallback: If no line items extracted but total exists, synthesize 1 line item
      if (items.isEmpty && total > 0) {
        items.add(ReceiptItem(
          name: data['merchantName']?.toString().trim() ?? 'Store Purchase',
          amount: total,
          category: 'Shopping',
          quantity: 1,
        ));
      }

      return ReceiptData(
        totalAmount: total,
        subtotal: subtotal,
        tax: tax,
        currency: currency,
        merchantName: data['merchantName']?.toString().trim() ?? 'Store Receipt',
        date: data['date']?.toString().trim() ?? '',
        items: items,
        imageBytes: imageBytes,
      );
    } on GeminiServiceException {
      throw Exception('AI service is temporarily busy. Please try scanning again in a moment.');
    } catch (e) {
      if (e is Exception) rethrow;
      throw Exception('Failed to process receipt: ${e.toString()}');
    } finally {
      try {
        File(image.path).deleteSync();
      } catch (_) {}
    }
  }

  Future<ReceiptData?> scanReceipt() async {
    final XFile? image = await pickImageOnly();
    if (image == null) return null;
    return processImageOnly(image);
  }
}
