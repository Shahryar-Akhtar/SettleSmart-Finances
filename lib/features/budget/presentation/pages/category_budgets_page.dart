import 'dart:async';

import 'package:homehq/core/widgets/settlesmart_loader.dart';
import 'package:homehq/core/widgets/app_loading.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:intl/intl.dart';
import 'package:homehq/core/utils/currency_extension.dart';
import 'package:homehq/core/theme/app_colors.dart';
import 'package:homehq/features/auth/presentation/bloc/auth_bloc.dart';
import 'package:homehq/features/budget/services/budget_service.dart';
import 'package:homehq/features/household/presentation/bloc/household_bloc.dart';
import 'package:homehq/core/constants/category_constants.dart';
import 'package:homehq/core/widgets/premium_primary_button.dart';

class CategoryBudgetsPage extends StatefulWidget {
  const CategoryBudgetsPage({super.key});

  @override
  State<CategoryBudgetsPage> createState() => _CategoryBudgetsPageState();
}

class _CategoryBudgetsPageState extends State<CategoryBudgetsPage> {
  final BudgetService _budgetService = BudgetService();
  BudgetData? _budgetData;
  Map<String, double> _categoryLimits = {};
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    final householdId = _getHouseholdId();
    _categoryLimits = _budgetService.getCategoryBudgets();

    if (householdId.isEmpty) {
      if (mounted) setState(() => _isLoading = false);
      return;
    }

    final cached = _budgetService.getCachedData(householdId);
    if (cached != null) {
      if (mounted) {
        setState(() {
          _budgetData = cached;
          _isLoading = false;
        });
      }
    } else {
      if (mounted) setState(() => _isLoading = true);
    }

    try {
      final data = await _budgetService.computeBudgetData(householdId);
      if (mounted) {
        setState(() {
          _budgetData = data;
          _isLoading = false;
        });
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

  double get _totalBudgeted {
    return _categoryLimits.values.fold(0.0, (sum, val) => sum + val);
  }

  double get _totalSpent {
    double sum = 0.0;
    for (final category in _categoryLimits.keys) {
      final normCat = ExpenseCategoryExtension.normalize(category);
      final spent =
          _budgetData?.spentByCategoryThisMonth[normCat] ??
          _budgetData?.spentByCategoryThisMonth[category] ??
          0.0;
      sum += spent;
    }
    return sum;
  }

  int get _overBudgetCount {
    int count = 0;
    for (final entry in _categoryLimits.entries) {
      final normCat = ExpenseCategoryExtension.normalize(entry.key);
      final spent =
          _budgetData?.spentByCategoryThisMonth[normCat] ??
          _budgetData?.spentByCategoryThisMonth[entry.key] ??
          0.0;
      if (spent > entry.value) {
        count++;
      }
    }
    return count;
  }

  double get _totalCategoryOverspend {
    double sum = 0.0;
    for (final entry in _categoryLimits.entries) {
      final normCat = ExpenseCategoryExtension.normalize(entry.key);
      final spent =
          _budgetData?.spentByCategoryThisMonth[normCat] ??
          _budgetData?.spentByCategoryThisMonth[entry.key] ??
          0.0;
      if (spent > entry.value) {
        sum += (spent - entry.value);
      }
    }
    return sum;
  }

  double get _totalCategorySavings {
    double sum = 0.0;
    for (final entry in _categoryLimits.entries) {
      final normCat = ExpenseCategoryExtension.normalize(entry.key);
      final spent =
          _budgetData?.spentByCategoryThisMonth[normCat] ??
          _budgetData?.spentByCategoryThisMonth[entry.key] ??
          0.0;
      if (spent < entry.value) {
        sum += (entry.value - spent);
      }
    }
    return sum;
  }

  double? _getExistingCategoryLimit(String category) {
    final norm = ExpenseCategoryExtension.normalize(category);
    for (final entry in _categoryLimits.entries) {
      if (ExpenseCategoryExtension.normalize(entry.key) == norm) {
        return entry.value;
      }
    }
    return null;
  }

  void _showAddCategoryBudgetDialog({
    String? initialCategory,
    double? initialAmount,
  }) {
    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => _CategoryBudgetDialog(
        initialCategory: initialCategory,
        initialAmount: initialAmount,
        currencyFormatter: context.personalCurrencyFormatter,
        getExistingCategoryLimit: (cat) => _getExistingCategoryLimit(cat),
        onDelete: (cat) async {
          final confirm = await _confirmDelete(cat);
          if (!confirm) return;
          await _budgetService.removeCategoryBudget(cat);
          if (mounted) await _loadData();
        },
        onSave: (cat, val) async {
          await _budgetService.setCategoryBudget(cat, val);
          if (mounted) await _loadData();
        },
      ),
    );
  }

  Future<bool> _confirmDelete(String item) async {
    return await showDialog<bool>(
          context: context,
          builder: (context) => AlertDialog(
            title: Text('Delete $item Budget?'),
            content: Text(
              'Are you sure you want to remove the monthly limit for $item? Your expense records will remain untouched.',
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
                  foregroundColor: Theme.of(context).colorScheme.onError,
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

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final formatter = context.personalCurrencyFormatter;

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Category Budgets',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        elevation: 0,
      ),
      floatingActionButton: _categoryLimits.isEmpty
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
                heroTag: 'fab_category_budgets',
                backgroundColor: Colors.transparent,
                elevation: 0,
                focusElevation: 0,
                hoverElevation: 0,
                highlightElevation: 0,
                foregroundColor: Colors.white,
                onPressed: () => _showAddCategoryBudgetDialog(),
                icon: const Icon(Icons.add_rounded, color: Colors.white),
                label: const Text(
                  'Set Limit',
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
          : RefreshIndicator(
              onRefresh: _loadData,
              child: CustomScrollView(
                physics: const AlwaysScrollableScrollPhysics(
                  parent: BouncingScrollPhysics(),
                ),
                slivers: [
                  if (_categoryLimits.isNotEmpty)
                    SliverToBoxAdapter(
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
                        child: _buildHeroCard(theme, isDark, formatter),
                      ),
                    ),
                  if (_categoryLimits.isEmpty)
                    SliverFillRemaining(
                      hasScrollBody: false,
                      child: _buildEmptyState(theme),
                    )
                  else
                    SliverPadding(
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 90),
                      sliver: SliverList(
                        delegate: SliverChildBuilderDelegate((context, index) {
                          final category = _categoryLimits.keys.elementAt(
                            index,
                          );
                          final limit = _categoryLimits[category]!;
                          final normCat = ExpenseCategoryExtension.normalize(
                            category,
                          );
                          final spent =
                              _budgetData?.spentByCategoryThisMonth[normCat] ??
                              _budgetData?.spentByCategoryThisMonth[category] ??
                              0.0;

                          return _buildCategoryProgressCard(
                            theme: theme,
                            isDark: isDark,
                            formatter: formatter,
                            category: category,
                            limit: limit,
                            spent: spent,
                            index: index,
                          );
                        }, childCount: _categoryLimits.length),
                      ),
                    ),
                ],
              ),
            ),
    );
  }

  Widget _buildHeroCard(ThemeData theme, bool isDark, NumberFormat formatter) {
    final totalBudgeted = _totalBudgeted;
    final totalSpent = _totalSpent;
    final totalOverspend = _totalCategoryOverspend;
    final totalSavings = _totalCategorySavings;
    final overCount = _overBudgetCount;
    final overallRatio = totalBudgeted > 0
        ? (totalSpent / totalBudgeted).clamp(0.0, 1.0)
        : 0.0;

    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(28),
        gradient: LinearGradient(
          colors: isDark
              ? [
                  const Color(0xFF064E3B),
                  const Color(0xFF047857),
                  const Color(0xFF065F46),
                ]
              : [
                  const Color(0xFFE8F5E9),
                  const Color(0xFFD0F0D8),
                  const Color(0xFFC8E6C9),
                ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF047857)
                .withValues(alpha: isDark ? 0.2 : 0.12),
            blurRadius: 22,
            offset: const Offset(0, 8),
          ),
        ],
        border: Border.all(
          color: (isDark ? const Color(0xFF10B981) : const Color(0xFF4CAF50))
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
                              ? const Color(0xFF10B981)
                              : const Color(0xFF2E7D32))
                          .withValues(alpha: 0.18),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color:
                        (isDark
                                ? const Color(0xFF10B981)
                                : const Color(0xFF2E7D32))
                            .withValues(alpha: 0.3),
                    width: 1,
                  ),
                ),
                child: Icon(
                  Icons.pie_chart_rounded,
                  color: isDark
                      ? const Color(0xFF86EFAC)
                      : const Color(0xFF1B5E20),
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
                    Container(
                      width: 7,
                      height: 7,
                      decoration: BoxDecoration(
                        color: overCount > 0
                            ? const Color(0xFFEF4444)
                            : const Color(0xFF10B981),
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      '${_categoryLimits.length} ${_categoryLimits.length == 1 ? 'CATEGORY' : 'CATEGORIES'} MONITORED',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.8,
                        color: isDark
                            ? const Color(0xFF86EFAC)
                            : const Color(0xFF1B4332),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          Text(
            'TOTAL CATEGORY BUDGET ALLOCATION',
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w800,
              letterSpacing: 1.2,
              color: isDark
                  ? const Color(0xFF86EFAC).withValues(alpha: 0.8)
                  : const Color(0xFF2E7D32),
            ),
          ),
          const SizedBox(height: 6),
          Text(
            formatter.format(totalBudgeted),
            style: TextStyle(
              fontSize: 34,
              fontWeight: FontWeight.w900,
              letterSpacing: -0.8,
              color: isDark ? Colors.white : const Color(0xFF0F2419),
            ),
          ),
          const SizedBox(height: 16),
          // Progress bar of category pool
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: Container(
              height: 8,
              color: (isDark ? Colors.white : Colors.black).withValues(
                alpha: 0.09,
              ),
              child: FractionallySizedBox(
                alignment: Alignment.centerLeft,
                widthFactor: overallRatio,
                child: Container(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(8),
                    gradient: LinearGradient(
                      colors: overCount > 0
                          ? [const Color(0xFFF87171), const Color(0xFFDC2626)]
                          : [const Color(0xFF34D399), const Color(0xFF059669)],
                    ),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 16),
          // 3-Metric Stat Badges
          Row(
            children: [
              Expanded(
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: (isDark ? Colors.black : Colors.white).withValues(
                      alpha: 0.25,
                    ),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: (isDark ? Colors.white : Colors.black).withValues(
                        alpha: 0.08,
                      ),
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Total Spent',
                        style: TextStyle(
                          fontSize: 11,
                          color: (isDark ? Colors.white : Colors.black)
                              .withValues(alpha: 0.6),
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        formatter.format(totalSpent),
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w800,
                          color: isDark
                              ? Colors.white
                              : const Color(0xFF0F2419),
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: (isDark ? Colors.black : Colors.white).withValues(
                      alpha: 0.25,
                    ),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: (isDark ? Colors.white : Colors.black).withValues(
                        alpha: 0.08,
                      ),
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        overCount > 0 ? 'Over Budget' : 'Remaining',
                        style: TextStyle(
                          fontSize: 11,
                          color: (isDark ? Colors.white : Colors.black)
                              .withValues(alpha: 0.6),
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        formatter.format(
                          overCount > 0 ? totalOverspend : totalSavings,
                        ),
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w800,
                          color: overCount > 0
                              ? const Color(0xFFEF4444)
                              : (isDark
                                    ? const Color(0xFF86EFAC)
                                    : const Color(0xFF1B5E20)),
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: (isDark ? Colors.black : Colors.white).withValues(
                      alpha: 0.25,
                    ),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: (isDark ? Colors.white : Colors.black).withValues(
                        alpha: 0.08,
                      ),
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Status',
                        style: TextStyle(
                          fontSize: 11,
                          color: (isDark ? Colors.white : Colors.black)
                              .withValues(alpha: 0.6),
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        overCount > 0 ? '$overCount Over' : 'On Track',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w800,
                          color: overCount > 0
                              ? const Color(0xFFEF4444)
                              : const Color(0xFF10B981),
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    ).animate().fadeIn(duration: 350.ms).slideY(begin: 0.08);
  }

  Widget _buildCategoryProgressCard({
    required ThemeData theme,
    required bool isDark,
    required NumberFormat formatter,
    required String category,
    required double limit,
    required double spent,
    required int index,
  }) {
    final progress = limit > 0 ? (spent / limit).clamp(0.0, 1.0) : 0.0;
    final remaining = limit - spent;
    final isOverBudget = remaining < 0;
    final isNearLimit = progress >= 0.8 && !isOverBudget;

    final catColor = AppColors.getCategoryColor(category);
    final catIcon = AppColors.getCategoryIcon(category);

    final statusColor = isOverBudget
        ? const Color(0xFFEF4444) // Red
        : isNearLimit
        ? const Color(0xFFF59E0B) // Amber
        : const Color(0xFF10B981); // Emerald

    final percentUsed = limit > 0 ? ((spent / limit) * 100).round() : 0;

    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF161F28) : Colors.white,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(
          color: isDark
              ? catColor.withValues(alpha: 0.22)
              : theme.colorScheme.outlineVariant.withValues(alpha: 0.6),
          width: 1.1,
        ),
        boxShadow: [
          BoxShadow(
            color: isDark
                ? Colors.black.withValues(alpha: 0.3)
                : Colors.black.withValues(alpha: 0.04),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(22),
          onTap: () => _showAddCategoryBudgetDialog(
            initialCategory: category,
            initialAmount: limit,
          ),
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 48,
                      height: 48,
                      decoration: BoxDecoration(
                        color: catColor.withValues(alpha: isDark ? 0.18 : 0.12),
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                          color: catColor.withValues(alpha: 0.3),
                          width: 1,
                        ),
                      ),
                      child: Icon(catIcon, color: catColor, size: 24),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            category,
                            style: const TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 17,
                              letterSpacing: -0.2,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            'Monthly Limit: ${formatter.format(limit)}',
                            style: TextStyle(
                              color: theme.colorScheme.onSurfaceVariant
                                  .withValues(alpha: 0.75),
                              fontSize: 12,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ],
                      ),
                    ),
                    // Status Badge Pill
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: statusColor.withValues(
                          alpha: isDark ? 0.18 : 0.12,
                        ),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: statusColor.withValues(alpha: 0.3),
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (isOverBudget)
                            const Icon(
                              Icons.warning_amber_rounded,
                              color: Color(0xFFEF4444),
                              size: 14,
                            )
                          else
                            Container(
                              width: 6,
                              height: 6,
                              decoration: BoxDecoration(
                                color: statusColor,
                                shape: BoxShape.circle,
                              ),
                            ),
                          const SizedBox(width: 6),
                          Text(
                            isOverBudget
                                ? 'OVER BY ${formatter.format(remaining.abs())}'
                                : isNearLimit
                                ? '$percentUsed% • ${formatter.format(remaining)} LEFT'
                                : '$percentUsed% • ON TRACK',
                            style: TextStyle(
                              color: statusColor,
                              fontWeight: FontWeight.w800,
                              fontSize: 11,
                              letterSpacing: 0.4,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 18),
                // Gradient Progress Bar
                ClipRRect(
                  borderRadius: BorderRadius.circular(6),
                  child: Container(
                    height: 10,
                    color: (isDark ? Colors.white : Colors.black).withValues(
                      alpha: 0.08,
                    ),
                    child: FractionallySizedBox(
                      alignment: Alignment.centerLeft,
                      widthFactor: progress,
                      child: Container(
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(6),
                          gradient: LinearGradient(
                            colors: isOverBudget
                                ? [
                                    const Color(0xFFF87171),
                                    const Color(0xFFDC2626),
                                  ]
                                : isNearLimit
                                ? [
                                    const Color(0xFFFBBF24),
                                    const Color(0xFFD97706),
                                  ]
                                : [catColor, catColor.withValues(alpha: 0.75)],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                // Bottom Details Row
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    RichText(
                      text: TextSpan(
                        children: [
                          TextSpan(
                            text: formatter.format(spent),
                            style: TextStyle(
                              color: isDark ? Colors.white : Colors.black87,
                              fontWeight: FontWeight.w800,
                              fontSize: 13,
                            ),
                          ),
                          TextSpan(
                            text: ' spent',
                            style: TextStyle(
                              color: theme.colorScheme.onSurfaceVariant
                                  .withValues(alpha: 0.7),
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Text(
                      isOverBudget
                          ? '$percentUsed% of limit'
                          : '${formatter.format(remaining)} left',
                      style: TextStyle(
                        color: isOverBudget
                            ? const Color(0xFFEF4444)
                            : statusColor,
                        fontWeight: FontWeight.w700,
                        fontSize: 13,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    ).animate().fadeIn(duration: 280.ms, delay: (40 * index).ms).slideX(begin: 0.06);
  }

  Widget _buildEmptyState(ThemeData theme) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 48),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                color: theme.colorScheme.primary.withValues(alpha: 0.1),
                shape: BoxShape.circle,
              ),
              child: Icon(
                Icons.pie_chart_outline_rounded,
                size: 64,
                color: theme.colorScheme.primary,
              ),
            ),
            const SizedBox(height: 20),
            Text(
              'No Category Budgets Set',
              style: theme.textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 10),
            Text(
              'Set monthly spending limits on Groceries, Transport, Dining, or Entertainment to stay in control of your finances.',
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
                height: 1.4,
              ),
            ),
            const SizedBox(height: 24),
            PremiumPrimaryButton(
              onPressed: () => _showAddCategoryBudgetDialog(),
              icon: Icons.add_rounded,
              label: 'Set Your First Limit',
            ),
          ],
        ),
      ),
    ).animate().fadeIn(duration: 300.ms);
  }
}

class _CategoryBudgetDialog extends StatefulWidget {
  final String? initialCategory;
  final double? initialAmount;
  final NumberFormat currencyFormatter;
  final double? Function(String) getExistingCategoryLimit;
  final Future<void> Function(String) onDelete;
  final Future<void> Function(String category, double amount) onSave;

  const _CategoryBudgetDialog({
    this.initialCategory,
    this.initialAmount,
    required this.currencyFormatter,
    required this.getExistingCategoryLimit,
    required this.onDelete,
    required this.onSave,
  });

  @override
  State<_CategoryBudgetDialog> createState() => _CategoryBudgetDialogState();
}

class _CategoryBudgetDialogState extends State<_CategoryBudgetDialog> {
  late final TextEditingController _amountController;
  String? _selectedCategory;
  String? _errorMessage;
  bool _isSaving = false;

  static const List<String> _availableCategories = [
    'Groceries',
    'Dining',
    'Transport',
    'Utilities',
    'Entertainment',
    'Shopping',
    'Health',
    'Rent',
    'Tax',
    'Other',
  ];

  @override
  void initState() {
    super.initState();
    _amountController = TextEditingController(
      text: widget.initialAmount != null
          ? widget.initialAmount!.toStringAsFixed(0)
          : '',
    );
    _selectedCategory = widget.initialCategory;
  }

  @override
  void dispose() {
    _amountController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final isEditing = widget.initialCategory != null;
    final existingLimit = (!isEditing && _selectedCategory != null)
        ? widget.getExistingCategoryLimit(_selectedCategory!)
        : null;
    final isAlreadyBudgeted = existingLimit != null;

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
              isEditing ? Icons.tune_rounded : Icons.add_chart_rounded,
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
                  isEditing ? 'Adjust Limit' : 'New Category Budget',
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 18,
                  ),
                ),
                Text(
                  isEditing
                      ? 'Editing ${widget.initialCategory}'
                      : 'Set your monthly limit',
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
            if (!isEditing) ...[
              Text(
                'SELECT CATEGORY',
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
                children: _availableCategories.map((cat) {
                  final isSelected = _selectedCategory == cat;
                  final catColor = AppColors.getCategoryColor(cat);
                  final catIcon = AppColors.getCategoryIcon(cat);
                  final isConfigured =
                      !isEditing &&
                      widget.getExistingCategoryLimit(cat) != null;

                  return ChoiceChip(
                    avatar: Icon(
                      isConfigured && !isSelected
                          ? Icons.check_circle_rounded
                          : catIcon,
                      size: 16,
                      color: isSelected
                          ? Colors.white
                          : (isConfigured
                                ? (isDark
                                      ? const Color(0xFF10B981)
                                      : const Color(0xFF059669))
                                : catColor),
                    ),
                    label: Text(cat),
                    selected: isSelected,
                    selectedColor: isDark
                        ? const Color(0xFF047857)
                        : const Color(0xFF2E7D32),
                    labelStyle: TextStyle(
                      color: isSelected
                          ? Colors.white
                          : (isDark ? Colors.white70 : Colors.black87),
                      fontWeight: isSelected
                          ? FontWeight.bold
                          : FontWeight.w500,
                      fontSize: 13,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                      side: BorderSide(
                        color: isSelected
                            ? Colors.transparent
                            : (isConfigured
                                  ? (isDark
                                        ? const Color(0xFF10B981)
                                              .withValues(alpha: 0.5)
                                        : const Color(0xFF059669)
                                              .withValues(alpha: 0.4))
                                  : theme.colorScheme.outlineVariant.withValues(
                                      alpha: 0.5,
                                    )),
                      ),
                    ),
                    onSelected: (val) {
                      if (val) {
                        setState(() {
                          _selectedCategory = cat;
                          _errorMessage = null;
                        });
                      }
                    },
                  );
                }).toList(),
              ),
              if (isAlreadyBudgeted) ...[
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 9,
                  ),
                  decoration: BoxDecoration(
                    color: (isDark ? Colors.amber[400]! : Colors.amber[700]!)
                        .withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: (isDark ? Colors.amber[400]! : Colors.amber[700]!)
                          .withValues(alpha: 0.35),
                    ),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(
                        Icons.info_outline_rounded,
                        size: 16,
                        color: isDark ? Colors.amber[300] : Colors.amber[800],
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'A budget limit for "$_selectedCategory" already exists (${widget.currencyFormatter.format(existingLimit)}). Tap its card on the main screen to edit.',
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w600,
                            color: isDark
                                ? Colors.amber[200]
                                : Colors.amber[900],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 20),
            ],
            Text(
              'MONTHLY LIMIT',
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w800,
                letterSpacing: 0.8,
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _amountController,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
              decoration: InputDecoration(
                prefixIcon: Icon(
                  Icons.account_balance_wallet_rounded,
                  color: isDark
                      ? const Color(0xFF10B981)
                      : const Color(0xFF1B4332),
                ),
                hintText: 'e.g. 10000',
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
              autofocus: isEditing,
            ),
            if (_errorMessage != null) ...[
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 9,
                ),
                decoration: BoxDecoration(
                  color: theme.colorScheme.error.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: theme.colorScheme.error.withValues(alpha: 0.35),
                  ),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(
                      Icons.error_outline_rounded,
                      size: 16,
                      color: theme.colorScheme.error,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        _errorMessage!,
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                          color: theme.colorScheme.error,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
      actionsPadding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
      actions: [
        if (isEditing)
          IconButton(
            tooltip: 'Delete Budget Limit',
            icon: Icon(
              Icons.delete_outline_rounded,
              color: theme.colorScheme.error,
            ),
            onPressed: () async {
              await widget.onDelete(widget.initialCategory!);
              if (context.mounted) {
                Navigator.pop(context);
              }
            },
          ),
        TextButton(
          onPressed: _isSaving ? null : () => Navigator.pop(context),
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
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
            ),
            onPressed: _isSaving
                ? null
                : () async {
                    final categoryToSave =
                        _selectedCategory ?? widget.initialCategory;
                    if (categoryToSave == null) {
                      setState(
                        () => _errorMessage = 'Please select a category first.',
                      );
                      return;
                    }

                    if (!isEditing &&
                        widget.getExistingCategoryLimit(categoryToSave) != null) {
                      unawaited(HapticFeedback.heavyImpact());
                      setState(() {
                        _errorMessage =
                            'A budget limit for "$categoryToSave" has already been created. Please select a different category or edit the existing limit.';
                      });
                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            behavior: SnackBarBehavior.floating,
                            backgroundColor: isDark
                                ? const Color(0xFFEF4444)
                                : const Color(0xFFDC2626),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                            content: Row(
                              children: [
                                const Icon(
                                  Icons.error_outline_rounded,
                                  color: Colors.white,
                                  size: 20,
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Text(
                                    'A budget limit for "$categoryToSave" already exists.',
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w600,
                                      color: Colors.white,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        );
                      }
                      return;
                    }

                    final value = double.tryParse(_amountController.text.trim());
                    if (value == null || value <= 0) {
                      unawaited(HapticFeedback.lightImpact());
                      setState(
                        () => _errorMessage = 'Please enter a valid monthly limit greater than zero.',
                      );
                      return;
                    }

                    setState(() {
                      _isSaving = true;
                      _errorMessage = null;
                    });
                    await widget.onSave(categoryToSave, value);
                    if (context.mounted) {
                      Navigator.pop(context);
                    }
                  },
            child: _isSaving
                ? const CustomLoadingIndicator.button(size: 24)
                : Text(
                    isEditing ? 'Save Changes' : 'Set Limit',
                    style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.white),
                  ),
          ),
        ),
      ],
    );
  }
}
