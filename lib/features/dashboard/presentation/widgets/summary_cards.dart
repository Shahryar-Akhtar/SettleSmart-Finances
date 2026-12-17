import 'package:flutter/material.dart';
import 'package:homehq/core/theme/app_colors.dart';
import 'package:homehq/core/utils/currency_extension.dart';

class SummaryCards extends StatelessWidget {
  final double totalMonth;
  final double totalToday;
  final double dailyAvg;

  const SummaryCards({
    super.key,
    required this.totalMonth,
    required this.totalToday,
    required this.dailyAvg,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: _SummaryCard(
            title: 'This Month',
            amount: totalMonth,
            color: Theme.of(context).colorScheme.primary,
            icon: Icons.calendar_month_rounded,
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: _SummaryCard(
            title: 'Today',
            amount: totalToday,
            color: Theme.of(context).colorScheme.secondary,
            icon: Icons.today_rounded,
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: _SummaryCard(
            title: 'Daily Avg',
            amount: dailyAvg,
            color: Theme.of(context).colorScheme.tertiary,
            icon: Icons.trending_up_rounded,
          ),
        ),
      ],
    );
  }
}

class _SummaryCard extends StatelessWidget {
  final String title;
  final double amount;
  final Color color;
  final IconData icon;

  const _SummaryCard({
    required this.title,
    required this.amount,
    required this.color,
    required this.icon,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 8),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF161F28) : theme.colorScheme.surface,
        borderRadius: BorderRadius.circular(20),
        border: isDark
            ? Border.all(
                color: Colors.white.withValues(alpha: 0.08),
                width: 1,
              )
            : null,
        boxShadow: AppColors.shadowLevel1(theme.brightness),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            color.withValues(alpha: isDark ? 0.12 : 0.08),
            color.withValues(alpha: isDark ? 0.03 : 0.02),
          ],
        ),
      ),
      child: Column(
        children: [
          Container(
            width: 28,
            height: 28,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Icon(
              icon,
              size: 16,
              color: color,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            title,
            style: theme.textTheme.labelSmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 4),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: TweenAnimationBuilder<double>(
              tween: Tween<double>(begin: 0, end: amount),
              duration: const Duration(milliseconds: 800),
              curve: Curves.easeOutCubic,
              builder: (context, value, child) {
                final formatted = value >= 1000000
                    ? context.compactCurrencyFormatter.format(value)
                    : context.currencyFormatter.format(value);
                return Text(
                  formatted,
                  style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.bold,
                        color: color,
                      ),
                  textAlign: TextAlign.center,
                  maxLines: 1,
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}


