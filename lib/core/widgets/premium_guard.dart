import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:purchases_flutter/purchases_flutter.dart';
import 'package:purchases_ui_flutter/purchases_ui_flutter.dart';
import 'package:homehq/core/services/subscription_service.dart';
import 'package:homehq/core/theme/app_colors.dart';
import 'package:homehq/core/widgets/settlesmart_paywall_sheet.dart';

enum _PaywallOutcome { purchased, restored, dismissed, signOut }

/// Callbacks wired into the hosted paywall surface for purchase, restore, and dismiss events.
@visibleForTesting
class PaywallSurfaceCallbacks {
  final void Function(CustomerInfo customerInfo, StoreTransaction transaction)
      onPurchaseCompleted;
  final VoidCallback onPurchaseCancelled;
  final void Function(PurchasesError error) onPurchaseError;
  final void Function(CustomerInfo customerInfo) onRestoreCompleted;
  final void Function(PurchasesError error) onRestoreError;
  final VoidCallback onDismiss;

  const PaywallSurfaceCallbacks({
    required this.onPurchaseCompleted,
    required this.onPurchaseCancelled,
    required this.onPurchaseError,
    required this.onRestoreCompleted,
    required this.onRestoreError,
    required this.onDismiss,
  });
}

class PremiumGuard {
  static const MethodChannel _androidPaywallChannel = MethodChannel(
    'com.settlesmart.finance/paywall',
  );
  static const Color _obsidianBg = Color(0xFF0A0F12);
  static const Color _dialogSurface = Color(0xFF11171E);
  static const Color _emeraldPrimary = Color(0xFF10B981);
  static const Color _mutedSlate = Color(0xFF94A3B8);

  /// Executes the [action] if the user is premium.
  /// Otherwise, presents the configured RevenueCat or fallback SettleSmart Paywall.
  static Future<void> execute(BuildContext context, VoidCallback action) async {
    final isPremium = await SubscriptionService.isPremium();
    if (isPremium) {
      action();
      return;
    }
    if (!context.mounted) return;
    final unlocked = await showPaywall(context: context);
    if (unlocked || await SubscriptionService.isPremium()) {
      action();
    }
  }

  /// Presents the hosted RevenueCat Paywall Builder paywall when configured,
  /// falling back to [SettleSmartPaywallSheet] when unconfigured or on error.
  ///
  /// Returns `true` when the user completes a purchase or restores access.
  static Future<bool> showPaywall({
    BuildContext? context,
    bool preferNativeFallback = false,
    bool isMandatory = false,
    VoidCallback? onMandatorySignOut,
  }) async {
    if (!preferNativeFallback && SubscriptionService.isConfigured) {
      if (context != null && context.mounted) {
        if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
          try {
            return await _presentAndroidNativePaywall(
              context,
              isMandatory: isMandatory,
              onSignOut: onMandatorySignOut,
            );
          } catch (e) {
            debugPrint(
              'Error showing native Android Paywall, trying Flutter host: $e',
            );
          }
        }
        if (context.mounted) {
          try {
            return await _presentHostedPaywall(
              context,
              isMandatory: isMandatory,
              onSignOut: onMandatorySignOut,
            );
          } catch (e) {
            debugPrint(
              'Error showing RevenueCat Paywall, using fallback sheet: $e',
            );
          }
        }
      } else {
        try {
          final result = await RevenueCatUI.presentPaywall();
          if (result == PaywallResult.purchased ||
              result == PaywallResult.restored) {
            return true;
          }
          if (result != PaywallResult.error) {
            return false;
          }
        } catch (e) {
          debugPrint('Error showing RevenueCat Paywall: $e');
        }
      }
    }
    if (context != null && context.mounted) {
      return SettleSmartPaywallSheet.show(
        context,
        isMandatory: isMandatory,
        onSignOut: onMandatorySignOut,
      );
    }
    return false;
  }

  /// Exposes the hosted paywall flow for widget tests without requiring native RevenueCat channels.
  @visibleForTesting
  static Future<bool> presentHostedPaywallForTest(
    BuildContext context, {
    required Widget Function(PaywallSurfaceCallbacks callbacks) paywallBuilder,
    Future<bool> Function(CustomerInfo info)? entitlementChecker,
    bool isMandatory = false,
    VoidCallback? onSignOut,
  }) {
    return _presentHostedPaywall(
      context,
      paywallBuilder: paywallBuilder,
      entitlementChecker: entitlementChecker,
      isMandatory: isMandatory,
      onSignOut: onSignOut,
    );
  }

  /// Exposes Android's native paywall channel bridge for widget tests.
  @visibleForTesting
  static Future<bool> presentAndroidPaywallForTest(
    BuildContext context, {
    bool isMandatory = false,
    VoidCallback? onSignOut,
  }) {
    return _presentAndroidNativePaywall(
      context,
      isMandatory: isMandatory,
      onSignOut: onSignOut,
    );
  }

  static Future<bool> _presentAndroidNativePaywall(
    BuildContext context, {
    bool isMandatory = false,
    VoidCallback? onSignOut,
  }) async {
    final messenger = ScaffoldMessenger.maybeOf(context);
    final outcome = await _androidPaywallChannel.invokeMethod<String>(
      'presentPaywall',
      isMandatory ? const <String, dynamic>{'mandatory': true} : null,
    );
    if (outcome == 'sign_out') {
      onSignOut?.call();
      return false;
    }
    if (outcome == 'restored') {
      _showRestoredSnackBar(messenger);
    }
    return outcome == 'purchased' || outcome == 'restored';
  }

  static Future<bool> _presentHostedPaywall(
    BuildContext context, {
    Widget Function(PaywallSurfaceCallbacks callbacks)? paywallBuilder,
    Future<bool> Function(CustomerInfo info)? entitlementChecker,
    bool isMandatory = false,
    VoidCallback? onSignOut,
  }) async {
    final messenger = ScaffoldMessenger.maybeOf(context);
    final outcome = await Navigator.of(
      context,
      rootNavigator: true,
    ).push<_PaywallOutcome>(
      MaterialPageRoute<_PaywallOutcome>(
        fullscreenDialog: true,
        builder: (_) => _RevenueCatPaywallPage(
          paywallBuilder: paywallBuilder ?? _defaultPaywallBuilder,
          entitlementChecker: entitlementChecker ?? _hasActiveAccess,
          isMandatory: isMandatory,
        ),
      ),
    );

    if (outcome == _PaywallOutcome.signOut) {
      onSignOut?.call();
      return false;
    }

    if (outcome == _PaywallOutcome.restored) {
      _showRestoredSnackBar(messenger);
    }

    return outcome == _PaywallOutcome.purchased ||
        outcome == _PaywallOutcome.restored;
  }

  static void _showRestoredSnackBar(ScaffoldMessengerState? messenger) {
    if (messenger == null || !messenger.mounted) return;
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        const SnackBar(
          content: Text('Subscription restored! SettleSmart Pro is active.'),
          backgroundColor: _emeraldPrimary,
        ),
      );
  }

  static Widget _defaultPaywallBuilder(PaywallSurfaceCallbacks callbacks) {
    return PaywallView(
      onPurchaseCompleted: callbacks.onPurchaseCompleted,
      onPurchaseCancelled: callbacks.onPurchaseCancelled,
      onPurchaseError: callbacks.onPurchaseError,
      onRestoreCompleted: callbacks.onRestoreCompleted,
      onRestoreError: callbacks.onRestoreError,
      onDismiss: callbacks.onDismiss,
    );
  }

  static Future<bool> _hasActiveAccess(CustomerInfo customerInfo) async {
    if (SubscriptionService.hasActiveEntitlement(customerInfo)) {
      return true;
    }
    if (!SubscriptionService.isConfigured) {
      return false;
    }
    return SubscriptionService.isPremium();
  }
}

class _RevenueCatPaywallPage extends StatefulWidget {
  final Widget Function(PaywallSurfaceCallbacks callbacks) paywallBuilder;
  final Future<bool> Function(CustomerInfo info) entitlementChecker;
  final bool isMandatory;

  const _RevenueCatPaywallPage({
    required this.paywallBuilder,
    required this.entitlementChecker,
    this.isMandatory = false,
  });

  @override
  State<_RevenueCatPaywallPage> createState() => _RevenueCatPaywallPageState();
}

class _RevenueCatPaywallPageState extends State<_RevenueCatPaywallPage> {
  bool _didCompleteRoute = false;
  bool _isShowingFeedbackDialog = false;

  void _close(_PaywallOutcome outcome) {
    if (!mounted || _didCompleteRoute) return;
    _didCompleteRoute = true;
    Navigator.of(context).pop(outcome);
  }

  Future<void> _handlePurchaseCompleted(
    CustomerInfo customerInfo,
    StoreTransaction _,
  ) async {
    final unlocked = await widget.entitlementChecker(customerInfo);
    if (!mounted || _didCompleteRoute) return;
    if (unlocked) {
      _close(_PaywallOutcome.purchased);
    } else {
      await _showStatusDialog(
        icon: Icons.hourglass_top_rounded,
        accentColor: AppColors.accentGold,
        title: 'Purchase Processing',
        message:
            'Your purchase was received and is syncing with the store. Try tapping Restore Purchases in a moment if Pro does not unlock immediately.',
      );
    }
  }

  Future<void> _handleRestoreCompleted(CustomerInfo customerInfo) async {
    final restored = await widget.entitlementChecker(customerInfo);
    if (!mounted || _didCompleteRoute) return;
    if (restored) {
      _close(_PaywallOutcome.restored);
      return;
    }
    await _showStatusDialog(
      icon: Icons.receipt_long_rounded,
      accentColor: AppColors.accentGold,
      title: 'No Active Purchases Found',
      message:
          'We checked your store account, but no active SettleSmart Pro subscription was found to restore.\n\nMake sure you are signed into the account you originally subscribed with, or start your 7-day free trial.',
    );
  }

  Future<void> _handlePurchaseError(PurchasesError error) async {
    if (error.code == PurchasesErrorCode.purchaseCancelledError) return;
    await _showStatusDialog(
      icon: Icons.error_outline_rounded,
      accentColor: AppColors.debtRed,
      title: 'Purchase Could Not Complete',
      message: _formatErrorMessage(error, isRestore: false),
    );
  }

  Future<void> _handleRestoreError(PurchasesError error) async {
    if (error.code == PurchasesErrorCode.purchaseCancelledError) return;
    await _showStatusDialog(
      icon: Icons.error_outline_rounded,
      accentColor: AppColors.debtRed,
      title: 'Unable to Restore Purchases',
      message: _formatErrorMessage(error, isRestore: true),
    );
  }

  String _formatErrorMessage(
    PurchasesError error, {
    required bool isRestore,
  }) {
    switch (error.code) {
      case PurchasesErrorCode.networkError:
      case PurchasesErrorCode.offlineConnectionError:
        return 'No internet connection detected. Please check your connection and try again.';
      case PurchasesErrorCode.storeProblemError:
        return 'The store billing service is temporarily unavailable. Please try again in a moment.';
      case PurchasesErrorCode.operationAlreadyInProgressError:
        return 'A billing request is already in progress. Please wait a moment and try again.';
      default:
        final trimmed = error.message.trim();
        if (trimmed.isNotEmpty) return trimmed;
        return isRestore
            ? 'Unable to verify previous purchases right now. Please try again shortly.'
            : 'Unable to complete your purchase right now. Please try again shortly.';
    }
  }

  Future<void> _handleMandatoryDismissAttempt() {
    return _showStatusDialog(
      icon: Icons.workspace_premium_rounded,
      accentColor: PremiumGuard._emeraldPrimary,
      title: 'Select a Plan to Continue',
      message:
          'Your account is signed up! Please choose the Monthly or Yearly plan to start your 7-day free trial and continue into SettleSmart.',
      primaryButtonText: 'Choose a Plan',
      secondaryActionLabel: 'Sign Out',
      onSecondaryAction: () => _close(_PaywallOutcome.signOut),
    );
  }

  Future<void> _showStatusDialog({
    required IconData icon,
    required Color accentColor,
    required String title,
    required String message,
    String primaryButtonText = 'Got It',
    String? secondaryActionLabel,
    VoidCallback? onSecondaryAction,
  }) async {
    if (!mounted || _didCompleteRoute || _isShowingFeedbackDialog) return;
    _isShowingFeedbackDialog = true;
    try {
      await showDialog<void>(
        context: context,
        builder: (dialogContext) => Dialog(
          backgroundColor: PremiumGuard._dialogSurface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(24),
            side: BorderSide(color: Colors.white.withValues(alpha: 0.12)),
          ),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(24, 24, 24, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 52,
                  height: 52,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: accentColor.withValues(alpha: 0.14),
                    border: Border.all(
                      color: accentColor.withValues(alpha: 0.35),
                    ),
                  ),
                  child: Icon(icon, color: accentColor, size: 26),
                ),
                const SizedBox(height: 16),
                Text(
                  title,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -0.2,
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  message,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: PremiumGuard._mutedSlate,
                    fontSize: 13.5,
                    height: 1.45,
                  ),
                ),
                const SizedBox(height: 22),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    style: FilledButton.styleFrom(
                      backgroundColor: PremiumGuard._emeraldPrimary,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    onPressed: () => Navigator.of(dialogContext).pop(),
                    child: Text(
                      primaryButtonText,
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                  ),
                ),
                if (secondaryActionLabel != null && onSecondaryAction != null) ...[
                  const SizedBox(height: 8),
                  TextButton(
                    onPressed: () {
                      Navigator.of(dialogContext).pop();
                      onSecondaryAction();
                    },
                    child: Text(
                      secondaryActionLabel,
                      style: const TextStyle(
                        color: PremiumGuard._mutedSlate,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      );
    } finally {
      if (mounted) {
        _isShowingFeedbackDialog = false;
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final callbacks = PaywallSurfaceCallbacks(
      onPurchaseCompleted: _handlePurchaseCompleted,
      onPurchaseCancelled: () {},
      onPurchaseError: _handlePurchaseError,
      onRestoreCompleted: _handleRestoreCompleted,
      onRestoreError: _handleRestoreError,
      onDismiss: () {
        if (widget.isMandatory) {
          _handleMandatoryDismissAttempt();
        } else {
          _close(_PaywallOutcome.dismissed);
        }
      },
    );

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) {
          if (widget.isMandatory) {
            _handleMandatoryDismissAttempt();
          } else {
            _close(_PaywallOutcome.dismissed);
          }
        }
      },
      child: AnnotatedRegion<SystemUiOverlayStyle>(
        value: SystemUiOverlayStyle.light.copyWith(
          statusBarColor: PremiumGuard._obsidianBg,
          systemNavigationBarColor: PremiumGuard._obsidianBg,
          systemNavigationBarIconBrightness: Brightness.light,
        ),
        child: Scaffold(
          backgroundColor: PremiumGuard._obsidianBg,
          body: SafeArea(
            child: widget.paywallBuilder(callbacks),
          ),
        ),
      ),
    );
  }
}
