import 'dart:async';
import 'package:homehq/features/mascot/presentation/widgets/mascot_celebration_dialog.dart';
import 'package:homehq/core/widgets/settlesmart_loader.dart';
import 'package:homehq/core/widgets/app_loading.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:intl/intl.dart';
import 'package:homehq/core/utils/currency_extension.dart';
import 'package:homehq/core/widgets/premium_primary_button.dart';
import 'package:homehq/features/budget/services/budget_service.dart';

class SavingsGoalsPage extends StatefulWidget {
  const SavingsGoalsPage({super.key});

  @override
  State<SavingsGoalsPage> createState() => _SavingsGoalsPageState();
}

class _SavingsGoalsPageState extends State<SavingsGoalsPage> {
  final BudgetService _budgetService = BudgetService();
  List<Map<String, dynamic>> _goals = [];
  double _currentRollover = 0;
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  void _loadData() {
    setState(() {
      _goals = _budgetService.getSavingsGoals();
      _currentRollover = _budgetService.getCurrentRollover();
      _isLoading = false;
    });
  }

  double get _allocatedTotal {
    return _goals.fold(0.0, (sum, g) => sum + (g['current'] as num).toDouble());
  }

  double get _availableToAllocate {
    final available = _currentRollover - _allocatedTotal;
    return available > 0 ? available : 0;
  }

  Future<bool> _confirmDelete(String item) async {
    return await showDialog<bool>(
          context: context,
          builder: (context) => AlertDialog(
            title: Text('Delete $item?'),
            content: const Text(
              'Are you sure you want to delete this savings goal? Allocated savings will return to your unallocated pool.',
            ),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(24),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: const Text('Cancel'),
              ),
              FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: Theme.of(context).colorScheme.error,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                onPressed: () => Navigator.pop(context, true),
                child: const Text('Delete'),
              ),
            ],
          ),
        ) ??
        false;
  }

  void _showAddGoalDialog() {
    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => _AddGoalDialog(
        currencySymbol: context.personalCurrencyFormatter.currencySymbol,
        onSave: (name, amount) async {
          await _budgetService.addSavingsGoal(name, amount);
          if (mounted) {
            _loadData();
          }
        },
      ),
    );
  }

  void _showFundGoalDialog(
    String id,
    String name,
    double target,
    double current,
  ) {
    final available = _availableToAllocate;
    final needed = target - current;

    if (needed <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("🎉 This goal is already fully funded!")),
      );
      return;
    }

    if (available <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            "No unallocated rollover savings available. Save money below your monthly budget to generate rollover savings.",
          ),
        ),
      );
      return;
    }

    final maxAllowed = available < needed ? available : needed;

    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => _FundGoalDialog(
        id: id,
        name: name,
        needed: needed,
        available: available,
        maxAllowed: maxAllowed,
        currencyFormatter: context.personalCurrencyFormatter,
        onFund: (amount) async {
          final willComplete = (amount >= needed);
          await _budgetService.fundSavingsGoal(id, amount);
          if (mounted) {
            _loadData();
            if (willComplete) {
              unawaited(
                MascotCelebrationDialog.showGoalReached(
                  context,
                  goalName: name,
                  targetAmount: needed,
                ),
              );
            }
          }
        },
      ),
    );
  }

  _GoalVisualConfig _getGoalVisualConfig(String name) {
    final lower = name.toLowerCase();
    if (lower.contains('vacation') ||
        lower.contains('trip') ||
        lower.contains('travel') ||
        lower.contains('flight') ||
        lower.contains('holiday') ||
        lower.contains('beach') ||
        lower.contains('tour')) {
      return _GoalVisualConfig(
        icon: Icons.beach_access_rounded,
        color: const Color(0xFF0EA5E9), // Ocean sky blue
        categoryLabel: 'Travel & Vacation',
      );
    }
    if (lower.contains('earbuds') ||
        lower.contains('headphones') ||
        lower.contains('phone') ||
        lower.contains('laptop') ||
        lower.contains('macbook') ||
        lower.contains('pc') ||
        lower.contains('tech') ||
        lower.contains('ipad') ||
        lower.contains('camera')) {
      return _GoalVisualConfig(
        icon: Icons.headphones_rounded,
        color: const Color(0xFF8B5CF6), // Purple / Indigo
        categoryLabel: 'Tech & Electronics',
      );
    }
    if (lower.contains('car') ||
        lower.contains('bike') ||
        lower.contains('vehicle') ||
        lower.contains('motorcycle') ||
        lower.contains('auto')) {
      return _GoalVisualConfig(
        icon: Icons.directions_car_rounded,
        color: const Color(0xFFF59E0B), // Amber
        categoryLabel: 'Vehicle & Transport',
      );
    }
    if (lower.contains('home') ||
        lower.contains('house') ||
        lower.contains('furniture') ||
        lower.contains('renovation') ||
        lower.contains('interior')) {
      return _GoalVisualConfig(
        icon: Icons.roofing_rounded,
        color: const Color(0xFFF97316), // Orange
        categoryLabel: 'Home & Living',
      );
    }
    if (lower.contains('emergency') ||
        lower.contains('buffer') ||
        lower.contains('health') ||
        lower.contains('medical') ||
        lower.contains('security')) {
      return _GoalVisualConfig(
        icon: Icons.shield_rounded,
        color: const Color(0xFF10B981), // Emerald
        categoryLabel: 'Safety & Emergency',
      );
    }
    if (lower.contains('wedding') ||
        lower.contains('gift') ||
        lower.contains('celebration') ||
        lower.contains('anniversary')) {
      return _GoalVisualConfig(
        icon: Icons.celebration_rounded,
        color: const Color(0xFFEC4899), // Pink
        categoryLabel: 'Celebration & Gift',
      );
    }
    return _GoalVisualConfig(
      icon: Icons.savings_rounded,
      color: const Color(0xFF10B981), // Emerald
      categoryLabel: 'Personal Goal',
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final NumberFormat formatter = context.personalCurrencyFormatter;

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Savings Goals',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        elevation: 0,
      ),
      floatingActionButton: _goals.isEmpty
          ? null
          : Container(
              height: 48,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(24),
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: isDark
                      ? const [Color(0xFF064E3B), Color(0xFF047857), Color(0xFF065F46)]
                      : const [Color(0xFF1B4332), Color(0xFF2D6A4F)],
                ),
                boxShadow: [
                  BoxShadow(
                    color: const Color(0xFF047857).withValues(alpha: isDark ? 0.35 : 0.25),
                    blurRadius: 14,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: FloatingActionButton.extended(
                heroTag: 'fab_savings_goals',
                backgroundColor: Colors.transparent,
                elevation: 0,
                focusElevation: 0,
                hoverElevation: 0,
                highlightElevation: 0,
                foregroundColor: Colors.white,
                onPressed: _showAddGoalDialog,
                icon: const Icon(Icons.add_rounded, color: Colors.white),
                label: const Text(
                  'New Goal',
                  style: TextStyle(fontWeight: FontWeight.bold, color: Colors.white),
                ),
              ),
            ),
      body: _isLoading
          ? Center(
              child: SettleSmartMascotLoader(
                size: 140,
                background: isDark
                    ? SettleSmartLoaderBackground.dark
                    : SettleSmartLoaderBackground.light,
              ),
            )
          : CustomScrollView(
              physics: const AlwaysScrollableScrollPhysics(
                parent: BouncingScrollPhysics(),
              ),
              slivers: [
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
                    child: _buildVaultHeroCard(theme, isDark, formatter),
                  ),
                ),
                if (_goals.isEmpty)
                  SliverFillRemaining(
                    hasScrollBody: false,
                    child: _buildEmptyState(theme),
                  )
                else
                  SliverPadding(
                    padding: const EdgeInsets.symmetric(horizontal: 16)
                        .copyWith(bottom: 100),
                    sliver: SliverList(
                      delegate: SliverChildBuilderDelegate((context, index) {
                        final goal = _goals[index];
                        final id = goal['id'] as String;
                        final name = goal['name'] as String;
                        final target = (goal['target'] as num).toDouble();
                        final current = (goal['current'] as num).toDouble();
                        final progress = target > 0
                            ? (current / target).clamp(0.0, 1.0)
                            : 0.0;
                        final isCompleted = progress >= 1.0;
                        final visual = _getGoalVisualConfig(name);

                        return _buildGoalCard(
                          theme: theme,
                          isDark: isDark,
                          formatter: formatter,
                          id: id,
                          name: name,
                          target: target,
                          current: current,
                          progress: progress,
                          isCompleted: isCompleted,
                          visual: visual,
                          index: index,
                        );
                      }, childCount: _goals.length),
                    ),
                  ),
              ],
            ),
    );
  }

  Widget _buildVaultHeroCard(
    ThemeData theme,
    bool isDark,
    NumberFormat formatter,
  ) {
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(28),
        gradient: LinearGradient(
          colors: isDark
              ? [
                  const Color(0xFF131B2E),
                  const Color(0xFF1E293B),
                  const Color(0xFF0F172A),
                ]
              : [
                  const Color(0xFFF0FDF4),
                  const Color(0xFFDCFCE7),
                  const Color(0xFFBBF7D0),
                ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        boxShadow: [
          BoxShadow(
            color: (isDark ? const Color(0xFF38BDF8) : const Color(0xFF059669))
                .withValues(alpha: isDark ? 0.12 : 0.14),
            blurRadius: 22,
            offset: const Offset(0, 8),
          ),
        ],
        border: Border.all(
          color: (isDark ? const Color(0xFF38BDF8) : const Color(0xFF10B981))
              .withValues(alpha: 0.25),
          width: 1.2,
        ),
      ),
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color:
                      (isDark
                              ? const Color(0xFF38BDF8)
                              : const Color(0xFF10B981))
                          .withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color:
                        (isDark
                                ? const Color(0xFF38BDF8)
                                : const Color(0xFF10B981))
                            .withValues(alpha: 0.3),
                    width: 1,
                  ),
                ),
                child: Icon(
                  Icons.savings_rounded,
                  color: isDark
                      ? const Color(0xFF7DD3FC)
                      : const Color(0xFF047857),
                  size: 26,
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: (isDark ? Colors.white : Colors.black).withValues(
                    alpha: 0.08,
                  ),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(
                    color: (isDark ? Colors.white : Colors.black).withValues(
                      alpha: 0.12,
                    ),
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.lock_open_rounded,
                      size: 12,
                      color: Color(0xFF10B981),
                    ),
                    const SizedBox(width: 5),
                    Text(
                      'UNALLOCATED VAULT',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.8,
                        color: isDark
                            ? const Color(0xFF7DD3FC)
                            : const Color(0xFF047857),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          Text(
            'AVAILABLE ROLLOVER SAVINGS',
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w800,
              letterSpacing: 1.2,
              color: isDark ? const Color(0xFF94A3B8) : const Color(0xFF047857),
            ),
          ),
          const SizedBox(height: 6),
          Text(
            formatter.format(_availableToAllocate),
            style: TextStyle(
              fontSize: 34,
              fontWeight: FontWeight.w900,
              letterSpacing: -0.8,
              color: isDark ? Colors.white : const Color(0xFF064E3B),
            ),
          ),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            decoration: BoxDecoration(
              color: (isDark ? Colors.black : Colors.white).withValues(
                alpha: isDark ? 0.35 : 0.65,
              ),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: (isDark ? Colors.white : Colors.black).withValues(
                  alpha: 0.08,
                ),
              ),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        'TOTAL ROLLOVER',
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 0.6,
                          color: isDark
                              ? const Color(0xFF94A3B8)
                              : const Color(0xFF64748B),
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        formatter.format(_currentRollover),
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: isDark
                              ? const Color(0xFFF1F5F9)
                              : const Color(0xFF1E293B),
                        ),
                      ),
                    ],
                  ),
                ),
                Container(
                  width: 1,
                  height: 28,
                  color: (isDark ? Colors.white : Colors.black).withValues(
                    alpha: 0.1,
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        'ALLOCATED',
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 0.6,
                          color: isDark
                              ? const Color(0xFF38BDF8)
                              : const Color(0xFF059669),
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        formatter.format(_allocatedTotal),
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: isDark
                              ? const Color(0xFF38BDF8)
                              : const Color(0xFF059669),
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
    ).animate().fadeIn(duration: 350.ms).slideY(begin: 0.08);
  }

  Widget _buildGoalCard({
    required ThemeData theme,
    required bool isDark,
    required NumberFormat formatter,
    required String id,
    required String name,
    required double target,
    required double current,
    required double progress,
    required bool isCompleted,
    required _GoalVisualConfig visual,
    required int index,
  }) {
    final needed = target - current > 0 ? target - current : 0.0;
    final accentColor = isCompleted ? const Color(0xFF10B981) : visual.color;

    return Container(
          margin: const EdgeInsets.only(bottom: 14),
          decoration: BoxDecoration(
            color: isDark ? const Color(0xFF161F28) : Colors.white,
            borderRadius: BorderRadius.circular(24),
            border: Border.all(
              color: isCompleted
                  ? const Color(0xFF10B981).withValues(alpha: 0.45)
                  : (isDark
                        ? visual.color.withValues(alpha: 0.22)
                        : theme.colorScheme.outlineVariant.withValues(
                            alpha: 0.5,
                          )),
              width: isCompleted ? 1.4 : 1.1,
            ),
            boxShadow: [
              BoxShadow(
                color: isCompleted
                    ? const Color(0xFF10B981)
                          .withValues(alpha: isDark ? 0.15 : 0.08)
                    : (isDark
                          ? Colors.black.withValues(alpha: 0.3)
                          : Colors.black.withValues(alpha: 0.03)),
                blurRadius: 14,
                offset: const Offset(0, 5),
              ),
            ],
          ),
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: accentColor.withValues(
                        alpha: isDark ? 0.18 : 0.12,
                      ),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: accentColor.withValues(alpha: 0.3),
                        width: 1,
                      ),
                    ),
                    child: Icon(
                      isCompleted ? Icons.check_circle_rounded : visual.icon,
                      color: accentColor,
                      size: 22,
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          name,
                          style: const TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 17,
                            letterSpacing: -0.2,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          visual.categoryLabel,
                          style: TextStyle(
                            color: theme.colorScheme.onSurfaceVariant
                                .withValues(alpha: 0.7),
                            fontSize: 12,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (isCompleted)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFF10B981).withValues(alpha: 0.18),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: const Color(0xFF10B981).withValues(alpha: 0.4),
                        ),
                      ),
                      child: const Text(
                        '100% REACHED',
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w800,
                          color: Color(0xFF10B981),
                          letterSpacing: 0.6,
                        ),
                      ),
                    ),
                  IconButton(
                    tooltip: 'Delete Goal',
                    icon: Icon(
                      Icons.delete_outline_rounded,
                      size: 19,
                      color: theme.colorScheme.error.withValues(alpha: 0.65),
                    ),
                    onPressed: () async {
                      await HapticFeedback.lightImpact();
                      final confirm = await _confirmDelete(name);
                      if (!confirm) return;
                      await _budgetService.deleteSavingsGoal(id);
                      _loadData();
                    },
                  ),
                ],
              ),
              const SizedBox(height: 18),
              SizedBox(
                width: double.infinity,
                child: Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 8,
                  runSpacing: 6,
                  children: [
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.baseline,
                      textBaseline: TextBaseline.alphabetic,
                      children: [
                        Text(
                          formatter.format(current),
                          style: TextStyle(
                            fontSize: 22,
                            fontWeight: FontWeight.w900,
                            letterSpacing: -0.5,
                            color: isCompleted
                                ? const Color(0xFF10B981)
                                : (isDark ? Colors.white : Colors.black87),
                          ),
                        ),
                        const SizedBox(width: 6),
                        Text(
                          'of ${formatter.format(target)}',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: theme.colorScheme.onSurfaceVariant.withValues(
                              alpha: 0.7,
                            ),
                          ),
                        ),
                      ],
                    ),
                    if (!isCompleted)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 9,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: (isDark ? Colors.white : Colors.black)
                              .withValues(alpha: 0.06),
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(
                            color: (isDark ? Colors.white : Colors.black)
                                .withValues(alpha: 0.06),
                          ),
                        ),
                        child: Text(
                          '${formatter.format(needed)} left',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: theme.colorScheme.onSurfaceVariant.withValues(
                              alpha: 0.8,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: SizedBox(
                  height: 10,
                  child: Stack(
                    children: [
                      Container(
                        color: (isDark ? Colors.white : Colors.black)
                            .withValues(alpha: 0.08),
                      ),
                      FractionallySizedBox(
                        widthFactor: progress,
                        child: Container(
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              colors: isCompleted
                                  ? [
                                      const Color(0xFF059669),
                                      const Color(0xFF10B981),
                                      const Color(0xFF34D399),
                                    ]
                                  : [
                                      visual.color,
                                      visual.color.withValues(alpha: 0.8),
                                      const Color(0xFF10B981),
                                    ],
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: accentColor.withValues(
                        alpha: isDark ? 0.14 : 0.08,
                      ),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      '${(progress * 100).toStringAsFixed(0)}% funded',
                      style: TextStyle(
                        color: accentColor,
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  if (!isCompleted)
                    FilledButton.tonalIcon(
                      style: FilledButton.styleFrom(
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 8,
                        ),
                        visualDensity: VisualDensity.compact,
                      ),
                      onPressed: () =>
                          _showFundGoalDialog(id, name, target, current),
                      icon: const Icon(Icons.add_rounded, size: 16),
                      label: const Text(
                        'Fund Goal',
                        style: TextStyle(fontWeight: FontWeight.bold),
                      ),
                    )
                  else
                    const Row(
                      children: [
                        Icon(
                          Icons.stars_rounded,
                          color: Color(0xFF10B981),
                          size: 18,
                        ),
                        SizedBox(width: 4),
                        Text(
                          'Fully Funded',
                          style: TextStyle(
                            color: Color(0xFF10B981),
                            fontWeight: FontWeight.bold,
                            fontSize: 13,
                          ),
                        ),
                      ],
                    ),
                ],
              ),
            ],
          ),
        )
        .animate()
        .fadeIn(duration: 280.ms, delay: (40 * index).ms)
        .slideX(begin: 0.05);
  }

  Widget _buildEmptyState(ThemeData theme) {
    final isDark = theme.brightness == Brightness.dark;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32.0),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.all(28),
              decoration: BoxDecoration(
                color:
                    (isDark
                            ? const Color(0xFF38BDF8)
                            : theme.colorScheme.primary)
                        .withValues(alpha: 0.1),
                shape: BoxShape.circle,
                border: Border.all(
                  color:
                      (isDark
                              ? const Color(0xFF38BDF8)
                              : theme.colorScheme.primary)
                          .withValues(alpha: 0.2),
                  width: 2,
                ),
              ),
              child: Icon(
                Icons.flag_rounded,
                size: 64,
                color: isDark
                    ? const Color(0xFF38BDF8)
                    : theme.colorScheme.primary,
              ),
            ),
            const SizedBox(height: 28),
            Text(
              'No Savings Goals Yet',
              style: theme.textTheme.headlineSmall?.copyWith(
                fontWeight: FontWeight.bold,
                letterSpacing: -0.4,
              ),
            ),
            const SizedBox(height: 10),
            Text(
              'Create virtual buckets to lock away your rollover surplus for dreams like a vacation, new phone, or rainy day buffer.',
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
                height: 1.4,
              ),
            ),
            const SizedBox(height: 24),
            PremiumPrimaryButton(
              onPressed: _showAddGoalDialog,
              icon: Icons.add_rounded,
              label: 'Create Your First Goal',
            ),
          ],
        ),
      ),
    ).animate().fadeIn(duration: 300.ms);
  }
}

class _GoalVisualConfig {
  final IconData icon;
  final Color color;
  final String categoryLabel;

  _GoalVisualConfig({
    required this.icon,
    required this.color,
    required this.categoryLabel,
  });
}

class _AddGoalDialog extends StatefulWidget {
  final String currencySymbol;
  final Future<void> Function(String name, double amount) onSave;

  const _AddGoalDialog({required this.currencySymbol, required this.onSave});

  @override
  State<_AddGoalDialog> createState() => _AddGoalDialogState();
}

class _AddGoalDialogState extends State<_AddGoalDialog> {
  late final TextEditingController _nameController;
  late final TextEditingController _amountController;
  bool _isSubmitting = false;

  static const List<Map<String, dynamic>> _suggestions = [
    {
      'name': 'Vacation',
      'icon': Icons.beach_access_rounded,
      'color': Color(0xFF06B6D4),
    },
    {
      'name': 'Emergency Fund',
      'icon': Icons.shield_rounded,
      'color': Color(0xFF10B981),
    },
    {
      'name': 'New Laptop',
      'icon': Icons.laptop_mac_rounded,
      'color': Color(0xFF6366F1),
    },
    {
      'name': 'Earbuds',
      'icon': Icons.headphones_rounded,
      'color': Color(0xFF8B5CF6),
    },
    {
      'name': 'Car',
      'icon': Icons.directions_car_rounded,
      'color': Color(0xFFF59E0B),
    },
    {'name': 'Home', 'icon': Icons.home_rounded, 'color': Color(0xFF3B82F6)},
  ];

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController();
    _amountController = TextEditingController();
  }

  @override
  void dispose() {
    _nameController.dispose();
    _amountController.dispose();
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
              Icons.flag_rounded,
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
                  'New Savings Goal',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
                ),
                Text(
                  'Target reserve & wealth building',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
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
              'INSPIRATION',
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w800,
                letterSpacing: 0.8,
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: _suggestions.map((s) {
                final sName = s['name'] as String;
                final sIcon = s['icon'] as IconData;
                final sColor = s['color'] as Color;
                final isSelected =
                    _nameController.text.trim().toLowerCase() ==
                    sName.toLowerCase();

                return InkWell(
                  borderRadius: BorderRadius.circular(12),
                  onTap: () {
                    setState(() {
                      _nameController.text = sName;
                    });
                  },
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 180),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: isSelected
                          ? (isDark
                                ? sColor.withValues(alpha: 0.25)
                                : sColor.withValues(alpha: 0.15))
                          : (isDark
                                ? const Color(0xFF161F28)
                                : const Color(0xFFF3F4F6)),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: isSelected
                            ? sColor
                            : (isDark
                                  ? Colors.white.withValues(alpha: 0.08)
                                  : Colors.black.withValues(alpha: 0.06)),
                        width: isSelected ? 1.5 : 1,
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(sIcon, size: 14, color: sColor),
                        const SizedBox(width: 6),
                        Text(
                          sName,
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: isSelected
                                ? FontWeight.bold
                                : FontWeight.w600,
                            color: isSelected
                                ? (isDark ? Colors.white : Colors.black87)
                                : (isDark ? Colors.white70 : Colors.black87),
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              }).toList(),
            ),
            const SizedBox(height: 18),
            Text(
              'GOAL NAME',
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w800,
                letterSpacing: 0.8,
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _nameController,
              enabled: !_isSubmitting,
              textCapitalization: TextCapitalization.words,
              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
              decoration: InputDecoration(
                prefixIcon: Icon(
                  Icons.label_outline_rounded,
                  color: isDark
                      ? const Color(0xFF10B981)
                      : const Color(0xFF1B4332),
                ),
                hintText: 'e.g. Vacation, New Laptop',
                filled: true,
                fillColor: isDark
                    ? const Color(0xFF161F28)
                    : const Color(0xFFF3F4F6),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(16),
                  borderSide: BorderSide.none,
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
              autofocus: true,
              onChanged: (_) => setState(() {}),
            ),
            const SizedBox(height: 16),
            Text(
              'TARGET SAVINGS AMOUNT',
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w800,
                letterSpacing: 0.8,
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _amountController,
              enabled: !_isSubmitting,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
              decoration: InputDecoration(
                prefixIcon: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 12,
                  ),
                  child: Text(
                    widget.currencySymbol,
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: isDark
                          ? const Color(0xFF10B981)
                          : const Color(0xFF1B4332),
                    ),
                  ),
                ),
                hintText: '0.00',
                filled: true,
                fillColor: isDark
                    ? const Color(0xFF161F28)
                    : const Color(0xFFF3F4F6),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(16),
                  borderSide: BorderSide.none,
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
          onPressed: _isSubmitting ? null : () => Navigator.pop(context),
          child: Text(
            'Cancel',
            style: TextStyle(
              color: isDark ? Colors.white60 : theme.colorScheme.onSurfaceVariant,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
        Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: isDark
                  ? const [Color(0xFF064E3B), Color(0xFF047857), Color(0xFF065F46)]
                  : const [Color(0xFF1B4332), Color(0xFF2D6A4F)],
            ),
            boxShadow: [
              BoxShadow(
                color: const Color(0xFF047857).withValues(alpha: isDark ? 0.35 : 0.2),
                blurRadius: 10,
                offset: const Offset(0, 3),
              ),
            ],
            border: Border.all(
              color: Colors.white.withValues(alpha: isDark ? 0.15 : 0.1),
              width: 1,
            ),
          ),
          child: ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.transparent,
              shadowColor: Colors.transparent,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
              padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 12),
            ),
            onPressed: _isSubmitting
                ? null
                : () async {
                    final name = _nameController.text.trim();
                    final amount = double.tryParse(_amountController.text.trim());
                    if (name.isNotEmpty && amount != null && amount > 0) {
                      setState(() => _isSubmitting = true);
                      await HapticFeedback.lightImpact();
                      await widget.onSave(name, amount);
                      if (context.mounted) {
                        Navigator.pop(context);
                      }
                    }
                  },
            child: _isSubmitting
                ? const CustomLoadingIndicator.button(size: 24)
                : const Text(
                    'Create Goal',
                    style: TextStyle(fontWeight: FontWeight.bold, color: Colors.white),
                  ),
          ),
        ),
      ],
    );
  }
}

class _FundGoalDialog extends StatefulWidget {
  final String id;
  final String name;
  final double needed;
  final double available;
  final double maxAllowed;
  final NumberFormat currencyFormatter;
  final Future<void> Function(double amount) onFund;

  const _FundGoalDialog({
    required this.id,
    required this.name,
    required this.needed,
    required this.available,
    required this.maxAllowed,
    required this.currencyFormatter,
    required this.onFund,
  });

  @override
  State<_FundGoalDialog> createState() => _FundGoalDialogState();
}

class _FundGoalDialogState extends State<_FundGoalDialog> {
  late final TextEditingController _fundController;
  bool _isSubmitting = false;

  @override
  void initState() {
    super.initState();
    _fundController = TextEditingController(
      text: widget.maxAllowed.toStringAsFixed(0),
    );
  }

  @override
  void dispose() {
    _fundController.dispose();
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
              Icons.savings_rounded,
              color: isDark ? const Color(0xFF10B981) : const Color(0xFF1B4332),
              size: 22,
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Fund ${widget.name}',
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 18,
                  ),
                ),
                Text(
                  'Allocate from surplus vault',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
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
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: (isDark ? Colors.black : Colors.white).withValues(
                  alpha: 0.25,
                ),
                borderRadius: BorderRadius.circular(18),
                border: Border.all(
                  color:
                      (isDark
                              ? const Color(0xFF10B981)
                              : const Color(0xFF1B4332))
                          .withValues(alpha: 0.2),
                ),
              ),
              child: Column(
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'Still Needed:',
                        style: TextStyle(
                          fontSize: 13,
                          color: theme.colorScheme.onSurfaceVariant,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      Text(
                        widget.currencyFormatter.format(widget.needed),
                        style: TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 14,
                          color: isDark ? Colors.white : Colors.black87,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'Available Unallocated:',
                        style: TextStyle(
                          fontSize: 13,
                          color: theme.colorScheme.onSurfaceVariant,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      Text(
                        widget.currencyFormatter.format(widget.available),
                        style: TextStyle(
                          fontWeight: FontWeight.w900,
                          fontSize: 14,
                          color: isDark
                              ? const Color(0xFF34D399)
                              : const Color(0xFF1B4332),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 18),
            Text(
              'QUICK PERCENTAGE',
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w800,
                letterSpacing: 0.8,
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              children:
                  [
                    {'label': '25%', 'ratio': 0.25},
                    {'label': '50%', 'ratio': 0.50},
                    {'label': '75%', 'ratio': 0.75},
                    {'label': 'Max Available', 'ratio': 1.0},
                  ].map((item) {
                    final label = item['label'] as String;
                    final ratio = item['ratio'] as double;
                    return InkWell(
                      borderRadius: BorderRadius.circular(10),
                      onTap: () {
                        setState(() {
                          _fundController.text = (widget.maxAllowed * ratio)
                              .clamp(1, widget.maxAllowed)
                              .toStringAsFixed(0);
                        });
                      },
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: (isDark ? Colors.white : Colors.black)
                              .withValues(alpha: 0.05),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: (isDark ? Colors.white : Colors.black)
                                .withValues(alpha: 0.1),
                          ),
                        ),
                        child: Text(
                          label,
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: isDark
                                ? const Color(0xFF34D399)
                                : const Color(0xFF1B4332),
                          ),
                        ),
                      ),
                    );
                  }).toList(),
            ),
            const SizedBox(height: 18),
            Text(
              'DEPOSIT AMOUNT',
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w800,
                letterSpacing: 0.8,
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _fundController,
              enabled: !_isSubmitting,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
              decoration: InputDecoration(
                prefixIcon: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 12,
                  ),
                  child: Text(
                    widget.currencyFormatter.currencySymbol,
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: isDark
                          ? const Color(0xFF10B981)
                          : const Color(0xFF1B4332),
                    ),
                  ),
                ),
                hintText: '0.00',
                filled: true,
                fillColor: isDark
                    ? const Color(0xFF161F28)
                    : const Color(0xFFF3F4F6),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(16),
                  borderSide: BorderSide.none,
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
              autofocus: true,
            ),
          ],
        ),
      ),
      actionsPadding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
      actions: [
        TextButton(
          onPressed: _isSubmitting ? null : () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: _isSubmitting
              ? null
              : () async {
                  final amount = double.tryParse(_fundController.text.trim());
                  if (amount == null || amount <= 0) return;

                  if (amount > widget.maxAllowed) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(
                          'Cannot allocate more than ${widget.currencyFormatter.format(widget.maxAllowed)}',
                        ),
                      ),
                    );
                    return;
                  }

                  setState(() => _isSubmitting = true);
                  await HapticFeedback.lightImpact();
                  await widget.onFund(amount);
                  if (context.mounted) {
                    Navigator.pop(context);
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
            padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 12),
            child: _isSubmitting
                ? const CustomLoadingIndicator.button(size: 32)
                : const Text(
                    'Confirm Deposit',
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
