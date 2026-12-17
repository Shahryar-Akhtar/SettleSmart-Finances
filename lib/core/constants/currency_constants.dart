class CurrencyData {
  final String code;
  final String symbol;
  final String name;

  const CurrencyData({
    required this.code,
    required this.symbol,
    required this.name,
  });

  String get displayName => '$code - $name ($symbol)';
}

const List<CurrencyData> globalCurrencies = [
  CurrencyData(code: 'USD', symbol: '\$', name: 'US Dollar'),
  CurrencyData(code: 'EUR', symbol: '€', name: 'Euro'),
  CurrencyData(code: 'GBP', symbol: '£', name: 'British Pound'),
  CurrencyData(code: 'JPY', symbol: '¥', name: 'Japanese Yen'),
  CurrencyData(code: 'AUD', symbol: 'A\$', name: 'Australian Dollar'),
  CurrencyData(code: 'CAD', symbol: 'C\$', name: 'Canadian Dollar'),
  CurrencyData(code: 'CHF', symbol: 'CHF', name: 'Swiss Franc'),
  CurrencyData(code: 'CNY', symbol: '¥', name: 'Chinese Yuan'),
  CurrencyData(code: 'SEK', symbol: 'kr', name: 'Swedish Krona'),
  CurrencyData(code: 'NZD', symbol: 'NZ\$', name: 'New Zealand Dollar'),
  CurrencyData(code: 'INR', symbol: '₹', name: 'Indian Rupee'),
  CurrencyData(code: 'PKR', symbol: 'Rs', name: 'Pakistani Rupee'),
  CurrencyData(code: 'BRL', symbol: 'R\$', name: 'Brazilian Real'),
  CurrencyData(code: 'RUB', symbol: '₽', name: 'Russian Ruble'),
  CurrencyData(code: 'ZAR', symbol: 'R', name: 'South African Rand'),
  CurrencyData(code: 'SGD', symbol: 'S\$', name: 'Singapore Dollar'),
  CurrencyData(code: 'HKD', symbol: 'HK\$', name: 'Hong Kong Dollar'),
  CurrencyData(code: 'AED', symbol: 'د.إ', name: 'UAE Dirham'),
  CurrencyData(code: 'SAR', symbol: '﷼', name: 'Saudi Riyal'),
  CurrencyData(code: 'KRW', symbol: '₩', name: 'South Korean Won'),
  CurrencyData(code: 'TRY', symbol: '₺', name: 'Turkish Lira'),
  CurrencyData(code: 'MXN', symbol: '\$', name: 'Mexican Peso'),
  CurrencyData(code: 'IDR', symbol: 'Rp', name: 'Indonesian Rupiah'),
  CurrencyData(code: 'MYR', symbol: 'RM', name: 'Malaysian Ringgit'),
  CurrencyData(code: 'PHP', symbol: '₱', name: 'Philippine Peso'),
  CurrencyData(code: 'THB', symbol: '฿', name: 'Thai Baht'),
  CurrencyData(code: 'VND', symbol: '₫', name: 'Vietnamese Dong'),
  CurrencyData(code: 'EGP', symbol: 'E£', name: 'Egyptian Pound'),
  CurrencyData(code: 'NGN', symbol: '₦', name: 'Nigerian Naira'),
  CurrencyData(code: 'KES', symbol: 'KSh', name: 'Kenyan Shilling'),
  CurrencyData(code: 'GHS', symbol: 'GH₵', name: 'Ghanaian Cedi'),
  CurrencyData(code: 'BDT', symbol: '৳', name: 'Bangladeshi Taka'),
  CurrencyData(code: 'LKR', symbol: 'Rs', name: 'Sri Lankan Rupee'),
];

String getCurrencySymbol(String? code) {
  if (code == null || code.isEmpty) return '\$';
  final match = globalCurrencies
      .where((c) => c.code.toUpperCase() == code.toUpperCase())
      .firstOrNull;
  return match?.symbol ?? code;
}
