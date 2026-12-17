import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';
import 'package:hive_ce/hive.dart';
import 'package:go_router/go_router.dart';
import 'package:homehq/core/services/receipt_scanner_service.dart';
import 'package:homehq/core/services/currency_exchange_service.dart';
import 'package:homehq/core/constants/currency_constants.dart';
import 'package:homehq/core/theme/app_colors.dart';
import 'package:homehq/core/widgets/currency_picker_bottom_sheet.dart';
import 'package:homehq/core/widgets/premium_primary_button.dart';
import 'package:homehq/features/household/presentation/bloc/household_bloc.dart';

/// Interactive receipt review / manual itemization screen showing line items.
class ReviewReceiptPage extends StatefulWidget {
  final ReceiptData receiptData;
  final String? initialHouseholdId;
  final bool isManual;
  final String defaultCategory;
  final String? existingExpenseId;

  const ReviewReceiptPage({
    super.key,
    required this.receiptData,
    this.initialHouseholdId,
    this.isManual = false,
    this.defaultCategory = 'Groceries',
    this.existingExpenseId,
  });

  @override
  State<ReviewReceiptPage> createState() => _ReviewReceiptPageState();
}

class _ReviewReceiptPageState extends State<ReviewReceiptPage> {
  late TextEditingController _merchantController;
  late DateTime _selectedDate;
  late List<ReceiptItem> _items;
  String _selectedHouseholdId = '';
  late String _receiptCurrency; // Currency in which the bill was paid (e.g. 'PKR', 'USD')
  late String _spaceCurrency;   // Currency of the target space (e.g. 'USD', 'PKR')

  final List<String> _availableCategories = const [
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
    _merchantController = TextEditingController(text: widget.receiptData.merchantName);
    _selectedDate = DateTime.tryParse(widget.receiptData.date) ?? DateTime.now();
    _items = List<ReceiptItem>.from(widget.receiptData.items);

    if (_items.isEmpty) {
      _items.add(ReceiptItem(
        name: '',
        amount: 0.0,
        category: widget.defaultCategory,
      ));
    } else if (widget.isManual && _items.length == 1 && _items.first.name.trim().isEmpty) {
      // Default price for initial itemization must be empty
      _items.first.amount = 0.0;
    }

    _selectedHouseholdId = widget.initialHouseholdId ?? '';
    _receiptCurrency = widget.receiptData.currency.isNotEmpty ? widget.receiptData.currency : 'PKR';
    _spaceCurrency = widget.isManual ? _receiptCurrency : _getInitialUserCurrency();
  }

  String _getInitialUserCurrency() {
    try {
      final box = Hive.box<dynamic>('settings_box');
      return box.get('currencyCode', defaultValue: 'PKR') as String;
    } catch (_) {
      return 'PKR';
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _resolveSpaceCurrency();
  }

  void _resolveSpaceCurrency() {
    try {
      final hState = context.read<HouseholdBloc>().state;
      if (hState is HouseholdsLoaded) {
        if (widget.isManual && widget.initialHouseholdId != null && widget.initialHouseholdId!.isNotEmpty) {
          _selectedHouseholdId = widget.initialHouseholdId!;
        } else if (_selectedHouseholdId.isEmpty) {
          _selectedHouseholdId = hState.activeHouseholdId ?? (hState.households.isNotEmpty ? hState.households.first.id : '');
        }
        final match = hState.households.where((h) => h.id == _selectedHouseholdId).firstOrNull;
        if (match != null) {
          if (match.isPersonal) {
            final box = Hive.box<dynamic>('settings_box');
            _spaceCurrency = box.get('currencyCode', defaultValue: 'PKR') as String;
          } else if (match.currency.isNotEmpty) {
            _spaceCurrency = match.currency;
          }
        }
      }
    } catch (_) {}
  }

  void _onSpaceChanged(String newHid) {
    setState(() {
      _selectedHouseholdId = newHid;
      _resolveSpaceCurrency();
    });
  }

  Future<void> _pickReceiptCurrency() async {
    final picked = await CurrencyPickerBottomSheet.show(context, _receiptCurrency);
    if (picked != null && picked != _receiptCurrency) {
      setState(() {
        _receiptCurrency = picked;
      });
    }
  }

  @override
  void dispose() {
    _merchantController.dispose();
    super.dispose();
  }

  double get _itemsTotal => _items.fold(0.0, (sum, i) => sum + (i.amount * i.quantity));

  double _convert(double amount) {
    if (_receiptCurrency == _spaceCurrency) return amount;
    return CurrencyExchangeService.convert(amount, _receiptCurrency, _spaceCurrency);
  }

  String get _receiptSymbol => getCurrencySymbol(_receiptCurrency);
  String get _spaceSymbol => getCurrencySymbol(_spaceCurrency);

  void _showImageZoom(Uint8List bytes) {
    HapticFeedback.lightImpact();
    showDialog<void>(
      context: context,
      builder: (ctx) => Dialog(
        backgroundColor: Colors.black.withValues(alpha: 0.9),
        insetPadding: const EdgeInsets.all(12),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        child: Stack(
          alignment: Alignment.topRight,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(20),
              child: InteractiveViewer(
                minScale: 0.8,
                maxScale: 4.0,
                child: Image.memory(bytes, fit: BoxFit.contain),
              ),
            ),
            Positioned(
              top: 10,
              right: 10,
              child: IconButton(
                icon: const Icon(Icons.close, color: Colors.white, size: 28),
                onPressed: () => Navigator.of(ctx).pop(),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _showCategoryPicker(int index) {
    HapticFeedback.selectionClick();
    final isDark = Theme.of(context).brightness == Brightness.dark;

    showModalBottomSheet<void>(
      context: context,
      backgroundColor: isDark ? const Color(0xFF161F28) : Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 18),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 38,
                    height: 4,
                    decoration: BoxDecoration(
                      color: Colors.grey.withValues(alpha: 0.35),
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: 18),
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(6),
                      decoration: BoxDecoration(
                        color: const Color(0xFF10B981).withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: const Icon(Icons.category_rounded, size: 18, color: Color(0xFF10B981)),
                    ),
                    const SizedBox(width: 10),
                    const Text(
                      'Choose Category',
                      style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  children: _availableCategories.map((cat) {
                    final isSelected = _items[index].category.toLowerCase() == cat.toLowerCase();
                    final catColor = AppColors.getCategoryColor(cat);
                    final catIcon = AppColors.getCategoryIcon(cat);

                    return InkWell(
                      borderRadius: BorderRadius.circular(12),
                      onTap: () {
                        setState(() {
                          _items[index].category = cat;
                        });
                        Navigator.of(ctx).pop();
                      },
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 150),
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                        decoration: BoxDecoration(
                          color: isSelected
                              ? catColor.withValues(alpha: isDark ? 0.25 : 0.15)
                              : (isDark ? const Color(0xFF1E293B) : const Color(0xFFF3F4F6)),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: isSelected ? catColor : (isDark ? Colors.white10 : Colors.black12),
                            width: isSelected ? 1.6 : 1.0,
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(catIcon, size: 15, color: isSelected ? catColor : (isDark ? Colors.white70 : Colors.black54)),
                            const SizedBox(width: 6),
                            Text(
                              cat,
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: isSelected ? FontWeight.bold : FontWeight.w600,
                                color: isSelected ? catColor : (isDark ? Colors.white : Colors.black87),
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  }).toList(),
                ),
                const SizedBox(height: 16),
              ],
            ),
          ),
        );
      },
    );
  }

  void _addNewItem() {
    HapticFeedback.lightImpact();
    setState(() {
      _items.add(ReceiptItem(
        name: 'Item ${_items.length + 1}',
        amount: 0.0,
        category: widget.defaultCategory,
      ));
    });
  }

  void _addTaxItem(double remainingDiff) {
    HapticFeedback.lightImpact();
    setState(() {
      _items.add(ReceiptItem(
        name: 'Tax / Surcharge',
        amount: remainingDiff,
        category: 'Tax',
      ));
    });
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Added Tax / Surcharge of $_receiptSymbol${remainingDiff.toStringAsFixed(2)}'),
        backgroundColor: const Color(0xFF10B981),
        duration: const Duration(seconds: 2),
      ),
    );
  }

  void _deleteItem(int index) {
    HapticFeedback.lightImpact();
    final removed = _items.removeAt(index);
    setState(() {});

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Removed "${removed.name}"'),
        action: SnackBarAction(
          label: 'Undo',
          textColor: const Color(0xFF10B981),
          onPressed: () {
            setState(() {
              _items.insert(index, removed);
            });
          },
        ),
        duration: const Duration(seconds: 3),
      ),
    );
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate,
      firstDate: DateTime(2020),
      lastDate: DateTime.now().add(const Duration(days: 365)),
    );
    if (picked != null) {
      setState(() => _selectedDate = picked);
    }
  }

  /// Validates line items and checks against expected total bill before saving.
  Future<void> _handleSavePressed() async {
    // 1. Validate list not empty
    if (_items.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please add at least 1 item.')),
      );
      return;
    }

    // 2. Validate every item has valid amount and name
    for (int i = 0; i < _items.length; i++) {
      if (_items[i].amount <= 0) {
        final label = _items[i].name.trim().isNotEmpty ? _items[i].name.trim() : 'Item ${i + 1}';
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Please enter a valid price for "$label".'),
            backgroundColor: Colors.red.shade700,
          ),
        );
        return;
      }
      if (_items[i].name.trim().isEmpty) {
        _items[i].name = 'Item ${i + 1}';
      }
    }

    final expectedTotal = widget.receiptData.totalAmount;
    final itemsSum = _itemsTotal;

    // 3. If there is an expected receipt total, check for discrepancies
    if (expectedTotal > 0) {
      final diff = expectedTotal - itemsSum;

      // Case A: Items total exceeds the expected bill total
      if (diff < -0.05) {
        final overAmount = (-diff).toStringAsFixed(2);
        final bool? autoAdjust = await showDialog<bool>(
          context: context,
          builder: (dialogCtx) => AlertDialog(
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
            title: const Row(
              children: [
                Icon(Icons.tune_rounded, color: Color(0xFF10B981), size: 24),
                SizedBox(width: 10),
                Expanded(child: Text('Adjust Items Total?', style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold))),
              ],
            ),
            content: Text(
              'Items total ($_receiptSymbol${itemsSum.toStringAsFixed(2)}) exceeds bill total ($_receiptSymbol${expectedTotal.toStringAsFixed(2)}) by $_receiptSymbol$overAmount.\n\nWould you like to auto-adjust item amounts to match the receipt bill total?',
              style: const TextStyle(height: 1.4, fontSize: 14),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogCtx, false),
                child: const Text('Edit Manually'),
              ),
              FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: const Color(0xFF10B981),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
                onPressed: () => Navigator.pop(dialogCtx, true),
                child: const Text('Auto-Adjust'),
              ),
            ],
          ),
        );

        if (autoAdjust == true && mounted) {
          final ratio = expectedTotal / itemsSum;
          setState(() {
            for (final item in _items) {
              item.amount = double.parse((item.amount * ratio).toStringAsFixed(2));
            }
          });
          _confirmAndReturn();
          return;
        } else {
          return;
        }
      }

      // Case B: Items total is less than expected bill total (e.g. 900 vs 1000)
      if (diff > 0.05) {
        final formattedDiff = '$_receiptSymbol${diff.toStringAsFixed(2)}';
        final formattedTotal = '$_receiptSymbol${expectedTotal.toStringAsFixed(2)}';
        final formattedItems = '$_receiptSymbol${itemsSum.toStringAsFixed(2)}';

        // Prompt the user: Was this remaining difference tax or a typo?
        final bool? addAsTax = await showDialog<bool>(
          context: context,
          builder: (dialogCtx) {
            final theme = Theme.of(dialogCtx);
            final isDark = theme.brightness == Brightness.dark;

            return Dialog(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(22),
                side: BorderSide(
                  color: isDark ? Colors.white.withValues(alpha: 0.1) : Colors.black.withValues(alpha: 0.08),
                  width: 1.2,
                ),
              ),
              backgroundColor: isDark ? const Color(0xFF161F28) : Colors.white,
              insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: Colors.amber.withValues(alpha: 0.15),
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(Icons.help_outline_rounded, color: Colors.amber, size: 22),
                        ),
                        const SizedBox(width: 10),
                        const Expanded(
                          child: Text(
                            'Unallocated Amount',
                            style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    Text(
                      'Your items total $formattedItems, but the actual bill was $formattedTotal.',
                      style: TextStyle(
                        fontSize: 13.5,
                        color: theme.colorScheme.onSurfaceVariant,
                        height: 1.4,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                      decoration: BoxDecoration(
                        color: Colors.amber.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: Colors.amber.withValues(alpha: 0.35)),
                      ),
                      child: LayoutBuilder(
                        builder: (context, constraints) {
                          return Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Flexible(
                                child: Text(
                                  'Remaining Difference:',
                                  style: TextStyle(
                                    fontWeight: FontWeight.w700,
                                    fontSize: 13,
                                    color: isDark ? Colors.white70 : Colors.black87,
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              const SizedBox(width: 8),
                              ConstrainedBox(
                                constraints: BoxConstraints(
                                  maxWidth: constraints.maxWidth * 0.55,
                                ),
                                child: FittedBox(
                                  fit: BoxFit.scaleDown,
                                  alignment: Alignment.centerRight,
                                  child: Text(
                                    formattedDiff,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w900,
                                      fontSize: 15,
                                      color: Colors.amber,
                                    ),
                                    maxLines: 1,
                                  ),
                                ),
                              ),
                            ],
                          );
                        },
                      ),
                    ),
                    const SizedBox(height: 14),
                    const Text(
                      'Was the remaining amount Tax, Tip, or Service Charges?',
                      style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                    ),
                    const SizedBox(height: 20),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton(
                            style: OutlinedButton.styleFrom(
                              side: BorderSide(
                                color: isDark ? Colors.white24 : Colors.black12,
                                width: 1.2,
                              ),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                              padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
                            ),
                            onPressed: () => Navigator.of(dialogCtx).pop(false),
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(
                                'No, It\'s a Typo',
                                style: TextStyle(
                                  color: theme.colorScheme.onSurfaceVariant,
                                  fontWeight: FontWeight.bold,
                                  fontSize: 13,
                                ),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: FilledButton(
                            style: FilledButton.styleFrom(
                              backgroundColor: const Color(0xFF10B981),
                              foregroundColor: Colors.white,
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                              padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
                            ),
                            onPressed: () => Navigator.of(dialogCtx).pop(true),
                            child: const FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(
                                'Yes, Add as Tax',
                                style: TextStyle(
                                  fontWeight: FontWeight.w800,
                                  fontSize: 13,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            );
          },
        );

        if (addAsTax == true) {
          // Add remaining amount as Tax and proceed to confirm
          setState(() {
            _items.add(ReceiptItem(
              name: 'Tax / Surcharge',
              amount: diff,
              category: 'Tax',
            ));
          });
          _confirmAndReturn();
          return;
        } else {
          // User indicated it was a typo: show helpful error and let user edit
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(
                  'Items total ($formattedItems) does not match total bill ($formattedTotal). Please adjust your item amounts.',
                ),
                backgroundColor: Colors.orange.shade800,
                duration: const Duration(seconds: 4),
              ),
            );
          }
          return;
        }
      }
    }

    // All checks satisfied! Confirm and return to Add Expense page
    _confirmAndReturn();
  }

  void _confirmAndReturn() {
    final merchant = _merchantController.text.trim().isEmpty
        ? (widget.receiptData.merchantName.isNotEmpty ? widget.receiptData.merchantName : 'Store Purchase')
        : _merchantController.text.trim();

    final updatedReceipt = ReceiptData(
      merchantName: merchant,
      date: _selectedDate.toIso8601String(),
      totalAmount: _itemsTotal > 0 ? _itemsTotal : widget.receiptData.totalAmount,
      currency: _receiptCurrency,
      items: _items,
    );

    if (Navigator.of(context).canPop()) {
      Navigator.of(context).pop(updatedReceipt);
    } else {
      context.pushReplacement(
        '/expenses/add',
        extra: {
          'title': updatedReceipt.merchantName,
          'amount': updatedReceipt.totalAmount,
          'receiptData': updatedReceipt,
        },
      );
    }
  }

  // Borderless clean input decoration for premium look without theme outline bleed-through
  static const InputDecoration _cleanInputDecoration = InputDecoration(
    isDense: true,
    border: InputBorder.none,
    enabledBorder: InputBorder.none,
    focusedBorder: InputBorder.none,
    errorBorder: InputBorder.none,
    disabledBorder: InputBorder.none,
    filled: false,
    contentPadding: EdgeInsets.zero,
  );

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final isManual = widget.isManual || (widget.receiptData.imageBytes == null && widget.receiptData.items.any((i) => i.name.isEmpty));
    final expectedTotal = widget.receiptData.totalAmount;
    final itemsSum = _itemsTotal;
    final diff = (expectedTotal - itemsSum).abs();
    final isMatch = expectedTotal <= 0 || diff < 0.05;
    final isConverted = _receiptCurrency != _spaceCurrency;
    final convertedItemsTotal = _convert(itemsSum);

    return Scaffold(
      backgroundColor: isDark ? const Color(0xFF0A0F12) : const Color(0xFFF8F9FA),
      appBar: AppBar(
        title: Text(
          isManual ? 'Itemize Expense' : 'Review Receipt',
          style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 18),
        ),
        centerTitle: true,
        elevation: 0,
        backgroundColor: Colors.transparent,
      ),
      body: SingleChildScrollView(
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        padding: EdgeInsets.fromLTRB(16, 8, 16, MediaQuery.paddingOf(context).bottom + 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
          // 1. Sleek Dual Space & Currency Bar
          BlocBuilder<HouseholdBloc, HouseholdState>(
            builder: (context, hState) {
              if (hState is HouseholdsLoaded && hState.households.isNotEmpty) {
                final currentSelected = hState.households.any((h) => h.id == _selectedHouseholdId)
                    ? _selectedHouseholdId
                    : (hState.activeHouseholdId ?? hState.households.first.id);

                final activeH = hState.households.firstWhere((h) => h.id == currentSelected, orElse: () => hState.households.first);
                final isConverted = _receiptCurrency != _spaceCurrency;

                return Container(
                  margin: const EdgeInsets.only(bottom: 14),
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: isDark ? const Color(0xFF161F28) : Colors.white,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(
                      color: isDark ? Colors.white.withValues(alpha: 0.08) : Colors.black.withValues(alpha: 0.06),
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: isDark ? 0.25 : 0.03),
                        blurRadius: 10,
                        offset: const Offset(0, 2),
                      ),
                    ],
                  ),
                  child: Column(
                    children: [
                      Row(
                        children: [
                          if (widget.isManual)
                            // Target Space Pill (Locked, inherited from Add Expense)
                            Expanded(
                              child: Container(
                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                                decoration: BoxDecoration(
                                  color: isDark ? const Color(0xFF1E293B) : const Color(0xFFF3F4F6),
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(
                                      activeH.isPersonal ? Icons.person_rounded : Icons.home_rounded,
                                      size: 14,
                                      color: const Color(0xFF10B981),
                                    ),
                                    const SizedBox(width: 6),
                                    Flexible(
                                      child: Text(
                                        activeH.name,
                                        style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            )
                          else
                            // Target Space Selector Pill (Scanned receipt mode)
                            Expanded(
                              child: Container(
                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                                decoration: BoxDecoration(
                                  color: isDark ? const Color(0xFF1E293B) : const Color(0xFFF3F4F6),
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: DropdownButtonHideUnderline(
                                  child: DropdownButton<String>(
                                    value: currentSelected,
                                    isDense: true,
                                    isExpanded: true,
                                    icon: const Icon(Icons.keyboard_arrow_down_rounded, size: 18, color: Color(0xFF10B981)),
                                    items: hState.households.map((h) {
                                      return DropdownMenuItem<String>(
                                        value: h.id,
                                        child: Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            Icon(
                                              h.isPersonal ? Icons.lock_outline_rounded : Icons.home_work_outlined,
                                              size: 14,
                                              color: const Color(0xFF10B981),
                                            ),
                                            const SizedBox(width: 6),
                                            Flexible(
                                              child: Text(
                                                h.name,
                                                style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
                                                overflow: TextOverflow.ellipsis,
                                              ),
                                            ),
                                          ],
                                        ),
                                      );
                                    }).toList(),
                                    onChanged: (val) {
                                      if (val != null) _onSpaceChanged(val);
                                    },
                                  ),
                                ),
                              ),
                            ),
                          const SizedBox(width: 10),
                          // Bill Paid In Currency Selector Pill
                          InkWell(
                            onTap: _pickReceiptCurrency,
                            borderRadius: BorderRadius.circular(12),
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                              decoration: BoxDecoration(
                                color: const Color(0xFF10B981).withValues(alpha: 0.12),
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(color: const Color(0xFF10B981).withValues(alpha: 0.35)),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Icon(Icons.payments_rounded, size: 14, color: Color(0xFF10B981)),
                                  const SizedBox(width: 6),
                                  Text(
                                    'Paid in $_receiptCurrency',
                                    style: const TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w800,
                                      color: Color(0xFF10B981),
                                    ),
                                  ),
                                  const SizedBox(width: 4),
                                  const Icon(Icons.arrow_drop_down_rounded, size: 16, color: Color(0xFF10B981)),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                      if (isConverted) ...[
                        const SizedBox(height: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                          decoration: BoxDecoration(
                            color: theme.colorScheme.primary.withValues(alpha: 0.08),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Row(
                            children: [
                              Icon(Icons.currency_exchange_rounded, size: 13, color: theme.colorScheme.primary),
                              const SizedBox(width: 6),
                              Expanded(
                                child: Text(
                                  'Bill in $_receiptCurrency will be auto-converted to $_spaceCurrency (${activeH.name} currency)',
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w600,
                                    color: theme.colorScheme.primary,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ],
                  ),
                );
              }
              return const SizedBox.shrink();
            },
          ),

          // 2. Premium Hero Expense Info Card (Store/Merchant Name & Date)
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: isDark ? const Color(0xFF161F28) : Colors.white,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                color: isDark ? Colors.white.withValues(alpha: 0.08) : Colors.black.withValues(alpha: 0.06),
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: isDark ? 0.25 : 0.03),
                  blurRadius: 10,
                  offset: const Offset(0, 3),
                ),
              ],
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                // Scanned Receipt Thumbnail with Tap-to-Zoom OR Stylized Avatar
                if (widget.receiptData.imageBytes != null)
                  GestureDetector(
                    onTap: () => _showImageZoom(widget.receiptData.imageBytes!),
                    child: Container(
                      width: 56,
                      height: 68,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: const Color(0xFF10B981).withValues(alpha: 0.4), width: 1.5),
                      ),
                      child: Stack(
                        alignment: Alignment.center,
                        children: [
                          ClipRRect(
                            borderRadius: BorderRadius.circular(10),
                            child: Image.memory(
                              widget.receiptData.imageBytes!,
                              width: 56,
                              height: 68,
                              fit: BoxFit.cover,
                            ),
                          ),
                          Container(
                            color: Colors.black.withValues(alpha: 0.25),
                            child: const Center(
                              child: Icon(Icons.zoom_in_rounded, color: Colors.white, size: 22),
                            ),
                          ),
                        ],
                      ),
                    ),
                  )
                else
                  Container(
                    width: 50,
                    height: 50,
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: [
                          const Color(0xFF10B981).withValues(alpha: 0.2),
                          const Color(0xFF059669).withValues(alpha: 0.1),
                        ],
                      ),
                      borderRadius: BorderRadius.circular(15),
                      border: Border.all(color: const Color(0xFF10B981).withValues(alpha: 0.25)),
                    ),
                    child: const Icon(Icons.storefront_rounded, color: Color(0xFF10B981), size: 24),
                  ),
                const SizedBox(width: 14),
                // Merchant/Title & Date
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        isManual ? 'EXPENSE TITLE' : 'MERCHANT / STORE',
                        style: TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.7,
                          color: theme.colorScheme.onSurfaceVariant.withValues(alpha: 0.75),
                        ),
                      ),
                      const SizedBox(height: 4),
                      TextField(
                        controller: _merchantController,
                        style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 17),
                        decoration: _cleanInputDecoration.copyWith(
                          hintText: 'Where did you spend?',
                          hintStyle: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w500,
                            color: theme.colorScheme.onSurfaceVariant.withValues(alpha: 0.45),
                          ),
                        ),
                      ),
                      const SizedBox(height: 8),
                      InkWell(
                        onTap: _pickDate,
                        borderRadius: BorderRadius.circular(8),
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                          decoration: BoxDecoration(
                            color: isDark ? const Color(0xFF1E293B) : const Color(0xFFF3F4F6),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(Icons.calendar_today_rounded, size: 13, color: Color(0xFF10B981)),
                              const SizedBox(width: 6),
                              Text(
                                DateFormat('MMM d, yyyy').format(_selectedDate),
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  color: isDark ? Colors.white70 : Colors.black87,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 14),

          // 3. Executive Financial Balance Card (Reconciliation & Amounts)
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: isDark
                    ? [const Color(0xFF064E3B), const Color(0xFF047857), const Color(0xFF065F46)]
                    : [const Color(0xFFF0FDF4), const Color(0xFFE8F5E9)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                color: isDark
                    ? Colors.white.withValues(alpha: 0.15)
                    : const Color(0xFF10B981).withValues(alpha: 0.35),
                width: 1.2,
              ),
              boxShadow: [
                BoxShadow(
                  color: const Color(0xFF10B981).withValues(alpha: isDark ? 0.2 : 0.06),
                  blurRadius: 16,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: Column(
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Items Sum
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'ITEMS SUM (${_items.length})',
                          style: TextStyle(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 0.6,
                            color: isDark ? Colors.white70 : Colors.black54,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.baseline,
                          textBaseline: TextBaseline.alphabetic,
                          children: [
                            Text(
                              '$_receiptSymbol${itemsSum.toStringAsFixed(2)}',
                              style: TextStyle(
                                fontSize: 22,
                                fontWeight: FontWeight.w900,
                                color: isDark ? const Color(0xFF34D399) : const Color(0xFF10B981),
                                letterSpacing: -0.5,
                              ),
                            ),
                            if (isConverted) ...[
                              const SizedBox(width: 6),
                              Text(
                                '(≈ $_spaceSymbol${convertedItemsTotal.toStringAsFixed(2)})',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: isDark ? Colors.white70 : Colors.black54,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ],
                    ),

                    // Expected Bill Total (if available)
                    if (expectedTotal > 0)
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text(
                            'EXPECTED TOTAL',
                            style: TextStyle(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 0.6,
                              color: isDark ? Colors.white70 : Colors.black54,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            '$_receiptSymbol${expectedTotal.toStringAsFixed(2)}',
                            style: TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.w800,
                              color: isDark ? Colors.white : Colors.black87,
                            ),
                          ),
                        ],
                      ),
                  ],
                ),

                const SizedBox(height: 12),
                Divider(
                  height: 1,
                  thickness: 0.8,
                  color: isDark ? Colors.white.withValues(alpha: 0.15) : null,
                ),
                const SizedBox(height: 10),

                // Reconciliation Status Badge & Quick Action
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                      decoration: BoxDecoration(
                        color: isMatch
                            ? const Color(0xFF10B981).withValues(alpha: 0.16)
                            : (itemsSum < expectedTotal ? Colors.amber.withValues(alpha: 0.16) : Colors.red.withValues(alpha: 0.16)),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: isMatch
                              ? const Color(0xFF10B981).withValues(alpha: 0.5)
                              : (itemsSum < expectedTotal ? Colors.amber.withValues(alpha: 0.6) : Colors.red.withValues(alpha: 0.6)),
                          width: 1,
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            isMatch ? Icons.check_circle_rounded : Icons.info_outline_rounded,
                            size: 14,
                            color: isMatch ? const Color(0xFF10B981) : (itemsSum < expectedTotal ? Colors.amber.shade700 : Colors.red),
                          ),
                          const SizedBox(width: 5),
                          Text(
                            isMatch
                                ? 'Matches Receipt'
                                : (itemsSum < expectedTotal
                                    ? 'Diff: $_receiptSymbol${diff.toStringAsFixed(2)}'
                                    : 'Over by $_receiptSymbol${diff.toStringAsFixed(2)}'),
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w800,
                              color: isMatch
                                  ? const Color(0xFF10B981)
                                  : (itemsSum < expectedTotal ? Colors.amber.shade800 : Colors.red),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const Spacer(),
                    // Quick Action: Add as Tax when itemsSum < expectedTotal
                    if (!isMatch && itemsSum < expectedTotal)
                      TextButton.icon(
                        onPressed: () => _addTaxItem(diff),
                        icon: const Icon(Icons.add_rounded, size: 15, color: Color(0xFF10B981)),
                        label: Text(
                          '+ Add Tax ($_receiptSymbol${diff.toStringAsFixed(2)})',
                          style: const TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w800,
                            color: Color(0xFF10B981),
                          ),
                        ),
                        style: TextButton.styleFrom(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                          backgroundColor: const Color(0xFF10B981).withValues(alpha: 0.12),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                          visualDensity: VisualDensity.compact,
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),

          const SizedBox(height: 14),

          // 5. Line Items Header
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Purchased Items (${_items.length})',
                style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900),
              ),
              InkWell(
                onTap: _addNewItem,
                borderRadius: BorderRadius.circular(12),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                  decoration: BoxDecoration(
                    color: const Color(0xFF10B981).withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: const Color(0xFF10B981).withValues(alpha: 0.3)),
                  ),
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.add_rounded, size: 15, color: Color(0xFF10B981)),
                      SizedBox(width: 4),
                      Text(
                        'Add Item',
                        style: TextStyle(
                          color: Color(0xFF10B981),
                          fontWeight: FontWeight.w800,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),

          const SizedBox(height: 10),

          // 6. Modern Itemized Line Cards (Clean, No Theme Outlines)
          ..._items.asMap().entries.map((entry) {
            final index = entry.key;
            final item = entry.value;
            final catIcon = AppColors.getCategoryIcon(item.category);
            final catColor = AppColors.getCategoryColor(item.category);

            return Container(
              key: ValueKey(item),
              margin: const EdgeInsets.only(bottom: 10),
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: isDark ? const Color(0xFF161F28) : Colors.white,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(
                  color: isDark ? Colors.white.withValues(alpha: 0.08) : Colors.black.withValues(alpha: 0.06),
                ),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: isDark ? 0.2 : 0.03),
                    blurRadius: 8,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              child: Column(
                children: [
                  // Row 1: Index Badge + Item Name Input + Delete Button
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      // Item Index Badge
                      Container(
                        width: 26,
                        height: 26,
                        decoration: BoxDecoration(
                          color: (isDark ? Colors.white10 : Colors.black.withValues(alpha: 0.05)),
                          shape: BoxShape.circle,
                        ),
                        child: Center(
                          child: Text(
                            '${index + 1}',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w900,
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      // Item Name Field
                      Expanded(
                        child: TextFormField(
                          initialValue: item.name,
                          style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15),
                          decoration: _cleanInputDecoration.copyWith(
                            hintText: 'Item name / description',
                            hintStyle: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w500,
                              color: theme.colorScheme.onSurfaceVariant.withValues(alpha: 0.45),
                            ),
                          ),
                          onChanged: (val) => item.name = val.trim(),
                        ),
                      ),
                      const SizedBox(width: 6),
                      // Delete Action
                      IconButton(
                        icon: Icon(Icons.delete_outline_rounded, size: 20, color: Colors.red.withValues(alpha: 0.7)),
                        onPressed: () => _deleteItem(index),
                        padding: EdgeInsets.zero,
                        constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                      ),
                    ],
                  ),

                  const SizedBox(height: 10),
                  const Divider(height: 1, thickness: 0.5),
                  const SizedBox(height: 10),

                  // Row 2: Category Chip Pill + Price Input Pill
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      // Category Selector Chip
                      GestureDetector(
                        onTap: () => _showCategoryPicker(index),
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                          decoration: BoxDecoration(
                            color: catColor.withValues(alpha: isDark ? 0.2 : 0.12),
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: catColor.withValues(alpha: 0.35)),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(catIcon, size: 13, color: catColor),
                              const SizedBox(width: 5),
                              Text(
                                item.category,
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w800,
                                  color: catColor,
                                ),
                              ),
                              const SizedBox(width: 3),
                              Icon(Icons.arrow_drop_down_rounded, size: 16, color: catColor),
                            ],
                          ),
                        ),
                      ),

                      // Price Input Box
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                            decoration: BoxDecoration(
                              color: isDark ? const Color(0xFF1E293B) : const Color(0xFFF3F4F6),
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: const Color(0xFF10B981).withValues(alpha: 0.35),
                                width: 1,
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  '$_receiptSymbol ',
                                  style: const TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w900,
                                    color: Color(0xFF10B981),
                                  ),
                                ),
                                SizedBox(
                                  width: 80,
                                  child: TextFormField(
                                    initialValue: item.amount > 0
                                        ? (item.amount % 1 == 0 ? item.amount.toStringAsFixed(0) : item.amount.toStringAsFixed(2))
                                        : '',
                                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                                    textAlign: TextAlign.right,
                                    style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 15),
                                    decoration: _cleanInputDecoration.copyWith(
                                      hintText: '0.00',
                                      hintStyle: TextStyle(
                                        fontSize: 14,
                                        fontWeight: FontWeight.w500,
                                        color: theme.colorScheme.onSurfaceVariant.withValues(alpha: 0.4),
                                      ),
                                    ),
                                    onChanged: (val) {
                                      setState(() {
                                        item.amount = double.tryParse(val) ?? 0.0;
                                      });
                                    },
                                  ),
                                ),
                              ],
                            ),
                          ),
                          if (isConverted && item.amount > 0)
                            Padding(
                              padding: const EdgeInsets.only(top: 3, right: 4),
                              child: Text(
                                '≈ $_spaceSymbol${_convert(item.amount).toStringAsFixed(2)}',
                                style: TextStyle(
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w700,
                                  color: theme.colorScheme.onSurfaceVariant.withValues(alpha: 0.8),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ],
                  ),
                ],
              ),
            );
          }),

          const SizedBox(height: 18),

          // 7. Prominent Save Action Button
          PremiumPrimaryButton(
            label: 'Save Items',
            icon: Icons.check_circle_outline_rounded,
            onPressed: _handleSavePressed,
          ),

          const SizedBox(height: 16),
        ],
      ),
    ),
  );
  }
}
