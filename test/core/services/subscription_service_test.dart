import 'package:flutter_test/flutter_test.dart';
import 'package:homehq/core/services/subscription_service.dart';

void main() {
  group('SubscriptionService', () {
    test('isValidApiKey rejects placeholders, blanks, and mismatched prefixes', () {
      expect(SubscriptionService.isValidApiKey('', isIOS: true), isFalse);
      expect(SubscriptionService.isValidApiKey('   ', isIOS: false), isFalse);
      expect(
        SubscriptionService.isValidApiKey('appl_api_key_here', isIOS: true),
        isFalse,
      );
      expect(
        SubscriptionService.isValidApiKey('goog_api_key_here', isIOS: false),
        isFalse,
      );
      expect(
        SubscriptionService.isValidApiKey('goog_123456', isIOS: true),
        isFalse,
      );
      expect(
        SubscriptionService.isValidApiKey('appl_123456', isIOS: false),
        isFalse,
      );
      expect(
        SubscriptionService.isValidApiKey('sk_secret_123', isIOS: true),
        isFalse,
      );

      expect(
        SubscriptionService.isValidApiKey('appl_live_example123', isIOS: true),
        isTrue,
      );
      expect(
        SubscriptionService.isValidApiKey('goog_live_example123', isIOS: false),
        isTrue,
      );
      expect(
        SubscriptionService.isValidApiKey(
          'test_abxadbwuRaipVPSWdqPxOFmILBx',
          isIOS: false,
          allowDebugTestKey: true,
        ),
        isTrue,
      );
      expect(
        SubscriptionService.isValidApiKey(
          'test_abxadbwuRaipVPSWdqPxOFmILBx',
          isIOS: false,
          allowDebugTestKey: false,
        ),
        isFalse,
      );
    });

    test('init and unconfigured helpers fail safe without RevenueCat setup', () async {
      await SubscriptionService.init();

      expect(SubscriptionService.isConfigured, isFalse);
      expect(await SubscriptionService.isPremium(), isTrue);
      expect(await SubscriptionService.getOfferings(), isNull);
      expect(await SubscriptionService.restorePurchases(), isFalse);

      await SubscriptionService.login('user-123');
      await SubscriptionService.logout();
    });

    test('exposes canonical entitlement id and SettleSmart Pro pricing spec', () {
      expect(SubscriptionService.entitlementId, 'settlesmart_premium');
      expect(SubscriptionService.freeTrialDays, 7);
      expect(SubscriptionService.monthlyIntroPriceUsd, 1.49);
      expect(SubscriptionService.monthlyIntroDurationMonths, 3);
      expect(SubscriptionService.monthlyStandardPriceUsd, 4.99);
      expect(SubscriptionService.yearlyPriceUsd, 39.99);
    });
  });
}
