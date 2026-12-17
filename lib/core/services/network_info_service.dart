import 'dart:async';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:homehq/core/events/app_events.dart';

class NetworkInfoService {
  static bool _lastKnownOnline = true;
  static DateTime _lastChecked = DateTime.fromMillisecondsSinceEpoch(0);
  static Timer? _monitorTimer;
  static Future<bool>? _inFlightCheck;
  static int _consecutiveFailures = 0;

  /// Default timeout for individual socket probes (ms).
  /// 1500ms allows for normal mobile/Wi-Fi latency jitter without timing out falsely,
  /// while failing in 0-2ms if the network interface is disconnected.
  static const Duration _probeTimeout = Duration(milliseconds: 1500);

  /// Interval for background connectivity monitoring.
  static const Duration _monitorInterval = Duration(seconds: 20);

  /// Initializes background connectivity monitoring on app startup.
  static void initialize() {
    _monitorTimer?.cancel();
    // Immediate initial check in background
    isOnline(force: true);
    // Periodic background health check every 20 seconds
    _monitorTimer = Timer.periodic(_monitorInterval, (_) {
      isOnline(force: true);
    });
  }

  /// Checks if the device has actual internet connectivity.
  /// Result is cached for 3 seconds to avoid socket connection storms.
  static Future<bool> isOnline({bool force = false}) {
    // If a check is already in flight, return that same future to prevent parallel probes
    if (_inFlightCheck != null) {
      return _inFlightCheck!;
    }

    final now = DateTime.now();
    if (!force && now.difference(_lastChecked) < const Duration(seconds: 3)) {
      return Future.value(_lastKnownOnline);
    }

    final future = _performCheck();
    _inFlightCheck = future;
    return future.whenComplete(() {
      _inFlightCheck = null;
    });
  }

  static Future<bool> _performCheck() async {
    // Try primary DNS (Google: 8.8.8.8:53)
    bool isReachable = await _probeSocket('8.8.8.8', 53, _probeTimeout);

    // If primary failed and it wasn't an immediate OS unreachable error, try secondary DNS (Cloudflare: 1.1.1.1:53)
    if (!isReachable && _consecutiveFailures < 2) {
      isReachable = await _probeSocket('1.1.1.1', 53, _probeTimeout);
    }

    _lastChecked = DateTime.now();

    if (isReachable) {
      _consecutiveFailures = 0;
      final wasOffline = !_lastKnownOnline;
      _lastKnownOnline = true;

      if (wasOffline) {
        debugPrint('[NetworkInfoService] Connectivity restored');
        AppEventBus.emit(const ConnectivityRestoredEvent());
      }
      return true;
    } else {
      _consecutiveFailures++;

      // Hysteresis: Require 2 consecutive failed probes before declaring offline,
      // UNLESS the app was already offline or the network interface is completely down.
      // This prevents single transient latency spikes/dropped packets from flapping the UI.
      if (!_lastKnownOnline || _consecutiveFailures >= 2) {
        final wasOnline = _lastKnownOnline;
        _lastKnownOnline = false;

        if (wasOnline) {
          debugPrint('[NetworkInfoService] Connectivity lost (failures: $_consecutiveFailures)');
          AppEventBus.emit(const ConnectivityLostEvent());
        }
        return false;
      }

      // First failure while previously online: treat as transient spike, return current status
      return _lastKnownOnline;
    }
  }

  /// Attempts a TCP socket connection. Returns true if connection succeeds, false otherwise.
  static Future<bool> _probeSocket(String host, int port, Duration timeout) async {
    try {
      final socket = await Socket.connect(host, port, timeout: timeout);
      socket.destroy();
      return true;
    } on SocketException catch (e) {
      // If the OS immediately reports network is unreachable / no route to host,
      // mark consecutive failures immediately to avoid delay.
      final msg = e.message.toLowerCase();
      final osMsg = e.osError?.message.toLowerCase() ?? '';
      if (msg.contains('unreachable') ||
          msg.contains('no route') ||
          osMsg.contains('unreachable') ||
          osMsg.contains('no route') ||
          e.osError?.errorCode == 101 || // Linux ENETUNREACH
          e.osError?.errorCode == 10051) { // Windows WSAENETUNREACH
        _consecutiveFailures = 2;
      }
      return false;
    } catch (_) {
      return false;
    }
  }

  /// Fast synchronous check of the last known connectivity status.
  static bool get lastKnownOnline => _lastKnownOnline;

  /// Helper to detect if an exception or error message is network/connectivity related.
  static bool isNetworkError(dynamic error) {
    if (error is TimeoutException ||
        error is SocketException ||
        error is HttpException) {
      return true;
    }
    final str = error.toString().toLowerCase();
    return str.contains('socketexception') ||
        str.contains('timeoutexception') ||
        str.contains('timed out') ||
        str.contains('failed host lookup') ||
        str.contains('network is unreachable') ||
        str.contains('connection refused') ||
        str.contains('connection timed out') ||
        str.contains('clientexception') ||
        str.contains('handshakeexception') ||
        str.contains('connection reset') ||
        str.contains('no address associated with hostname') ||
        str.contains('software caused connection abort') ||
        str.contains('broken pipe');
  }

  /// For testing or manual overrides.
  @visibleForTesting
  static void setMockStatus(bool online) {
    _lastKnownOnline = online;
    _consecutiveFailures = online ? 0 : 2;
    _lastChecked = DateTime.now();
  }
}
