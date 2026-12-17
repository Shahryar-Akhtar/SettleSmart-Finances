import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:purchases_flutter/purchases_flutter.dart';
import 'package:supabase_flutter/supabase_flutter.dart' hide AuthState;

import 'package:homehq/core/services/plan_selection_gate_service.dart';
import 'package:homehq/core/services/subscription_service.dart';
import 'package:homehq/core/widgets/premium_guard.dart';
import 'package:homehq/core/widgets/settlesmart_paywall_sheet.dart';
import 'package:homehq/features/auth/domain/entities/app_user.dart';
import 'package:homehq/features/auth/presentation/bloc/auth_bloc.dart';

/// Mandatory full-screen SettleSmart Pro plan selection screen shown right after
/// a new account signs up (Email, Google, or Apple) and re-shown on subsequent
/// launches until the user selects a plan or restores an active subscription.
class PlanSelectionPage extends StatefulWidget {
  final Offerings? initialOfferings;
  final Future<Offerings?> Function()? loadOfferings;
  final Future<bool> Function(Package package)? onPurchasePackage;
  final Future<bool> Function()? onRestorePurchases;

  const PlanSelectionPage({
    super.key,
    this.initialOfferings,
    this.loadOfferings,
    this.onPurchasePackage,
    this.onRestorePurchases,
  });

  @override
  State<PlanSelectionPage> createState() => _PlanSelectionPageState();
}

class _PlanSelectionPageState extends State<PlanSelectionPage> {
  bool _hasCheckedHostedPaywall = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _maybePresentConfiguredPaywall();
    });
  }

  Future<void> _maybePresentConfiguredPaywall() async {
    if (_hasCheckedHostedPaywall || !mounted) return;
    _hasCheckedHostedPaywall = true;

    if (!SubscriptionService.isConfigured) return;

    final authState = context.read<AuthBloc>().state;
    if (authState is! Authenticated) return;

    try {
      if (await SubscriptionService.isPremium()) {
        await _completeForUser(authState.user, 'active_entitlement');
        return;
      }
    } catch (_) {}

    if (!mounted) return;
    final unlocked = await PremiumGuard.showPaywall(
      context: context,
      isMandatory: true,
      onMandatorySignOut: _handleSignOut,
    );

    if (!mounted) return;
    if (unlocked) {
      await _completeForUser(authState.user, 'subscription');
    }
  }

  Future<void> _completeForUser(AppUser user, String planId) async {
    SupabaseClient? client;
    try {
      client = Supabase.instance.client;
    } catch (_) {
      client = null;
    }

    await PlanSelectionGateService.markCompleted(
      user.uid,
      email: user.email,
      planId: planId,
      supabaseClient: client,
    );

    if (!mounted) return;
    try {
      GoRouter.of(context).go('/dashboard');
    } catch (_) {}
  }

  void _handleSignOut() {
    if (!mounted) return;
    context.read<AuthBloc>().add(const SignOutRequested());
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bgColor = isDark ? const Color(0xFF0A0F12) : const Color(0xFFF3F5F1);

    return PopScope(
      canPop: false,
      child: Scaffold(
        backgroundColor: bgColor,
        body: BlocBuilder<AuthBloc, AuthState>(
          builder: (context, authState) {
            final user = authState is Authenticated ? authState.user : null;
            return SettleSmartPaywallSheet(
              initialOfferings: widget.initialOfferings,
              loadOfferings: widget.loadOfferings,
              onPurchasePackage: widget.onPurchasePackage,
              onRestorePurchases: widget.onRestorePurchases,
              isMandatory: true,
              isFullScreen: true,
              onSignOut: _handleSignOut,
              onPlanActivated: user == null
                  ? null
                  : (planId) => _completeForUser(user, planId),
            );
          },
        ),
      ),
    );
  }
}
