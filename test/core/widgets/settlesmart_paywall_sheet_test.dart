import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:purchases_flutter/purchases_flutter.dart';
import 'package:homehq/core/theme/app_theme.dart';
import 'package:homehq/core/widgets/settlesmart_paywall_sheet.dart';

Offerings _buildMockOfferings() {
  const offeringContext = PresentedOfferingContext('default', null, null);
  const annualProduct = StoreProduct(
    'settlesmart_pro_yearly',
    'SettleSmart Pro Annual',
    'SettleSmart Pro Yearly',
    39.99,
    r'$39.99',
    'USD',
    introductoryPrice: IntroductoryPrice(
      0.0,
      r'$0.00',
      'P7D',
      1,
      PeriodUnit.day,
      7,
    ),
    subscriptionPeriod: 'P1Y',
    pricePerMonth: 3.33,
    pricePerMonthString: r'$3.33',
    presentedOfferingContext: offeringContext,
  );
  const monthlyProduct = StoreProduct(
    'settlesmart_pro_monthly',
    'SettleSmart Pro Monthly',
    'SettleSmart Pro Monthly',
    4.99,
    r'$4.99',
    'USD',
    introductoryPrice: IntroductoryPrice(
      1.49,
      r'$1.49',
      'P1M',
      3,
      PeriodUnit.month,
      1,
    ),
    subscriptionPeriod: 'P1M',
    presentedOfferingContext: offeringContext,
  );
  const annualPackage = Package(
    r'$rc_annual',
    PackageType.annual,
    annualProduct,
    offeringContext,
  );
  const monthlyPackage = Package(
    r'$rc_monthly',
    PackageType.monthly,
    monthlyProduct,
    offeringContext,
  );
  const offering = Offering(
    'default',
    'Default SettleSmart Pro offering',
    {},
    [annualPackage, monthlyPackage],
    annual: annualPackage,
    monthly: monthlyPackage,
  );
  return const Offerings({'default': offering}, current: offering);
}

void main() {
  testWidgets(
    'renders SettleSmart branding, 7-day trial, and fallback pricing when offerings are absent',
    (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.darkTheme,
          home: const Scaffold(
            body: SettleSmartPaywallSheet(),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 100));

      expect(find.text('Unlock SettleSmart Pro'), findsOneWidget);
      expect(
        find.text('Every new user starts with a 7-day free trial'),
        findsOneWidget,
      );
      expect(
        find.text('Unlimited Spaces & Offline-First Sync'),
        findsOneWidget,
      );
      expect(find.text('Yearly'), findsOneWidget);
      expect(find.text(r'$39.99/yr'), findsOneWidget);
      expect(
        find.text(r'7-day free trial · ~$3.33/mo · Billed annually'),
        findsOneWidget,
      );
      expect(find.text('Monthly'), findsOneWidget);
      expect(find.text('70% OFF · FIRST 3 MO'), findsOneWidget);
      expect(find.text(r'$4.99/mo'), findsOneWidget);
      expect(find.text(r'$1.49/mo'), findsOneWidget);
      expect(
        find.text(r'7-day free trial · First 3 mo $1.49/mo, then $4.99/mo'),
        findsOneWidget,
      );
      expect(find.text('Start 7-Day Free Trial'), findsOneWidget);
      expect(find.text('Restore Purchases'), findsOneWidget);
      expect(find.text('Terms'), findsOneWidget);
      expect(find.text('Privacy'), findsOneWidget);
      expect(find.text('Refunds'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'fits compact phone viewport (360x640) in light theme without overflow',
    (tester) async {
      tester.view.physicalSize = const Size(360, 640);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          home: Scaffold(
            body: SettleSmartPaywallSheet(
              initialOfferings: _buildMockOfferings(),
            ),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 100));

      expect(tester.takeException(), isNull);
      expect(find.text('Unlock SettleSmart Pro'), findsOneWidget);
      expect(
        find.text(r'7-day free trial · $3.33/mo eq. · Cancel anytime'),
        findsOneWidget,
      );
      await tester.ensureVisible(find.byKey(const Key('paywall_restore_button')));
      await tester.pump(const Duration(milliseconds: 50));
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'switches between Yearly and Monthly packages and invokes purchase callback',
    (tester) async {
      Package? purchasedPackage;
      bool? sheetResult;

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.darkTheme,
          home: Scaffold(
            body: Builder(
              builder: (context) => ElevatedButton(
                onPressed: () async {
                  sheetResult = await showModalBottomSheet<bool>(
                    context: context,
                    isScrollControlled: true,
                    useSafeArea: true,
                    builder: (_) => SettleSmartPaywallSheet(
                      initialOfferings: _buildMockOfferings(),
                      onPurchasePackage: (pkg) async {
                        purchasedPackage = pkg;
                        return true;
                      },
                    ),
                  );
                },
                child: const Text('Open Paywall'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Open Paywall'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.text('Start 7-Day Free Trial'), findsOneWidget);

      final monthlyFinder = find.byKey(const Key('paywall_plan_monthly'));
      await tester.ensureVisible(monthlyFinder);
      await tester.tap(monthlyFinder);
      await tester.pump(const Duration(milliseconds: 100));

      expect(find.text('Start 7-Day Free Trial'), findsOneWidget);
      expect(find.text(r'$4.99/mo'), findsOneWidget);
      expect(find.text(r'$1.49/mo'), findsOneWidget);
      expect(
        find.text(r'7-day free trial · First 3 mo $1.49/mo, then $4.99/mo'),
        findsOneWidget,
      );

      final ctaFinder = find.byKey(const Key('paywall_cta_button'));
      await tester.ensureVisible(ctaFinder);
      await tester.tap(ctaFinder);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(purchasedPackage?.identifier, r'$rc_monthly');
      expect(sheetResult, isTrue);
    },
  );

  testWidgets(
    'loads offerings asynchronously, restores purchases, and supports close button',
    (tester) async {
      var restoreCalled = false;
      bool? sheetResult;

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.darkTheme,
          home: Scaffold(
            body: Builder(
              builder: (context) => ElevatedButton(
                onPressed: () async {
                  sheetResult = await showModalBottomSheet<bool>(
                    context: context,
                    isScrollControlled: true,
                    useSafeArea: true,
                    builder: (_) => SettleSmartPaywallSheet(
                      loadOfferings: () async => _buildMockOfferings(),
                      onRestorePurchases: () async {
                        restoreCalled = true;
                        return true;
                      },
                    ),
                  );
                },
                child: const Text('Open Paywall'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Open Paywall'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(
        find.text(r'7-day free trial · $3.33/mo eq. · Cancel anytime'),
        findsOneWidget,
      );

      final restoreFinder = find.byKey(const Key('paywall_restore_button'));
      await tester.ensureVisible(restoreFinder);
      await tester.tap(restoreFinder);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(restoreCalled, isTrue);
      expect(sheetResult, isTrue);

      // Re-open and close explicitly to verify cancel returns false.
      await tester.tap(find.text('Open Paywall'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      await tester.tap(find.byKey(const Key('paywall_close_button')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(sheetResult, isFalse);
    },
  );
}
