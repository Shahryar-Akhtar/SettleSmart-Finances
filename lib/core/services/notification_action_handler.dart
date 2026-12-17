import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Handles notification action responses for bank transaction notifications.
/// When user taps "Add" or "Dismiss" on a transaction notification,
/// this handler processes the action.
class NotificationActionHandler {
  static final FlutterLocalNotificationsPlugin _notifications =
      FlutterLocalNotificationsPlugin();

  /// Store the last notification payload for the app to pick up when it opens.
  static String? pendingPayload;
  static bool _initialized = false;

  /// Initialize the notification action handler.
  /// Must be called after FlutterLocalNotificationsPlugin is initialized.
  static void initialize() {
    if (_initialized) return;
    _initialized = true;

    _notifications.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings('@mipmap/launcher_icon'),
        iOS: DarwinInitializationSettings(),
      ),
      onDidReceiveNotificationResponse: _onNotificationResponse,
      onDidReceiveBackgroundNotificationResponse: _onBackgroundResponse,
    );
  }

  static void _onNotificationResponse(NotificationResponse response) {
    debugPrint('Notification response: action=${response.actionId}, payload=${response.payload}');

    if (response.payload == null) return;

    // Parse payload: "transactionId|amount|merchant"
    final parts = response.payload!.split('|');
    if (parts.length < 2) return;

    final transactionId = parts[0];
    final amount = double.tryParse(parts[1]) ?? 0;
    final merchant = parts.length > 2 ? parts[2] : '';

    switch (response.actionId) {
      case 'add_expense':
        // Store payload so the app can navigate to AddExpensePage with pre-filled data
        pendingPayload = response.payload;
        debugPrint('Transaction $transactionId: User wants to add as expense ($amount at $merchant)');
        break;
      case 'dismiss':
        // Mark the transaction as dismissed in Supabase
        _dismissTransaction(transactionId);
        break;
      default:
        // User tapped the notification body itself — treat as wanting to add
        pendingPayload = response.payload;
        break;
    }
  }

  @pragma('vm:entry-point')
  static void _onBackgroundResponse(NotificationResponse response) {
    // Background handler — limited capabilities
    debugPrint('Background notification response: ${response.actionId}');
  }

  static Future<void> _dismissTransaction(String transactionId) async {
    try {
      final supabase = Supabase.instance.client;
      await supabase
          .from('pending_transactions')
          .update({'status': 'dismissed'})
          .eq('id', transactionId);
    } catch (e) {
      debugPrint('Failed to dismiss transaction: $e');
    }
  }
}
