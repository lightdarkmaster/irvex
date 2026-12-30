import '../ir_bridge.dart';
import '../ir_protocol.dart';
import '../ir_signal.dart';

/// Normalizes an already-captured raw timing sequence for transmission.
abstract final class RawEncoder {
  /// Off duration appended when a raw capture ends on a mark (an odd number of
  /// timings). Android's `ConsumerIrManager.transmit` requires an even-length
  /// pattern that ends with an off duration.
  static const int defaultTrailingGapUs = 10000;

  /// Builds an [IrSignal] from raw [timings] in microseconds.
  ///
  /// [timings] starts with an on/mark duration and must contain positive
  /// values only. If it has an odd number of entries, [trailingGapUs] is
  /// appended so the final mark has an off duration. Even-length captures are
  /// preserved exactly.
  static IrSignal encode({
    required int carrierFrequencyHz,
    required List<int> timings,
    int trailingGapUs = defaultTrailingGapUs,
  }) {
    if (timings.isEmpty) {
      throw ArgumentError.value(
        timings,
        'timings',
        'A raw timing sequence must not be empty.',
      );
    }
    for (var index = 0; index < timings.length; index++) {
      final duration = timings[index];
      if (duration <= 0 || duration > IrPattern.maxMicroseconds) {
        throw ArgumentError.value(
          duration,
          'timings[$index]',
          'Timing durations must be between 1 and '
              '${IrPattern.maxMicroseconds} microseconds.',
        );
      }
    }
    if (trailingGapUs <= 0 || trailingGapUs > IrPattern.maxMicroseconds) {
      throw RangeError.range(
        trailingGapUs,
        1,
        IrPattern.maxMicroseconds,
        'trailingGapUs',
      );
    }

    final pattern = List<int>.of(timings);
    if (pattern.length.isOdd) {
      pattern.add(trailingGapUs);
    }
    return IrSignal(
      carrierFrequencyHz: carrierFrequencyHz,
      pattern: pattern,
      protocol: IrProtocol.raw,
    );
  }
}
