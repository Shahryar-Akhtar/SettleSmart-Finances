import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:homehq/core/events/app_events.dart';
import 'package:homehq/core/theme/app_colors.dart';
import 'package:homehq/core/widgets/guest_guard.dart';
import 'package:homehq/core/widgets/sign_up_bottom_sheet.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:go_router/go_router.dart';
import 'package:homehq/core/services/network_info_service.dart';
import 'package:homehq/core/widgets/offline_notice_bottom_sheet.dart';
import 'package:homehq/core/utils/currency_extension.dart';
import 'package:homehq/features/budget/services/budget_service.dart';
import 'package:homehq/features/onboarding_tour/services/tour_service.dart';

class BudgetHeroCard extends StatefulWidget {
  final BudgetData budgetData;
  final VoidCallback? onTap;

  const BudgetHeroCard({super.key, required this.budgetData, this.onTap});

  @override
  State<BudgetHeroCard> createState() => _BudgetHeroCardState();
}

class _BudgetHeroCardState extends State<BudgetHeroCard> {
  double _scale = 1.0;
  StreamSubscription<ConnectivityRestoredEvent>? _connectivityRestoredSub;
  StreamSubscription<ConnectivityLostEvent>? _connectivityLostSub;

  @override
  void initState() {
    super.initState();
    _connectivityRestoredSub = AppEventBus.on<ConnectivityRestoredEvent>().listen((_) {
      if (mounted) setState(() {});
    });
    _connectivityLostSub = AppEventBus.on<ConnectivityLostEvent>().listen((_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _connectivityRestoredSub?.cancel();
    _connectivityLostSub?.cancel();
    super.dispose();
  }

  void _onTapDown(TapDownDetails _) {
    HapticFeedback.lightImpact();
    setState(() => _scale = 0.97);
  }

  void _onTapUp(TapUpDetails _) {
    setState(() => _scale = 1.0);
  }

  void _onTapCancel() {
    setState(() => _scale = 1.0);
  }

  @override
  Widget build(BuildContext context) {
    final budget = widget.budgetData;
    final theme = Theme.of(context);
    final formatter = context.personalCurrencyFormatter;
    final isLight = theme.brightness == Brightness.light;

    final isOnline = NetworkInfoService.lastKnownOnline;
    if (!isOnline) {
      return _buildOfflineCard(context, theme, isLight);
    }

    if (budget.monthlyBudget <= 0) {
      return _buildSetupCard(context, theme, isLight);
    }

    final totalSpent = budget.spentThisMonth + budget.fixedBillsTotal;
    final progress = budget.effectiveBudget > 0
        ? (totalSpent / budget.effectiveBudget).clamp(0.0, 1.5)
        : 0.0;
    final isOverBudget = budget.remaining < 0;
    final isNearLimit = progress > 0.8 && !isOverBudget;

    final Color statusColor = isOverBudget
        ? Colors.red.shade400
        : isNearLimit
            ? Colors.orange.shade400
            : AppColors.accentMint;

    final percentUsed = (progress * 100).clamp(0, 999).toInt();

    return GestureDetector(
      onTapDown: _onTapDown,
      onTapUp: _onTapUp,
      onTapCancel: _onTapCancel,
      onTap: () async {
        if (!GuestGuard.isAuthenticated(context)) {
          final hasTried = TourService.hasTriedGuestBudgetTour;
          if (!hasTried) {
            await TourService.markGuestBudgetTourTried();
            TourService.startBudgetTour();
            if (context.mounted) {
              context.push('/budget');
            }
          } else {
            SignUpBottomSheet.show(context, showSmartBudgetTourOption: true);
          }
        } else {
          if (widget.onTap != null) {
            widget.onTap!();
          } else {
            context.push('/budget');
          }
        }
      },
      child: AnimatedScale(
        scale: _scale,
        duration: const Duration(milliseconds: 150),
        curve: Curves.easeOutCubic,
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: isLight
                  ? const [Color(0xFF1B4332), Color(0xFF2D6A4F)]
                  : const [Color(0xFF064E3B), Color(0xFF047857), Color(0xFF065F46)],
            ),
            borderRadius: BorderRadius.circular(24),
            border: Border.all(
              color: Colors.white.withValues(alpha: isLight ? 0.08 : 0.12),
              width: 1.0,
            ),
            boxShadow: [
              BoxShadow(
                color: const Color(0xFF047857).withValues(alpha: isLight ? 0.2 : 0.32),
                blurRadius: 20,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Top row: label + status badge + chevron
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(6),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.15),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: const Icon(
                          Icons.account_balance_wallet_rounded,
                          size: 18,
                          color: Colors.white,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Text(
                        'Smart Budget',
                        style: theme.textTheme.labelLarge?.copyWith(
                          color: Colors.white,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 0.5,
                        ),
                      ),
                    ],
                  ),
                  Row(
                    children: [
                      // Status badge
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(
                          color: statusColor.withValues(alpha: 0.20),
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(
                            color: statusColor.withValues(alpha: 0.35),
                            width: 0.9,
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              isOverBudget
                                  ? Icons.warning_rounded
                                  : Icons.check_circle_rounded,
                              size: 14,
                              color: statusColor,
                            ),
                            const SizedBox(width: 4),
                            Text(
                              isOverBudget
                                  ? 'Over'
                                  : isNearLimit
                                      ? 'Caution'
                                      : 'On Track',
                              style: theme.textTheme.labelSmall?.copyWith(
                                color: statusColor,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      Icon(Icons.chevron_right_rounded,
                          color: Colors.white.withValues(alpha: 0.6)),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 20),

              // Safe to Spend amount with shimmer on first load
              TweenAnimationBuilder<double>(
                tween: Tween(begin: 0, end: budget.safeToSpendPerDay),
                duration: const Duration(milliseconds: 900),
                curve: Curves.easeOutCubic,
                builder: (context, value, _) => Text(
                  formatter.format(value),
                  style: theme.textTheme.headlineLarge?.copyWith(
                    fontWeight: FontWeight.w800,
                    color: Colors.white,
                    letterSpacing: -0.5,
                  ),
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'safe to spend per day',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: Colors.white.withValues(alpha: 0.75),
                  fontWeight: FontWeight.w500,
                ),
              ),
              const SizedBox(height: 20),

              // Premium progress bar
              Stack(
                children: [
                  Container(
                    height: 8,
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
                  TweenAnimationBuilder<double>(
                    tween: Tween(begin: 0, end: progress.clamp(0.0, 1.0)),
                    duration: const Duration(milliseconds: 1200),
                    curve: Curves.easeOutCubic,
                    builder: (context, value, _) => FractionallySizedBox(
                      widthFactor: value,
                      child: Container(
                        height: 8,
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            colors: [
                              statusColor,
                              statusColor.withValues(alpha: 0.7),
                            ],
                          ),
                          borderRadius: BorderRadius.circular(8),
                          boxShadow: [
                            BoxShadow(
                              color: statusColor.withValues(alpha: 0.4),
                              blurRadius: 6,
                              offset: const Offset(0, 2),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),

              // Bottom section: spent / budget on left, percentage + savings at bottom right
              Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    '${formatter.format(totalSpent)} of ${formatter.format(budget.monthlyBudget)}',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: Colors.white.withValues(alpha: 0.90),
                      fontWeight: FontWeight.w600,
                      fontSize: 12,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Align(
                    alignment: Alignment.centerRight,
                    child: Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      alignment: WrapAlignment.end,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2.5),
                          decoration: BoxDecoration(
                            color: Colors.black.withValues(alpha: 0.22),
                            borderRadius: BorderRadius.circular(6),
                            border: Border.all(
                              color: Colors.white.withValues(alpha: 0.15),
                              width: 0.8,
                            ),
                          ),
                          child: Text(
                            '$percentUsed% used',
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: Colors.white.withValues(alpha: 0.95),
                              fontWeight: FontWeight.w600,
                              fontSize: 11,
                            ),
                          ),
                        ),
                        if (budget.unallocatedRollover != 0)
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 8, vertical: 3),
                            decoration: BoxDecoration(
                              color: budget.unallocatedRollover > 0
                                  ? const Color(0xFF10B981).withValues(alpha: 0.22)
                                  : Colors.red.withValues(alpha: 0.22),
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(
                                color: budget.unallocatedRollover > 0
                                    ? const Color(0xFF34D399).withValues(alpha: 0.35)
                                    : Colors.red.withValues(alpha: 0.35),
                                width: 0.9,
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  budget.unallocatedRollover > 0
                                      ? Icons.arrow_upward_rounded
                                      : Icons.arrow_downward_rounded,
                                  size: 11,
                                  color: budget.unallocatedRollover > 0
                                      ? const Color(0xFF34D399)
                                      : const Color(0xFFF87171),
                                ),
                                const SizedBox(width: 3),
                                Text(
                                  '${budget.unallocatedRollover > 0 ? '+' : ''}${formatter.format(budget.unallocatedRollover)}',
                                  style: theme.textTheme.labelSmall?.copyWith(
                                    color: budget.unallocatedRollover > 0
                                        ? const Color(0xFF34D399)
                                        : const Color(0xFFF87171),
                                    fontWeight: FontWeight.bold,
                                    fontSize: 11.5,
                                  ),
                                ),
                              ],
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    ).animate().fadeIn(duration: 500.ms).slideY(begin: 0.08, end: 0);
  }

  Widget _buildSetupCard(BuildContext context, ThemeData theme, bool isLight) {
    return GestureDetector(
      onTapDown: _onTapDown,
      onTapUp: _onTapUp,
      onTapCancel: _onTapCancel,
      onTap: () async {
        if (!GuestGuard.isAuthenticated(context)) {
          final hasTried = TourService.hasTriedGuestBudgetTour;
          if (!hasTried) {
            await TourService.markGuestBudgetTourTried();
            TourService.startBudgetTour();
            if (context.mounted) {
              context.push('/budget');
            }
          } else {
            SignUpBottomSheet.show(context, showSmartBudgetTourOption: true);
          }
        } else {
          if (widget.onTap != null) {
            widget.onTap!();
          } else {
            context.push('/budget');
          }
        }
      },
      child: AnimatedScale(
        scale: _scale,
        duration: const Duration(milliseconds: 150),
        curve: Curves.easeOutCubic,
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 22),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: isLight
                  ? [const Color(0xFF1B4332), const Color(0xFF2D6A4F)]
                  : [
                      const Color(0xFF064E3B),
                      const Color(0xFF047857),
                      const Color(0xFF065F46),
                    ],
            ),
            borderRadius: BorderRadius.circular(24),
            border: isLight
                ? null
                : Border.all(
                    color: Colors.white.withValues(alpha: 0.12),
                    width: 1,
                  ),
            boxShadow: AppColors.shadowLevel3(
                theme.colorScheme.primary, theme.brightness),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: const Icon(
                  Icons.account_balance_wallet_rounded,
                  size: 28,
                  color: Colors.white,
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      'Set Your Monthly Budget',
                      style: theme.textTheme.titleSmall?.copyWith(
                        color: Colors.white,
                        fontWeight: FontWeight.w700,
                        fontSize: 16,
                        letterSpacing: -0.2,
                      ),
                    ),
                    const SizedBox(height: 5),
                    Text(
                      'Track spending, save money, and see your daily safe-to-spend limit.',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: Colors.white.withValues(alpha: 0.82),
                        fontSize: 12.5,
                        height: 1.35,
                      ),
                    ),
                    if (!GuestGuard.isAuthenticated(context) && TourService.hasTriedGuestBudgetTour) ...[
                      const SizedBox(height: 10),
                      GestureDetector(
                        onTap: () {
                          TourService.startBudgetTour();
                          context.push('/budget');
                        },
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.18),
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(
                              color: Colors.white.withValues(alpha: 0.28),
                              width: 1,
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.auto_awesome_rounded,
                                size: 13,
                                color: isLight ? Colors.amber.shade200 : const Color(0xFFFBBF24),
                              ),
                              const SizedBox(width: 5),
                              const Text(
                                'View Smart Budget Tour',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 8),
              const Icon(
                Icons.chevron_right_rounded,
                color: Colors.white70,
              ),
            ],
          ),
        ),
      ),
    ).animate().fadeIn(duration: 500.ms).slideY(begin: 0.08, end: 0);
  }

  Widget _buildOfflineCard(BuildContext context, ThemeData theme, bool isLight) {
    return GestureDetector(
      onTapDown: _onTapDown,
      onTapUp: _onTapUp,
      onTapCancel: _onTapCancel,
      onTap: () {
        HapticFeedback.lightImpact();
        OfflineNoticeBottomSheet.show(context, featureName: 'Smart Budget tracking');
      },
      child: AnimatedScale(
        scale: _scale,
        duration: const Duration(milliseconds: 150),
        curve: Curves.easeOutCubic,
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.all(22),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: isLight
                  ? [const Color(0xFF1B4332), const Color(0xFF2D6A4F)]
                  : [
                      const Color(0xFF064E3B),
                      const Color(0xFF047857),
                      const Color(0xFF065F46),
                    ],
            ),
            borderRadius: BorderRadius.circular(24),
            border: isLight
                ? null
                : Border.all(
                    color: Colors.white.withValues(alpha: 0.12),
                    width: 1,
                  ),
            boxShadow: AppColors.shadowLevel3(
              theme.colorScheme.primary,
              theme.brightness,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(6),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.15),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: const Icon(
                          Icons.account_balance_wallet_rounded,
                          size: 18,
                          color: Colors.white,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Text(
                        'Smart Budget',
                        style: theme.textTheme.labelLarge?.copyWith(
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                          letterSpacing: 0.5,
                        ),
                      ),
                    ],
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.18),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.cloud_off_rounded,
                          size: 13,
                          color: Colors.white,
                        ),
                        SizedBox(width: 4),
                        Text(
                          'Offline',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: Colors.white,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 18),
              Text(
                'Connect to internet to track your smart budget',
                style: theme.textTheme.titleMedium?.copyWith(
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                  fontSize: 17,
                  letterSpacing: -0.2,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'Real-time spending, daily safe limits, and category budgets will resume automatically when online.',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: Colors.white.withValues(alpha: 0.8),
                  height: 1.35,
                ),
              ),
            ],
          ),
        ),
      ),
    ).animate().fadeIn(duration: 500.ms).slideY(begin: 0.08, end: 0);
  }
}
