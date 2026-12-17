import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:homehq/core/utils/currency_extension.dart';
import 'package:homehq/features/dashboard/domain/entities/dashboard_summary.dart';
import 'package:intl/intl.dart';
import 'package:homehq/core/theme/app_colors.dart';
import 'dart:math' as math;

class SpendingChart extends StatefulWidget {
  final List<DailySpending> dailySpending;

  const SpendingChart({super.key, required this.dailySpending});

  @override
  State<SpendingChart> createState() => _SpendingChartState();
}

class _SpendingChartState extends State<SpendingChart> {
  int _selectedRange = 30; // Default to 30 days

  @override
  Widget build(BuildContext context) {
    if (widget.dailySpending.isEmpty) {
      return const SizedBox.shrink();
    }

    final currencySymbol = context.compactCurrencyFormatter.currencySymbol;

    // Sort and slice data based on filter
    var sortedData = List<DailySpending>.from(widget.dailySpending)..sort((a, b) => a.date.compareTo(b.date));
    
    // Filter to selected range (last N days)
    if (sortedData.length > _selectedRange) {
      sortedData = sortedData.sublist(sortedData.length - _selectedRange);
    }

    // Dynamic Max Calculation for clean Y-axis
    double rawMax = sortedData.isEmpty ? 0 : sortedData.map((e) => e.amount).reduce((a, b) => a > b ? a : b);
    double niceMax = 10;
    if (rawMax > 0) {
      double interval = rawMax / 4;
      if (interval < 1) interval = 1;
      else {
        int power = (math.log(interval) / math.ln10).floor();
        double magnitude = math.pow(10, power).toDouble();
        double normalized = interval / magnitude;
        double niceNormalized;
        if (normalized <= 1.0) niceNormalized = 1.0;
        else if (normalized <= 1.5) niceNormalized = 1.5;
        else if (normalized <= 2.0) niceNormalized = 2.0;
        else if (normalized <= 2.5) niceNormalized = 2.5;
        else if (normalized <= 5.0) niceNormalized = 5.0;
        else niceNormalized = 10.0;
        interval = niceNormalized * magnitude;
      }
      niceMax = interval * 4;
    }

    const neonGreen = AppColors.neonGreen;

    return Container(
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surfaceContainerHigh,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: Theme.of(context).colorScheme.outlineVariant.withValues(alpha: 0.2)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.1),
            blurRadius: 20,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      padding: const EdgeInsets.only(top: 24, bottom: 20, left: 16, right: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Sleek Header with Filter Chips
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'SPENDING TREND',
                style: Theme.of(context).textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w800,
                  letterSpacing: 1.2,
                  color: Theme.of(context).colorScheme.onSurface,
                ),
              ),
              // Segmented Filter
              Container(
                decoration: BoxDecoration(
                  color: Theme.of(context).colorScheme.surfaceContainerHighest,
                  borderRadius: BorderRadius.circular(12),
                ),
                padding: const EdgeInsets.all(4),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _buildFilterChip('7D', 7),
                    const SizedBox(width: 4),
                    _buildFilterChip('30D', 30),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 32),
          
          // Beautiful Curved Line Chart
          AspectRatio(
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
                        color: Theme.of(context).colorScheme.outlineVariant.withValues(alpha: 0.2),
                        strokeWidth: 1,
                        dashArray: [8, 4],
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
                        reservedSize: 28,
                        interval: 1,
                        getTitlesWidget: (value, meta) {
                          final index = value.toInt();
                          if (index < 0 || index >= sortedData.length) return const SizedBox.shrink();
                          
                          // Show 4 evenly spaced dates to ensure perfect symmetry and no crowding
                          final interval = (sortedData.length / 4).ceil();
                          if (index % interval != 0 && index != sortedData.length - 1) {
                            return const SizedBox.shrink();
                          }
                          
                          return SideTitleWidget(
                            meta: meta,
                            space: 8.0,
                            child: Text(
                              DateFormat('MMM d').format(sortedData[index].date),
                              style: TextStyle(
                                color: Theme.of(context).colorScheme.onSurfaceVariant, 
                                fontSize: 10, 
                                fontWeight: FontWeight.w600
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                    leftTitles: AxisTitles(
                      sideTitles: SideTitles(
                        showTitles: true,
                        reservedSize: 48,
                        interval: niceMax / 4 == 0 ? 1 : niceMax / 4,
                        getTitlesWidget: (value, meta) {
                          if (value == 0) return const SizedBox.shrink();
                          final text = context.compactCurrencyFormatter.format(value).replaceAll(currencySymbol, '').trim();
                            
                          return Padding(
                            padding: const EdgeInsets.only(right: 12.0),
                            child: Text(
                              text,
                              style: TextStyle(
                                color: Theme.of(context).colorScheme.onSurfaceVariant, 
                                fontSize: 10, 
                                fontWeight: FontWeight.bold
                              ),
                              textAlign: TextAlign.right,
                            ),
                          );
                        },
                      ),
                    ),
                  ),
                  borderData: FlBorderData(show: false),
                  minX: 0,
                  maxX: (sortedData.length - 1).toDouble(),
                  minY: 0,
                  maxY: niceMax,
                  lineBarsData: [
                    // Glow Effect Line
                    LineChartBarData(
                      spots: sortedData.asMap().entries.map((e) => FlSpot(e.key.toDouble(), e.value.amount)).toList(),
                      isCurved: true,
                      preventCurveOverShooting: true,
                      curveSmoothness: 0.35,
                      color: neonGreen.withValues(alpha: 0.3),
                      barWidth: 8,
                      isStrokeCapRound: true,
                      dotData: const FlDotData(show: false),
                      belowBarData: BarAreaData(show: false),
                    ),
                    // Main Line
                    LineChartBarData(
                      spots: sortedData.asMap().entries.map((e) => FlSpot(e.key.toDouble(), e.value.amount)).toList(),
                      isCurved: true,
                      preventCurveOverShooting: true,
                      curveSmoothness: 0.35,
                      color: neonGreen,
                      barWidth: 4,
                      isStrokeCapRound: true,
                      dotData: FlDotData(
                        show: true,
                        checkToShowDot: (spot, barData) => spot.y > 0, // Only show dots where money was actually spent!
                        getDotPainter: (spot, percent, barData, index) {
                          return FlDotCirclePainter(
                            radius: 5,
                            color: Theme.of(context).colorScheme.surfaceContainerHigh,
                            strokeWidth: 2,
                            strokeColor: neonGreen,
                          );
                        },
                      ),
                      belowBarData: BarAreaData(
                        show: true,
                        gradient: LinearGradient(
                          colors: [
                            neonGreen.withValues(alpha: 0.4),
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
                          FlLine(color: Theme.of(context).colorScheme.onSurfaceVariant.withValues(alpha: 0.3), strokeWidth: 2, dashArray: [4, 4]),
                          FlDotData(
                            show: true,
                            getDotPainter: (spot, percent, barData, index) {
                              return FlDotCirclePainter(radius: 6, color: neonGreen, strokeWidth: 0);
                            },
                          ),
                        );
                      }).toList();
                    },
                    touchTooltipData: LineTouchTooltipData(
                      getTooltipColor: (touchedSpot) => 
                        Theme.of(context).brightness == Brightness.dark 
                          ? const Color(0xFF2C3242).withValues(alpha: 0.98)
                          : const Color(0xFFFFFFFF).withValues(alpha: 0.98),
                      tooltipPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                      tooltipBorder: BorderSide(
                        color: Theme.of(context).colorScheme.outlineVariant.withValues(alpha: 0.5),
                        width: 1,
                      ),
                      getTooltipItems: (touchedSpots) {
                        return touchedSpots.map((LineBarSpot touchedSpot) {
                          final date = sortedData[touchedSpot.x.toInt()].date;
                          final valStr = context.compactCurrencyFormatter.format(touchedSpot.y);
                          
                          return LineTooltipItem(
                            '${DateFormat('MMM d').format(date)}\n',
                            TextStyle(
                              color: Theme.of(context).colorScheme.onSurfaceVariant,
                              fontSize: 12,
                              fontWeight: FontWeight.normal,
                            ),
                            children: [
                              TextSpan(
                                text: valStr,
                                style: TextStyle(
                                  color: Theme.of(context).colorScheme.onSurface,
                                  fontWeight: FontWeight.bold,
                                  fontSize: 16,
                                ),
                              ),
                            ],
                          );
                        }).toList();
                      },
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFilterChip(String label, int days) {
    final isSelected = _selectedRange == days;
    return GestureDetector(
      onTap: () => setState(() => _selectedRange = days),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: isSelected ? Theme.of(context).colorScheme.primary : Colors.transparent,
          borderRadius: BorderRadius.circular(8),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: isSelected ? Theme.of(context).colorScheme.onPrimary : Theme.of(context).colorScheme.onSurfaceVariant,
            fontWeight: FontWeight.bold,
            fontSize: 12,
          ),
        ),
      ),
    );
  }
}
