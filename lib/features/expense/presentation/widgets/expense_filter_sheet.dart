import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:homehq/core/theme/app_colors.dart';

class ExpenseFilterSheet extends StatefulWidget {
  final DateTime? initialStartDate;
  final DateTime? initialEndDate;
  final String title;
  final void Function(DateTime? start, DateTime? end) onApply;

  const ExpenseFilterSheet({
    super.key,
    this.initialStartDate,
    this.initialEndDate,
    this.title = 'Filter by Date Range',
    required this.onApply,
  });

  @override
  State<ExpenseFilterSheet> createState() => _ExpenseFilterSheetState();
}

class _ExpenseFilterSheetState extends State<ExpenseFilterSheet> {
  DateTime? _startDate;
  DateTime? _endDate;
  String? _selectedPreset;

  @override
  void initState() {
    super.initState();
    _startDate = widget.initialStartDate;
    _endDate = widget.initialEndDate;
    _detectPreset();
  }

  void _detectPreset() {
    if (_startDate == null || _endDate == null) {
      _selectedPreset = null;
      return;
    }
    final s = DateTime(_startDate!.year, _startDate!.month, _startDate!.day);
    final e = DateTime(_endDate!.year, _endDate!.month, _endDate!.day);

    final diffDays = e.difference(s).inDays;

    if (diffDays == 6 || diffDays == 7) {
      _selectedPreset = 'week';
    } else if (diffDays >= 27 && diffDays <= 31 && s.day == 1) {
      _selectedPreset = 'month';
    } else if (diffDays >= 88 && diffDays <= 91) {
      _selectedPreset = '90days';
    } else {
      _selectedPreset = 'custom';
    }
  }

  void _setDatePreset(String preset, int daysBack) {
    HapticFeedback.selectionClick();
    final now = DateTime.now();
    setState(() {
      _selectedPreset = preset;
      if (preset == 'month') {
        _startDate = DateTime(now.year, now.month, 1);
        _endDate = DateTime(now.year, now.month + 1, 0, 23, 59, 59, 999);
      } else {
        _endDate = DateTime(now.year, now.month, now.day, 23, 59, 59, 999);
        _startDate = DateTime(now.year, now.month, now.day).subtract(Duration(days: daysBack));
      }
    });
  }

  Future<void> _pickCustomRange() async {
    HapticFeedback.selectionClick();
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2020),
      lastDate: DateTime.now().add(const Duration(days: 365)),
      initialDateRange: (_startDate != null && _endDate != null)
          ? DateTimeRange(start: _startDate!, end: _endDate!)
          : null,
      builder: (context, child) {
        return Theme(
          data: theme.copyWith(
            colorScheme: theme.colorScheme.copyWith(
              primary: isDark ? AppColors.neonGreen : const Color(0xFF047857),
              onPrimary: isDark ? Colors.black : Colors.white,
              surface: isDark ? const Color(0xFF161F28) : Colors.white,
              onSurface: isDark ? Colors.white : Colors.black87,
            ),
          ),
          child: child!,
        );
      },
    );

    if (picked != null) {
      setState(() {
        _selectedPreset = 'custom';
        _startDate = DateTime(picked.start.year, picked.start.month, picked.start.day);
        _endDate = DateTime(picked.end.year, picked.end.month, picked.end.day, 23, 59, 59, 999);
      });
    }
  }

  void _reset() {
    HapticFeedback.selectionClick();
    setState(() {
      _selectedPreset = null;
      _startDate = null;
      _endDate = null;
    });
  }

  Widget _buildPresetCard({
    required String presetKey,
    required String label,
    required IconData icon,
    required VoidCallback onTap,
    required bool isDark,
    required Color primaryColor,
  }) {
    final isSelected = _selectedPreset == presetKey;

    return InkWell(
      borderRadius: BorderRadius.circular(16),
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: isSelected
              ? primaryColor.withValues(alpha: isDark ? 0.22 : 0.12)
              : (isDark ? const Color(0xFF161F28) : const Color(0xFFF3F4F6)),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: isSelected
                ? primaryColor
                : (isDark ? Colors.white.withValues(alpha: 0.1) : Colors.black.withValues(alpha: 0.08)),
            width: isSelected ? 1.5 : 1.0,
          ),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              icon,
              size: 16,
              color: isSelected ? primaryColor : (isDark ? Colors.white70 : Colors.black87),
            ),
            const SizedBox(width: 8),
            Text(
              label,
              style: TextStyle(
                fontSize: 13,
                fontWeight: isSelected ? FontWeight.w700 : FontWeight.w600,
                color: isSelected ? (isDark ? Colors.white : primaryColor) : (isDark ? Colors.white : Colors.black87),
              ),
            ),
            if (isSelected) ...[
              const SizedBox(width: 6),
              Icon(
                Icons.check_circle_rounded,
                size: 14,
                color: primaryColor,
              ),
            ],
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final primaryAccent = isDark ? AppColors.neonGreen : const Color(0xFF047857);

    return Container(
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF161F28) : Colors.white,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
        border: Border.all(
          color: (isDark ? Colors.white : Colors.black).withValues(alpha: 0.1),
        ),
      ),
      padding: EdgeInsets.only(
        left: 20,
        right: 20,
        top: 12,
        bottom: MediaQuery.of(context).viewInsets.bottom + 24,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Drag handle
          Center(
            child: Container(
              width: 38,
              height: 4,
              decoration: BoxDecoration(
                color: (isDark ? Colors.white : Colors.black).withValues(alpha: 0.2),
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
          const SizedBox(height: 18),

          // Header
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: primaryAccent.withValues(alpha: isDark ? 0.2 : 0.12),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(
                  Icons.date_range_rounded,
                  size: 20,
                  color: primaryAccent,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      widget.title,
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Filter expenses by a specific timeframe',
                      style: TextStyle(
                        fontSize: 12,
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                icon: const Icon(Icons.close_rounded),
                onPressed: () => Navigator.pop(context),
              ),
            ],
          ),
          const SizedBox(height: 20),

          // Presets Grid
          Row(
            children: [
              Expanded(
                child: _buildPresetCard(
                  presetKey: 'week',
                  label: 'This Week',
                  icon: Icons.view_week_rounded,
                  onTap: () => _setDatePreset('week', 6),
                  isDark: isDark,
                  primaryColor: primaryAccent,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _buildPresetCard(
                  presetKey: 'month',
                  label: 'This Month',
                  icon: Icons.calendar_month_rounded,
                  onTap: () => _setDatePreset('month', 30),
                  isDark: isDark,
                  primaryColor: primaryAccent,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: _buildPresetCard(
                  presetKey: '90days',
                  label: 'Last 90 Days',
                  icon: Icons.history_rounded,
                  onTap: () => _setDatePreset('90days', 89),
                  isDark: isDark,
                  primaryColor: primaryAccent,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _buildPresetCard(
                  presetKey: 'custom',
                  label: 'Custom Range',
                  icon: Icons.edit_calendar_rounded,
                  onTap: _pickCustomRange,
                  isDark: isDark,
                  primaryColor: primaryAccent,
                ),
              ),
            ],
          ),

          // Date preview banner if selected
          if (_startDate != null && _endDate != null) ...[
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                color: primaryAccent.withValues(alpha: isDark ? 0.15 : 0.08),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: primaryAccent.withValues(alpha: 0.35),
                ),
              ),
              child: Row(
                children: [
                  Icon(Icons.event_available_rounded, size: 18, color: primaryAccent),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      '${DateFormat('MMM d, yyyy').format(_startDate!)}  →  ${DateFormat('MMM d, yyyy').format(_endDate!)}',
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 13,
                        color: isDark ? AppColors.neonGreen : const Color(0xFF047857),
                      ),
                    ),
                  ),
                  GestureDetector(
                    onTap: _reset,
                    child: Container(
                      padding: const EdgeInsets.all(4),
                      decoration: BoxDecoration(
                        color: primaryAccent.withValues(alpha: 0.2),
                        shape: BoxShape.circle,
                      ),
                      child: Icon(Icons.close_rounded, size: 12, color: primaryAccent),
                    ),
                  ),
                ],
              ),
            ),
          ],

          const SizedBox(height: 24),

          // Bottom Actions: Reset & Apply
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  style: OutlinedButton.styleFrom(
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    side: BorderSide(
                      color: isDark ? Colors.white.withValues(alpha: 0.15) : Colors.black.withValues(alpha: 0.12),
                    ),
                  ),
                  onPressed: _reset,
                  child: Text(
                    'Reset',
                    style: TextStyle(
                      fontWeight: FontWeight.w600,
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                flex: 2,
                child: FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor: isDark ? const Color(0xFF047857) : const Color(0xFF2E7D32),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                    padding: const EdgeInsets.symmetric(vertical: 14),
                  ),
                  onPressed: () {
                    HapticFeedback.mediumImpact();
                    widget.onApply(_startDate, _endDate);
                    Navigator.pop(context);
                  },
                  child: const Text(
                    'Apply Filter',
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
