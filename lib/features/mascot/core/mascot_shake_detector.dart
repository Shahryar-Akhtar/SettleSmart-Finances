import 'dart:async';
import 'dart:math';
import 'package:flutter/foundation.dart';
import 'package:sensors_plus/sensors_plus.dart';

/// Shake detection service using device accelerometer.
class MascotShakeService {
  static StreamSubscription<UserAccelerometerEvent>? _subscription;
  static DateTime? _lastShakeTime;
  static final Map<Object, VoidCallback> _listeners = <Object, VoidCallback>{};
  static final Object _defaultOwner = Object();

  /// Starts listening for phone shakes on behalf of [owner].
  static void startListening({
    required VoidCallback onShake,
    Object? owner,
  }) {
    final key = owner ?? _defaultOwner;
    _listeners[key] = onShake;
    if (_subscription != null) return;

    try {
      _subscription = userAccelerometerEventStream().listen(
        (UserAccelerometerEvent event) {
          if (_listeners.isEmpty) return;
          final gX = event.x;
          final gY = event.y;
          final gZ = event.z;

          final netAcceleration = sqrt(gX * gX + gY * gY + gZ * gZ);

          // Threshold ~12.5 m/s² for user accelerometer (acceleration excluding gravity)
          if (netAcceleration > 12.5) {
            final now = DateTime.now();
            if (_lastShakeTime == null ||
                now.difference(_lastShakeTime!) > const Duration(milliseconds: 2500)) {
              _lastShakeTime = now;
              _listeners.values.last.call();
            }
          }
        },
        onError: (error) {
          // Gracefully ignore on platforms/emulators without motion sensors
        },
        cancelOnError: false,
      );
    } catch (_) {
      // Gracefully ignore on platforms where sensors_plus stream cannot be opened
    }
  }

  /// Stops listening for shakes for [owner] (or clears all active listeners).
  static void stopListening({Object? owner}) {
    if (owner == null) {
      _listeners.clear();
    } else {
      _listeners.remove(owner);
    }
    if (_listeners.isEmpty) {
      _subscription?.cancel();
      _subscription = null;
    }
  }
}
