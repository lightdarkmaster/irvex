import 'dart:async';
import 'dart:ui' show Offset;

import 'package:flutter/foundation.dart';
import 'package:sensors_plus/sensors_plus.dart';

/// Low-pass filtered device tilt in the range -1..1 on both axes.
///
/// Only runs while [enabled] is true. Sensor errors (no accelerometer, test
/// host, permission denial) are swallowed and the value stays level, so the
/// remote remains fully usable without motion sensors.
class TiltMotion extends ChangeNotifier implements ValueListenable<Offset> {
  TiltMotion({this.stream, bool enabled = true}) {
    setEnabled(enabled);
  }

  /// Optional injected sensor stream for tests.
  final Stream<AccelerometerEvent>? stream;
  StreamSubscription<AccelerometerEvent>? _subscription;
  Offset _value = Offset.zero;
  Offset _target = Offset.zero;
  bool _enabled = false;
  bool _disposed = false;

  @override
  Offset get value => _value;

  bool get enabled => _enabled;

  void setEnabled(bool enabled) {
    if (_disposed || _enabled == enabled) {
      return;
    }
    _enabled = enabled;
    if (!enabled) {
      _subscription?.cancel();
      _subscription = null;
      _target = Offset.zero;
      if (_value != Offset.zero) {
        _value = Offset.zero;
        notifyListeners();
      }
      return;
    }

    try {
      // The tilt reflection is intentionally subtle. Sampling at the UI
      // interval (instead of game interval) cuts sensor work and repaints by
      // roughly 3x while keeping the motion smooth enough for a passive effect.
      final source =
          stream ??
          accelerometerEventStream(samplingPeriod: SensorInterval.uiInterval);
      _subscription = source.listen(
        _onEvent,
        onError: (Object _, StackTrace _) {},
        cancelOnError: true,
      );
    } catch (_) {
      _subscription = null;
    }
  }

  void _onEvent(AccelerometerEvent event) {
    if (!_enabled || _disposed) {
      return;
    }
    // Phone held upright: x is left/right lean and z is forward/back lean.
    // Clamp small hand movements to a subtle -1..1 range.
    final next = Offset(
      (event.x / 4.5).clamp(-1.0, 1.0),
      (event.z / 6.0).clamp(-1.0, 1.0),
    );
    _target = next;
    final blended = Offset.lerp(_value, _target, 0.2)!;
    // Coalesce imperceptible sensor noise so we do not schedule a repaint for
    // every accelerometer sample.
    if ((blended - _value).distanceSquared < 0.000005) {
      return;
    }
    _value = blended;
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _subscription?.cancel();
    _subscription = null;
    super.dispose();
  }
}
