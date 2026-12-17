import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';
import 'package:hive_ce/hive.dart';
import 'package:homehq/features/household/presentation/bloc/household_bloc.dart';
import 'package:homehq/features/settings/presentation/bloc/settings_bloc.dart';
import 'package:homehq/features/expense/domain/entities/expense.dart';

class OriginalPaymentResolver {
  static ({double? amount, String? currency}) resolve(Expense expense) {
    if (expense.originalAmount != null &&
        expense.originalCurrency != null &&
        expense.originalAmount! > 0) {
      return (
        amount: expense.originalAmount,
        currency: normalizeCurrencyCode(expense.originalCurrency!),
      );
    }

    final notes = expense.notes;
    if (notes != null && notes.isNotEmpty) {
      final match = RegExp(
        r'Paid in\s+([A-Za-z]{3}|\$|Rs|€|£)\s*([\d\.,]+)',
        caseSensitive: false,
      ).firstMatch(notes);

      if (match != null) {
        final currRaw = match.group(1);
        final amtRaw = match.group(2)?.replaceAll(',', '');
        final parsedAmt = double.tryParse(amtRaw ?? '');
        if (parsedAmt != null && parsedAmt > 0 && currRaw != null) {
          return (
            amount: parsedAmt,
            currency: normalizeCurrencyCode(currRaw),
          );
        }
      }

      // Check itemized lines in notes (e.g. "• Item - $8.96")
      final itemMatch = RegExp(r'[\$€£]\s*([\d\.,]+)').firstMatch(notes);
      if (itemMatch != null) {
        final rawSymbol = itemMatch.group(0)?[0];
        final curr = rawSymbol == '\$'
            ? 'USD'
            : (rawSymbol == '€'
                ? 'EUR'
                : (rawSymbol == '£' ? 'GBP' : null));
        final amt = double.tryParse(itemMatch.group(1)?.replaceAll(',', '') ?? '');
        if (curr != null) {
          return (amount: amt, currency: curr);
        }
      }
    }

    return (amount: null, currency: null);
  }

  static String normalizeCurrencyCode(String raw) {
    final s = raw.trim().toUpperCase();
    if (s == r'$' || s.contains('USD') || s.contains('DOLLAR')) return 'USD';
    if (s == 'RS' || s == 'PKR' || s.contains('RUPEE')) return 'PKR';
    if (s == '€' || s.contains('EUR')) return 'EUR';
    if (s == '£' || s.contains('GBP') || s.contains('POUND')) return 'GBP';
    return s;
  }
}

String? _cachedCurrencyCode;
NumberFormat? _cachedCompactFormatter;
NumberFormat? _cachedCurrencyFormatter;

String? _cachedPersonalCurrencyCode;
NumberFormat? _cachedPersonalFormatter;
NumberFormat? _cachedPersonalCompactFormatter;

extension CurrencyExtension on BuildContext {
  String get activeCurrencyCode {
    try {
      final householdState = watch<HouseholdBloc>().state;
      final settingsState = watch<SettingsBloc>().state;
      
      if (householdState is HouseholdsLoaded && householdState.activeHouseholdId != null) {
        try {
          final active = householdState.households.firstWhere((h) => h.id == householdState.activeHouseholdId);
          if (active.name != 'Personal' && active.id != 'demo') {
            return active.currency;
          }
        } catch (_) {}
      }
      return settingsState.currencyCode;
    } catch (_) {
      try {
        if (Hive.isBoxOpen('settings_box')) {
          return Hive.box<dynamic>('settings_box').get('currencyCode', defaultValue: 'USD') as String;
        }
      } catch (_) {}
      return _cachedCurrencyCode ?? 'USD';
    }
  }

  NumberFormat get compactCurrencyFormatter {
    final code = activeCurrencyCode;
    if (_cachedCurrencyCode == code && _cachedCompactFormatter != null) {
      return _cachedCompactFormatter!;
    }
    _cachedCurrencyCode = code;
    _cachedCompactFormatter = NumberFormat.compactSimpleCurrency(name: code);
    
    // Also invalidate currencyFormatter since currency code changed
    final format = NumberFormat.simpleCurrency(name: code);
    format.maximumFractionDigits = 2;
    format.minimumFractionDigits = 0;
    _cachedCurrencyFormatter = format;
    
    return _cachedCompactFormatter!;
  }

  NumberFormat get currencyFormatter {
    final code = activeCurrencyCode;
    if (_cachedCurrencyCode == code && _cachedCurrencyFormatter != null) {
      return _cachedCurrencyFormatter!;
    }
    _cachedCurrencyCode = code;
    final format = NumberFormat.simpleCurrency(name: code);
    format.maximumFractionDigits = 2;
    format.minimumFractionDigits = 0;
    _cachedCurrencyFormatter = format;
    
    // Also invalidate compactCurrencyFormatter since currency code changed
    _cachedCompactFormatter = NumberFormat.compactSimpleCurrency(name: code);
    
    return _cachedCurrencyFormatter!;
  }

  String get personalCurrencyCode {
    try {
      final settingsState = watch<SettingsBloc>().state;
      return settingsState.currencyCode;
    } catch (_) {
      try {
        return read<SettingsBloc>().state.currencyCode;
      } catch (_) {
        return _cachedPersonalCurrencyCode ?? 'USD';
      }
    }
  }

  NumberFormat get personalCurrencyFormatter {
    String code = 'USD';
    try {
      final settingsState = watch<SettingsBloc>().state;
      code = settingsState.currencyCode;
    } catch (_) {
      try {
        code = read<SettingsBloc>().state.currencyCode;
      } catch (_) {
        code = _cachedPersonalCurrencyCode ?? 'USD';
      }
    }
    if (_cachedPersonalCurrencyCode == code && _cachedPersonalFormatter != null) {
      return _cachedPersonalFormatter!;
    }
    _cachedPersonalCurrencyCode = code;
    final format = NumberFormat.simpleCurrency(name: code);
    format.maximumFractionDigits = 2;
    format.minimumFractionDigits = 0;
    _cachedPersonalFormatter = format;

    // Invalidate personal compact formatter as well
    _cachedPersonalCompactFormatter = NumberFormat.compactSimpleCurrency(name: code);

    return _cachedPersonalFormatter!;
  }

  NumberFormat get personalCompactCurrencyFormatter {
    String code = 'USD';
    try {
      final settingsState = watch<SettingsBloc>().state;
      code = settingsState.currencyCode;
    } catch (_) {
      try {
        code = read<SettingsBloc>().state.currencyCode;
      } catch (_) {
        code = _cachedPersonalCurrencyCode ?? 'USD';
      }
    }
    if (_cachedPersonalCurrencyCode == code && _cachedPersonalCompactFormatter != null) {
      return _cachedPersonalCompactFormatter!;
    }
    _cachedPersonalCurrencyCode = code;
    _cachedPersonalCompactFormatter = NumberFormat.compactSimpleCurrency(name: code);

    // Invalidate personal regular formatter as well
    final format = NumberFormat.simpleCurrency(name: code);
    format.maximumFractionDigits = 2;
    format.minimumFractionDigits = 0;
    _cachedPersonalFormatter = format;

    return _cachedPersonalCompactFormatter!;
  }
}
