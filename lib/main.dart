import 'package:homehq/core/services/currency_exchange_service.dart';
import 'dart:io';
import 'dart:ui';
import 'package:firebase_core/firebase_core.dart';
import 'firebase_options.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:hive_ce_flutter/hive_flutter.dart';
import 'package:homehq/core/services/subscription_service.dart';
import 'core/di/injection.dart';
import 'app.dart';
import 'core/widgets/restart_widget.dart';
import 'core/services/firebase_messaging_service.dart';
import 'core/services/chore_reminder_service.dart';
import 'core/services/notification_action_handler.dart';
import 'core/services/offline_sync_service.dart';
import 'core/services/network_info_service.dart';
import 'core/services/sentry_service.dart';
import 'fallback_app.dart';

Future<void> main() async {
  try {
  WidgetsFlutterBinding.ensureInitialized();
  await ChoreReminderService.initialize();
  
  // Lock to portrait orientation and enable edge-to-edge system UI
  await SystemChrome.setPreferredOrientations([
    DeviceOrientation.portraitUp,
    DeviceOrientation.portraitDown,
  ]);
  await SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  
  // Initialize Supabase
  await Supabase.initialize(
    url: 'https://bfodpbxfsktwcvlyawbx.supabase.co',
    anonKey: 'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6ImJmb2RwYnhmc2t0d2N2bHlhd2J4Iiwicm9sZSI6ImFub24iLCJpYXQiOjE3OTA4NDU0NTUsImV4cCI6MjEwNjQyMTQ1NX0.WarjqiJebNMbk6417s1j98dfb5i6CEzxIJKML5rFaxg',
  );

  // Initialize Firebase (Required for FCM Push Notifications)
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  
  // Initialize Hive and open boxes
  await Hive.initFlutter();
  await Hive.openBox('expenses_box');
  await Hive.openBox('settings_box');
  
  // Initialize dependency injection
  await configureDependencies();

  // Initialize Offline Outbox Sync Service
  OfflineExpenseSyncService.initialize();
  NetworkInfoService.initialize();

  await CurrencyExchangeService.init();

  // Initialize RevenueCat Subscriptions
  await SubscriptionService.init();

  // Initialize FCM
  try {
    await FirebaseMessagingService.init();
  } catch (e) {
    debugPrint('FCM Init Error: $e');
  }
  
  // Initialize notification action handler (for bank transaction notifications)
  NotificationActionHandler.initialize();

  // Initialize SMS Transaction Service on Android
  if (Platform.isAndroid) {
    _initSmsService();
  }
  
  FlutterError.onError = (details) {
    FlutterError.presentError(details);
    debugPrint(details.toString());
    SentryService.captureException(details.exception, stackTrace: details.stack);
  };
  
  PlatformDispatcher.instance.onError = (error, stack) { 
    debugPrint(error.toString()); 
    SentryService.captureException(error, stackTrace: stack);
    return true; 
  };
  
  await SentryService.init(() {
    runApp(const RestartWidget(child: SettleSmartApp()));
  });
  } catch (e, stack) {
    SentryService.captureException(e, stackTrace: stack);
    runApp(FallbackApp(e, stack));
  }
}

/// Initialize SMS listening for bank transaction detection.
/// This runs only on Android and only if the user has linked accounts.
void _initSmsService() {
  // The SMS service is started lazily when the user authenticates
  // and has linked bank accounts. See BankLinkBloc for the trigger.
  debugPrint('SMS Transaction Service: Ready (will activate on auth)');
}
