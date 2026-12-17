import 'package:flutter/material.dart';
import '../theme/app_colors.dart';

enum ExpenseCategory {
  groceries,
  utilities,
  rent,
  transport,
  entertainment,
  dining,
  health,
  shopping,
  tax,
  other;

  String get name {
    switch (this) {
      case ExpenseCategory.groceries:
        return 'Groceries';
      case ExpenseCategory.utilities:
        return 'Utilities';
      case ExpenseCategory.rent:
        return 'Rent';
      case ExpenseCategory.transport:
        return 'Transport';
      case ExpenseCategory.entertainment:
        return 'Entertainment';
      case ExpenseCategory.dining:
        return 'Dining';
      case ExpenseCategory.health:
        return 'Health';
      case ExpenseCategory.shopping:
        return 'Shopping';
      case ExpenseCategory.tax:
        return 'Tax';
      case ExpenseCategory.other:
        return 'Other';
    }
  }

  IconData get icon => AppColors.getCategoryIcon(name);

  Color get color => AppColors.getCategoryColor(name);
}

extension ExpenseCategoryExtension on ExpenseCategory {
  static String normalize(String? category) {
    if (category == null) return 'Other';
    final lower = category.trim().toLowerCase();
    if (lower == 'transportation' || lower == 'transport') return 'Transport';
    if (lower == 'dining out' || lower == 'dining') return 'Dining';
    if (lower == 'groceries' || lower == 'grocery') return 'Groceries';
    if (lower == 'utilities' || lower == 'utility') return 'Utilities';
    if (lower == 'entertainment') return 'Entertainment';
    if (lower == 'rent') return 'Rent';
    if (lower == 'health' || lower == 'healthcare') return 'Health';
    if (lower == 'shopping') return 'Shopping';
    if (lower == 'tax' ||
        lower == 'taxes' ||
        lower == 'surcharge' ||
        lower == 'extra charges' ||
        lower == 'tax / surcharge' ||
        lower == 'tax/surcharge') {
      return 'Tax';
    }
    return category.trim();
  }
}
