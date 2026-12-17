import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:hive_ce_flutter/hive_flutter.dart';

class CurrencyExchangeService {
  static const String _boxName = 'exchange_rates_box';
  static const String _ratesKey = 'rates';
  static const String _lastUpdateKey = 'last_update';
  
  static Future<void> init() async {
    await Hive.openBox(_boxName);
    // Optionally trigger background fetch if older than 24 hours
    _fetchRatesInBackground();
  }

  static Future<void> _fetchRatesInBackground() async {
    try {
      final box = Hive.box(_boxName);
      final lastUpdateStr = box.get(_lastUpdateKey) as String?;
      if (lastUpdateStr != null) {
        final lastUpdate = DateTime.parse(lastUpdateStr);
        if (DateTime.now().difference(lastUpdate).inHours < 24) {
          return; // Rates are fresh enough
        }
      }

      final url = Uri.parse('https://api.exchangerate-api.com/v4/latest/USD');
      final response = await http.get(url);

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        final rates = data['rates'] as Map<String, dynamic>;
        
        await box.put(_ratesKey, rates);
        await box.put(_lastUpdateKey, DateTime.now().toIso8601String());
      }
    } catch (e) {
      // Silently fail and use old cached rates
    }
  }

  static double convert(double amount, String fromCurrency, String toCurrency) {
    if (fromCurrency == toCurrency) return amount;
    
    final box = Hive.box(_boxName);
    final rates = box.get(_ratesKey) as Map<dynamic, dynamic>?;
    
    if (rates == null || rates.isEmpty) {
      // If we somehow have no rates, return amount directly as fallback
      return amount;
    }

    // Normalizing keys to String
    final normalizedRates = rates.map((key, value) => MapEntry(key.toString(), (value as num).toDouble()));
    
    // Everything is relative to USD (base)
    final fromRate = normalizedRates[fromCurrency] ?? 1.0;
    final toRate = normalizedRates[toCurrency] ?? 1.0;
    
    // Convert to USD first, then to target currency
    final amountInUsd = amount / fromRate;
    final convertedAmount = amountInUsd * toRate;
    
    return convertedAmount;
  }
}
