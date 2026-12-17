import 'dart:async';
import 'package:flutter/gestures.dart';

/// Unified gesture recognizer that captures pointer immediately to prevent ancestor
/// scrollables (like ListView / CustomScrollView) from stealing drag, while cleanly differentiating:
/// - Single tap / Belly tap / Double tap / 5-tap fast (when touch releases without moving or holding)
/// - Press and hold (hug with hearts when finger is held stationary for >= 450ms)
/// - Drag and drop (when finger moves > 8px)
class MascotCompanionGestureRecognizer extends OneSequenceGestureRecognizer {
  Offset? _initialPosition;
  Offset? _lastPosition;
  bool _moved = false;
  bool _held = false;
  Timer? _holdTimer;
  int? _primaryPointer;

  void Function(Offset localPos, Offset globalPos)? onDown;
  void Function()? onHoldStart;
  void Function()? onHoldEnd;
  void Function(Offset globalPos)? onDragStart;
  void Function(Offset globalPos, Offset delta)? onDragUpdate;
  void Function(Offset globalPos)? onDragEnd;
  void Function(Offset localPos)? onTap;

  @override
  void addAllowedPointer(PointerDownEvent event) {
    startTrackingPointer(event.pointer, event.transform);
    resolve(GestureDisposition.accepted);
  }

  @override
  void handleEvent(PointerEvent event) {
    if (event is PointerDownEvent) {
      _primaryPointer = event.pointer;
      _initialPosition = event.position;
      _lastPosition = event.position;
      _moved = false;
      _held = false;
      onDown?.call(event.localPosition, event.position);

      _holdTimer?.cancel();
      _holdTimer = Timer(const Duration(milliseconds: 450), () {
        if (!_moved && _primaryPointer != null) {
          _held = true;
          onHoldStart?.call();
        }
      });
    } else if (event is PointerMoveEvent && event.pointer == _primaryPointer) {
      final current = event.position;
      final delta = current - (_lastPosition ?? current);
      _lastPosition = current;

      if (!_moved) {
        final totalDist = (current - (_initialPosition ?? current)).distance;
        if (totalDist > 8.0) {
          _moved = true;
          _holdTimer?.cancel();
          if (_held) {
            _held = false;
            onHoldEnd?.call();
          }
          onDragStart?.call(current);
          onDragUpdate?.call(current, delta);
        }
      } else {
        onDragUpdate?.call(current, delta);
      }
    } else if (event is PointerUpEvent && event.pointer == _primaryPointer) {
      _holdTimer?.cancel();
      final localPos = event.localPosition;
      final globalPos = event.position;
      final moved = _moved;
      final held = _held;

      _primaryPointer = null;
      _initialPosition = null;
      _lastPosition = null;
      _moved = false;
      _held = false;

      if (moved) {
        onDragEnd?.call(globalPos);
      } else if (held) {
        onHoldEnd?.call();
      } else {
        onTap?.call(localPos);
      }
      stopTrackingPointer(event.pointer);
    } else if (event is PointerCancelEvent && event.pointer == _primaryPointer) {
      _holdTimer?.cancel();
      if (_moved) {
        onDragEnd?.call(_lastPosition ?? Offset.zero);
      } else if (_held) {
        onHoldEnd?.call();
      }
      _primaryPointer = null;
      _initialPosition = null;
      _lastPosition = null;
      _moved = false;
      _held = false;
      stopTrackingPointer(event.pointer);
    }
  }

  @override
  String get debugDescription => 'mascot_companion_gesture_recognizer';

  @override
  void didStopTrackingLastPointer(int pointer) {
    _holdTimer?.cancel();
  }
}
