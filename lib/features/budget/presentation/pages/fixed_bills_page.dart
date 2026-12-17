import 'package:homehq/core/widgets/settlesmart_loader.dart';
import 'package:homehq/core/widgets/app_loading.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:intl/intl.dart';
import 'package:homehq/core/utils/currency_extension.dart';
import 'package:homehq/core/widgets/premium_primary_button.dart';
import 'package:homehq/features/budget/services/budget_service.dart';

class FixedBillsPage extends StatefulWidget {
  const FixedBillsPage({super.key});

  @override
  State<FixedBillsPage> createState() => _FixedBillsPageState();
}

class _FixedBillsPageState extends State<FixedBillsPage> {
  final BudgetService _budgetService = BudgetService();
  List<Map<String, dynamic>> _bills = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadBills();
  }

  void _loadBills() {
    setState(() {
      _bills = _budgetService.getFixedBills();
      _isLoading = false;
    });
  }

  Future<bool> _confirmDelete(String item) async {
    return await showDialog<bool>(
          context: context,
          builder: (context) => AlertDialog(
            title: Text('Delete $item?'),
            content: const Text(
              'Are you sure you want to delete this bill? It will no longer be subtracted from your disposable budget.',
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

  void _showAddOrEditBillDialog({Map<String, dynamic>? existingBill}) {
    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => _FixedBillDialog(
        existingBill: existingBill,
        currencySymbol: context.personalCurrencyFormatter.currencySymbol,
        onSave: (name, amount) async {
          final isEditing = existingBill != null;
          if (isEditing && existingBill["name"] != name) {
            await _budgetService.removeFixedBill(
              existingBill["name"] as String,
            );
          } else if (isEditing) {
            await _budgetService.removeFixedBill(name);
          }
          await _budgetService.addFixedBill(name, amount);
          if (mounted) {
            _loadBills();
          }
        },
      ),
    );
  }

  _BillVisualConfig _getBillVisualConfig(String name) {
    final lower = name.toLowerCase();
    if (lower.contains('netflix') ||
        lower.contains('spotify') ||
        lower.contains('disney') ||
        lower.contains('hulu') ||
        lower.contains('youtube') ||
        lower.contains('apple') ||
        lower.contains('prime') ||
        lower.contains('hbo') ||
        lower.contains('music')) {
      return _BillVisualConfig(
        icon: Icons.movie_filter_rounded,
        color: const Color(0xFFE11D48), // Rose red
        categoryLabel: 'Entertainment & Media',
      );
    }
    if (lower.contains('gym') ||
        lower.contains('fitness') ||
        lower.contains('workout') ||
        lower.contains('crossfit') ||
        lower.contains('yoga')) {
      return _BillVisualConfig(
        icon: Icons.fitness_center_rounded,
        color: const Color(0xFF06B6D4), // Cyan
        categoryLabel: 'Health & Fitness',
      );
    }
    if (lower.contains('rent') ||
        lower.contains('mortgage') ||
        lower.contains('lease') ||
        lower.contains('apartment') ||
        lower.contains('housing')) {
      return _BillVisualConfig(
        icon: Icons.home_work_rounded,
        color: const Color(0xFFF59E0B), // Amber
        categoryLabel: 'Housing & Rent',
      );
    }
    if (lower.contains('wifi') ||
        lower.contains('internet') ||
        lower.contains('broadband') ||
        lower.contains('phone') ||
        lower.contains('mobile') ||
        lower.contains('sim')) {
      return _BillVisualConfig(
        icon: Icons.wifi_rounded,
        color: const Color(0xFF3B82F6), // Blue
        categoryLabel: 'Internet & Mobile',
      );
    }
    if (lower.contains('electricity') ||
        lower.contains('power') ||
        lower.contains('water') ||
        lower.contains('gas') ||
        lower.contains('electric') ||
        lower.contains('utility')) {
      return _BillVisualConfig(
        icon: Icons.bolt_rounded,
        color: const Color(0xFFEAB308), // Yellow
        categoryLabel: 'Utilities',
      );
    }
    return _BillVisualConfig(
      icon: Icons.receipt_long_rounded,
      color: const Color(0xFF10B981), // Emerald
      categoryLabel: 'Recurring Bill',
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final formatter = context.personalCurrencyFormatter;

    final double total = _bills.fold(
      0.0,
      (sum, bill) => sum + (bill['amount'] as num).toDouble(),
    );

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Fixed Bills',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        elevation: 0,
      ),
      floatingActionButton: _bills.isEmpty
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
                heroTag: 'fab_fixed_bills',
                backgroundColor: Colors.transparent,
                elevation: 0,
                focusElevation: 0,
                hoverElevation: 0,
                highlightElevation: 0,
                foregroundColor: Colors.white,
                onPressed: () => _showAddOrEditBillDialog(),
                icon: const Icon(Icons.add_rounded, color: Colors.white),
                label: const Text(
                  'Add Bill',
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
          : _bills.isEmpty
          ? _buildEmptyState(theme)
          : CustomScrollView(
              physics: const AlwaysScrollableScrollPhysics(
                parent: BouncingScrollPhysics(),
              ),
              slivers: [
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
                    child: _buildHeroCard(theme, isDark, formatter, total),
                  ),
                ),
                SliverPadding(
                  padding: const EdgeInsets.symmetric(horizontal: 16)
                      .copyWith(bottom: 100),
                  sliver: SliverList(
                    delegate: SliverChildBuilderDelegate((context, index) {
                      final bill = _bills[index];
                      final name = bill['name'] as String;
                      final amount = (bill['amount'] as num).toDouble();
                      final visual = _getBillVisualConfig(name);

                      return _buildBillCard(
                        theme: theme,
                        isDark: isDark,
                        formatter: formatter,
                        name: name,
                        amount: amount,
                        visual: visual,
                        bill: bill,
                        index: index,
                      );
                    }, childCount: _bills.length),
                  ),
                ),
              ],
            ),
    );
  }

  Widget _buildHeroCard(
    ThemeData theme,
    bool isDark,
    NumberFormat formatter,
    double total,
  ) {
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
            blurRadius: 20,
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
                  Icons.calendar_month_rounded,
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
                      decoration: const BoxDecoration(
                        color: Color(0xFF10B981),
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      '${_bills.length} ${_bills.length == 1 ? 'BILL' : 'BILLS'} ACTIVE',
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
            'MONTHLY FIXED COMMITMENTS',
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
            formatter.format(total),
            style: TextStyle(
              fontSize: 34,
              fontWeight: FontWeight.w900,
              letterSpacing: -0.8,
              color: isDark ? Colors.white : const Color(0xFF0F2419),
            ),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Icon(
                Icons.info_outline_rounded,
                size: 14,
                color: isDark
                    ? Colors.white.withValues(alpha: 0.6)
                    : Colors.black.withValues(alpha: 0.6),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  'Auto-deducted from your monthly disposable budget',
                  style: TextStyle(
                    fontSize: 12,
                    color: isDark
                        ? Colors.white.withValues(alpha: 0.7)
                        : Colors.black.withValues(alpha: 0.65),
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    ).animate().fadeIn(duration: 350.ms).slideY(begin: 0.08);
  }

  Widget _buildBillCard({
    required ThemeData theme,
    required bool isDark,
    required NumberFormat formatter,
    required String name,
    required double amount,
    required _BillVisualConfig visual,
    required Map<String, dynamic> bill,
    required int index,
  }) {
    return Container(
          margin: const EdgeInsets.only(bottom: 12),
          decoration: BoxDecoration(
            color: isDark ? const Color(0xFF161F28) : Colors.white,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: isDark
                  ? visual.color.withValues(alpha: 0.18)
                  : theme.colorScheme.outlineVariant.withValues(alpha: 0.5),
              width: 1.1,
            ),
            boxShadow: [
              BoxShadow(
                color: isDark
                    ? Colors.black.withValues(alpha: 0.3)
                    : Colors.black.withValues(alpha: 0.03),
                blurRadius: 10,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              borderRadius: BorderRadius.circular(20),
              onTap: () => _showAddOrEditBillDialog(existingBill: bill),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 14,
                ),
                child: Row(
                  children: [
                    Container(
                      width: 48,
                      height: 48,
                      decoration: BoxDecoration(
                        color: visual.color.withValues(
                          alpha: isDark ? 0.16 : 0.12,
                        ),
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                          color: visual.color.withValues(alpha: 0.3),
                          width: 1,
                        ),
                      ),
                      child: Icon(visual.icon, color: visual.color, size: 24),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            name,
                            style: const TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 16,
                              letterSpacing: -0.2,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            visual.categoryLabel,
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
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(
                          formatter.format(amount),
                          style: TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 17,
                            letterSpacing: -0.3,
                            color: isDark ? Colors.white : Colors.black87,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'per month',
                          style: TextStyle(
                            color: theme.colorScheme.onSurfaceVariant
                                .withValues(alpha: 0.6),
                            fontSize: 11,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(width: 8),
                    IconButton(
                      tooltip: 'Delete Bill',
                      icon: Icon(
                        Icons.delete_outline_rounded,
                        size: 20,
                        color: theme.colorScheme.error.withValues(alpha: 0.7),
                      ),
                      onPressed: () async {
                        await HapticFeedback.lightImpact();
                        final confirm = await _confirmDelete(name);
                        if (!confirm) return;
                        await _budgetService.removeFixedBill(name);
                        _loadBills();
                      },
                    ),
                  ],
                ),
              ),
            ),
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
                            ? const Color(0xFF10B981)
                            : theme.colorScheme.primary)
                        .withValues(alpha: 0.1),
                shape: BoxShape.circle,
                border: Border.all(
                  color:
                      (isDark
                              ? const Color(0xFF10B981)
                              : theme.colorScheme.primary)
                          .withValues(alpha: 0.2),
                  width: 2,
                ),
              ),
              child: Icon(
                Icons.calendar_month_rounded,
                size: 64,
                color: isDark
                    ? const Color(0xFF10B981)
                    : theme.colorScheme.primary,
              ),
            ),
            const SizedBox(height: 28),
            Text(
              'No Fixed Bills Added',
              style: theme.textTheme.headlineSmall?.copyWith(
                fontWeight: FontWeight.bold,
                letterSpacing: -0.4,
              ),
            ),
            const SizedBox(height: 10),
            Text(
              'Add recurring commitments like Rent, Netflix, or Gym to automate your monthly budget deductions.',
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
                height: 1.4,
              ),
            ),
            const SizedBox(height: 24),
            PremiumPrimaryButton(
              onPressed: () => _showAddOrEditBillDialog(),
              icon: Icons.add_rounded,
              label: 'Add Your First Bill',
            ),
          ],
        ),
      ),
    ).animate().fadeIn(duration: 300.ms);
  }
}

class _BillVisualConfig {
  final IconData icon;
  final Color color;
  final String categoryLabel;

  _BillVisualConfig({
    required this.icon,
    required this.color,
    required this.categoryLabel,
  });
}

class _FixedBillDialog extends StatefulWidget {
  final Map<String, dynamic>? existingBill;
  final String currencySymbol;
  final Future<void> Function(String name, double amount) onSave;

  const _FixedBillDialog({
    this.existingBill,
    required this.currencySymbol,
    required this.onSave,
  });

  @override
  State<_FixedBillDialog> createState() => _FixedBillDialogState();
}

class _FixedBillDialogState extends State<_FixedBillDialog> {
  late final TextEditingController _nameController;
  late final TextEditingController _amountController;
  bool _isSaving = false;

  static const List<Map<String, dynamic>> _suggestions = [
    {
      'name': 'Netflix',
      'icon': Icons.movie_filter_rounded,
      'color': Color(0xFFEF4444),
    },
    {
      'name': 'Rent',
      'icon': Icons.home_work_rounded,
      'color': Color(0xFFF59E0B),
    },
    {
      'name': 'Gym',
      'icon': Icons.fitness_center_rounded,
      'color': Color(0xFF06B6D4),
    },
    {
      'name': 'Internet',
      'icon': Icons.wifi_rounded,
      'color': Color(0xFF3B82F6),
    },
    {
      'name': 'Electricity',
      'icon': Icons.bolt_rounded,
      'color': Color(0xFFEAB308),
    },
    {
      'name': 'Spotify',
      'icon': Icons.music_note_rounded,
      'color': Color(0xFF10B981),
    },
  ];

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(
      text: (widget.existingBill?['name'] as String?) ?? '',
    );
    _amountController = TextEditingController(
      text: widget.existingBill != null
          ? (widget.existingBill!['amount'] as num).toStringAsFixed(0)
          : '',
    );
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
    final isEditing = widget.existingBill != null;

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
              isEditing ? Icons.tune_rounded : Icons.receipt_long_rounded,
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
                  isEditing ? 'Edit Fixed Bill' : 'Add Fixed Bill',
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 18,
                  ),
                ),
                Text(
                  'Recurring monthly commitment',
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
                'QUICK SUGGESTIONS',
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
            ],
            Text(
              'BILL NAME',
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
              enabled: !_isSaving,
              textCapitalization: TextCapitalization.words,
              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
              decoration: InputDecoration(
                prefixIcon: Icon(
                  Icons.label_outline_rounded,
                  color: isDark
                      ? const Color(0xFF10B981)
                      : const Color(0xFF1B4332),
                ),
                hintText: 'e.g. Netflix, Gym, Rent',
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
              autofocus: !isEditing,
              onChanged: (_) => setState(() {}),
            ),
            const SizedBox(height: 16),
            Text(
              'MONTHLY COMMITMENT AMOUNT',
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
              enabled: !_isSaving,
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
              padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 12),
            ),
            onPressed: _isSaving
                ? null
                : () async {
                    final name = _nameController.text.trim();
                    final amount = double.tryParse(_amountController.text.trim());
                    if (name.isNotEmpty && amount != null && amount > 0) {
                      setState(() => _isSaving = true);
                      await HapticFeedback.lightImpact();
                      await widget.onSave(name, amount);
                      if (context.mounted) {
                        Navigator.pop(context);
                      }
                    }
                  },
            child: _isSaving
                ? const CustomLoadingIndicator.button(size: 24)
                : Text(
                    isEditing ? 'Save Changes' : 'Add Bill',
                    style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.white),
                  ),
          ),
        ),
      ],
    );
  }
}
