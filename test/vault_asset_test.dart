import 'package:flutter_test/flutter_test.dart';
import 'package:homehq/features/budget/domain/entities/vault_asset.dart';
import 'package:homehq/features/budget/data/models/vault_asset_model.dart';

void main() {
  group('VaultAsset calculations & domain logic', () {
    test('Calculates active warranty correctly', () {
      final now = DateTime.now();
      final asset = VaultAsset(
        id: '1',
        householdId: 'h1',
        userId: 'u1',
        name: 'Refrigerator',
        purchaseDate: now.subtract(const Duration(days: 30)),
        warrantyDurationMonths: 12,
        createdAt: now,
        updatedAt: now,
      );

      expect(asset.isLifetime, false);
      expect(asset.warrantyStatus, WarrantyStatus.active);
      expect(asset.daysRemaining, greaterThan(30));
    });

    test('Calculates expiring soon warranty correctly (<= 30 days)', () {
      final now = DateTime.now();
      // Purchased 11 months and 15 days ago with 12 month warranty -> ~15 days left
      final asset = VaultAsset(
        id: '2',
        householdId: 'h1',
        userId: 'u1',
        name: 'Washing Machine',
        purchaseDate: DateTime(now.year, now.month - 11, now.day - 15),
        warrantyDurationMonths: 12,
        createdAt: now,
        updatedAt: now,
      );

      expect(asset.warrantyStatus, WarrantyStatus.expiringSoon);
    });

    test('Calculates expired warranty correctly (< 0 days)', () {
      final now = DateTime.now();
      final asset = VaultAsset(
        id: '3',
        householdId: 'h1',
        userId: 'u1',
        name: 'Microwave',
        purchaseDate: now.subtract(const Duration(days: 500)),
        warrantyDurationMonths: 12,
        createdAt: now,
        updatedAt: now,
      );

      expect(asset.warrantyStatus, WarrantyStatus.expired);
      expect(asset.daysRemaining, lessThan(0));
    });

    test('Calculates lifetime warranty correctly', () {
      final now = DateTime.now();
      final asset = VaultAsset(
        id: '4',
        householdId: 'h1',
        userId: 'u1',
        name: 'Cast Iron Skillet',
        purchaseDate: now.subtract(const Duration(days: 1000)),
        warrantyDurationMonths: 0,
        createdAt: now,
        updatedAt: now,
      );

      expect(asset.isLifetime, true);
      expect(asset.warrantyStatus, WarrantyStatus.lifetime);
      expect(asset.warrantyStatusLabel, 'Lifetime Warranty');
    });

    test('VaultAssetModel serializes and deserializes properly', () {
      final now = DateTime.now();
      final model = VaultAssetModel(
        id: 'test-123',
        householdId: 'h-100',
        userId: 'u-500',
        name: 'Samsung TV',
        category: 'Electronics',
        brand: 'Samsung',
        modelNumber: 'QN65',
        serialNumber: 'SN-78912',
        purchasePrice: 1299.99,
        currency: 'USD',
        purchaseDate: now,
        warrantyDurationMonths: 24,
        storeName: 'Best Buy',
        notes: 'Extended warranty purchased',
        reminders: [
          MaintenanceReminder(
            id: 'r1',
            title: 'Dust vents',
            frequencyMonths: 6,
            nextDueDate: now.add(const Duration(days: 180)),
          ),
        ],
        maintenanceLogs: [
          MaintenanceLog(
            id: 'l1',
            date: now,
            serviceType: 'Firmware upgrade',
            cost: 0,
            provider: 'Samsung',
          ),
        ],
        createdAt: now,
        updatedAt: now,
      );

      final json = model.toJson();
      final revived = VaultAssetModel.fromJson(json);

      expect(revived.id, 'test-123');
      expect(revived.name, 'Samsung TV');
      expect(revived.brand, 'Samsung');
      expect(revived.purchasePrice, 1299.99);
      expect(revived.reminders.length, 1);
      expect(revived.reminders.first.title, 'Dust vents');
      expect(revived.maintenanceLogs.length, 1);
      expect(revived.maintenanceLogs.first.serviceType, 'Firmware upgrade');
    });
  });
}
