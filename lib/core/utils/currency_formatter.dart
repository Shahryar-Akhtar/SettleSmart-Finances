import 'package:intl/intl.dart';

class CurrencyFormatter {
  CurrencyFormatter._();

  static String formatCurrency(
    double amount, {
    String? locale,
    String? currencyCode,
  }) {
    final format = NumberFormat.simpleCurrency(
      locale: locale ?? Intl.defaultLocale,
      name: currencyCode,
    );
    format.maximumFractionDigits = 2;
    format.minimumFractionDigits = 0;
    return format.format(amount);
  }

  static String getCurrencySymbol({String? locale}) {
    final format = NumberFormat.simpleCurrency(
      locale: locale ?? Intl.defaultLocale,
    );
    return format.currencySymbol;
  }
}
