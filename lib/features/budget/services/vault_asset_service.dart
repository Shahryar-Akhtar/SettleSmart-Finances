import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:hive_ce_flutter/hive_flutter.dart';
import 'package:image_picker/image_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/services/gemini_service.dart';
import '../../../core/services/network_info_service.dart';
import '../domain/entities/vault_asset.dart';
import '../data/models/vault_asset_model.dart';

class VaultAssetService {
  static final VaultAssetService _instance = VaultAssetService._internal();
  factory VaultAssetService() => _instance;
  VaultAssetService._internal();

  String _cacheKey(String householdId) => 'cached_vault_assets_$householdId';

  List<VaultAsset> getCachedAssets(String householdId) {
    if (householdId.isEmpty) return [];
    try {
      final box = Hive.box<dynamic>('settings_box');
      final raw = box.get(_cacheKey(householdId));
      if (raw is List) {
        return raw
            .map((item) => VaultAssetModel.fromJson(Map<String, dynamic>.from(item as Map)))
            .toList();
      }
    } catch (e) {
      debugPrint('Error reading cached vault assets: $e');
    }
    return [];
  }

  Future<void> _saveToCache(String householdId, List<VaultAsset> assets) async {
    try {
      final box = Hive.box<dynamic>('settings_box');
      final list = assets.map((a) => VaultAssetModel.fromEntity(a).toJson()).toList();
      await box.put(_cacheKey(householdId), list);
    } catch (e) {
      debugPrint('Error saving vault assets to cache: $e');
    }
  }

  Future<List<VaultAsset>> loadAssets(String householdId) async {
    final cached = getCachedAssets(householdId);
    if (!NetworkInfoService.lastKnownOnline || householdId.isEmpty) {
      return cached;
    }

    try {
      final supabase = Supabase.instance.client;
      final response = await supabase
          .from('household_assets')
          .select()
          .eq('household_id', householdId)
          .order('purchase_date', ascending: false)
          .timeout(const Duration(seconds: 4));

      final remoteAssets = (response as List)
          .map((item) => VaultAssetModel.fromSupabase(Map<String, dynamic>.from(item as Map)))
          .toList();

      await _saveToCache(householdId, remoteAssets);
      return remoteAssets;
    } catch (e) {
      debugPrint('Remote vault assets fetch failed, returning cache: $e');
      return cached;
    }
  }

  Future<VaultAsset> saveAsset(VaultAsset asset) async {
    final current = getCachedAssets(asset.householdId);
    final index = current.indexWhere((a) => a.id == asset.id);
    List<VaultAsset> updated;
    if (index >= 0) {
      updated = List.of(current)..[index] = asset;
    } else {
      updated = [asset, ...current];
    }

    await _saveToCache(asset.householdId, updated);

    // Sync to Supabase in background if online
    if (NetworkInfoService.lastKnownOnline) {
      try {
        final supabase = Supabase.instance.client;
        final model = VaultAssetModel.fromEntity(asset);
        await supabase.from('household_assets').upsert(model.toSupabase());
      } catch (e) {
        debugPrint('Supabase asset sync skipped: $e');
      }
    }

    return asset;
  }

  Future<void> deleteAsset(String assetId, String householdId) async {
    final current = getCachedAssets(householdId);
    final updated = current.where((a) => a.id != assetId).toList();
    await _saveToCache(householdId, updated);

    if (NetworkInfoService.lastKnownOnline) {
      try {
        final supabase = Supabase.instance.client;
        await supabase.from('household_assets').delete().eq('id', assetId);
      } catch (e) {
        debugPrint('Supabase asset delete skipped: $e');
      }
    }
  }

  Future<VaultAsset?> addMaintenanceLog(
    String assetId,
    String householdId,
    MaintenanceLog log,
  ) async {
    final current = getCachedAssets(householdId);
    final index = current.indexWhere((a) => a.id == assetId);
    if (index < 0) return null;

    final target = current[index];
    final updatedLogs = [log, ...target.maintenanceLogs];
    final updatedAsset = target.copyWith(
      maintenanceLogs: updatedLogs,
      updatedAt: DateTime.now(),
    );

    return await saveAsset(updatedAsset);
  }

  Future<VaultAsset?> toggleReminder(
    String assetId,
    String householdId,
    String reminderId,
  ) async {
    final current = getCachedAssets(householdId);
    final index = current.indexWhere((a) => a.id == assetId);
    if (index < 0) return null;

    final target = current[index];
    final updatedReminders = target.reminders.map((r) {
      if (r.id == reminderId) {
        // Advance to next period
        final nextDate = DateTime(
          r.nextDueDate.year,
          r.nextDueDate.month + r.frequencyMonths,
          r.nextDueDate.day,
        );
        return r.copyWith(nextDueDate: nextDate, isCompleted: false);
      }
      return r;
    }).toList();

    final updatedAsset = target.copyWith(
      reminders: updatedReminders,
      updatedAt: DateTime.now(),
    );

    return await saveAsset(updatedAsset);
  }

  Future<Map<String, dynamic>?> parseReceiptWithAI(XFile imageFile) async {
    const apiKey = AppConstants.geminiApiKey;
    if (apiKey.isEmpty) return null;

    try {
      final imageBytes = await imageFile.readAsBytes();
      final base64Image = base64Encode(imageBytes);

      final parts = [
        {
          'text':
              'Analyze this purchase receipt, appliance invoice, or product warranty sticker. '
              'Extract the item details for home asset recording:\n'
              '- name: Full product name or appliance title (e.g. "Samsung French Door Refrigerator", "LG 65\\" OLED 4K TV")\n'
              '- brand: Manufacturer / Brand name (e.g. "Samsung", "LG", "Apple", "Sony", "Whirlpool")\n'
              '- modelNumber: Model number if visible (e.g. "RF28R7351SR")\n'
              '- serialNumber: Serial number if printed on tag/invoice\n'
              '- totalPrice: Total purchase price paid (number only, no currency symbol)\n'
              '- date: Purchase date in YYYY-MM-DD format\n'
              '- storeName: Retailer or seller (e.g. "Best Buy", "Home Depot", "Amazon", "Costco")\n'
              '- category: One of: "Appliances", "Electronics", "Vehicles", "Furniture", "Home Systems", "Tools", or "Other"\n'
              '- warrantyMonths: Duration of warranty in months if specified on receipt (e.g. 12, 24, 60), or 12 by default.\n'
              'Return ONLY valid JSON matching this schema: '
              '{"name": "...", "brand": "...", "modelNumber": "...", "serialNumber": "...", "totalPrice": 0.0, "date": "YYYY-MM-DD", "storeName": "...", "category": "...", "warrantyMonths": 12}',
        },
        {
          'inlineData': {
            'mimeType': 'image/jpeg',
            'data': base64Image,
          },
        },
      ];

      final text = await GeminiService.generateJson(parts: parts);

      if (text.isNotEmpty) {
        final cleaned = text.replaceAll('```json', '').replaceAll('```', '').trim();
        return jsonDecode(cleaned) as Map<String, dynamic>;
      }
    } catch (e) {
      debugPrint('AI receipt parsing error: $e');
    }
    return null;
  }
}
