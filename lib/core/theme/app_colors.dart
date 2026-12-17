import 'package:flutter/material.dart';

class AppColors {
  AppColors._();

  static const Color seedColor = Color(0xFF2E7D32); // Forest Green

  // Premium Accent Tokens
  static const Color accentGold = Color(0xFFD4AF37);
  static const Color accentMint = Color(0xFF34D399);
  static const Color neonGreen = Color(0xFF68E187);
  static const Color debtGreen = Color(0xFF4ADE80);
  static const Color debtRed = Color(0xFFF87171);

  // Expense Category Colors
  static const Color categoryGroceries = Color(0xFF4CAF50);
  static const Color categoryDining = Color(0xFFFF9800);
  static const Color categoryUtilities = Color(0xFF2196F3);
  static const Color categoryRent = Color(0xFF9C27B0);
  static const Color categoryTransportation = Color(0xFFF44336);
  static const Color categoryEntertainment = Color(0xFFE91E63);
  static const Color categoryHealthcare = Color(0xFF00BCD4);
  static const Color categoryShopping = Color(0xFFFFC107);
  static const Color categoryTax = Color(0xFF0EA5E9);
  static const Color categoryPersonal = Color(0xFF673AB7);
  static const Color categoryHousehold = Color(0xFF795548);
  static const Color categoryOther = Color(0xFF9E9E9E);

  /// Centralized category color lookup
  static Color getCategoryColor(String? category) {
    switch (category?.toLowerCase().trim()) {
      case 'groceries':
      case 'grocery':
      case 'food':
        return categoryGroceries;
      case 'settlement':
        return const Color(0xFF10B981);
      case 'dining':
      case 'dining out':
      case 'restaurant':
        return categoryDining;
      case 'utilities':
      case 'utility':
      case 'bills':
        return categoryUtilities;
      case 'rent':
      case 'housing':
        return categoryRent;
      case 'transportation':
      case 'transport':
      case 'travel':
      case 'fuel':
        return categoryTransportation;
      case 'entertainment':
        return categoryEntertainment;
      case 'healthcare':
      case 'health':
      case 'medical':
        return categoryHealthcare;
      case 'shopping':
        return categoryShopping;
      case 'tax':
      case 'taxes':
      case 'surcharge':
      case 'extra charges':
      case 'tax / surcharge':
      case 'tax/surcharge':
        return categoryTax;
      case 'personal':
        return categoryPersonal;
      case 'household':
        return categoryHousehold;
      default:
        return categoryOther;
    }
  }

  /// Centralized category icon lookup
  static IconData getCategoryIcon(String? category) {
    switch (category?.toLowerCase().trim()) {
      case 'groceries':
      case 'grocery':
      case 'food':
        return Icons.shopping_cart_rounded;
      case 'settlement':
        return Icons.handshake_rounded;
      case 'dining':
      case 'dining out':
      case 'restaurant':
        return Icons.restaurant_rounded;
      case 'utilities':
      case 'utility':
      case 'bills':
        return Icons.bolt_rounded;
      case 'rent':
      case 'housing':
        return Icons.home_rounded;
      case 'transportation':
      case 'transport':
      case 'travel':
      case 'fuel':
        return Icons.directions_car_rounded;
      case 'entertainment':
        return Icons.movie_rounded;
      case 'healthcare':
      case 'health':
      case 'medical':
        return Icons.favorite_rounded;
      case 'shopping':
        return Icons.shopping_bag_rounded;
      case 'tax':
      case 'taxes':
      case 'surcharge':
      case 'extra charges':
      case 'tax / surcharge':
      case 'tax/surcharge':
        return Icons.receipt_long_rounded;
      case 'personal':
        return Icons.person_rounded;
      case 'household':
        return Icons.chair_rounded;
      default:
        return Icons.receipt_long_rounded;
    }
  }

  // Premium Shadow System
  static List<BoxShadow> shadowLevel1(Brightness brightness) => [
    BoxShadow(
      color: brightness == Brightness.dark
          ? Colors.black.withValues(alpha: 0.2)
          : Colors.black.withValues(alpha: 0.12),
      blurRadius: 8,
      offset: const Offset(0, 2),
    ),
  ];

  static List<BoxShadow> shadowLevel2(Brightness brightness) => [
    BoxShadow(
      color: brightness == Brightness.dark
          ? Colors.black.withValues(alpha: 0.3)
          : Colors.black.withValues(alpha: 0.22),
      blurRadius: 16,
      offset: const Offset(0, 4),
    ),
    BoxShadow(
      color: brightness == Brightness.dark
          ? Colors.black.withValues(alpha: 0.15)
          : Colors.black.withValues(alpha: 0.10),
      blurRadius: 4,
      offset: const Offset(0, 1),
    ),
  ];

  static List<BoxShadow> shadowLevel3(Color primaryColor, Brightness brightness) => [
    BoxShadow(
      color: brightness == Brightness.dark
          ? primaryColor.withValues(alpha: 0.2)
          : primaryColor.withValues(alpha: 0.12),
      blurRadius: 24,
      offset: const Offset(0, 8),
    ),
    BoxShadow(
      color: brightness == Brightness.dark
          ? Colors.black.withValues(alpha: 0.2)
          : Colors.black.withValues(alpha: 0.15),
      blurRadius: 8,
      offset: const Offset(0, 2),
    ),
  ];
}
