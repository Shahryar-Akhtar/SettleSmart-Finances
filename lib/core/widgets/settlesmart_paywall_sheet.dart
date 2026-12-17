import 'package:flutter/material.dart';
import 'package:purchases_flutter/purchases_flutter.dart';
import 'package:homehq/core/services/subscription_service.dart';
import 'package:homehq/core/theme/app_colors.dart';
import 'package:homehq/core/theme/app_theme.dart';
import 'package:homehq/core/widgets/legal_policy_dialog.dart';
import 'package:homehq/features/mascot/domain/models/mascot_enums.dart';
import 'package:homehq/features/mascot/domain/models/mascot_outfit.dart';
import 'package:homehq/features/mascot/presentation/widgets/notey_mascot.dart';

enum _BillingPlanChoice { annual, monthly }

/// Native SettleSmart Pro paywall modal sheet styled with SettleSmart's
/// Obsidian/Pearl theme, Notey mascot hero, and RevenueCat billing helpers.
class SettleSmartPaywallSheet extends StatefulWidget {
  final Offerings? initialOfferings;
  final Future<Offerings?> Function()? loadOfferings;
  final Future<bool> Function(Package package)? onPurchasePackage;
  final Future<bool> Function()? onRestorePurchases;
  final bool isMandatory;
  final bool isFullScreen;
  final Future<void> Function(String selectedPlanId)? onPlanActivated;
  final VoidCallback? onSignOut;

  const SettleSmartPaywallSheet({
    super.key,
    this.initialOfferings,
    this.loadOfferings,
    this.onPurchasePackage,
    this.onRestorePurchases,
    this.isMandatory = false,
    this.isFullScreen = false,
    this.onPlanActivated,
    this.onSignOut,
  });

  /// Presents the paywall modal bottom sheet and returns `true` if Pro was unlocked.
  static Future<bool> show(
    BuildContext context, {
    bool isMandatory = false,
    VoidCallback? onSignOut,
  }) async {
    final result = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      isDismissible: !isMandatory,
      enableDrag: !isMandatory,
      backgroundColor: Colors.transparent,
      builder: (_) => SettleSmartPaywallSheet(
        isMandatory: isMandatory,
        onSignOut: onSignOut,
      ),
    );
    return result == true;
  }

  @override
  State<SettleSmartPaywallSheet> createState() => _SettleSmartPaywallSheetState();
}

class _SettleSmartPaywallSheetState extends State<SettleSmartPaywallSheet> {
  _BillingPlanChoice _selectedPlan = _BillingPlanChoice.annual;
  Offerings? _offerings;
  bool _isLoadingOfferings = false;
  bool _isSubmitting = false;

  @override
  void initState() {
    super.initState();
    _offerings = widget.initialOfferings;
    if (_offerings == null && SubscriptionService.isConfigured) {
      _fetchOfferings();
    } else if (_offerings == null && widget.loadOfferings != null) {
      _fetchOfferings();
    }
  }

  Future<void> _fetchOfferings() async {
    setState(() => _isLoadingOfferings = true);
    try {
      final loader = widget.loadOfferings ?? SubscriptionService.getOfferings;
      final fetched = await loader();
      if (mounted) {
        setState(() {
          _offerings = fetched;
          _isLoadingOfferings = false;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() => _isLoadingOfferings = false);
      }
    }
  }

  Package? _findPackage(PackageType targetType) {
    final current = _offerings?.current;
    if (current == null) return null;
    if (targetType == PackageType.annual && current.annual != null) {
      return current.annual;
    }
    if (targetType == PackageType.monthly && current.monthly != null) {
      return current.monthly;
    }
    for (final pkg in current.availablePackages) {
      if (pkg.packageType == targetType) return pkg;
    }
    return null;
  }

  Package? get _selectedPackage => _selectedPlan == _BillingPlanChoice.annual
      ? _findPackage(PackageType.annual)
      : _findPackage(PackageType.monthly);

  String _formatPeriodUnit(IntroductoryPrice intro) {
    final count = intro.periodNumberOfUnits * (intro.cycles > 1 ? intro.cycles : 1);
    if ((intro.periodUnit == PeriodUnit.week && count == 1) ||
        (intro.periodUnit == PeriodUnit.day && count == 7)) {
      return '7-day';
    }
    final unit = switch (intro.periodUnit) {
      PeriodUnit.day => 'day',
      PeriodUnit.week => 'week',
      PeriodUnit.month => 'month',
      PeriodUnit.year => 'year',
      PeriodUnit.unknown => 'period',
    };
    return '$count-$unit';
  }

  String _annualSubtitle(Package? annualPkg) {
    final intro = annualPkg?.storeProduct.introductoryPrice;
    final perMonth = annualPkg?.storeProduct.pricePerMonthString;
    if (intro != null && intro.price == 0) {
      final periodLabel = _formatPeriodUnit(intro);
      final monthlyBreak = perMonth != null ? ' · $perMonth/mo eq.' : '';
      return '$periodLabel free trial$monthlyBreak · Cancel anytime';
    }
    final approxMonthly = '\$${(SubscriptionService.yearlyPriceUsd / 12).toStringAsFixed(2)}/mo';
    return '${SubscriptionService.freeTrialDays}-day free trial · ~$approxMonthly · Billed annually';
  }

  String _monthlySubtitle(Package? monthlyPkg) {
    final intro = monthlyPkg?.storeProduct.introductoryPrice;
    final stdPrice =
        monthlyPkg?.storeProduct.priceString ??
        '\$${SubscriptionService.monthlyStandardPriceUsd.toStringAsFixed(2)}';
    final defaultIntroPrice =
        '\$${SubscriptionService.monthlyIntroPriceUsd.toStringAsFixed(2)}';
    if (intro != null && intro.price > 0) {
      final cycles = intro.cycles > 1 ? intro.cycles : SubscriptionService.monthlyIntroDurationMonths;
      return '${SubscriptionService.freeTrialDays}-day free trial · First $cycles mo ${intro.priceString}/mo, then $stdPrice/mo';
    }
    return '${SubscriptionService.freeTrialDays}-day free trial · First ${SubscriptionService.monthlyIntroDurationMonths} mo $defaultIntroPrice/mo, then $stdPrice/mo';
  }

  String _ctaLabel() {
    final pkg = _selectedPackage;
    final intro = pkg?.storeProduct.introductoryPrice;
    if (intro != null && intro.price == 0) {
      final label = _formatPeriodUnit(intro);
      final parts = label.split('-');
      final titleLabel = parts.length == 2 && parts[1].isNotEmpty
          ? '${parts[0]}-${parts[1][0].toUpperCase()}${parts[1].substring(1)}'
          : label;
      return 'Start $titleLabel Free Trial';
    }
    return 'Start ${SubscriptionService.freeTrialDays}-Day Free Trial';
  }

  String get _selectedPlanId =>
      _selectedPlan == _BillingPlanChoice.annual ? 'yearly' : 'monthly';

  Future<void> _completeActivation(String planId) async {
    if (widget.onPlanActivated != null) {
      await widget.onPlanActivated!(planId);
      if (mounted) {
        setState(() => _isSubmitting = false);
      }
      return;
    }
    if (mounted) {
      Navigator.of(context).pop(true);
    }
  }

  Future<void> _handlePurchase() async {
    if (_isSubmitting) return;
    final pkg = _selectedPackage;
    if (pkg == null) {
      if (widget.isMandatory &&
          !SubscriptionService.isConfigured &&
          widget.onPurchasePackage == null) {
        setState(() => _isSubmitting = true);
        _showFeedback(
          'Your ${SubscriptionService.freeTrialDays}-day free trial (${_selectedPlanId == 'yearly' ? 'Yearly' : 'Monthly'} plan) is selected!',
          isSuccess: true,
        );
        await _completeActivation(_selectedPlanId);
        return;
      }
      _showFeedback(
        SubscriptionService.isConfigured
            ? 'Loading subscription plans — please try again in a moment.'
            : 'Store products are not linked yet. Add your RevenueCat API key to purchase.',
      );
      return;
    }

    setState(() => _isSubmitting = true);
    try {
      final purchaser = widget.onPurchasePackage ?? SubscriptionService.purchasePackage;
      final unlocked = await purchaser(pkg);
      if (!mounted) return;
      if (unlocked) {
        _showFeedback('Welcome to SettleSmart Pro!', isSuccess: true);
        await _completeActivation(_selectedPlanId);
      } else {
        setState(() => _isSubmitting = false);
      }
    } catch (_) {
      if (!mounted) return;
      setState(() => _isSubmitting = false);
      _showFeedback('Purchase could not be completed. Please try again.');
    }
  }

  Future<void> _handleRestore() async {
    if (_isSubmitting) return;
    setState(() => _isSubmitting = true);
    try {
      final restorer = widget.onRestorePurchases ?? SubscriptionService.restorePurchases;
      final restored = await restorer();
      if (!mounted) return;
      if (restored) {
        _showFeedback('Subscription restored!', isSuccess: true);
        await _completeActivation('restored');
      } else {
        setState(() => _isSubmitting = false);
        _showFeedback('No active subscription found for this account.');
      }
    } catch (_) {
      if (!mounted) return;
      setState(() => _isSubmitting = false);
      _showFeedback('Unable to restore purchases right now.');
    }
  }

  void _showFeedback(String message, {bool isSuccess = false}) {
    final messenger = ScaffoldMessenger.maybeOf(context);
    if (messenger == null) return;
    messenger.showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: isSuccess ? const Color(0xFF10B981) : null,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final sheetBg = isDark ? const Color(0xFF0A0F12) : const Color(0xFFF3F5F1);
    final cardBg = isDark ? const Color(0xFF11171E) : Colors.white;
    final mutedText = isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B);
    final annualPkg = _findPackage(PackageType.annual);
    final monthlyPkg = _findPackage(PackageType.monthly);

    final annualPriceText =
        annualPkg?.storeProduct.priceString ??
        '\$${SubscriptionService.yearlyPriceUsd.toStringAsFixed(2)}';
    final monthlyIntro = monthlyPkg?.storeProduct.introductoryPrice;
    final monthlyStandardPriceText =
        monthlyPkg?.storeProduct.priceString ??
        '\$${SubscriptionService.monthlyStandardPriceUsd.toStringAsFixed(2)}';
    final monthlyPriceText = (monthlyIntro != null && monthlyIntro.price > 0)
        ? monthlyIntro.priceString
        : '\$${SubscriptionService.monthlyIntroPriceUsd.toStringAsFixed(2)}';

    final content = Container(
      decoration: BoxDecoration(
        color: sheetBg,
        borderRadius: widget.isFullScreen
            ? BorderRadius.zero
            : const BorderRadius.vertical(
                top: Radius.circular(AppTheme.radiusSheet),
              ),
        border: (!widget.isFullScreen && isDark)
            ? Border.all(color: Colors.white.withValues(alpha: 0.08))
            : null,
      ),
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(
          20,
          widget.isFullScreen ? 16 : 12,
          20,
          24,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (!widget.isMandatory)
              // Drag handle & Close button
              Row(
                children: [
                  const SizedBox(width: 40),
                  Expanded(
                    child: Center(
                      child: Container(
                        width: 42,
                        height: 4,
                        decoration: BoxDecoration(
                          color: isDark ? Colors.white24 : Colors.black12,
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                    ),
                  ),
                  IconButton(
                    key: const Key('paywall_close_button'),
                    onPressed: _isSubmitting ? null : () => Navigator.of(context).pop(false),
                    icon: Icon(Icons.close_rounded, color: mutedText),
                    tooltip: 'Close',
                  ),
                ],
              )
            else ...[
              Container(
                key: const Key('paywall_mandatory_banner'),
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(
                  color: const Color(0xFF10B981).withValues(alpha: isDark ? 0.16 : 0.12),
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(
                    color: const Color(0xFF10B981).withValues(alpha: 0.35),
                  ),
                ),
                child: Text(
                  'ACCOUNT SIGNED UP · SELECT A PLAN TO CONTINUE',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.7,
                    color: isDark ? AppColors.accentMint : const Color(0xFF047857),
                  ),
                ),
              ),
              const SizedBox(height: 12),
            ],

              // Hero card with Notey Mascot & Pro Trial Pill
              Container(
                width: double.infinity,
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 18),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: isDark
                        ? const [Color(0xFF064E3B), Color(0xFF0B241E), Color(0xFF11171E)]
                        : const [Color(0xFFECFDF5), Color(0xFFD1FAE5), Colors.white],
                  ),
                  borderRadius: BorderRadius.circular(AppTheme.radiusHero),
                  border: Border.all(
                    color: const Color(0xFF10B981).withValues(alpha: isDark ? 0.35 : 0.25),
                  ),
                ),
                child: Column(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
                      decoration: BoxDecoration(
                        color: AppColors.accentGold.withValues(alpha: isDark ? 0.2 : 0.16),
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(
                          color: AppColors.accentGold.withValues(alpha: 0.45),
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.workspace_premium_rounded,
                            size: 15,
                            color: isDark ? const Color(0xFFFDE68A) : const Color(0xFFB45309),
                          ),
                          const SizedBox(width: 6),
                          Text(
                            'SETTLESMART PRO',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 0.9,
                              color: isDark ? const Color(0xFFFDE68A) : const Color(0xFF92400E),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 8),
                    const NoteyMascot(
                      size: 86,
                      mood: MascotMood.celebrate,
                      outfit: MascotOutfit(head: HeadAccessory.crown),
                      interactive: false,
                      showSpeechBubble: false,
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Unlock SettleSmart Pro',
                      textAlign: TextAlign.center,
                      style: theme.textTheme.headlineSmall?.copyWith(
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      widget.isMandatory
                          ? 'Your account is active — pick Monthly or Yearly to start your ${SubscriptionService.freeTrialDays}-day free trial'
                          : 'Every new user starts with a ${SubscriptionService.freeTrialDays}-day free trial',
                      textAlign: TextAlign.center,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: isDark ? AppColors.accentMint : const Color(0xFF047857),
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),

              // Value Propositions
              _PaywallFeatureRow(
                icon: Icons.document_scanner_rounded,
                title: 'Smart Safe-to-Spend & AI Receipt Scanning',
                subtitle: 'Know your daily budget headroom and scan bills in seconds.',
                isDark: isDark,
              ),
              const SizedBox(height: 10),
              _PaywallFeatureRow(
                icon: Icons.groups_rounded,
                title: 'Shared Spaces & Debt Simplification',
                subtitle: 'Split expenses fairly and settle group balances cleanly.',
                isDark: isDark,
              ),
              const SizedBox(height: 10),
              _PaywallFeatureRow(
                icon: Icons.auto_awesome_rounded,
                title: 'Full Notey Companion & Cloud Backup',
                subtitle: 'Unlock wardrobe streaks, chores, and real-time device sync.',
                isDark: isDark,
              ),
              const SizedBox(height: 10),
              _PaywallFeatureRow(
                icon: Icons.cloud_done_rounded,
                title: 'Unlimited Spaces & Offline-First Sync',
                subtitle: 'Manage unlimited shared spaces offline with automatic sync.',
                isDark: isDark,
              ),
              const SizedBox(height: 18),

              if (_isLoadingOfferings)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 10),
                  child: LinearProgressIndicator(minHeight: 2),
                ),

              // Yearly Plan Card
              _PlanOptionCard(
                key: const Key('paywall_plan_annual'),
                title: 'Yearly',
                badgeText: 'SAVE 33% · BEST VALUE',
                badgeColor: AppColors.accentGold,
                priceLabel: '$annualPriceText/yr',
                subtitle: _annualSubtitle(annualPkg),
                isSelected: _selectedPlan == _BillingPlanChoice.annual,
                cardBg: cardBg,
                isDark: isDark,
                onTap: () => setState(() => _selectedPlan = _BillingPlanChoice.annual),
              ),
              const SizedBox(height: 10),

              // Monthly Plan Card
              _PlanOptionCard(
                key: const Key('paywall_plan_monthly'),
                title: 'Monthly',
                badgeText: '70% OFF · FIRST 3 MO',
                badgeColor: const Color(0xFF10B981),
                strikePriceLabel: '$monthlyStandardPriceText/mo',
                priceLabel: '$monthlyPriceText/mo',
                subtitle: _monthlySubtitle(monthlyPkg),
                isSelected: _selectedPlan == _BillingPlanChoice.monthly,
                cardBg: cardBg,
                isDark: isDark,
                onTap: () => setState(() => _selectedPlan = _BillingPlanChoice.monthly),
              ),
              const SizedBox(height: 18),

              // Primary Subscribe CTA
              SizedBox(
                width: double.infinity,
                height: 52,
                child: FilledButton(
                  key: const Key('paywall_cta_button'),
                  style: FilledButton.styleFrom(
                    backgroundColor: const Color(0xFF10B981),
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                  ),
                  onPressed: _isSubmitting ? null : _handlePurchase,
                  child: _isSubmitting
                      ? const SizedBox(
                          width: 22,
                          height: 22,
                          child: CircularProgressIndicator(
                            strokeWidth: 2.4,
                            color: Colors.white,
                          ),
                        )
                      : Text(
                          _ctaLabel(),
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                ),
              ),
              const SizedBox(height: 10),
              Text(
                'Cancel anytime in Google Play or Apple App Store before trial ends.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 12, color: mutedText),
              ),
              const SizedBox(height: 12),

              // Restore & Legal Policy Links
              Wrap(
                alignment: WrapAlignment.center,
                spacing: 6,
                runSpacing: 2,
                children: [
                  TextButton(
                    key: const Key('paywall_restore_button'),
                    onPressed: _isSubmitting ? null : _handleRestore,
                    child: Text(
                      'Restore Purchases',
                      style: TextStyle(fontSize: 12.5, color: mutedText),
                    ),
                  ),
                  TextButton(
                    onPressed: () => LegalPolicyViewer.show(context, LegalPolicyType.terms),
                    child: Text(
                      'Terms',
                      style: TextStyle(fontSize: 12.5, color: mutedText),
                    ),
                  ),
                  TextButton(
                    onPressed: () => LegalPolicyViewer.show(context, LegalPolicyType.privacy),
                    child: Text(
                      'Privacy',
                      style: TextStyle(fontSize: 12.5, color: mutedText),
                    ),
                  ),
                  TextButton(
                    onPressed: () => LegalPolicyViewer.show(context, LegalPolicyType.refund),
                    child: Text(
                      'Refunds',
                      style: TextStyle(fontSize: 12.5, color: mutedText),
                    ),
                  ),
                ],
              ),
              if (widget.isMandatory && widget.onSignOut != null) ...[
                const SizedBox(height: 4),
                TextButton(
                  key: const Key('paywall_sign_out_button'),
                  onPressed: _isSubmitting
                      ? null
                      : () {
                          if (!widget.isFullScreen) {
                            Navigator.of(context).pop(false);
                          }
                          widget.onSignOut?.call();
                        },
                  child: Text(
                    'Sign out & use another account',
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: mutedText,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      );

    final wrapped = widget.isFullScreen
        ? SafeArea(child: SizedBox.expand(child: content))
        : ConstrainedBox(
            constraints: BoxConstraints(
              maxHeight: MediaQuery.sizeOf(context).height * 0.92,
            ),
            child: content,
          );

    return PopScope(
      canPop: !widget.isMandatory,
      child: wrapped,
    );
  }
}

class _PaywallFeatureRow extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final bool isDark;

  const _PaywallFeatureRow({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.isDark,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 34,
          height: 34,
          decoration: BoxDecoration(
            color: const Color(0xFF10B981).withValues(alpha: isDark ? 0.16 : 0.12),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Icon(
            icon,
            size: 18,
            color: isDark ? AppColors.accentMint : const Color(0xFF047857),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: theme.textTheme.bodyMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              Text(
                subtitle,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _PlanOptionCard extends StatelessWidget {
  final String title;
  final String badgeText;
  final Color badgeColor;
  final String? strikePriceLabel;
  final String priceLabel;
  final String subtitle;
  final bool isSelected;
  final Color cardBg;
  final bool isDark;
  final VoidCallback onTap;

  const _PlanOptionCard({
    super.key,
    required this.title,
    required this.badgeText,
    required this.badgeColor,
    this.strikePriceLabel,
    required this.priceLabel,
    required this.subtitle,
    required this.isSelected,
    required this.cardBg,
    required this.isDark,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final borderColor = isSelected
        ? const Color(0xFF10B981)
        : (isDark ? Colors.white.withValues(alpha: 0.1) : Colors.black.withValues(alpha: 0.08));

    return Material(
      color: cardBg,
      borderRadius: BorderRadius.circular(AppTheme.radiusCard),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppTheme.radiusCard),
        child: Container(
          padding: const EdgeInsets.all(15),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppTheme.radiusCard),
            border: Border.all(
              color: borderColor,
              width: isSelected ? 2 : 1,
            ),
            color: isSelected
                ? const Color(0xFF10B981).withValues(alpha: isDark ? 0.08 : 0.05)
                : null,
          ),
          child: Row(
            children: [
              Icon(
                isSelected ? Icons.check_circle_rounded : Icons.radio_button_unchecked_rounded,
                color: isSelected
                    ? const Color(0xFF10B981)
                    : (isDark ? Colors.white38 : Colors.black26),
                size: 22,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: 8,
                      runSpacing: 4,
                      children: [
                        Text(
                          title,
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                          decoration: BoxDecoration(
                            color: badgeColor.withValues(alpha: isDark ? 0.2 : 0.14),
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Text(
                            badgeText,
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w800,
                              color: isDark ? badgeColor : badgeColor.withValues(alpha: 1.0),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      subtitle,
                      style: TextStyle(
                        fontSize: 12.5,
                        color: isDark ? const Color(0xFF94A3B8) : const Color(0xFF475569),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (strikePriceLabel != null)
                    Text(
                      strikePriceLabel!,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        decoration: TextDecoration.lineThrough,
                        color: isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B),
                      ),
                    ),
                  Text(
                    priceLabel,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
