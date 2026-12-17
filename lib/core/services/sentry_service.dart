import 'package:flutter/foundation.dart';
import 'package:sentry_flutter/sentry_flutter.dart';

/// Sentry Crash & Error Tracking Service for SettleSmart.
/// Free Tier on https://sentry.io/ allows up to 5,000 errors and 10,000 performance transactions per month.
class SentryService {
  /// Sentry DSN key for SettleSmart.
  /// You can paste your project DSN string here directly, or pass it via:
  /// flutter run --dart-define=SENTRY_DSN="https://..."
  static const String dsn = String.fromEnvironment(
    'SENTRY_DSN',
    defaultValue: 'https://1543d62d2593f0caca82506f9782f61b@o4512305865359360.ingest.us.sentry.io/4512306605785088',
  );

  static bool get isEnabled => dsn.trim().isNotEmpty;

  /// Initializes Sentry and starts the application runner.
  static Future<void> init(AppRunner appRunner) async {
    if (!isEnabled) {
      debugPrint('[Sentry] Sentry DSN is empty. Error tracking is currently dormant.');
      appRunner();
      return;
    }

    try {
      await SentryFlutter.init(
        (options) {
          options.dsn = dsn;
          options.tracesSampleRate = 1.0;
          options.attachScreenshot = true;
          options.environment = kReleaseMode ? 'production' : 'development';
        },
        appRunner: appRunner,
      );
      debugPrint('[Sentry] Initialized successfully in ${kReleaseMode ? 'production' : 'development'} mode.');
    } catch (e) {
      debugPrint('[Sentry] Initialization error: $e');
      appRunner();
    }
  }

  /// Manually log an exception with optional stack trace.
  static void captureException(dynamic error, {dynamic stackTrace}) {
    if (!isEnabled) return;
    try {
      Sentry.captureException(error, stackTrace: stackTrace);
    } catch (_) {}
  }
}
