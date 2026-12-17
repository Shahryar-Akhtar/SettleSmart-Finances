import 'package:flutter/material.dart';
import 'package:homehq/core/services/currency_exchange_service.dart';
import 'package:homehq/core/constants/currency_constants.dart';

class CurrencyConverterBottomSheet {
  static void show(
    BuildContext context, {
    String? initialFromCurrency,
    String? initialToCurrency,
    void Function(double)? onAmountSelected,
  }) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (modalContext) {
        return _CurrencyConverterSheet(
          initialFromCurrency: initialFromCurrency ?? 'USD',
          initialToCurrency: initialToCurrency ?? 'PKR',
          onAmountSelected: onAmountSelected,
        );
      },
    );
  }
}

class _CurrencyConverterSheet extends StatefulWidget {
  final String initialFromCurrency;
  final String initialToCurrency;
  final void Function(double)? onAmountSelected;

  const _CurrencyConverterSheet({
    required this.initialFromCurrency,
    required this.initialToCurrency,
    this.onAmountSelected,
  });

  @override
  State<_CurrencyConverterSheet> createState() => _CurrencyConverterSheetState();
}

class _CurrencyConverterSheetState extends State<_CurrencyConverterSheet> {
  late String _fromCurrency;
  late String _toCurrency;
  late final TextEditingController _calcAmountController;
  double _convertedAmount = 0.0;

  @override
  void initState() {
    super.initState();
    _fromCurrency = widget.initialFromCurrency;
    _toCurrency = widget.initialToCurrency;
    _calcAmountController = TextEditingController();
  }

  @override
  void dispose() {
    _calcAmountController.dispose();
    super.dispose();
  }

  void _calculate() {
    final amount = double.tryParse(_calcAmountController.text) ?? 0.0;
    setState(() {
      _convertedAmount = CurrencyExchangeService.convert(amount, _fromCurrency, _toCurrency);
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return Padding(
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewInsets.bottom + 24,
        top: 24,
        left: 24,
        right: 24,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Icon(Icons.currency_exchange_rounded),
              const SizedBox(width: 12),
              Text('Currency Converter', style: Theme.of(context).textTheme.titleLarge),
            ],
          ),
          const SizedBox(height: 24),
          Row(
            children: [
              Expanded(
                child: DropdownButtonFormField<String>(
                  value: _fromCurrency,
                  decoration: const InputDecoration(labelText: 'From', border: OutlineInputBorder()),
                  items: globalCurrencies.map((c) => DropdownMenuItem(value: c.code, child: Text(c.code))).toList(),
                  onChanged: (val) {
                    if (val != null) {
                      setState(() => _fromCurrency = val);
                      _calculate();
                    }
                  },
                ),
              ),
              IconButton(
                tooltip: 'Swap currencies',
                icon: const Icon(Icons.swap_horiz_rounded),
                onPressed: () {
                  setState(() {
                    final temp = _fromCurrency;
                    _fromCurrency = _toCurrency;
                    _toCurrency = temp;
                  });
                  _calculate();
                },
              ),
              Expanded(
                child: DropdownButtonFormField<String>(
                  value: _toCurrency,
                  decoration: const InputDecoration(labelText: 'To', border: OutlineInputBorder()),
                  items: globalCurrencies.map((c) => DropdownMenuItem(value: c.code, child: Text(c.code))).toList(),
                  onChanged: (val) {
                    if (val != null) {
                      setState(() => _toCurrency = val);
                      _calculate();
                    }
                  },
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          TextFormField(
            controller: _calcAmountController,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: InputDecoration(
              labelText: 'Amount in $_fromCurrency',
              border: const OutlineInputBorder(),
              prefixText: '${globalCurrencies.firstWhere((c) => c.code == _fromCurrency).symbol} ',
            ),
            onChanged: (_) => _calculate(),
          ),
          const SizedBox(height: 24),
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.surfaceContainerHigh,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Column(
              children: [
                Text(
                  'Converted Amount',
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  '$_toCurrency ${_convertedAmount.toStringAsFixed(2)}',
                  style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                    color: isDark ? const Color(0xFF34D399) : const Color(0xFF1B4332),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),
          if (widget.onAmountSelected != null)
            Container(
              height: 48,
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
                    color: const Color(0xFF047857).withValues(alpha: isDark ? 0.35 : 0.22),
                    blurRadius: 10,
                    offset: const Offset(0, 3),
                  ),
                ],
                border: Border.all(
                  color: Colors.white.withValues(alpha: isDark ? 0.15 : 0.1),
                  width: 1,
                ),
              ),
              child: ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.transparent,
                  shadowColor: Colors.transparent,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                ),
                icon: const Icon(Icons.check_rounded, color: Colors.white),
                label: const Text('Use this Amount', style: TextStyle(fontWeight: FontWeight.bold, color: Colors.white)),
                onPressed: () {
                  if (_convertedAmount > 0) {
                    widget.onAmountSelected!(_convertedAmount);
                  }
                  Navigator.pop(context);
                },
              ),
            )
          else
            Container(
              height: 48,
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
                    color: const Color(0xFF047857).withValues(alpha: isDark ? 0.35 : 0.22),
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
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                ),
                onPressed: () => Navigator.pop(context),
                child: const Text('Close', style: TextStyle(fontWeight: FontWeight.bold, color: Colors.white, fontSize: 15)),
              ),
            ),
        ],
      ),
    );
  }
}
