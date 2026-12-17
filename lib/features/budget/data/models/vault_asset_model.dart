import 'package:flutter/foundation.dart';
import '../../domain/entities/vault_asset.dart';

class VaultAssetModel extends VaultAsset {
  const VaultAssetModel({
    required super.id,
    required super.householdId,
    required super.userId,
    required super.name,
    super.category = 'Appliances',
    super.brand = '',
    super.modelNumber = '',
    super.serialNumber = '',
    super.purchasePrice = 0.0,
    super.currency = 'USD',
    required super.purchaseDate,
    super.warrantyDurationMonths = 12,
    super.warrantyExpiryDate,
    super.receiptImagePath,
    super.storeName,
    super.notes,
    super.warrantyNotes,
    super.supportPhone,
    super.supportEmail,
    super.supportUrl,
    super.reminders = const [],
    super.maintenanceLogs = const [],
    required super.createdAt,
    required super.updatedAt,
  });

  factory VaultAssetModel.fromEntity(VaultAsset entity) {
    return VaultAssetModel(
      id: entity.id,
      householdId: entity.householdId,
      userId: entity.userId,
      name: entity.name,
      category: entity.category,
      brand: entity.brand,
      modelNumber: entity.modelNumber,
      serialNumber: entity.serialNumber,
      purchasePrice: entity.purchasePrice,
      currency: entity.currency,
      purchaseDate: entity.purchaseDate,
      warrantyDurationMonths: entity.warrantyDurationMonths,
      warrantyExpiryDate: entity.warrantyExpiryDate,
      receiptImagePath: entity.receiptImagePath,
      storeName: entity.storeName,
      notes: entity.notes,
      warrantyNotes: entity.warrantyNotes,
      supportPhone: entity.supportPhone,
      supportEmail: entity.supportEmail,
      supportUrl: entity.supportUrl,
      reminders: entity.reminders,
      maintenanceLogs: entity.maintenanceLogs,
      createdAt: entity.createdAt,
      updatedAt: entity.updatedAt,
    );
  }

  factory VaultAssetModel.fromJson(Map<String, dynamic> json) {
    List<MaintenanceReminder> remindersList = [];
    if (json['reminders'] is List) {
      remindersList = (json['reminders'] as List)
          .map((item) => MaintenanceReminder.fromJson(Map<String, dynamic>.from(item as Map)))
          .toList();
    }

    List<MaintenanceLog> logsList = [];
    if (json['maintenance_logs'] is List) {
      logsList = (json['maintenance_logs'] as List)
          .map((item) => MaintenanceLog.fromJson(Map<String, dynamic>.from(item as Map)))
          .toList();
    }

    return VaultAssetModel(
      id: json['id'] as String? ?? '',
      householdId: json['household_id'] as String? ?? '',
      userId: json['user_id'] as String? ?? '',
      name: json['name'] as String? ?? '',
      category: json['category'] as String? ?? 'Appliances',
      brand: json['brand'] as String? ?? '',
      modelNumber: json['model_number'] as String? ?? '',
      serialNumber: json['serial_number'] as String? ?? '',
      purchasePrice: (json['purchase_price'] as num?)?.toDouble() ?? 0.0,
      currency: json['currency'] as String? ?? 'USD',
      purchaseDate: json['purchase_date'] != null
          ? DateTime.tryParse(json['purchase_date'].toString()) ?? DateTime.now()
          : DateTime.now(),
      warrantyDurationMonths: (json['warranty_duration_months'] as num?)?.toInt() ?? 12,
      warrantyExpiryDate: json['warranty_expiry_date'] != null
          ? DateTime.tryParse(json['warranty_expiry_date'].toString())
          : null,
      receiptImagePath: json['receipt_image_path'] as String?,
      storeName: json['store_name'] as String?,
      notes: json['notes'] as String?,
      warrantyNotes: json['warranty_notes'] as String?,
      supportPhone: json['support_phone'] as String?,
      supportEmail: json['support_email'] as String?,
      supportUrl: json['support_url'] as String?,
      reminders: remindersList,
      maintenanceLogs: logsList,
      createdAt: json['created_at'] != null
          ? DateTime.tryParse(json['created_at'].toString()) ?? DateTime.now()
          : DateTime.now(),
      updatedAt: json['updated_at'] != null
          ? DateTime.tryParse(json['updated_at'].toString()) ?? DateTime.now()
          : DateTime.now(),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'household_id': householdId,
      'user_id': userId,
      'name': name,
      'category': category,
      'brand': brand,
      'model_number': modelNumber,
      'serial_number': serialNumber,
      'purchase_price': purchasePrice,
      'currency': currency,
      'purchase_date': purchaseDate.toIso8601String(),
      'warranty_duration_months': warrantyDurationMonths,
      'warranty_expiry_date': warrantyExpiryDate?.toIso8601String(),
      'receipt_image_path': receiptImagePath,
      'store_name': storeName,
      'notes': notes,
      'warranty_notes': warrantyNotes,
      'support_phone': supportPhone,
      'support_email': supportEmail,
      'support_url': supportUrl,
      'reminders': reminders.map((r) => r.toJson()).toList(),
      'maintenance_logs': maintenanceLogs.map((l) => l.toJson()).toList(),
      'created_at': createdAt.toIso8601String(),
      'updated_at': updatedAt.toIso8601String(),
    };
  }

  factory VaultAssetModel.fromSupabase(Map<String, dynamic> map) {
    return VaultAssetModel.fromJson(map);
  }

  Map<String, dynamic> toSupabase() {
    return toJson();
  }
}
