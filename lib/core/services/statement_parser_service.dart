import 'dart:convert';
import 'dart:io';
import 'package:file_picker/file_picker.dart';
import 'package:homehq/core/constants/category_constants.dart';
import 'package:homehq/core/services/gemini_service.dart';

class StatementTransaction {
  final String date;
  final String description;
  final double amount;
  final bool isDebit;
  final String category;

  StatementTransaction({
    required this.date,
    required this.description,
    required this.amount,
    required this.isDebit,
    this.category = 'Other',
  });

  factory StatementTransaction.fromJson(Map<String, dynamic> json) {
    double parseAmount(dynamic value) {
      if (value == null) return 0.0;
      if (value is num) return value.toDouble();
      if (value is String) return double.tryParse(value.replaceAll(RegExp(r'[^0-9\.]'), '')) ?? 0.0;
      return 0.0;
    }

    final rawDesc = json['description']?.toString() ?? 'Unknown';
    final isDebit = json['isDebit'] == true || json['isDebit'] == 'true';
    final rawCat = json['category']?.toString();

    String effectiveCategory = 'Other';
    if (rawCat != null && rawCat.trim().isNotEmpty) {
      effectiveCategory = ExpenseCategoryExtension.normalize(rawCat.trim());
    }
    if (effectiveCategory == 'Other') {
      effectiveCategory = predictCategory(rawDesc, isDebit: isDebit);
    }

    return StatementTransaction(
      date: json['date']?.toString() ?? '',
      description: rawDesc,
      amount: parseAmount(json['amount']),
      isDebit: isDebit,
      category: effectiveCategory,
    );
  }

  static String predictCategory(String description, {bool isDebit = true}) {
    if (!isDebit) return 'Other';
    final desc = description.toLowerCase();

    // Groceries
    if (desc.contains('mart') ||
        desc.contains('grocer') ||
        desc.contains('departmental') ||
        desc.contains('super') ||
        desc.contains('store') ||
        desc.contains('bazaar') ||
        desc.contains('meat') ||
        desc.contains('milk') ||
        desc.contains('dairy')) {
      return 'Groceries';
    }

    // Dining & Food
    if (desc.contains('restaurant') ||
        desc.contains('cafe') ||
        desc.contains('coffee') ||
        desc.contains('burger') ||
        desc.contains('pizza') ||
        desc.contains('tea') ||
        desc.contains('bakery') ||
        desc.contains('bake') ||
        desc.contains('sweet') ||
        desc.contains('dine') ||
        desc.contains('kitchen') ||
        desc.contains('food') ||
        desc.contains('mcdonald') ||
        desc.contains('kfc') ||
        desc.contains('subway')) {
      return 'Dining';
    }

    // Health & Personal Care / Saloon
    if (desc.contains('saloon') ||
        desc.contains('salon') ||
        desc.contains('hair') ||
        desc.contains('barber') ||
        desc.contains('spa') ||
        desc.contains('pharmacy') ||
        desc.contains('chemist') ||
        desc.contains('medical') ||
        desc.contains('medicine') ||
        desc.contains('clinic') ||
        desc.contains('doctor') ||
        desc.contains('hospital') ||
        desc.contains('dent')) {
      return 'Health';
    }

    // Transport & Fuel
    if (desc.contains('fuel') ||
        desc.contains('petrol') ||
        desc.contains('cng') ||
        desc.contains('diesel') ||
        desc.contains('uber') ||
        desc.contains('careem') ||
        desc.contains('indrive') ||
        desc.contains('bykea') ||
        desc.contains('cab') ||
        desc.contains('taxi') ||
        desc.contains('pso') ||
        desc.contains('shell') ||
        desc.contains('total') ||
        desc.contains('gas station')) {
      return 'Transport';
    }

    // Utilities & Bills
    if (desc.contains('electric') ||
        desc.contains('lesco') ||
        desc.contains('kelectric') ||
        desc.contains('k-electric') ||
        desc.contains('iesco') ||
        desc.contains('sui') ||
        desc.contains('gas bill') ||
        desc.contains('water') ||
        desc.contains('ptcl') ||
        desc.contains('nayatel') ||
        desc.contains('stormfiber') ||
        desc.contains('wifi') ||
        desc.contains('internet') ||
        desc.contains('telecom') ||
        desc.contains('jazz') ||
        desc.contains('telenor') ||
        desc.contains('zong') ||
        desc.contains('ufone') ||
        desc.contains('bill')) {
      return 'Utilities';
    }

    // Entertainment
    if (desc.contains('cinema') ||
        desc.contains('movie') ||
        desc.contains('netflix') ||
        desc.contains('spotify') ||
        desc.contains('game') ||
        desc.contains('gaming') ||
        desc.contains('steam') ||
        desc.contains('playstation') ||
        desc.contains('xbox') ||
        desc.contains('theatre')) {
      return 'Entertainment';
    }

    // Shopping
    if (desc.contains('shopping') ||
        desc.contains('daraz') ||
        desc.contains('amazon') ||
        desc.contains('aliexpress') ||
        desc.contains('cloth') ||
        desc.contains('shoes') ||
        desc.contains('outfit') ||
        desc.contains('mall') ||
        desc.contains('apparel')) {
      return 'Shopping';
    }

    // Rent & Housing
    if (desc.contains('rent') ||
        desc.contains('flat') ||
        desc.contains('apartment') ||
        desc.contains('landlord') ||
        desc.contains('estate') ||
        desc.contains('housing') ||
        desc.contains('maintenance')) {
      return 'Rent';
    }

    // Taxes & Surcharges
    if ((desc.contains('tax') && !desc.contains('taxi')) ||
        desc.contains('surcharge') ||
        desc.contains('fed') ||
        desc.contains('fbr') ||
        desc.contains('withholding') ||
        desc.contains('service charge') ||
        desc.contains('duty') ||
        desc.contains('vat') ||
        desc.contains('gst')) {
      return 'Tax';
    }

    return 'Other';
  }
}

class StatementParserService {
  Future<List<StatementTransaction>> parseStatement(PlatformFile file) async {
    final isPdf = file.extension?.toLowerCase() == 'pdf';
    final isCsv = file.extension?.toLowerCase() == 'csv';

    if (!isPdf && !isCsv) {
      throw Exception('Unsupported file format. Please upload a PDF or CSV.');
    }

    final fileBytes = await File(file.path!).readAsBytes();

    String csvString = '';
    if (isCsv) {
      try {
        csvString = utf8.decode(fileBytes);
      } catch (_) {
        csvString = latin1.decode(fileBytes);
      }
    }

    final parts = <Map<String, dynamic>>[
      {
        'text': 'Analyze this bank statement. Extract all the transactions. '
            'For each transaction, extract the Date (strictly in YYYY-MM-DD format), '
            'the Amount, whether it was money going out (isDebit = true) or money coming in (isDebit = false), '
            'and intelligently predict the Category from: Groceries, Dining, Transport, Utilities, Entertainment, Shopping, Health, Rent, Tax, Other. '
            'CRITICAL INSTRUCTION FOR DESCRIPTION: Clean up and shorten the description. Remove banking filler words like "Outgoing fund transfer to", "Incoming fund transfer from", "Paid to", "POS", or account numbers/bank names. '
            'Make it concise and human-readable (e.g., "Sheharyar Akhtar" instead of "Outgoing fund transfer to Sheharyar Akhtar easypaisa Bank-9934"). '
            'Return ONLY a valid JSON array containing objects with these exact keys: "date", "description", "amount", "isDebit", "category". '
            'Do NOT include any extra text, no markdown, no code fences. Just a raw JSON array of objects.'
      },
      if (isPdf)
        {
          'inlineData': {
            'mimeType': 'application/pdf',
            'data': base64Encode(fileBytes),
          }
        }
      else
        {
          'text': '\n\nCSV Data:\n$csvString'
        }
    ];

    try {
      final text = await GeminiService.generateJson(
        parts: parts,
        timeout: const Duration(seconds: 40),
      );

      if (text.isEmpty) {
        throw Exception('Received empty response from AI.');
      }

      final cleaned = text.replaceAll('```json', '').replaceAll('```', '').trim();
      final dynamic parsed = jsonDecode(cleaned);
      List<dynamic> jsonList;
      if (parsed is List) {
        jsonList = parsed;
      } else if (parsed is Map) {
        final candidate = parsed.values.firstWhere(
          (v) => v is List,
          orElse: () => <dynamic>[],
        );
        jsonList = candidate as List<dynamic>;
      } else {
        jsonList = [];
      }

      if (jsonList.isEmpty && isCsv && csvString.isNotEmpty) {
        final localParsed = _parseCsvLocally(csvString);
        if (localParsed.isNotEmpty) return localParsed;
      }

      return jsonList.map((e) => StatementTransaction.fromJson(e as Map<String, dynamic>)).toList();
    } on GeminiServiceException {
      // If AI fails and we have CSV, run local CSV fallback parser seamlessly
      if (isCsv && csvString.isNotEmpty) {
        final local = _parseCsvLocally(csvString);
        if (local.isNotEmpty) return local;
      }
      throw Exception('Unable to import statement: AI servers are momentarily busy. Please try again in a few moments, or upload a CSV export from your bank.');
    } catch (e) {
      if (isCsv && csvString.isNotEmpty) {
        final local = _parseCsvLocally(csvString);
        if (local.isNotEmpty) return local;
      }
      if (e is Exception) rethrow;
      throw Exception('Failed to parse bank statement: ${e.toString()}');
    }
  }

  /// Client-side robust CSV fallback parser in case AI service is unavailable
  List<StatementTransaction> _parseCsvLocally(String csv) {
    final lines = csv.split(RegExp(r'\r?\n')).where((l) => l.trim().isNotEmpty).toList();
    if (lines.length < 2) return [];

    // Parse header to find date, description, amount/debit/credit column indices
    final header = lines.first.toLowerCase().split(RegExp(r'[,;\t]'));
    int dateCol = -1;
    int descCol = -1;
    int amountCol = -1;
    int debitCol = -1;
    int creditCol = -1;

    for (int i = 0; i < header.length; i++) {
      final h = header[i].trim().replaceAll('"', '').replaceAll("'", '');
      if (h.contains('date') && dateCol == -1) dateCol = i;
      if ((h.contains('desc') || h.contains('detail') || h.contains('particular') || h.contains('narrat') || h.contains('memo') || h.contains('party') || h.contains('title')) && descCol == -1) {
        descCol = i;
      }
      if (h.contains('debit') && debitCol == -1) debitCol = i;
      if (h.contains('credit') && creditCol == -1) creditCol = i;
      if ((h.contains('amount') || h.contains('total')) && amountCol == -1) amountCol = i;
    }

    if (descCol == -1 && header.length > 1) descCol = 1;
    if (amountCol == -1 && debitCol == -1 && header.length > 2) amountCol = 2;

    final result = <StatementTransaction>[];

    for (int rowIdx = 1; rowIdx < lines.length; rowIdx++) {
      final line = lines[rowIdx].trim();
      if (line.isEmpty) continue;
      final cols = line.split(RegExp(r'[,;\t]')).map((c) => c.trim().replaceAll('"', '').replaceAll("'", '')).toList();

      String dateStr = DateTime.now().toIso8601String().split('T').first;
      if (dateCol != -1 && dateCol < cols.length && cols[dateCol].isNotEmpty) {
        dateStr = cols[dateCol];
      }

      String desc = 'Transaction #$rowIdx';
      if (descCol != -1 && descCol < cols.length && cols[descCol].isNotEmpty) {
        desc = cols[descCol];
      }

      double amount = 0.0;
      bool isDebit = true;

      if (debitCol != -1 && debitCol < cols.length && cols[debitCol].isNotEmpty) {
        final dVal = double.tryParse(cols[debitCol].replaceAll(RegExp(r'[^0-9\.]'), '')) ?? 0.0;
        if (dVal > 0) {
          amount = dVal;
          isDebit = true;
        }
      }

      if (amount == 0.0 && creditCol != -1 && creditCol < cols.length && cols[creditCol].isNotEmpty) {
        final cVal = double.tryParse(cols[creditCol].replaceAll(RegExp(r'[^0-9\.]'), '')) ?? 0.0;
        if (cVal > 0) {
          amount = cVal;
          isDebit = false;
        }
      }

      if (amount == 0.0 && amountCol != -1 && amountCol < cols.length) {
        final raw = cols[amountCol];
        isDebit = !raw.startsWith('+');
        amount = double.tryParse(raw.replaceAll(RegExp(r'[^0-9\.]'), '')) ?? 0.0;
      }

      if (amount > 0) {
        result.add(
          StatementTransaction(
            date: dateStr,
            description: desc,
            amount: amount,
            isDebit: isDebit,
            category: StatementTransaction.predictCategory(desc, isDebit: isDebit),
          ),
        );
      }
    }

    return result;
  }
}
