import 'package:flutter/foundation.dart';

import 'ir_bridge.dart';
import 'ir_protocol.dart';

/// A transmit-ready infrared signal: carrier frequency plus an alternating
/// on/off microsecond pattern.
///
/// The pattern always starts with an on (mark) duration, has an even number of
/// entries, and ends with an off (space) duration. Every value is positive.
@immutable
class IrSignal {
  IrSignal({
    required this.carrierFrequencyHz,
    required List<int> pattern,
    this.protocol = IrProtocol.raw,
  }) : pattern = List<int>.unmodifiable(pattern) {
    if (carrierFrequencyHz < minCarrierFrequencyHz ||
        carrierFrequencyHz > maxCarrierFrequencyHz) {
      throw RangeError.range(
        carrierFrequencyHz,
        minCarrierFrequencyHz,
        maxCarrierFrequencyHz,
        'carrierFrequencyHz',
      );
    }
    try {
      IrPattern.validate(this.pattern);
    } on IrException catch (error) {
      throw ArgumentError.value(pattern, 'pattern', error.message);
    }
  }

  static const int minCarrierFrequencyHz = 10000;
  static const int maxCarrierFrequencyHz = 1000000;

  final int carrierFrequencyHz;

  /// Alternating mark/space durations in microseconds, starting with a mark
  /// and ending with a space.
  final List<int> pattern;

  /// The protocol that produced this signal, or [IrProtocol.raw].
  final IrProtocol protocol;

  /// Sum of every mark and space in [pattern], in microseconds.
  int get totalDurationMicroseconds =>
      pattern.fold<int>(0, (sum, duration) => sum + duration);

  @override
  String toString() =>
      'IrSignal($protocol.label, $carrierFrequencyHz Hz, '
      '${pattern.length} timings, $totalDurationMicroseconds us)';
}
