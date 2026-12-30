import '../ir_protocol.dart';
import '../ir_signal.dart';

/// Builds an alternating mark/space waveform.
///
/// Adjacent runs at the same level are merged, which is required for
/// Manchester-coded protocols (RC5, RC6) and for extending a frame's final
/// space into its idle gap.
class IrWaveformBuilder {
  final List<int> _durations = <int>[];
  final List<bool> _marks = <bool>[];
  int _totalMicroseconds = 0;

  int get totalDurationMicroseconds => _totalMicroseconds;

  bool get isEmpty => _durations.isEmpty;

  bool get endsWithMark => _marks.isNotEmpty && _marks.last;

  void addMark(int microseconds) {
    _add(isMark: true, microseconds: microseconds);
  }

  void addSpace(int microseconds) {
    _add(isMark: false, microseconds: microseconds);
  }

  /// Adds an off duration so the waveform ends at [targetTotalMicroseconds].
  ///
  /// Throws [StateError] if the waveform has already reached or passed the
  /// target, which catches malformed protocol timing tables.
  void padToTotal(int targetTotalMicroseconds) {
    final remaining = targetTotalMicroseconds - _totalMicroseconds;
    if (remaining <= 0) {
      throw StateError(
        'Cannot pad waveform from $_totalMicroseconds us to '
        '$targetTotalMicroseconds us.',
      );
    }
    addSpace(remaining);
  }

  /// Builds a validated [IrSignal]. The waveform must start with a mark and
  /// end with a space.
  IrSignal build({
    required int carrierFrequencyHz,
    required IrProtocol protocol,
  }) {
    if (_marks.isEmpty || !_marks.first) {
      throw StateError('An IR waveform must start with a mark.');
    }
    if (_marks.last) {
      throw StateError('An IR waveform must end with a space.');
    }
    return IrSignal(
      carrierFrequencyHz: carrierFrequencyHz,
      pattern: _durations,
      protocol: protocol,
    );
  }

  void _add({required bool isMark, required int microseconds}) {
    if (microseconds <= 0) {
      throw ArgumentError.value(
        microseconds,
        'microseconds',
        'Timing durations must be positive.',
      );
    }
    if (_marks.isNotEmpty && _marks.last == isMark) {
      _durations[_durations.length - 1] += microseconds;
    } else {
      _marks.add(isMark);
      _durations.add(microseconds);
    }
    _totalMicroseconds += microseconds;
  }
}
