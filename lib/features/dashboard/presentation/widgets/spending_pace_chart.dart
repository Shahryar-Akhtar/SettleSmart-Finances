import 'dart:math' as math;
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:homehq/core/services/currency_exchange_service.dart';
import 'package:homehq/core/theme/app_colors.dart';
import 'package:homehq/core/utils/currency_extension.dart';
import 'package:homehq/features/budget/services/budget_service.dart';
import 'package:homehq/features/dashboard/domain/entities/dashboard_summary.dart';
import 'package:intl/intl.dart';

enum PaceChartMode {
  cumulative,
  daily,
}

class SpendingPaceChart extends StatefulWidget {
  final List<DailySpending> dailySpending;
  final BudgetData? budgetData;
  final double totalSpentThisMonth;
  final NumberFormat? customCurrencyFormatter;
  final NumberFormat? customCompactCurrencyFormatter;
  final bool showBudgetTarget;
  final DateTime? selectedMonth;

  const SpendingPaceChart({
    super.key,
    required this.dailySpending,
    this.budgetData,
    required this.totalSpentThisMonth,
    this.customCurrencyFormatter,
    this.customCompactCurrencyFormatter,
    this.showBudgetTarget = true,
    this.selectedMonth,
  });

  @override
  State<SpendingPaceChart> createState() => _SpendingPaceChartState();
}

class _SpendingPaceChartState extends State<SpendingPaceChart> {
  PaceChartMode _mode = PaceChartMode.cumulative;
  int _dailyRange = 30; // For daily spikes view: 7 or 30 days

  NumberFormat get _currencyFormatter =>
      widget.customCurrencyFormatter ?? context.currencyFormatter;
  NumberFormat get _compactCurrencyFormatter =>
      widget.customCompactCurrencyFormatter ?? context.compactCurrencyFormatter;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final now = DateTime.now();
    final targetMonth = widget.selectedMonth ?? DateTime(now.year, now.month, 1);
    final isCurrentMonth = targetMonth.year == now.year && targetMonth.month == now.month;
    final daysInMonth = DateTime(targetMonth.year, targetMonth.month + 1, 0).day;
    final currentDay = isCurrentMonth ? math.min(now.day, daysInMonth) : daysInMonth;

    // Determine target budget
    final rawBudget = widget.budgetData?.monthlyBudget ?? 0.0;
    final effectiveBudget = widget.budgetData?.effectiveBudget ?? 0.0;
    final bool hasExplicitBudget = widget.showBudgetTarget && (rawBudget > 0 || effectiveBudget > 0);
    final double targetBudget = hasExplicitBudget
        ? (rawBudget > 0 ? rawBudget : effectiveBudget)
        : 0.0;

    // Currency detection & conversion for foreign space
    String activeCurr = '';
    String personalCurr = '';
    try {
      activeCurr = context.activeCurrencyCode;
      personalCurr = context.personalCurrencyCode;
    } catch (_) {}
    final isForeignSpace = activeCurr.isNotEmpty &&
        personalCurr.isNotEmpty &&
        activeCurr.toUpperCase() != personalCurr.toUpperCase();

    // Daily spending map for the selected month
    final monthSpendByDay = <int, double>{};
    for (int d = 1; d <= daysInMonth; d++) {
      monthSpendByDay[d] = 0.0;
    }

    for (final ds in widget.dailySpending) {
      if (ds.date.year == targetMonth.year && ds.date.month == targetMonth.month) {
        monthSpendByDay[ds.date.day] = (monthSpendByDay[ds.date.day] ?? 0.0) + ds.amount;
      }
    }

    // Cumulative spots up to current day (Day 1 to currentDay)
    double runningTotal = 0.0;
    final cumulativeSpots = <FlSpot>[];

    for (int d = 1; d <= currentDay; d++) {
      runningTotal += monthSpendByDay[d] ?? 0.0;
      cumulativeSpots.add(FlSpot(d.toDouble(), runningTotal));
    }

    if (cumulativeSpots.isEmpty) {
      cumulativeSpots.add(const FlSpot(1, 0));
    }

    // Align the last spot to totalSpentThisMonth ONLY if there has been actual spend recorded
    final bool hasAnySpend = monthSpendByDay.values.any((v) => v > 0);
    if (widget.totalSpentThisMonth > 0 && hasAnySpend && widget.totalSpentThisMonth > runningTotal && cumulativeSpots.isNotEmpty) {
      final lastSpot = cumulativeSpots.removeLast();
      cumulativeSpots.add(FlSpot(lastSpot.x, widget.totalSpentThisMonth));
      runningTotal = widget.totalSpentThisMonth;
    }

    // Budget pace spots across the entire month (strictly Day 1 to daysInMonth)
    // One spot per day ensures touching Day X pairs Day X Pace with Day X Actual synchronously.
    final paceSpots = hasExplicitBudget
        ? List.generate(
            daysInMonth,
            (i) {
              final d = i + 1;
              return FlSpot(d.toDouble(), (targetBudget / daysInMonth) * d);
            },
          )
        : <FlSpot>[];

    // Pacing calculations
    final expectedPaceToday = hasExplicitBudget ? (targetBudget / daysInMonth) * currentDay : 0.0;
    final actualSpend = runningTotal;
    final isUnderPace = hasExplicitBudget ? actualSpend <= expectedPaceToday : true;
    final paceDiff = hasExplicitBudget ? (actualSpend - expectedPaceToday).abs() : 0.0;
    final double? convertedSpend = isForeignSpace && actualSpend > 0
        ? CurrencyExchangeService.convert(actualSpend, activeCurr, personalCurr)
        : null;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Mode Sub-Toggle Row
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            // Left: Mode pill toggle
            Container(
              padding: const EdgeInsets.all(3),
              decoration: BoxDecoration(
                color: theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.5),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _buildSubTab(
                    label: 'Cumulative',
                    isActive: _mode == PaceChartMode.cumulative,
                    onTap: () {
                      HapticFeedback.selectionClick();
                      setState(() => _mode = PaceChartMode.cumulative);
                    },
                  ),
                  _buildSubTab(
                    label: 'Daily Spikes',
                    isActive: _mode == PaceChartMode.daily,
                    onTap: () {
                      HapticFeedback.selectionClick();
                      setState(() => _mode = PaceChartMode.daily);
                    },
                  ),
                ],
              ),
            ),

            // Right: Status badge or 7D/30D filter
            if (_mode == PaceChartMode.cumulative) ...[
              if (widget.showBudgetTarget) ...[
                if (hasExplicitBudget)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: isUnderPace
                          ? AppColors.neonGreen.withValues(alpha: 0.15)
                          : Colors.amber.withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(
                        color: isUnderPace
                            ? AppColors.neonGreen.withValues(alpha: 0.4)
                            : Colors.amber.withValues(alpha: 0.4),
                        width: 1,
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          isUnderPace ? Icons.check_circle_rounded : Icons.trending_up_rounded,
                          size: 13,
                          color: isUnderPace ? (isDark ? AppColors.neonGreen : const Color(0xFF047857)) : Colors.amber[700],
                        ),
                        const SizedBox(width: 4),
                        Text(
                          isUnderPace ? 'On Pace' : 'Ahead',
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: isUnderPace
                                ? (isDark ? AppColors.neonGreen : const Color(0xFF047857))
                                : Colors.amber[800],
                            fontWeight: FontWeight.w700,
                            letterSpacing: 0.2,
                          ),
                        ),
                      ],
                    ),
                  )
                else
                  GestureDetector(
                    onTap: () => context.push('/budget'),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.6),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(
                          color: theme.colorScheme.outlineVariant.withValues(alpha: 0.25),
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.tune_rounded,
                            size: 13,
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            'No Budget Set',
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ] else ...[
              Container(
                padding: const EdgeInsets.all(3),
                decoration: BoxDecoration(
                  color: theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.5),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _buildSubTab(
                      label: '7D',
                      isActive: _dailyRange == 7,
                      onTap: () {
                        HapticFeedback.selectionClick();
                        setState(() => _dailyRange = 7);
                      },
                    ),
                    _buildSubTab(
                      label: '30D',
                      isActive: _dailyRange == 30,
                      onTap: () {
                        HapticFeedback.selectionClick();
                        setState(() => _dailyRange = 30);
                      },
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),

        const SizedBox(height: 16),

        // Amounts Header
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'ACTUAL SPENT',
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: isDark ? AppColors.neonGreen : const Color(0xFF059669),
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.8,
                  ),
                ),
                const SizedBox(height: 2),
                Wrap(
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 6,
                  children: [
                    Text(
                      _currencyFormatter.format(actualSpend),
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w900,
                        letterSpacing: -0.5,
                      ),
                    ),
                    if (convertedSpend != null)
                      Text(
                        '(≈ ${context.personalCurrencyFormatter.format(convertedSpend)})',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: theme.colorScheme.onSurfaceVariant.withValues(alpha: 0.8),
                        ),
                      ),
                  ],
                ),
              ],
            ),
            if (widget.showBudgetTarget)
              hasExplicitBudget
                  ? Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(
                          'BUDGET TARGET',
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 0.8,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          _currencyFormatter.format(targetBudget),
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w700,
                            color: theme.colorScheme.onSurfaceVariant,
                            letterSpacing: -0.5,
                          ),
                        ),
                      ],
                    )
                  : GestureDetector(
                      onTap: () => context.push('/budget'),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                        decoration: BoxDecoration(
                          color: (isDark ? AppColors.neonGreen : const Color(0xFF10B981)).withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: (isDark ? AppColors.neonGreen : const Color(0xFF10B981)).withValues(alpha: 0.35),
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.add_circle_outline_rounded,
                              size: 14,
                              color: isDark ? AppColors.neonGreen : const Color(0xFF047857),
                            ),
                            const SizedBox(width: 5),
                            Text(
                              'Set Budget',
                              style: theme.textTheme.labelSmall?.copyWith(
                                color: isDark ? AppColors.neonGreen : const Color(0xFF047857),
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ],
                        ),
                      ),
                    )
            else if (_mode == PaceChartMode.cumulative && actualSpend > 0)
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    'DAILY AVG',
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.8,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '${_currencyFormatter.format(actualSpend / currentDay)}/day',
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                      color: theme.colorScheme.onSurfaceVariant,
                      letterSpacing: -0.3,
                    ),
                  ),
                ],
              ),
          ],
        ),

        const SizedBox(height: 20),

        // Chart Content
        _mode == PaceChartMode.cumulative
            ? (widget.showBudgetTarget && !hasExplicitBudget && actualSpend == 0
                ? _buildNoBudgetSetupCard(context)
                : _buildCumulativeChart(
                    context,
                    cumulativeSpots,
                    paceSpots,
                    daysInMonth,
                    currentDay,
                    targetBudget,
                    actualSpend,
                    hasExplicitBudget,
                    targetMonth,
                  ))
            : _buildDailySpikesChart(
                context,
                monthSpendByDay,
                daysInMonth,
                currentDay,
                targetMonth,
              ),

        const SizedBox(height: 16),

        // Legend & Pacing Insight Footer
        if (_mode == PaceChartMode.cumulative && (hasExplicitBudget || actualSpend > 0)) ...[
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 8,
                    height: 8,
                    decoration: const BoxDecoration(
                      color: AppColors.neonGreen,
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 6),
                  Text(
                    'Actual spending',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
              if (hasExplicitBudget) ...[
                const SizedBox(width: 20),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    SizedBox(
                      width: 14,
                      child: Divider(
                        color: theme.colorScheme.outlineVariant.withValues(alpha: 0.8),
                        thickness: 2,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      'Budget pace',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ],
            ],
          ),
          const SizedBox(height: 8),
          Center(
            child: widget.showBudgetTarget
                ? (hasExplicitBudget
                    ? Text(
                        actualSpend == 0
                            ? 'No spending recorded yet this month • Full budget intact'
                            : (isUnderPace
                                ? 'On track: Spending is ${_compactCurrencyFormatter.format(paceDiff)} below your Day $currentDay target'
                                : 'Pacing ahead: Spending is ${_compactCurrencyFormatter.format(paceDiff)} above your Day $currentDay target'),
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant.withValues(alpha: 0.85),
                          fontSize: 11.5,
                          fontWeight: FontWeight.w500,
                        ),
                      )
                    : GestureDetector(
                        onTap: () => context.push('/budget'),
                        child: Text(
                          'Set a monthly budget to compare your spending against a target pace →',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.colorScheme.primary,
                            fontSize: 11.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ))
                : Text(
                    actualSpend == 0
                        ? 'No spending recorded yet this month in this space'
                        : 'Month-to-date cumulative spending in this space',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant.withValues(alpha: 0.85),
                      fontSize: 11.5,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
          ),
        ],
      ],
    );
  }

  Widget _buildSubTab({
    required String label,
    required bool isActive,
    required VoidCallback onTap,
  }) {
    final theme = Theme.of(context);
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: isActive
              ? theme.colorScheme.surfaceContainer
              : Colors.transparent,
          borderRadius: BorderRadius.circular(8),
          boxShadow: isActive
              ? [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.08),
                    blurRadius: 4,
                    offset: const Offset(0, 1),
                  ),
                ]
              : null,
        ),
        child: Text(
          label,
          style: theme.textTheme.labelSmall?.copyWith(
            fontWeight: isActive ? FontWeight.w700 : FontWeight.w500,
            color: isActive
                ? theme.colorScheme.onSurface
                : theme.colorScheme.onSurfaceVariant,
          ),
        ),
      ),
    );
  }

  Widget _buildNoBudgetSetupCard(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return Container(
      constraints: const BoxConstraints(minHeight: 180),
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
      alignment: Alignment.center,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: isDark
                  ? AppColors.neonGreen.withValues(alpha: 0.12)
                  : const Color(0xFFD1FAE5),
              shape: BoxShape.circle,
            ),
            child: Icon(
              Icons.track_changes_rounded,
              size: 26,
              color: isDark ? AppColors.neonGreen : const Color(0xFF047857),
            ),
          ),
          const SizedBox(height: 10),
          Text(
            'Track Your Spending Pace',
            style: theme.textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'Set your monthly budget to track your cumulative spending pace vs ideal targets.',
            textAlign: TextAlign.center,
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
              fontSize: 11.5,
            ),
          ),
          const SizedBox(height: 12),
          ElevatedButton.icon(
            onPressed: () => context.push('/budget'),
            icon: const Icon(Icons.add_rounded, size: 16),
            label: const Text('Set Monthly Budget'),
            style: ElevatedButton.styleFrom(
              backgroundColor: theme.colorScheme.primary,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              elevation: 0,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCumulativeChart(
    BuildContext context,
    List<FlSpot> cumulativeSpots,
    List<FlSpot> paceSpots,
    int daysInMonth,
    int currentDay,
    double targetBudget,
    double actualSpend,
    bool hasExplicitBudget,
    DateTime targetMonth,
  ) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final currencySymbol = _compactCurrencyFormatter.currencySymbol;

    final double highestValue = hasExplicitBudget
        ? math.max(targetBudget, actualSpend)
        : (actualSpend > 0 ? actualSpend : 100);
    final double niceMax = _computeNiceMax(highestValue > 0 ? highestValue * 1.15 : 100);

    const neonGreen = AppColors.neonGreen;
    final paceLineColor = isDark
        ? theme.colorScheme.primary.withValues(alpha: 0.45)
        : theme.colorScheme.outlineVariant;

    return AspectRatio(
      aspectRatio: 1.7,
      child: RepaintBoundary(
        child: LineChart(
          LineChartData(
            gridData: FlGridData(
              show: true,
              drawVerticalLine: false,
              horizontalInterval: niceMax / 4 == 0 ? 1 : niceMax / 4,
              getDrawingHorizontalLine: (value) {
                return FlLine(
                  color: theme.colorScheme.outlineVariant.withValues(alpha: 0.2),
                  strokeWidth: 1,
                  dashArray: [6, 4],
                );
              },
            ),
            titlesData: FlTitlesData(
              show: true,
              rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
              topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
              bottomTitles: AxisTitles(
                sideTitles: SideTitles(
                  showTitles: true,
                  reservedSize: 26,
                  interval: 1,
                  getTitlesWidget: (value, meta) {
                    final day = value.toInt();
                    final monthName = DateFormat('MMM').format(targetMonth);

                    String text = '';
                    if (day == 1) {
                      text = '$monthName 1';
                    } else if (day == 7 || day == 14 || day == 21 || day == daysInMonth) {
                      text = '$day';
                    }

                    if (text.isEmpty) return const SizedBox.shrink();

                    return SideTitleWidget(
                      meta: meta,
                      space: 6.0,
                      child: Text(
                        text,
                        style: TextStyle(
                          color: theme.colorScheme.onSurfaceVariant,
                          fontSize: 10,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    );
                  },
                ),
              ),
              leftTitles: AxisTitles(
                sideTitles: SideTitles(
                  showTitles: true,
                  reservedSize: 46,
                  interval: niceMax / 4 == 0 ? 1 : niceMax / 4,
                  getTitlesWidget: (value, meta) {
                    if (value == 0) return const SizedBox.shrink();
                    final text = _compactCurrencyFormatter
                        .format(value)
                        .replaceAll(currencySymbol, '')
                        .trim();
                    return Padding(
                      padding: const EdgeInsets.only(right: 8.0),
                      child: Text(
                        text,
                        style: TextStyle(
                          color: theme.colorScheme.onSurfaceVariant,
                          fontSize: 10,
                          fontWeight: FontWeight.bold,
                        ),
                        textAlign: TextAlign.right,
                      ),
                    );
                  },
                ),
              ),
            ),
            borderData: FlBorderData(show: false),
            minX: 1,
            maxX: daysInMonth.toDouble(),
            minY: 0,
            maxY: niceMax,
            lineBarsData: [
              // 1. Budget Pace Dashed Line (only if budget is set)
              if (hasExplicitBudget)
                LineChartBarData(
                  spots: paceSpots,
                  isCurved: false,
                  color: paceLineColor,
                  barWidth: 2,
                  dashArray: [6, 4],
                  dotData: const FlDotData(show: false),
                  belowBarData: BarAreaData(show: false),
                ),
              // 2. Actual Spending Curve Glow Layer
              LineChartBarData(
                spots: cumulativeSpots,
                isCurved: true,
                curveSmoothness: 0.25,
                preventCurveOverShooting: true,
                color: neonGreen.withValues(alpha: 0.35),
                barWidth: 7,
                isStrokeCapRound: true,
                dotData: const FlDotData(show: false),
                belowBarData: BarAreaData(show: false),
              ),
              // 3. Actual Spending Curve
              LineChartBarData(
                spots: cumulativeSpots,
                isCurved: true,
                curveSmoothness: 0.25,
                preventCurveOverShooting: true,
                color: neonGreen,
                barWidth: 3.5,
                isStrokeCapRound: true,
                dotData: FlDotData(
                  show: true,
                  checkToShowDot: (spot, barData) {
                    // Only show dot at the latest actual spot
                    return spot == barData.spots.last && spot.x >= 1;
                  },
                  getDotPainter: (spot, percent, barData, index) {
                    return FlDotCirclePainter(
                      radius: 6,
                      color: neonGreen,
                      strokeWidth: 3,
                      strokeColor: theme.colorScheme.surfaceContainerHigh,
                    );
                  },
                ),
                belowBarData: BarAreaData(
                  show: true,
                  gradient: LinearGradient(
                    colors: [
                      neonGreen.withValues(alpha: 0.35),
                      neonGreen.withValues(alpha: 0.0),
                    ],
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                  ),
                ),
              ),
            ],
            lineTouchData: LineTouchData(
              getTouchedSpotIndicator: (LineChartBarData barData, List<int> spotIndexes) {
                return spotIndexes.map((index) {
                  // Ignore glow layer (barWidth > 5) so indicator is only drawn once
                  if (barData.barWidth > 5) {
                    return null;
                  }
                  final isPaceLine = hasExplicitBudget && barData.dashArray != null;
                  return TouchedSpotIndicatorData(
                    FlLine(
                      color: theme.colorScheme.outlineVariant.withValues(alpha: 0.5),
                      strokeWidth: 1.5,
                      dashArray: [4, 4],
                    ),
                    FlDotData(
                      show: !isPaceLine,
                      getDotPainter: (spot, percent, barData, index) {
                        return FlDotCirclePainter(
                          radius: 5,
                          color: AppColors.neonGreen,
                          strokeWidth: 2,
                          strokeColor: theme.colorScheme.surfaceContainerHigh,
                        );
                      },
                    ),
                  );
                }).toList();
              },
              touchTooltipData: LineTouchTooltipData(
                getTooltipColor: (_) => isDark ? const Color(0xFF1E293B) : Colors.white,
                tooltipPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                tooltipBorder: BorderSide(
                  color: theme.colorScheme.outlineVariant.withValues(alpha: 0.4),
                ),
                getTooltipItems: (touchedSpots) {
                  // Identify touched day accurately from pace line or touched spot
                  final paceSpot = hasExplicitBudget
                      ? touchedSpots.where((s) => s.barIndex == 0).firstOrNull
                      : null;
                  final touchedDay = paceSpot != null
                      ? paceSpot.x.toInt()
                      : touchedSpots.firstOrNull?.x.toInt();

                  return touchedSpots.map((spot) {
                    if (hasExplicitBudget) {
                      // barIndex 0: Pace line
                      // barIndex 1: Glow curve (ignored)
                      // barIndex 2: Actual curve
                      if (spot.barIndex == 1) return null;

                      final day = spot.x.toInt();
                      final formattedAmount = _currencyFormatter.format(spot.y);

                      if (spot.barIndex == 0) {
                        return LineTooltipItem(
                          'Day $day Pace\n$formattedAmount',
                          TextStyle(
                            color: isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B),
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                          ),
                        );
                      } else {
                        // Actual curve: only show if this actual spot matches the touched day
                        if (touchedDay != null && day != touchedDay) return null;
                        if (day > currentDay) return null;

                        return LineTooltipItem(
                          'Day $day Actual\n$formattedAmount',
                          const TextStyle(
                            color: AppColors.neonGreen,
                            fontSize: 12,
                            fontWeight: FontWeight.w800,
                          ),
                        );
                      }
                    } else {
                      // Without explicit budget: barIndex 0 is glow (ignored), barIndex 1 is actual curve
                      if (spot.barIndex == 0) return null;

                      final day = spot.x.toInt();
                      if (day > currentDay) return null;

                      final formattedAmount = _currencyFormatter.format(spot.y);
                      return LineTooltipItem(
                        'Day $day Actual\n$formattedAmount',
                        const TextStyle(
                          color: AppColors.neonGreen,
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                        ),
                      );
                    }
                  }).toList();
                },
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildDailySpikesChart(
    BuildContext context,
    Map<int, double> monthSpendByDay,
    int daysInMonth,
    int currentDay,
    DateTime targetMonth,
  ) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final currencySymbol = _compactCurrencyFormatter.currencySymbol;
    const neonGreen = AppColors.neonGreen;

    final bool is7D = _dailyRange == 7;

    final List<FlSpot> spots = [];
    double minX = 1.0;
    double maxX = daysInMonth.toDouble();
    List<DateTime> sevenDays = [];

    if (is7D) {
      final now = DateTime.now();
      final isCurrentMonth = targetMonth.year == now.year && targetMonth.month == now.month;
      final baseDate = isCurrentMonth ? now : DateTime(targetMonth.year, targetMonth.month, daysInMonth);
      sevenDays = List.generate(7, (i) {
        final d = baseDate.subtract(Duration(days: 6 - i));
        return DateTime(d.year, d.month, d.day);
      });
      minX = 0;
      maxX = 6;
      for (int i = 0; i < 7; i++) {
        final targetDate = sevenDays[i];
        double total = 0.0;
        for (final ds in widget.dailySpending) {
          if (ds.date.year == targetDate.year &&
              ds.date.month == targetDate.month &&
              ds.date.day == targetDate.day) {
            total += ds.amount;
          }
        }
        spots.add(FlSpot(i.toDouble(), total));
      }
    } else {
      // Month view: strictly starts from Day 1 to daysInMonth of the current month
      minX = 1.0;
      maxX = daysInMonth.toDouble();
      for (int d = 1; d <= currentDay; d++) {
        spots.add(FlSpot(d.toDouble(), monthSpendByDay[d] ?? 0.0));
      }
      if (spots.isEmpty) {
        spots.add(const FlSpot(1, 0.0));
      }
    }

    final double rawMax = spots.map((e) => e.y).fold(0.0, math.max);
    final double niceMax = _computeNiceMax(rawMax > 0 ? rawMax * 1.15 : 100);

    return AspectRatio(
      aspectRatio: 1.7,
      child: RepaintBoundary(
        child: LineChart(
          LineChartData(
            gridData: FlGridData(
              show: true,
              drawVerticalLine: false,
              horizontalInterval: niceMax / 4 == 0 ? 1 : niceMax / 4,
              getDrawingHorizontalLine: (value) {
                return FlLine(
                  color: theme.colorScheme.outlineVariant.withValues(alpha: 0.2),
                  strokeWidth: 1,
                  dashArray: [6, 4],
                );
              },
            ),
            titlesData: FlTitlesData(
              show: true,
              rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
              topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
              bottomTitles: AxisTitles(
                sideTitles: SideTitles(
                  showTitles: true,
                  reservedSize: 26,
                  interval: 1,
                  getTitlesWidget: (value, meta) {
                    if (is7D) {
                      final index = value.toInt();
                      if (index < 0 || index >= sevenDays.length) return const SizedBox.shrink();
                      if (index % 2 != 0 && index != 6) {
                        return const SizedBox.shrink();
                      }
                      return SideTitleWidget(
                        meta: meta,
                        space: 6.0,
                        child: Text(
                          DateFormat('MMM d').format(sevenDays[index]),
                          style: TextStyle(
                            color: theme.colorScheme.onSurfaceVariant,
                            fontSize: 10,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      );
                    } else {
                      final day = value.toInt();
                      final monthName = DateFormat('MMM').format(targetMonth);

                      String text = '';
                      if (day == 1) {
                        text = '$monthName 1';
                      } else if (day == 7 || day == 14 || day == 21 || day == daysInMonth) {
                        text = '$day';
                      }

                      if (text.isEmpty) return const SizedBox.shrink();

                      return SideTitleWidget(
                        meta: meta,
                        space: 6.0,
                        child: Text(
                          text,
                          style: TextStyle(
                            color: theme.colorScheme.onSurfaceVariant,
                            fontSize: 10,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      );
                    }
                  },
                ),
              ),
              leftTitles: AxisTitles(
                sideTitles: SideTitles(
                  showTitles: true,
                  reservedSize: 46,
                  interval: niceMax / 4 == 0 ? 1 : niceMax / 4,
                  getTitlesWidget: (value, meta) {
                    if (value == 0) return const SizedBox.shrink();
                    final text = _compactCurrencyFormatter
                        .format(value)
                        .replaceAll(currencySymbol, '')
                        .trim();
                    return Padding(
                      padding: const EdgeInsets.only(right: 8.0),
                      child: Text(
                        text,
                        style: TextStyle(
                          color: theme.colorScheme.onSurfaceVariant,
                          fontSize: 10,
                          fontWeight: FontWeight.bold,
                        ),
                        textAlign: TextAlign.right,
                      ),
                    );
                  },
                ),
              ),
            ),
            borderData: FlBorderData(show: false),
            minX: minX,
            maxX: maxX,
            minY: 0,
            maxY: niceMax,
            lineBarsData: [
              LineChartBarData(
                spots: spots,
                isCurved: true,
                curveSmoothness: 0.35,
                preventCurveOverShooting: true,
                color: neonGreen,
                barWidth: 3.5,
                isStrokeCapRound: true,
                dotData: FlDotData(
                  show: true,
                  checkToShowDot: (spot, barData) => spot.y > 0,
                  getDotPainter: (spot, percent, barData, index) {
                    return FlDotCirclePainter(
                      radius: 4.5,
                      color: theme.colorScheme.surfaceContainerHigh,
                      strokeWidth: 2.5,
                      strokeColor: neonGreen,
                    );
                  },
                ),
                belowBarData: BarAreaData(
                  show: true,
                  gradient: LinearGradient(
                    colors: [
                      neonGreen.withValues(alpha: 0.35),
                      neonGreen.withValues(alpha: 0.0),
                    ],
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                  ),
                ),
              ),
            ],
            lineTouchData: LineTouchData(
              getTouchedSpotIndicator: (LineChartBarData barData, List<int> spotIndexes) {
                return spotIndexes.map((index) {
                  return TouchedSpotIndicatorData(
                    FlLine(
                      color: theme.colorScheme.outlineVariant.withValues(alpha: 0.5),
                      strokeWidth: 1.5,
                      dashArray: [4, 4],
                    ),
                    FlDotData(
                      show: true,
                      getDotPainter: (spot, percent, barData, index) {
                        return FlDotCirclePainter(
                          radius: 5,
                          color: neonGreen,
                          strokeWidth: 2,
                          strokeColor: theme.colorScheme.surfaceContainerHigh,
                        );
                      },
                    ),
                  );
                }).toList();
              },
              touchTooltipData: LineTouchTooltipData(
                getTooltipColor: (_) =>
                    isDark ? const Color(0xFF1E293B) : Colors.white,
                tooltipPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                tooltipBorder: BorderSide(
                  color: theme.colorScheme.outlineVariant.withValues(alpha: 0.4),
                ),
                getTooltipItems: (touchedSpots) {
                  return touchedSpots.map((spot) {
                    if (is7D) {
                      final idx = spot.x.toInt();
                      if (idx < 0 || idx >= sevenDays.length) return null;
                      final date = sevenDays[idx];
                      return LineTooltipItem(
                        '${DateFormat('MMM d').format(date)}\n${_currencyFormatter.format(spot.y)}',
                        const TextStyle(
                          color: AppColors.neonGreen,
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                        ),
                      );
                    } else {
                      final day = spot.x.toInt();
                      if (day < 1 || day > currentDay) return null;
                      final date = DateTime(targetMonth.year, targetMonth.month, day);
                      return LineTooltipItem(
                        '${DateFormat('MMM d').format(date)}\n${_currencyFormatter.format(spot.y)}',
                        const TextStyle(
                          color: AppColors.neonGreen,
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                        ),
                      );
                    }
                  }).toList();
                },
              ),
            ),
          ),
        ),
      ),
    );
  }

  double _computeNiceMax(double rawMax) {
    if (rawMax <= 0) return 10;
    double interval = rawMax / 4;
    if (interval < 1) return 4;
    final int power = (math.log(interval) / math.ln10).floor();
    final double magnitude = math.pow(10, power).toDouble();
    final double normalized = interval / magnitude;
    double niceNormalized;
    if (normalized <= 1.0) {
      niceNormalized = 1.0;
    } else if (normalized <= 1.5) {
      niceNormalized = 1.5;
    } else if (normalized <= 2.0) {
      niceNormalized = 2.0;
    } else if (normalized <= 2.5) {
      niceNormalized = 2.5;
    } else if (normalized <= 5.0) {
      niceNormalized = 5.0;
    } else {
      niceNormalized = 10.0;
    }
    interval = niceNormalized * magnitude;
    return interval * 4;
  }
}
