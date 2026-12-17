import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:homehq/core/theme/app_colors.dart';
import 'package:homehq/core/utils/currency_extension.dart';

class CategoryChart extends StatefulWidget {
  final Map<String, double> spendingByCategory;
  final NumberFormat? customCurrencyFormatter;

  const CategoryChart({
    super.key,
    required this.spendingByCategory,
    this.customCurrencyFormatter,
  });

  @override
  State<CategoryChart> createState() => _CategoryChartState();
}

class _CategoryChartState extends State<CategoryChart> {
  int _touchedIndex = -1;

  NumberFormat get _formatter =>
      widget.customCurrencyFormatter ?? context.currencyFormatter;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    if (widget.spendingByCategory.isEmpty) {
      return SizedBox(
        height: 372,
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.pie_chart_outline_rounded,
                size: 44,
                color: theme.colorScheme.onSurfaceVariant.withValues(alpha: 0.35),
              ),
              const SizedBox(height: 12),
              Text(
                'No data for categories',
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant.withValues(alpha: 0.7),
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      );
    }

    final double total = widget.spendingByCategory.values.fold(0, (sum, item) => sum + item);

    final entries = widget.spendingByCategory.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));

    const double centerRadius = 60.0;
    const double standardSliceRadius = 20.0;
    const double touchedSliceRadius = 26.0;
    const double maxInnerWidth = 104.0;

    final isCategoryTouched = _touchedIndex >= 0 && _touchedIndex < entries.length;
    final touchedEntry = isCategoryTouched ? entries[_touchedIndex] : null;
    final touchedPercentage = (touchedEntry != null && total > 0)
        ? (touchedEntry.value / total) * 100
        : 0.0;

    return SizedBox(
      height: 372,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // 1. Donut Pie Chart Area (Fixed 195px)
          SizedBox(
            height: 195,
            child: Stack(
              alignment: Alignment.center,
              children: [
                PieChart(
                  PieChartData(
                    pieTouchData: PieTouchData(
                      touchCallback: (FlTouchEvent event, pieTouchResponse) {
                        setState(() {
                          if (!event.isInterestedForInteractions ||
                              pieTouchResponse == null ||
                              pieTouchResponse.touchedSection == null) {
                            _touchedIndex = -1;
                            return;
                          }
                          final newIndex =
                              pieTouchResponse.touchedSection!.touchedSectionIndex;
                          if (newIndex != _touchedIndex) {
                            HapticFeedback.selectionClick();
                          }
                          _touchedIndex = newIndex;
                        });
                      },
                    ),
                    sectionsSpace: 2.5,
                    centerSpaceRadius: centerRadius,
                    sections: entries.asMap().entries.map((item) {
                      final index = item.key;
                      final entry = item.value;
                      final isTouched = index == _touchedIndex;
                      final color = AppColors.getCategoryColor(entry.key);

                      return PieChartSectionData(
                        color: color,
                        value: entry.value,
                        title: '',
                        radius: isTouched ? touchedSliceRadius : standardSliceRadius,
                        badgeWidget: isTouched
                            ? Container(
                                width: 8,
                                height: 8,
                                decoration: const BoxDecoration(
                                  color: Colors.white,
                                  shape: BoxShape.circle,
                                ),
                              )
                            : null,
                        badgePositionPercentageOffset: 0.98,
                      );
                    }).toList(),
                  ),
                ),
                Center(
                  child: SizedBox(
                    width: maxInnerWidth,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(
                          isCategoryTouched ? (touchedEntry?.key ?? 'Total') : 'Total',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.colorScheme.onSurface.withValues(alpha: 0.65),
                            fontWeight: FontWeight.w600,
                            letterSpacing: 0.3,
                          ),
                        ),
                        const SizedBox(height: 2),
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.center,
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 2),
                            child: Text(
                              _formatter.format(
                                isCategoryTouched ? (touchedEntry?.value ?? total) : total,
                              ),
                              maxLines: 1,
                              style: theme.textTheme.titleLarge?.copyWith(
                                fontWeight: FontWeight.w900,
                                letterSpacing: -0.5,
                              ),
                            ),
                          ),
                        ),
                        if (isCategoryTouched && touchedEntry != null) ...[
                          const SizedBox(height: 1),
                          Text(
                            '${touchedPercentage.toStringAsFixed(1)}%',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: AppColors.getCategoryColor(touchedEntry.key),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 12),

          // 2. Structured Category Breakdown List (165px)
          Expanded(
            child: ListView.separated(
              padding: EdgeInsets.zero,
              physics: const BouncingScrollPhysics(),
              itemCount: entries.length,
              separatorBuilder: (_, __) => const SizedBox(height: 8),
              itemBuilder: (context, index) {
                final entry = entries[index];
                final isTouched = index == _touchedIndex;
                final color = AppColors.getCategoryColor(entry.key);
                final percentage = total > 0 ? (entry.value / total) * 100 : 0.0;
                final icon = AppColors.getCategoryIcon(entry.key);

                return Material(
                  color: Colors.transparent,
                  child: InkWell(
                    onTap: () {
                      HapticFeedback.selectionClick();
                      setState(() {
                        _touchedIndex = _touchedIndex == index ? -1 : index;
                      });
                    },
                    borderRadius: BorderRadius.circular(14),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 200),
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                      decoration: BoxDecoration(
                        color: isTouched
                            ? color.withValues(alpha: isDark ? 0.18 : 0.12)
                            : (isDark
                                ? theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.25)
                                : theme.colorScheme.surfaceContainerLow),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: isTouched
                              ? color.withValues(alpha: 0.6)
                              : theme.colorScheme.outlineVariant.withValues(alpha: 0.15),
                          width: isTouched ? 1.5 : 1,
                        ),
                      ),
                      child: Row(
                        children: [
                          Container(
                            width: 32,
                            height: 32,
                            decoration: BoxDecoration(
                              color: color.withValues(alpha: 0.18),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Icon(icon, size: 16, color: color),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Row(
                                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                  children: [
                                    Flexible(
                                      child: Text(
                                        entry.key,
                                        style: theme.textTheme.bodyMedium?.copyWith(
                                          fontWeight: isTouched ? FontWeight.w800 : FontWeight.w600,
                                          color: isTouched ? color : theme.colorScheme.onSurface,
                                          fontSize: 12.5,
                                        ),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                    Text(
                                      _formatter.format(entry.value),
                                      style: TextStyle(
                                        fontWeight: FontWeight.w800,
                                        fontSize: 12.5,
                                        color: isTouched ? color : theme.colorScheme.onSurface,
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 4),
                                Row(
                                  children: [
                                    Expanded(
                                      child: ClipRRect(
                                        borderRadius: BorderRadius.circular(3),
                                        child: LinearProgressIndicator(
                                          value: (percentage / 100).clamp(0.01, 1.0),
                                          minHeight: 4,
                                          backgroundColor: theme.colorScheme.outlineVariant.withValues(alpha: 0.2),
                                          valueColor: AlwaysStoppedAnimation<Color>(color),
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Text(
                                      '${percentage.toStringAsFixed(1)}%',
                                      style: TextStyle(
                                        fontSize: 10.5,
                                        fontWeight: FontWeight.w700,
                                        color: isTouched ? color : theme.colorScheme.onSurfaceVariant,
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
