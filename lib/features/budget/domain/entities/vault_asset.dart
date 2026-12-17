import 'package:flutter/material.dart';

enum WarrantyStatus {
  active,
  expiringSoon,
  expired,
  lifetime,
}

class MaintenanceReminder {
  final String id;
  final String title;
  final int frequencyMonths;
  final DateTime nextDueDate;
  final bool isCompleted;

  const MaintenanceReminder({
    required this.id,
    required this.title,
    required this.frequencyMonths,
    required this.nextDueDate,
    this.isCompleted = false,
  });

  MaintenanceReminder copyWith({
    String? id,
    String? title,
    int? frequencyMonths,
    DateTime? nextDueDate,
    bool? isCompleted,
  }) {
    return MaintenanceReminder(
      id: id ?? this.id,
      title: title ?? this.title,
      frequencyMonths: frequencyMonths ?? this.frequencyMonths,
      nextDueDate: nextDueDate ?? this.nextDueDate,
      isCompleted: isCompleted ?? this.isCompleted,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'title': title,
    'frequency_months': frequencyMonths,
    'next_due_date': nextDueDate.toIso8601String(),
    'is_completed': isCompleted,
  };

  factory MaintenanceReminder.fromJson(Map<String, dynamic> json) {
    return MaintenanceReminder(
      id: json['id'] as String? ?? '',
      title: json['title'] as String? ?? '',
      frequencyMonths: (json['frequency_months'] as num?)?.toInt() ?? 6,
      nextDueDate: json['next_due_date'] != null
          ? DateTime.tryParse(json['next_due_date'].toString()) ?? DateTime.now()
          : DateTime.now(),
      isCompleted: json['is_completed'] as bool? ?? false,
    );
  }
}

class MaintenanceLog {
  final String id;
  final DateTime date;
  final String serviceType;
  final double cost;
  final String provider;
  final String notes;

  const MaintenanceLog({
    required this.id,
    required this.date,
    required this.serviceType,
    this.cost = 0.0,
    this.provider = '',
    this.notes = '',
  });

  Map<String, dynamic> toJson() => {
    'id': id,
    'date': date.toIso8601String(),
    'service_type': serviceType,
    'cost': cost,
    'provider': provider,
    'notes': notes,
  };

  factory MaintenanceLog.fromJson(Map<String, dynamic> json) {
    return MaintenanceLog(
      id: json['id'] as String? ?? '',
      date: json['date'] != null
          ? DateTime.tryParse(json['date'].toString()) ?? DateTime.now()
          : DateTime.now(),
      serviceType: json['service_type'] as String? ?? '',
      cost: (json['cost'] as num?)?.toDouble() ?? 0.0,
      provider: json['provider'] as String? ?? '',
      notes: json['notes'] as String? ?? '',
    );
  }
}

class VaultAsset {
  final String id;
  final String householdId;
  final String userId;
  final String name;
  final String category;
  final String brand;
  final String modelNumber;
  final String serialNumber;
  final double purchasePrice;
  final String currency;
  final DateTime purchaseDate;
  final int warrantyDurationMonths; // 0 = Lifetime
  final DateTime? warrantyExpiryDate;
  final String? receiptImagePath;
  final String? storeName;
  final String? notes;
  final String? warrantyNotes;
  final String? supportPhone;
  final String? supportEmail;
  final String? supportUrl;
  final List<MaintenanceReminder> reminders;
  final List<MaintenanceLog> maintenanceLogs;
  final DateTime createdAt;
  final DateTime updatedAt;

  const VaultAsset({
    required this.id,
    required this.householdId,
    required this.userId,
    required this.name,
    this.category = 'Appliances',
    this.brand = '',
    this.modelNumber = '',
    this.serialNumber = '',
    this.purchasePrice = 0.0,
    this.currency = 'USD',
    required this.purchaseDate,
    this.warrantyDurationMonths = 12,
    this.warrantyExpiryDate,
    this.receiptImagePath,
    this.storeName,
    this.notes,
    this.warrantyNotes,
    this.supportPhone,
    this.supportEmail,
    this.supportUrl,
    this.reminders = const [],
    this.maintenanceLogs = const [],
    required this.createdAt,
    required this.updatedAt,
  });

  bool get isLifetime => warrantyDurationMonths <= 0;

  DateTime get calculatedExpiryDate {
    if (warrantyExpiryDate != null) return warrantyExpiryDate!;
    if (isLifetime) return DateTime(2099, 12, 31);
    return DateTime(
      purchaseDate.year,
      purchaseDate.month + warrantyDurationMonths,
      purchaseDate.day,
    );
  }

  int get daysRemaining {
    if (isLifetime) return 9999;
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final expiry = DateTime(
      calculatedExpiryDate.year,
      calculatedExpiryDate.month,
      calculatedExpiryDate.day,
    );
    return expiry.difference(today).inDays;
  }

  WarrantyStatus get warrantyStatus {
    if (isLifetime) return WarrantyStatus.lifetime;
    final days = daysRemaining;
    if (days < 0) return WarrantyStatus.expired;
    if (days <= 30) return WarrantyStatus.expiringSoon;
    return WarrantyStatus.active;
  }

  String get warrantyStatusLabel {
    switch (warrantyStatus) {
      case WarrantyStatus.lifetime:
        return 'Lifetime Warranty';
      case WarrantyStatus.expired:
        return 'Warranty Expired';
      case WarrantyStatus.expiringSoon:
        final days = daysRemaining;
        return days == 0 ? 'Expires Today' : 'Expires in $days ${days == 1 ? 'day' : 'days'}';
      case WarrantyStatus.active:
        final days = daysRemaining;
        if (days > 365) {
          final years = (days / 365.25).toStringAsFixed(1);
          return '$years years remaining';
        }
        if (days > 60) {
          final months = (days / 30.4).round();
          return '$months months remaining';
        }
        return '$days days remaining';
    }
  }

  Color get statusColor {
    switch (warrantyStatus) {
      case WarrantyStatus.lifetime:
        return const Color(0xFF6366F1); // Indigo
      case WarrantyStatus.active:
        return const Color(0xFF10B981); // Emerald Green
      case WarrantyStatus.expiringSoon:
        return const Color(0xFFF59E0B); // Amber
      case WarrantyStatus.expired:
        return const Color(0xFF94A3B8); // Slate Grey
    }
  }

  IconData get categoryIcon {
    switch (category.toLowerCase()) {
      case 'appliances':
      case 'appliance':
        return Icons.kitchen_rounded;
      case 'electronics':
        return Icons.devices_rounded;
      case 'vehicles':
      case 'vehicle':
        return Icons.directions_car_rounded;
      case 'furniture':
        return Icons.chair_rounded;
      case 'home systems':
      case 'hvac':
      case 'plumbing':
        return Icons.hvac_rounded;
      case 'tools':
      case 'hardware':
        return Icons.handyman_rounded;
      default:
        return Icons.inventory_2_rounded;
    }
  }

  VaultAsset copyWith({
    String? id,
    String? householdId,
    String? userId,
    String? name,
    String? category,
    String? brand,
    String? modelNumber,
    String? serialNumber,
    double? purchasePrice,
    String? currency,
    DateTime? purchaseDate,
    int? warrantyDurationMonths,
    DateTime? warrantyExpiryDate,
    String? receiptImagePath,
    String? storeName,
    String? notes,
    String? warrantyNotes,
    String? supportPhone,
    String? supportEmail,
    String? supportUrl,
    List<MaintenanceReminder>? reminders,
    List<MaintenanceLog>? maintenanceLogs,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return VaultAsset(
      id: id ?? this.id,
      householdId: householdId ?? this.householdId,
      userId: userId ?? this.userId,
      name: name ?? this.name,
      category: category ?? this.category,
      brand: brand ?? this.brand,
      modelNumber: modelNumber ?? this.modelNumber,
      serialNumber: serialNumber ?? this.serialNumber,
      purchasePrice: purchasePrice ?? this.purchasePrice,
      currency: currency ?? this.currency,
      purchaseDate: purchaseDate ?? this.purchaseDate,
      warrantyDurationMonths: warrantyDurationMonths ?? this.warrantyDurationMonths,
      warrantyExpiryDate: warrantyExpiryDate ?? this.warrantyExpiryDate,
      receiptImagePath: receiptImagePath ?? this.receiptImagePath,
      storeName: storeName ?? this.storeName,
      notes: notes ?? this.notes,
      warrantyNotes: warrantyNotes ?? this.warrantyNotes,
      supportPhone: supportPhone ?? this.supportPhone,
      supportEmail: supportEmail ?? this.supportEmail,
      supportUrl: supportUrl ?? this.supportUrl,
      reminders: reminders ?? this.reminders,
      maintenanceLogs: maintenanceLogs ?? this.maintenanceLogs,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}
