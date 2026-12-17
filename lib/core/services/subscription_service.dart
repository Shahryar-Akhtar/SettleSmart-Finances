import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:purchases_flutter/purchases_flutter.dart';

class SubscriptionService {
  // Replace placeholders or pass --dart-define=REVENUECAT_APPLE_API_KEY=...
  // and --dart-define=REVENUECAT_GOOGLE_API_KEY=... at build time.
  static const String _appleKeyPlaceholder = 'appl_api_key_here';
  static const String _googleKeyPlaceholder = 'goog_api_key_here';

  static const String _defaultGoogleApiKey = 'goog_omXbaGPbVmWwtcHTLjtioaFYeWI';

  static const String _appleApiKey = String.fromEnvironment(
    'REVENUECAT_APPLE_API_KEY',
    defaultValue: _appleKeyPlaceholder,
  );
  static const String _googleApiKey = String.fromEnvironment(
    'REVENUECAT_GOOGLE_API_KEY',
    defaultValue: _defaultGoogleApiKey,
  );

  // Identifier of your entitlement in the RevenueCat dashboard.
  // Supports both the wizard-created `settlesmart_premium` ID and `premium`.
  static const String entitlementId = 'settlesmart_premium';
  static const List<String> _supportedEntitlementIds = <String>[
    entitlementId,
    'premium',
  ];

  // Canonical SettleSmart Pro pricing (enforced via Play Console / App Store Connect).
  static const int freeTrialDays = 7;
  static const double monthlyIntroPriceUsd = 1.49;
  static const int monthlyIntroDurationMonths = 3;
  static const double monthlyStandardPriceUsd = 4.99;
  static const double yearlyPriceUsd = 39.99;

  static bool _isConfigured = false;
  static bool get isConfigured => _isConfigured;

  /// Returns `true` when [customerInfo] contains an active SettleSmart Pro entitlement.
  static bool hasActiveEntitlement(CustomerInfo customerInfo) {
    return _supportedEntitlementIds.any(
      (id) => customerInfo.entitlements.all[id]?.isActive == true,
    );
  }

  /// Returns true when [key] is a configured public RevenueCat SDK key
  /// matching the expected platform prefix (`appl_` on iOS, `goog_` on Android),
  /// or a `test_` Test Store key when [allowDebugTestKey] is enabled in debug builds.
  @visibleForTesting
  static bool isValidApiKey(
    String key, {
    required bool isIOS,
    bool allowDebugTestKey = kDebugMode,
  }) {
    final trimmed = key.trim();
    if (trimmed.isEmpty) return false;
    if (trimmed == _appleKeyPlaceholder || trimmed == _googleKeyPlaceholder) {
      return false;
    }
    if (allowDebugTestKey && trimmed.startsWith('test_')) {
      return true;
    }
    final expectedPrefix = isIOS ? 'appl_' : 'goog_';
    return trimmed.startsWith(expectedPrefix);
  }

  /// Initializes RevenueCat when a valid platform API key is provided.
  ///
  /// Skips configuration cleanly when placeholder keys are still in place so
  /// startup on Android and iOS never throws before store products are linked.
  static Future<void> init() async {
    _isConfigured = false;
    if (kIsWeb || (!Platform.isAndroid && !Platform.isIOS)) {
      return;
    }

    final isIOS = Platform.isIOS;
    final apiKey = isIOS ? _appleApiKey : _googleApiKey;
    if (!isValidApiKey(apiKey, isIOS: isIOS)) {
      debugPrint(
        'RevenueCat skipped on ${isIOS ? 'iOS' : 'Android'}: API key not configured. Running in unlocked preview mode.',
      );
      return;
    }

    try {
      await Purchases.setLogLevel(kDebugMode ? LogLevel.debug : LogLevel.error);
      await Purchases.configure(PurchasesConfiguration(apiKey));
      _isConfigured = true;
    } catch (e) {
      debugPrint('Failed to initialize RevenueCat: $e');
      _isConfigured = false;
    }
  }

  static Future<void> login(String userId) async {
    if (!_isConfigured) return;
    try {
      await Purchases.logIn(userId);
    } catch (e) {
      debugPrint('Error logging into RevenueCat: $e');
    }
  }

  static Future<void> logout() async {
    if (!_isConfigured) return;
    try {
      final isAnonymous = await Purchases.isAnonymous;
      if (!isAnonymous) {
        await Purchases.logOut();
      }
    } catch (e) {
      debugPrint('Error logging out of RevenueCat: $e');
    }
  }

  static Future<bool> isPremium() async {
    // Keep features unlocked while RevenueCat is not yet configured for this store.
    if (!_isConfigured) {
      return true;
    }
    try {
      final customerInfo = await Purchases.getCustomerInfo();
      return hasActiveEntitlement(customerInfo);
    } catch (e) {
      debugPrint('Failed to check premium status: $e');
      return false;
    }
  }

  static Future<Offerings?> getOfferings() async {
    if (!_isConfigured) return null;
    try {
      final offerings = await Purchases.getOfferings();
      return offerings;
    } catch (e) {
      debugPrint('Failed to fetch offerings: $e');
      return null;
    }
  }

  static Future<bool> purchasePackage(Package package) async {
    if (!_isConfigured) return false;
    try {
      final purchaseResult = await Purchases.purchase(
        PurchaseParams.package(package),
      );
      return hasActiveEntitlement(purchaseResult.customerInfo);
    } catch (e) {
      debugPrint('Failed to purchase package: $e');
      return false;
    }
  }

  static Future<bool> restorePurchases() async {
    if (!_isConfigured) return false;
    try {
      final customerInfo = await Purchases.restorePurchases();
      return hasActiveEntitlement(customerInfo);
    } catch (e) {
      debugPrint('Failed to restore purchases: $e');
      return false;
    }
  }
}
