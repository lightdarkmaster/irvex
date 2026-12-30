import 'dart:async';

/// Sequential press-and-hold repeater.
///
/// Each callback finishes before the next tick is scheduled, so IR sends on
/// the native bridge never overlap. A hold repeats immediately and then every
/// [gap] after the previous send completes.
class HoldRepeat {
  HoldRepeat({this.gap = const Duration(milliseconds: 20)});

  final Duration gap;
  Timer? _timer;
  bool _active = false;
  bool _busy = false;
  bool _disposed = false;

  bool get isActive => _active;

  void start(Future<void> Function() callback) {
    if (_disposed) {
      return;
    }
    _timer?.cancel();
    _active = true;
    unawaited(_fire(callback));
  }

  Future<void> _fire(Future<void> Function() callback) async {
    if (!_active || _disposed || _busy) {
      return;
    }
    _busy = true;
    try {
      await callback();
    } catch (_) {
      // The screen reports IR errors; keep the repeat loop alive.
    } finally {
      _busy = false;
    }
    if (!_active || _disposed) {
      return;
    }
    _timer?.cancel();
    _timer = Timer(gap, () => unawaited(_fire(callback)));
  }

  void stop() {
    _active = false;
    _timer?.cancel();
    _timer = null;
  }

  void dispose() {
    _disposed = true;
    stop();
  }
}
