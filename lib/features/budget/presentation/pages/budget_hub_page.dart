import 'dart:async';
import 'package:homehq/core/events/app_events.dart';
import 'package:homehq/core/widgets/guest_guard.dart';
import 'package:homehq/core/widgets/currency_converter_bottom_sheet.dart';
import 'package:homehq/core/widgets/settlesmart_loader.dart';
import 'package:homehq/core/widgets/app_loading.dart';
import 'package:flutter/material.dart';
import 'package:homehq/core/widgets/app_bar_logo.dart';
import 'package:flutter/services.dart';
import 'package:homehq/core/theme/app_colors.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:go_router/go_router.dart';
import 'package:homehq/core/utils/currency_extension.dart';
import 'package:homehq/features/auth/presentation/bloc/auth_bloc.dart';
import 'package:homehq/features/budget/services/budget_service.dart';
import 'package:homehq/features/household/presentation/bloc/household_bloc.dart';
import 'package:intl/intl.dart';
import 'package:homehq/features/onboarding_tour/domain/tour_registry.dart';
import 'package:homehq/features/onboarding_tour/presentation/budget_tour_overlay.dart';
import 'package:homehq/features/onboarding_tour/services/tour_service.dart';
import 'package:homehq/features/expense/domain/utils/expense_cache_manager.dart';
import 'package:homehq/features/mascot/mascot.dart';

class BudgetHubPage extends StatefulWidget {
  const BudgetHubPage({super.key});

  @override
  State<BudgetHubPage> createState() => _BudgetHubPageState();
}

class _BudgetHubPageState extends State<BudgetHubPage> {
  final BudgetService _budgetService = BudgetService();
  final ScrollController _scrollController = ScrollController();
  BudgetData? _budgetData;
  bool _isLoading = true;
  bool _initialAnimationDone = false;
  bool _isShowingTour = false;
  StreamSubscription<ExpensesSyncedEvent>? _expensesSyncedSub;
  StreamSubscription<ExpenseDeletedEvent>? _expenseDeletedSub;
  StreamSubscription<ExpenseCreatedEvent>? _expenseCreatedSub;

  @override
  void initState() {
    super.initState();
    TourService.budgetTourTriggerNotifier.addListener(_onTourTrigger);
    _expensesSyncedSub = AppEventBus.on<ExpensesSyncedEvent>().listen((_) {
      if (mounted) _loadBudgetData(true);
    });
    _expenseDeletedSub = AppEventBus.on<ExpenseDeletedEvent>().listen((_) {
      if (mounted) _loadBudgetData(true);
    });
    _expenseCreatedSub = AppEventBus.on<ExpenseCreatedEvent>().listen((_) {
      if (mounted) _loadBudgetData(true);
    });
    ExpenseCacheManager.loadFromHive();
    _loadBudgetData();
  }

  @override
  void dispose() {
    _expensesSyncedSub?.cancel();
    _expenseDeletedSub?.cancel();
    _expenseCreatedSub?.cancel();
    TourService.budgetTourTriggerNotifier.removeListener(_onTourTrigger);
    _scrollController.dispose();
    super.dispose();
  }

  void _onTourTrigger() {
    if (TourService.budgetTourTriggerNotifier.value && mounted) {
      if (_budgetData != null && _budgetData!.monthlyBudget > 0) {
        _checkTourTrigger();
      }
    }
  }

  void _checkTourTrigger() {
    if (TourService.budgetTourTriggerNotifier.value &&
        !_isShowingTour) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || _isShowingTour || _budgetData == null || _budgetData!.monthlyBudget <= 0) return;
        final route = ModalRoute.of(context);
        if (route != null && route.animation != null && !route.animation!.isCompleted) {
          void onRouteCompleted(AnimationStatus status) {
            if (status == AnimationStatus.completed) {
              route.animation!.removeStatusListener(onRouteCompleted);
              if (mounted && !_isShowingTour && _budgetData != null && _budgetData!.monthlyBudget > 0) {
                setState(() => _isShowingTour = true);
              }
            }
          }
          route.animation!.addStatusListener(onRouteCompleted);
        } else {
          setState(() => _isShowingTour = true);
        }
      });
    }
  }

  Future<void> _loadBudgetData([bool forceRefresh = false]) async {
    final authState = context.read<AuthBloc>().state;
    final isGuest = authState is! Authenticated;

    if (isGuest) {
      if (!TourService.budgetTourTriggerNotifier.value && !_isShowingTour) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) {
            if (context.canPop()) {
              context.pop();
            } else {
              context.go('/dashboard');
            }
          }
        });
        return;
      }
      if (mounted) {
        setState(() {
          _budgetData = BudgetData.demo;
          _isLoading = false;
        });
        _checkTourTrigger();
      }
      return;
    }

    final householdId = _getHouseholdId();
    if (householdId.isEmpty) {
      if (mounted) setState(() => _isLoading = false);
      return;
    }

    final cached = forceRefresh ? null : _budgetService.getCachedData(householdId);
    if (cached != null) {
      if (mounted) {
        setState(() {
          _budgetData = cached;
          _isLoading = false;
        });
        _checkTourTrigger();
      }
    } else {
      if (mounted) setState(() => _isLoading = true);
    }

    try {
      final data = await _budgetService.computeBudgetData(householdId, forceRefresh: forceRefresh);
      if (mounted) {
        setState(() {
          _budgetData = data;
          _isLoading = false;
        });
        _checkTourTrigger();
      }
    } catch (e) {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  String _getHouseholdId() {
    final hState = context.read<HouseholdBloc>().state;
    if (hState is HouseholdsLoaded && hState.activeHouseholdId != null) {
      return hState.activeHouseholdId!;
    }
    final authState = context.read<AuthBloc>().state;
    if (authState is Authenticated) {
      return authState.user.activeHouseholdId ??
          authState.user.personalHouseholdId ??
          '';
    }
    return '';
  }

  void _showSetBudgetDialog() {
    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => _SetBudgetDialog(
        initialBudget: _budgetData != null && _budgetData!.monthlyBudget > 0
            ? _budgetData!.monthlyBudget.toStringAsFixed(0)
            : "",
        initialRollover: _budgetData != null
            ? _budgetData!.rollover.toStringAsFixed(0)
            : "0",
        currencySymbol: context.personalCurrencyFormatter.currencySymbol,
        onSave: (budgetValue, rolloverValue) async {
          await _budgetService.setMonthlyBudgetWithRollover(
            budgetValue,
            rolloverValue,
          );
          if (mounted) {
            _loadBudgetData();
          }
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final formatter = context.personalCurrencyFormatter;

    return Stack(
      children: [
        Scaffold(
          appBar: AppBar(
            title: const Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                AppBarLogo(height: 24),
                SizedBox(width: 12),
                Text('Smart Budget'),
              ],
            ),
            actions: [
              if (_budgetData != null && _budgetData!.monthlyBudget > 0) ...[
                IconButton(
                  icon: const Icon(Icons.edit_rounded),
                  tooltip: 'Set Budget',
                  onPressed: () => GuestGuard.execute(context, _showSetBudgetDialog),
                ),
              ],
            ],
          ),
          body: _isLoading
              ? Center(
                  child: SettleSmartMascotLoader(
                    size: 140,
                    background: Theme.of(context).brightness == Brightness.dark
                        ? SettleSmartLoaderBackground.dark
                        : SettleSmartLoaderBackground.light,
                  ),
                )
              : Stack(
                  children: [
                    Builder(
                  builder: (context) {
                    if (_budgetData != null && !_initialAnimationDone) {
                      WidgetsBinding.instance.addPostFrameCallback((_) {
                        if (mounted && !_initialAnimationDone) {
                          setState(() => _initialAnimationDone = true);
                        }
                      });
                    }
                    final bool tourActiveOrPending =
                        _isShowingTour || TourService.budgetTourTriggerNotifier.value;
                    return RefreshIndicator(
                      onRefresh: _loadBudgetData,
                      child: ListView(
                        controller: _scrollController,
                        padding: const EdgeInsets.all(16),
                        cacheExtent: 1200,
                        children: [
                          if (_budgetData == null ||
                              _budgetData!.monthlyBudget <= 0) ...[
                            _buildPremiumNoBudgetHeroCard(theme)
                                .animate(
                                  autoPlay: !tourActiveOrPending && !_initialAnimationDone,
                                  target: (tourActiveOrPending || _initialAnimationDone) ? 1 : 0,
                                )
                                .fadeIn(duration: 400.ms, delay: 0.ms)
                                .slideY(begin: tourActiveOrPending ? 0.0 : 0.05, end: 0),
                            const SizedBox(height: 20),
                            _buildAnalyticsAndExpensesRow(
                              theme,
                              formatter,
                              attachKeys: false,
                            ),
                            const SizedBox(height: 28),
                          ] else ...[
                            _buildAiInsightsBanner(theme)
                                .animate(
                                  autoPlay: !tourActiveOrPending && !_initialAnimationDone,
                                  target: (tourActiveOrPending || _initialAnimationDone) ? 1 : 0,
                                )
                                .fadeIn(duration: 400.ms, delay: 0.ms)
                                .slideX(begin: tourActiveOrPending ? 0.0 : 0.1),
                            const SizedBox(height: 14),

                            _buildMainBudgetCard(
                              theme,
                              formatter,
                              key: TourRegistry.budgetMainCardKey,
                            )
                                .animate(
                                  autoPlay: !_initialAnimationDone,
                                  target: _initialAnimationDone ? 1 : 0,
                                )
                                .fadeIn(duration: 400.ms, delay: 0.ms)
                                .slideY(begin: 0.05, end: 0),
                            const SizedBox(height: 20),
                            _buildSafeToSpendCard(
                                  theme,
                                  formatter,
                                  key: TourRegistry.budgetSafeToSpendKey,
                                )
                                .animate(
                                  autoPlay: !_initialAnimationDone,
                                  target: _initialAnimationDone ? 1 : 0,
                                )
                                .fadeIn(duration: 400.ms, delay: 0.ms)
                                .slideY(begin: 0.05, end: 0),
                            const SizedBox(height: 20),
                            _buildAnalyticsAndExpensesRow(
                              theme,
                              formatter,
                              attachKeys: true,
                            ),
                            const SizedBox(height: 20),
                            _buildMonthlyBreakdown(theme, formatter),
                            const SizedBox(height: 32),

                            // Smart Features Menu
                            Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8.0,
                              ),
                              child: Text(
                                'Power Features',
                                style: theme.textTheme.titleMedium?.copyWith(
                                  fontWeight: FontWeight.bold,
                                  color: theme.colorScheme.primary,
                                ),
                              ),
                            ),
                            const SizedBox(height: 16),
                            _buildFeatureButton(
                                  theme,
                                  key: TourRegistry.budgetVaultKey,
                                  icon: Icons.shield_rounded,
                                  title: 'SettleSmart Vault',
                                  subtitle: 'Appliance warranties, receipts & service care.',
                                  color: const Color(0xFFD97706),
                                  onTap: () => GuestGuard.execute(context, () async {
                                    await context.push('/budget/vault');
                                    _loadBudgetData();
                                  }),
                                )
                                .animate(
                                  autoPlay: !_initialAnimationDone,
                                  target: _initialAnimationDone ? 1 : 0,
                                )
                                .fadeIn(duration: 400.ms, delay: 0.ms)
                                .slideX(begin: 0.1),
                            const SizedBox(height: 12),
                            _buildFeatureButton(
                                  theme,
                                  key: TourRegistry.budgetCategoriesKey,
                                  icon: Icons.pie_chart_rounded,
                                  title: 'Category Micro-Budgets',
                                  subtitle: 'Set specific limits for food, transport, etc.',
                                  color: Colors.blue,
                                  onTap: () => GuestGuard.execute(context, () async {
                                    await context.push('/budget/categories');
                                    _loadBudgetData();
                                  }),
                                )
                                .animate(
                                  autoPlay: !_initialAnimationDone,
                                  target: _initialAnimationDone ? 1 : 0,
                                )
                                .fadeIn(duration: 400.ms, delay: 0.ms)
                                .slideX(begin: 0.1),
                            const SizedBox(height: 12),
                            _buildFeatureButton(
                                  theme,
                                  key: TourRegistry.budgetFixedBillsKey,
                                  icon: Icons.calendar_month_rounded,
                                  title: 'Fixed Bills',
                                  subtitle: 'Auto-subtract rent, Netflix, and gym bills.',
                                  color: Colors.purple,
                                  onTap: () => GuestGuard.execute(context, () async {
                                    await context.push('/budget/fixed');
                                    _loadBudgetData();
                                  }),
                                )
                                .animate(
                                  autoPlay: !_initialAnimationDone,
                                  target: _initialAnimationDone ? 1 : 0,
                                )
                                .fadeIn(duration: 400.ms, delay: 0.ms)
                                .slideX(begin: 0.1),
                            const SizedBox(height: 12),
                            _buildFeatureButton(
                                  theme,
                                  key: TourRegistry.budgetSavingsKey,
                                  icon: Icons.track_changes_rounded,
                                  title: 'Savings Goal Buckets',
                                  subtitle: 'Lock your rollover savings into specific goals.',
                                  color: Colors.green,
                                  onTap: () => GuestGuard.execute(context, () async {
                                    await context.push('/budget/savings');
                                    _loadBudgetData();
                                  }),
                                )
                                .animate(
                                  autoPlay: !_initialAnimationDone,
                                  target: _initialAnimationDone ? 1 : 0,
                                )
                                .fadeIn(duration: 400.ms, delay: 0.ms)
                                .slideX(begin: 0.1),
                            const SizedBox(height: 12),
                            _buildFeatureButton(
                                  theme,
                                  icon: Icons.currency_exchange_rounded,
                                  title: 'Currency Converter',
                                  subtitle: 'Live exchange rates on the go.',
                                  color: Colors.teal,
                                  onTap: () =>
                                      CurrencyConverterBottomSheet.show(
                                        context,
                                      ),
                                )
                                .animate(
                                  autoPlay: !_initialAnimationDone,
                                  target: _initialAnimationDone ? 1 : 0,
                                )
                                .fadeIn(duration: 400.ms, delay: 0.ms)
                                .slideX(begin: 0.1),
                            const SizedBox(height: 40),
                          ],
                        ],
                      ),
                    );
                  },
                ),
              ],
            ),
        ),
        ValueListenableBuilder<bool>(
          valueListenable: MascotSettingsService.companionNotifier,
          builder: (context, enabled, _) {
            if (!enabled || !MascotFeatureFlag.isEnabled || _budgetData == null) {
              return const SizedBox.shrink();
            }
            final isGuest = context.watch<AuthBloc>().state is! Authenticated;
            return MascotMovableCompanion(
              anchorKey: TourRegistry.budgetMainCardKey,
              scrollController: _scrollController,
              budgetData: _budgetData,
              currencySymbol: formatter.currencySymbol,
              enableButtonHug: false,
              isGuest: isGuest,
            );
          },
        ),
        if (_isShowingTour)
          Positioned.fill(
            child: BudgetTourOverlay(
              scrollController: _scrollController,
              onCompleted: () {
                if (mounted) {
                  setState(() => _isShowingTour = false);
                  if (!GuestGuard.isAuthenticated(context)) {
                    if (context.canPop()) {
                      context.pop();
                    } else {
                      context.go('/dashboard');
                    }
                  }
                }
              },
            ),
          ),
      ],
    );
  }

  Widget _buildAiInsightsBanner(ThemeData theme) {
    final isDark = theme.brightness == Brightness.dark;

    // Obsidian Gold palette for dark mode, warm sunshine yellow for light mode
    final gradientColors = isDark
        ? const [Color(0xFF161F28), Color(0xFF1B231D)]
        : const [Color(0xFFFEF9C3), Color(0xFFFEF08A)];
    final borderColor = isDark
        ? const Color(0xFFF59E0B).withValues(alpha: 0.35)
        : const Color(0xFFEAB308).withValues(alpha: 0.55);
    final shadowColor = isDark
        ? const Color(0xFFF59E0B).withValues(alpha: 0.10)
        : const Color(0xFFEAB308).withValues(alpha: 0.2);
    final iconBgColor = isDark
        ? const Color(0xFFF59E0B).withValues(alpha: 0.18)
        : const Color(0xFFEAB308).withValues(alpha: 0.22);
    final iconColor = isDark
        ? const Color(0xFFFBBF24)
        : const Color(0xFF854D0E);
    final titleColor = isDark ? Colors.white : const Color(0xFF713F12);
    final subtitleColor = isDark
        ? const Color(0xFFFDE68A).withValues(alpha: 0.85)
        : const Color(0xFF854D0E).withValues(alpha: 0.85);

    return Material(
      key: TourRegistry.budgetInsightsKey,
      color: Colors.transparent,
      child: InkWell(
        onTap: () => GuestGuard.execute(context, () {
          HapticFeedback.lightImpact();
          context.push('/budget/insights');
        }),
        borderRadius: BorderRadius.circular(16),
        child: Ink(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: gradientColors,
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: borderColor, width: 1.0),
            boxShadow: [
              BoxShadow(
                color: shadowColor,
                blurRadius: 10,
                offset: const Offset(0, 3),
              ),
            ],
          ),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          child: Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: iconBgColor,
                  borderRadius: BorderRadius.circular(11),
                ),
                child: Icon(
                  Icons.auto_awesome_rounded,
                  color: iconColor,
                  size: 20,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(
                        'AI Spending Insights',
                        maxLines: 1,
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: titleColor,
                          letterSpacing: -0.2,
                        ),
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Smart analysis on your spending habits.',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w500,
                        color: subtitleColor,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Icon(Icons.chevron_right_rounded, color: iconColor, size: 20),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildFeatureButton(
    ThemeData theme, {
    Key? key,
    required IconData icon,
    required String title,
    required String subtitle,
    required Color color,
    required VoidCallback onTap,
  }) {
    final isDark = theme.brightness == Brightness.dark;
    return InkWell(
      key: key,
      onTap: () async {
        HapticFeedback.lightImpact();
        onTap();
      },
      borderRadius: BorderRadius.circular(20),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: isDark
              ? const Color(0xFF161F28)
              : theme.colorScheme.surfaceContainerHighest.withValues(
                  alpha: 0.5,
                ),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: (isDark ? Colors.white : Colors.black).withValues(
              alpha: isDark ? 0.08 : 0.06,
            ),
            width: 0.9,
          ),
          boxShadow: AppColors.shadowLevel1(theme.brightness),
        ),
        child: Row(
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: color.withValues(alpha: isDark ? 0.20 : 0.14),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: color.withValues(alpha: isDark ? 0.35 : 0.2),
                  width: 1,
                ),
              ),
              child: Center(child: Icon(icon, color: color, size: 22)),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.bold,
                      color: isDark ? Colors.white : null,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: theme.textTheme.labelMedium?.copyWith(
                      color: isDark
                          ? const Color(0xFF94A3B8)
                          : theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
            Icon(
              Icons.chevron_right_rounded,
              color: isDark
                  ? Colors.white38
                  : theme.colorScheme.onSurfaceVariant,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPremiumNoBudgetHeroCard(ThemeData theme) {
    return Container(
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF1B4332), Color(0xFF2D6A4F)],
        ),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.12),
          width: 1,
        ),
        boxShadow: AppColors.shadowLevel3(
          const Color(0xFF1B4332),
          Brightness.light,
        ),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Top Tag Row
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.auto_awesome_rounded,
                      size: 13,
                      color: AppColors.neonGreen,
                    ),
                    SizedBox(width: 5),
                    Text(
                      'SMART BUDGET ENGINE',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 10.5,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.8,
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 0.2),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  'Getting Started',
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.8),
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),

          const SizedBox(height: 20),

          // Central Icon Badge with glowing rings
          Center(
            child: Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: Colors.white.withValues(alpha: 0.1),
                border: Border.all(
                  color: AppColors.neonGreen.withValues(alpha: 0.35),
                  width: 2,
                ),
                boxShadow: [
                  BoxShadow(
                    color: AppColors.neonGreen.withValues(alpha: 0.18),
                    blurRadius: 18,
                    spreadRadius: 2,
                  ),
                ],
              ),
              child: const Icon(
                Icons.account_balance_wallet_rounded,
                size: 38,
                color: AppColors.neonGreen,
              ),
            ),
          ),

          const SizedBox(height: 18),

          // Title & Subtitle
          const Text(
            'Take Control of Your Spending',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: Colors.white,
              fontSize: 22,
              fontWeight: FontWeight.w900,
              letterSpacing: -0.5,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Establish your monthly spending limit to unlock real-time pace tracking, daily safe-to-spend limits, and intelligent rollover savings.',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.82),
              fontSize: 13.5,
              height: 1.45,
            ),
          ),

          const SizedBox(height: 20),

          // 3 Feature Value Highlights
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              color: Colors.black.withValues(alpha: 0.18),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
            ),
            child: Column(
              children: [
                _buildBenefitRow(
                  icon: Icons.shield_outlined,
                  title: 'Daily Safe-to-Spend',
                  description:
                      'Dynamic limit adjusting to daily spending habits',
                ),
                const SizedBox(height: 10),
                _buildBenefitRow(
                  icon: Icons.speed_rounded,
                  title: 'Live Pace Trajectory',
                  description: 'Stay ahead of your month-end budget target',
                ),
                const SizedBox(height: 10),
                _buildBenefitRow(
                  icon: Icons.savings_outlined,
                  title: 'Automated Rollover',
                  description: 'Unspent budget rolls into personal savings',
                ),
              ],
            ),
          ),

          const SizedBox(height: 22),

          // Primary Call-To-Action Button
          ElevatedButton.icon(
            onPressed: () {
              HapticFeedback.selectionClick();
              _showSetBudgetDialog();
            },
            icon: const Icon(Icons.add_rounded, size: 20),
            label: const Text(
              'Set Your Monthly Budget',
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w900,
                letterSpacing: 0.2,
              ),
            ),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.neonGreen,
              foregroundColor: const Color(0xFF064E3B),
              padding: const EdgeInsets.symmetric(vertical: 15),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
              elevation: 4,
              shadowColor: AppColors.neonGreen.withValues(alpha: 0.5),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBenefitRow({
    required IconData icon,
    required String title,
    required String description,
  }) {
    return Row(
      children: [
        Icon(icon, size: 18, color: AppColors.neonGreen),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w800,
                  fontSize: 12.5,
                ),
              ),
              Text(
                description,
                style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.7),
                  fontSize: 11,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildMainBudgetCard(
    ThemeData theme,
    NumberFormat formatter, {
    Key? key,
  }) {
    final data = _budgetData!;
    final totalSpent = data.spentThisMonth + data.fixedBillsTotal;
    final progress = data.effectiveBudget > 0
        ? (totalSpent / data.effectiveBudget).clamp(0.0, 1.5)
        : 0.0;
    final isOverBudget = data.remaining < 0;
    final isNearLimit = progress > 0.8 && !isOverBudget;
    final isLight = theme.brightness == Brightness.light;
    const textColor = Colors.white;
    const subtitleColor = Colors.white70;

    final Color statusColor = isOverBudget
        ? const Color(0xFFF87171)
        : isNearLimit
        ? const Color(0xFFFBBF24)
        : const Color(0xFF34D399);

    final String statusText = isOverBudget
        ? 'Over Budget!'
        : isNearLimit
        ? 'Nearing Limit'
        : 'On Track';

    return Container(
          key: key,
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: isLight
                  ? const [Color(0xFF1B4332), Color(0xFF2D6A4F)]
                  : const [
                      Color(0xFF064E3B),
                      Color(0xFF047857),
                      Color(0xFF065F46),
                    ],
            ),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: Colors.white.withValues(alpha: isLight ? 0.08 : 0.12),
              width: 1,
            ),
            boxShadow: [
              BoxShadow(
                color: const Color(0xFF047857)
                    .withValues(alpha: isLight ? 0.2 : 0.32),
                blurRadius: 18,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      DateFormat('MMMM yyyy').format(DateTime.now()),
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.bold,
                        color: textColor,
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 6,
                      ),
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
                                : isNearLimit
                                ? Icons.info_rounded
                                : Icons.check_circle_rounded,
                            size: 14,
                            color: statusColor,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            statusText,
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: statusColor,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 20),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    formatter.format(totalSpent),
                    style: theme.textTheme.headlineLarge?.copyWith(
                      fontWeight: FontWeight.bold,
                      color: textColor,
                    ),
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'spent of ${formatter.format(data.effectiveBudget)} effective budget',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: subtitleColor,
                  ),
                ),
                const SizedBox(height: 20),
                ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: LinearProgressIndicator(
                    value: progress,
                    minHeight: 10,
                    backgroundColor: Colors.white.withValues(alpha: 0.16),
                    valueColor: AlwaysStoppedAnimation<Color>(statusColor),
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      '${(progress * 100).toStringAsFixed(0)}% used',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: subtitleColor,
                      ),
                    ),
                    Text(
                      '${formatter.format(data.remaining.abs())} ${isOverBudget ? 'over' : 'remaining'}',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: statusColor,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        )
        .animate(
          autoPlay: !_initialAnimationDone,
          target: _initialAnimationDone ? 1 : 0,
        )
        .fadeIn(duration: 400.ms, delay: 0.ms)
        .slideY(begin: 0.05, end: 0);
  }

  Widget _buildSafeToSpendCard(
    ThemeData theme,
    NumberFormat formatter, {
    Key? key,
  }) {
    final data = _budgetData!;
    final isDark = theme.brightness == Brightness.dark;

    return Container(
          key: key,
          decoration: BoxDecoration(
            color: theme.colorScheme.surfaceContainer,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: (isDark ? Colors.white : Colors.black).withValues(
                alpha: isDark ? 0.08 : 0.06,
              ),
              width: 0.9,
            ),
            boxShadow: AppColors.shadowLevel1(theme.brightness),
          ),
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: const Color(0xFF10B981)
                        .withValues(alpha: isDark ? 0.18 : 0.12),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: const Color(0xFF10B981)
                          .withValues(alpha: isDark ? 0.3 : 0.2),
                      width: 1,
                    ),
                  ),
                  child: const Icon(
                    Icons.savings_rounded,
                    color: Color(0xFF34D399),
                    size: 28,
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Safe to Spend Today',
                        style: theme.textTheme.labelLarge?.copyWith(
                          color: isDark
                              ? const Color(0xFF94A3B8)
                              : theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                      const SizedBox(height: 4),
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Text(
                          formatter.format(data.safeToSpendPerDay),
                          style: theme.textTheme.headlineSmall?.copyWith(
                            fontWeight: FontWeight.bold,
                            color: data.safeToSpendPerDay > 0
                                ? (isDark
                                      ? const Color(0xFF34D399)
                                      : Colors.green.shade700)
                                : (isDark
                                      ? const Color(0xFFF87171)
                                      : Colors.red.shade600),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      '${data.daysLeftInMonth}',
                      style: theme.textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.bold,
                        color: isDark
                            ? const Color(0xFF34D399)
                            : theme.colorScheme.primary,
                      ),
                    ),
                    Text(
                      'days left',
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: isDark
                            ? const Color(0xFF94A3B8)
                            : theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        )
        .animate(
          autoPlay: !_initialAnimationDone,
          target: _initialAnimationDone ? 1 : 0,
        )
        .fadeIn(duration: 400.ms, delay: 0.ms)
        .slideY(begin: 0.05, end: 0);
  }

  Widget _buildAnalyticsAndExpensesRow(
    ThemeData theme,
    NumberFormat formatter, {
    bool attachKeys = false,
  }) {
    final isLight = theme.brightness == Brightness.light;
    final isDark = theme.brightness == Brightness.dark;

    final cardGradient = LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: isDark
          ? const [Color(0xFF161F28), Color(0xFF1E293B)]
          : const [Color(0xFF1B4332), Color(0xFF2D6A4F)],
    );
    final cardBorder = Border.all(
      color: isDark
          ? const Color(0xFF10B981).withValues(alpha: 0.25)
          : Colors.white.withValues(alpha: 0.15),
      width: 1,
    );

    return IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Analytics Button Card
              Expanded(
                child: Material(
                  color: Colors.transparent,
                  child: InkWell(
                    onTap: () => GuestGuard.execute(context, () async {
                      HapticFeedback.selectionClick();
                      await context.push('/budget/analytics');
                      _loadBudgetData();
                    }),
                    borderRadius: BorderRadius.circular(20),
                    child: Container(
                      key: attachKeys ? TourRegistry.budgetAnalyticsKey : null,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(20),
                        gradient: cardGradient,
                        border: cardBorder,
                        boxShadow: [
                          BoxShadow(
                            color:
                                (isLight
                                        ? const Color(0xFF1B4332)
                                        : Colors.black)
                                    .withValues(alpha: 0.22),
                            blurRadius: 10,
                            offset: const Offset(0, 3),
                          ),
                        ],
                      ),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 14,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Row(
                            children: [
                              Icon(
                                Icons.insights_rounded,
                                color: Colors.white.withValues(alpha: 0.95),
                                size: 19,
                              ),
                              const SizedBox(width: 6),
                              Expanded(
                                child: FittedBox(
                                  fit: BoxFit.scaleDown,
                                  alignment: Alignment.centerLeft,
                                  child: Text(
                                    'Analytics',
                                    maxLines: 1,
                                    style: TextStyle(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 14,
                                      color: Colors.white,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              FittedBox(
                                fit: BoxFit.scaleDown,
                                alignment: Alignment.centerLeft,
                                child: Text(
                                  'View All',
                                  style: TextStyle(
                                    fontSize: 20,
                                    fontWeight: FontWeight.bold,
                                    color: Colors.white,
                                    letterSpacing: -0.3,
                                  ),
                                ),
                              ),
                              Icon(
                                Icons.arrow_forward_rounded,
                                size: 18,
                                color: AppColors.neonGreen,
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              // My Expenses Button Card
              Expanded(
                child: Material(
                  color: Colors.transparent,
                  child: InkWell(
                    onTap: () => GuestGuard.execute(context, () async {
                      HapticFeedback.selectionClick();
                      final now = DateTime.now();
                      final start = DateTime(now.year, now.month, 1);
                      final end = DateTime(
                        now.year,
                        now.month + 1,
                        0,
                        23,
                        59,
                        59,
                      );
                      await context.pushNamed(
                        'personal_expenses',
                        extra: {'startDate': start, 'endDate': end},
                      );
                      _loadBudgetData();
                    }),
                    borderRadius: BorderRadius.circular(20),
                    child: Container(
                      key: attachKeys ? TourRegistry.budgetExpensesKey : null,
                      decoration: BoxDecoration(
                        gradient: cardGradient,
                        borderRadius: BorderRadius.circular(20),
                        border: cardBorder,
                        boxShadow: [
                          BoxShadow(
                            color:
                                (isLight
                                        ? const Color(0xFF1B4332)
                                        : Colors.black)
                                    .withValues(alpha: 0.22),
                            blurRadius: 10,
                            offset: const Offset(0, 4),
                          ),
                        ],
                      ),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 14,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Row(
                            children: [
                              Icon(
                                Icons.receipt_long_rounded,
                                color: Colors.white.withValues(alpha: 0.95),
                                size: 19,
                              ),
                              const SizedBox(width: 6),
                              const Expanded(
                                child: FittedBox(
                                  fit: BoxFit.scaleDown,
                                  alignment: Alignment.centerLeft,
                                  child: Text(
                                    'My Expenses',
                                    maxLines: 1,
                                    style: TextStyle(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 14,
                                      color: Colors.white,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              const FittedBox(
                                fit: BoxFit.scaleDown,
                                alignment: Alignment.centerLeft,
                                child: Text(
                                  'View All',
                                  style: TextStyle(
                                    fontSize: 20,
                                    fontWeight: FontWeight.bold,
                                    color: Colors.white,
                                    letterSpacing: -0.3,
                                  ),
                                ),
                              ),
                              const Icon(
                                Icons.arrow_forward_rounded,
                                size: 18,
                                color: AppColors.neonGreen,
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        )
        .animate(
          autoPlay: !_initialAnimationDone,
          target: _initialAnimationDone ? 1 : 0,
        )
        .fadeIn(duration: 400.ms, delay: 0.ms)
        .slideY(begin: 0.05, end: 0);
  }

  Widget _buildMonthlyBreakdown(ThemeData theme, NumberFormat formatter) {
    final data = _budgetData!;
    final isDark = theme.brightness == Brightness.dark;

    return Container(
          decoration: BoxDecoration(
            color: theme.colorScheme.surfaceContainer,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: (isDark ? Colors.white : Colors.black).withValues(
                alpha: isDark ? 0.08 : 0.06,
              ),
              width: 0.9,
            ),
            boxShadow: AppColors.shadowLevel1(theme.brightness),
          ),
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Budget Breakdown',
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.bold,
                    color: isDark ? Colors.white : null,
                  ),
                ),
                const SizedBox(height: 16),
                _buildBreakdownRow(
                  theme,
                  formatter,
                  'Base Budget',
                  data.monthlyBudget,
                  Icons.account_balance_wallet_rounded,
                  isDark ? const Color(0xFF10B981) : theme.colorScheme.primary,
                ),
                if (data.rollover != 0) ...[
                  const SizedBox(height: 12),
                  _buildBreakdownRow(
                    theme,
                    formatter,
                    data.rollover > 0
                        ? 'Previous Savings'
                        : 'Previous Overspend',
                    data.rollover,
                    data.rollover > 0
                        ? Icons.arrow_upward_rounded
                        : Icons.arrow_downward_rounded,
                    data.rollover > 0
                        ? (isDark
                              ? const Color(0xFF34D399)
                              : Colors.green.shade600)
                        : (isDark
                              ? const Color(0xFFF87171)
                              : Colors.red.shade600),
                  ),
                ],
                if (data.fixedBillsTotal > 0) ...[
                  const SizedBox(height: 12),
                  _buildBreakdownRow(
                    theme,
                    formatter,
                    'Fixed Bills (Pre-deducted)',
                    -data.fixedBillsTotal,
                    Icons.calendar_month_rounded,
                    isDark
                        ? const Color(0xFFF87171)
                        : theme.colorScheme.tertiary,
                  ),
                ],
                Divider(
                  height: 24,
                  color: isDark
                      ? Colors.white12
                      : theme.colorScheme.outlineVariant.withValues(alpha: 0.5),
                ),
                _buildBreakdownRow(
                  theme,
                  formatter,
                  'Disposable Budget',
                  data.disposableBudget,
                  Icons.auto_awesome_rounded,
                  isDark ? Colors.white : theme.colorScheme.tertiary,
                  isBold: true,
                ),
                const SizedBox(height: 12),
                _buildBreakdownRow(
                  theme,
                  formatter,
                  'Spent This Month',
                  -data.spentThisMonth,
                  Icons.shopping_cart_rounded,
                  isDark ? const Color(0xFFF59E0B) : Colors.orange.shade400,
                ),
                Divider(
                  height: 24,
                  color: isDark
                      ? Colors.white12
                      : theme.colorScheme.outlineVariant.withValues(alpha: 0.5),
                ),
                _buildBreakdownRow(
                  theme,
                  formatter,
                  'Remaining',
                  data.remaining,
                  data.remaining >= 0
                      ? Icons.check_circle_rounded
                      : Icons.error_rounded,
                  data.remaining >= 0
                      ? (isDark
                            ? const Color(0xFF34D399)
                            : Colors.green.shade600)
                      : (isDark
                            ? const Color(0xFFF87171)
                            : Colors.red.shade600),
                  isBold: true,
                ),
              ],
            ),
          ),
        )
        .animate(
          autoPlay: !_initialAnimationDone,
          target: _initialAnimationDone ? 1 : 0,
        )
        .fadeIn(duration: 400.ms, delay: 0.ms)
        .slideY(begin: 0.05, end: 0);
  }

  Widget _buildBreakdownRow(
    ThemeData theme,
    NumberFormat formatter,
    String label,
    double amount,
    IconData icon,
    Color color, {
    bool isBold = false,
  }) {
    return Row(
      children: [
        Icon(icon, size: 20, color: color),
        const SizedBox(width: 12),
        Expanded(
          child: Text(
            label,
            style: (isBold
                ? theme.textTheme.bodyMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                  )
                : theme.textTheme.bodyMedium),
          ),
        ),
        Text(
          '${amount >= 0 ? '' : '-'}${formatter.format(amount.abs())}',
          style: theme.textTheme.bodyMedium?.copyWith(
            fontWeight: isBold ? FontWeight.bold : FontWeight.w500,
            color: color,
          ),
        ),
      ],
    );
  }
}

class _SetBudgetDialog extends StatefulWidget {
  final String initialBudget;
  final String initialRollover;
  final String currencySymbol;
  final Future<void> Function(double budget, double rollover) onSave;

  const _SetBudgetDialog({
    required this.initialBudget,
    required this.initialRollover,
    required this.currencySymbol,
    required this.onSave,
  });

  @override
  State<_SetBudgetDialog> createState() => _SetBudgetDialogState();
}

class _SetBudgetDialogState extends State<_SetBudgetDialog> {
  late final TextEditingController _budgetController;
  late final TextEditingController _rolloverController;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    _budgetController = TextEditingController(text: widget.initialBudget);
    _rolloverController = TextEditingController(text: widget.initialRollover);
  }

  @override
  void dispose() {
    _budgetController.dispose();
    _rolloverController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
      title: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: (isDark ? const Color(0xFF10B981) : const Color(0xFF1B4332))
                  .withValues(alpha: isDark ? 0.2 : 0.12),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Icon(
              Icons.account_balance_wallet_rounded,
              color: isDark ? const Color(0xFF10B981) : const Color(0xFF1B4332),
              size: 22,
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Set Monthly Budget',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
                ),
                Text(
                  'Configure spending target & rollover',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: isDark
                        ? Colors.white60
                        : theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Base Monthly Spending Target',
              style: TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 13,
                color: isDark
                    ? Colors.white70
                    : theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _budgetController,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              autofocus: true,
              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
              decoration: InputDecoration(
                prefixText: '${widget.currencySymbol} ',
                hintText: '0',
                filled: true,
                fillColor: isDark
                    ? const Color(0xFF1E293B)
                    : const Color(0xFFF8FAFC),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(16),
                  borderSide: BorderSide(
                    color: isDark
                        ? Colors.white.withValues(alpha: 0.1)
                        : Colors.black.withValues(alpha: 0.08),
                  ),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(16),
                  borderSide: BorderSide(
                    color: isDark
                        ? Colors.white.withValues(alpha: 0.1)
                        : Colors.black.withValues(alpha: 0.08),
                  ),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(16),
                  borderSide: BorderSide(
                    color: isDark
                        ? const Color(0xFF10B981)
                        : const Color(0xFF1B4332),
                    width: 1.5,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 18),
            Text(
              'Carryover / Rollover from Previous Month',
              style: TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 13,
                color: isDark
                    ? Colors.white70
                    : theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'Positive = extra savings carried forward. Negative = deficit/debt carried over.',
              style: TextStyle(
                fontSize: 11,
                color: isDark
                    ? Colors.white38
                    : theme.colorScheme.onSurfaceVariant.withValues(alpha: 0.7),
              ),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _rolloverController,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
                signed: true,
              ),
              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
              decoration: InputDecoration(
                prefixText: '${widget.currencySymbol} ',
                hintText: '0',
                filled: true,
                fillColor: isDark
                    ? const Color(0xFF1E293B)
                    : const Color(0xFFF8FAFC),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(16),
                  borderSide: BorderSide(
                    color: isDark
                        ? Colors.white.withValues(alpha: 0.1)
                        : Colors.black.withValues(alpha: 0.08),
                  ),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(16),
                  borderSide: BorderSide(
                    color: isDark
                        ? Colors.white.withValues(alpha: 0.1)
                        : Colors.black.withValues(alpha: 0.08),
                  ),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(16),
                  borderSide: BorderSide(
                    color: isDark
                        ? const Color(0xFF10B981)
                        : const Color(0xFF1B4332),
                    width: 1.5,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
      actionsPadding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
      actions: [
        TextButton(
          onPressed: _isSaving ? null : () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: _isSaving
              ? null
              : () async {
                  final budgetValue = double.tryParse(
                    _budgetController.text.trim(),
                  );
                  final rolloverValue =
                      double.tryParse(_rolloverController.text.trim()) ?? 0.0;

                  if (budgetValue != null && budgetValue > 0) {
                    setState(() => _isSaving = true);
                    await HapticFeedback.lightImpact();
                    await widget.onSave(budgetValue, rolloverValue);
                    if (context.mounted) {
                      Navigator.pop(context);
                    }
                  }
                },
          child: Container(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: isDark
                    ? const [
                        Color(0xFF064E3B),
                        Color(0xFF047857),
                        Color(0xFF065F46),
                      ]
                    : const [Color(0xFF1B4332), Color(0xFF2D6A4F)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: Colors.white.withValues(alpha: isDark ? 0.15 : 0.10),
                width: 1.0,
              ),
              boxShadow: [
                BoxShadow(
                  color: const Color(0xFF047857).withValues(
                    alpha: isDark ? 0.35 : 0.20,
                  ),
                  blurRadius: 10,
                  offset: const Offset(0, 3),
                ),
              ],
            ),
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
            child: _isSaving
                ? const CustomLoadingIndicator.button(size: 32)
                : const Text(
                    'Save Budget',
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      color: Colors.white,
                    ),
                  ),
          ),
        ),
      ],
    );
  }
}
