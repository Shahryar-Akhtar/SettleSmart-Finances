import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:purchases_flutter/purchases_flutter.dart';
import 'package:homehq/core/theme/app_theme.dart';
import 'package:homehq/core/widgets/premium_guard.dart';
import 'package:homehq/core/widgets/settlesmart_paywall_sheet.dart';

CustomerInfo _buildCustomerInfo({required bool activeEntitlement}) {
  final entitlements = activeEntitlement
      ? const EntitlementInfos(
          {
            'settlesmart_premium': EntitlementInfo(
              'settlesmart_premium',
              true,
              true,
              '2026-11-12T00:00:00Z',
              '2026-11-12T00:00:00Z',
              'settlesmart_pro_yearly',
              true,
            ),
          },
          {
            'settlesmart_premium': EntitlementInfo(
              'settlesmart_premium',
              true,
              true,
              '2026-11-12T00:00:00Z',
              '2026-11-12T00:00:00Z',
              'settlesmart_pro_yearly',
              true,
            ),
          },
        )
      : const EntitlementInfos({}, {});

  return CustomerInfo(
    entitlements,
    const {},
    activeEntitlement ? const ['settlesmart_pro_yearly'] : const [],
    activeEntitlement ? const ['settlesmart_pro_yearly'] : const [],
    const [],
    '2026-11-12T00:00:00Z',
    'user_123',
    const {},
    '2026-11-12T00:00:00Z',
  );
}

Future<void> _pumpHostedLauncher(
  WidgetTester tester, {
  required void Function(bool result) onResult,
  required PaywallSurfaceCallbacks Function() captureCallbacks,
  required Widget Function(PaywallSurfaceCallbacks callbacks) surfaceBuilder,
}) async {
  await tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.darkTheme,
      home: Scaffold(
        body: Builder(
          builder: (context) => ElevatedButton(
            onPressed: () async {
              final unlocked = await PremiumGuard.presentHostedPaywallForTest(
                context,
                paywallBuilder: surfaceBuilder,
              );
              onResult(unlocked);
            },
            child: const Text('Trigger Hosted Paywall'),
          ),
        ),
      ),
    ),
  );

  await tester.tap(find.text('Trigger Hosted Paywall'));
  await tester.pumpAndSettle();
  captureCallbacks();
}

void main() {
  testWidgets(
    'PremiumGuard.showPaywall falls back to SettleSmartPaywallSheet when unconfigured',
    (tester) async {
      bool? result;

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.darkTheme,
          home: Scaffold(
            body: Builder(
              builder: (context) => ElevatedButton(
                onPressed: () async {
                  result = await PremiumGuard.showPaywall(context: context);
                },
                child: const Text('Trigger Paywall'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Trigger Paywall'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.byType(SettleSmartPaywallSheet), findsOneWidget);
      expect(find.text('Unlock SettleSmart Pro'), findsOneWidget);

      await tester.tap(find.byKey(const Key('paywall_close_button')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(result, isFalse);
    },
  );

  testWidgets(
    'Hosted paywall restore with active entitlement unlocks Pro and shows emerald confirmation',
    (tester) async {
      bool? result;
      late PaywallSurfaceCallbacks callbacks;

      await _pumpHostedLauncher(
        tester,
        onResult: (unlocked) => result = unlocked,
        captureCallbacks: () => callbacks,
        surfaceBuilder: (cb) {
          callbacks = cb;
          return Center(
            child: ElevatedButton(
              onPressed: () => cb.onRestoreCompleted(
                _buildCustomerInfo(activeEntitlement: true),
              ),
              child: const Text('Restore'),
            ),
          );
        },
      );

      await tester.tap(find.text('Restore'));
      await tester.pumpAndSettle();

      expect(result, isTrue);
      expect(
        find.text('Subscription restored! SettleSmart Pro is active.'),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    'Hosted paywall restore with no active entitlement shows Obsidian dialog and stays open',
    (tester) async {
      bool? result;
      late PaywallSurfaceCallbacks callbacks;

      await _pumpHostedLauncher(
        tester,
        onResult: (unlocked) => result = unlocked,
        captureCallbacks: () => callbacks,
        surfaceBuilder: (cb) {
          callbacks = cb;
          return Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              ElevatedButton(
                onPressed: () => cb.onRestoreCompleted(
                  _buildCustomerInfo(activeEntitlement: false),
                ),
                child: const Text('Restore Empty'),
              ),
              ElevatedButton(
                onPressed: cb.onDismiss,
                child: const Text('Close Paywall'),
              ),
            ],
          );
        },
      );

      await tester.tap(find.text('Restore Empty'));
      await tester.pumpAndSettle();

      expect(result, isNull);
      expect(find.text('No Active Purchases Found'), findsOneWidget);

      await tester.tap(find.text('Got It'));
      await tester.pumpAndSettle();

      expect(find.text('No Active Purchases Found'), findsNothing);
      expect(find.text('Close Paywall'), findsOneWidget);

      await tester.tap(find.text('Close Paywall'));
      await tester.pumpAndSettle();

      expect(result, isFalse);
    },
  );

  testWidgets(
    'Hosted paywall restore error shows formatted feedback once without closing paywall',
    (tester) async {
      bool? result;
      late PaywallSurfaceCallbacks callbacks;

      await _pumpHostedLauncher(
        tester,
        onResult: (unlocked) => result = unlocked,
        captureCallbacks: () => callbacks,
        surfaceBuilder: (cb) {
          callbacks = cb;
          return const Center(child: Text('Hosted Surface'));
        },
      );

      const networkError = PurchasesError(
        PurchasesErrorCode.networkError,
        'Socket timeout',
        '',
        'NETWORK_ERROR',
      );
      callbacks.onRestoreError(networkError);
      callbacks.onRestoreError(networkError);
      await tester.pumpAndSettle();

      expect(result, isNull);
      expect(find.text('Unable to Restore Purchases'), findsOneWidget);
      expect(
        find.text(
          'No internet connection detected. Please check your connection and try again.',
        ),
        findsOneWidget,
      );

      await tester.tap(find.text('Got It'));
      await tester.pumpAndSettle();
      expect(find.text('Unable to Restore Purchases'), findsNothing);

      callbacks.onDismiss();
      await tester.pumpAndSettle();
      expect(result, isFalse);
    },
  );

  testWidgets(
    'Hosted paywall purchase completion unlocks Pro and cancelled purchase error is ignored',
    (tester) async {
      bool? result;
      late PaywallSurfaceCallbacks callbacks;

      await _pumpHostedLauncher(
        tester,
        onResult: (unlocked) => result = unlocked,
        captureCallbacks: () => callbacks,
        surfaceBuilder: (cb) {
          callbacks = cb;
          return const Center(child: Text('Hosted Surface'));
        },
      );

      callbacks.onPurchaseError(
        const PurchasesError(
          PurchasesErrorCode.purchaseCancelledError,
          'Cancelled',
          '',
          'PURCHASE_CANCELLED',
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(Dialog), findsNothing);
      expect(result, isNull);

      callbacks.onPurchaseCompleted(
        _buildCustomerInfo(activeEntitlement: true),
        const StoreTransaction(
          'tx_001',
          'settlesmart_pro_yearly',
          '2026-11-12T00:00:00Z',
        ),
      );
      await tester.pumpAndSettle();

      expect(result, isTrue);
    },
  );

  group('Android native paywall channel', () {
    const channel = MethodChannel('com.settlesmart.finance/paywall');

    Future<bool> invokeAndroidChannel(
      WidgetTester tester,
      String? nativeOutcome,
    ) async {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (call) async {
        expect(call.method, 'presentPaywall');
        return nativeOutcome;
      });
      addTearDown(
        () => TestDefaultBinaryMessengerBinding
            .instance.defaultBinaryMessenger
            .setMockMethodCallHandler(channel, null),
      );

      late Future<bool> resultFuture;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => ElevatedButton(
                onPressed: () {
                  resultFuture = PremiumGuard.presentAndroidPaywallForTest(
                    context,
                  );
                },
                child: const Text('Upgrade'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Upgrade'));
      await tester.pumpAndSettle();
      return resultFuture;
    }

    testWidgets(
      'returns true and shows luxury snackbar when native activity reports restored',
      (tester) async {
        final result = await invokeAndroidChannel(tester, 'restored');

        expect(result, isTrue);
        expect(
          find.text('Subscription restored! SettleSmart Pro is active.'),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'returns true without restore snackbar when native activity reports purchased',
      (tester) async {
        final result = await invokeAndroidChannel(tester, 'purchased');

        expect(result, isTrue);
        expect(
          find.text('Subscription restored! SettleSmart Pro is active.'),
          findsNothing,
        );
      },
    );

    testWidgets(
      'returns false when native activity reports dismissed',
      (tester) async {
        final result = await invokeAndroidChannel(tester, 'dismissed');

        expect(result, isFalse);
        expect(
          find.text('Subscription restored! SettleSmart Pro is active.'),
          findsNothing,
        );
      },
    );
  });
}
