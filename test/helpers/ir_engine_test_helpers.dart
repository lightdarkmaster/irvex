import 'package:flutter_test/flutter_test.dart';
import 'package:irvex/core/ir/ir_protocol.dart';
import 'package:irvex/core/ir/ir_signal.dart';

/// A pulse-distance frame decoded by timing rather than by calling encoder
/// internals, so tests independently verify bit order and space lengths.
class DecodedPulseDistanceFrame {
  const DecodedPulseDistanceFrame({
    required this.bits,
    required this.nextIndex,
    required this.trailingGapUs,
  });

  /// Data bits in transmission order (first transmitted bit first).
  final List<int> bits;

  /// Pattern index immediately after the trailing off duration.
  final int nextIndex;

  /// The trailing off duration that followed the stop mark.
  final int trailingGapUs;
}

DecodedPulseDistanceFrame readPulseDistanceFrame(
  IrSignal signal, {
  int startIndex = 0,
  required int bitCount,
  required int leaderMarkUs,
  required int leaderSpaceUs,
  required int bitMarkUs,
  required int zeroSpaceUs,
  required int oneSpaceUs,
  required int stopMarkUs,
}) {
  final pattern = signal.pattern;
  var index = startIndex;

  void take(String label, int expected) {
    expect(index, lessThan(pattern.length), reason: 'Missing $label');
    expect(pattern[index], expected, reason: '$label at pattern[$index]');
    index++;
  }

  take('leader mark', leaderMarkUs);
  take('leader space', leaderSpaceUs);

  final bits = <int>[];
  for (var bitIndex = 0; bitIndex < bitCount; bitIndex++) {
    take('bit $bitIndex mark', bitMarkUs);
    expect(
      index,
      lessThan(pattern.length),
      reason: 'Missing bit $bitIndex space',
    );
    final space = pattern[index++];
    if (space == zeroSpaceUs) {
      bits.add(0);
    } else if (space == oneSpaceUs) {
      bits.add(1);
    } else {
      fail(
        'Bit $bitIndex has space $space us; expected $zeroSpaceUs (0) or '
        '$oneSpaceUs (1).',
      );
    }
  }
  take('stop mark', stopMarkUs);

  expect(index, lessThan(pattern.length), reason: 'Missing trailing gap');
  final gap = pattern[index++];
  expect(gap, greaterThan(0));

  return DecodedPulseDistanceFrame(
    bits: bits,
    nextIndex: index,
    trailingGapUs: gap,
  );
}

/// Packs transmission-order LSB-first bits into bytes (8 bits per byte).
List<int> bytesFromLsbBits(List<int> bits) {
  expect(bits.length % 8, 0, reason: 'Bit count must be a multiple of 8');
  final bytes = <int>[];
  for (var offset = 0; offset < bits.length; offset += 8) {
    var value = 0;
    for (var bit = 0; bit < 8; bit++) {
      value |= bits[offset + bit] << bit;
    }
    bytes.add(value);
  }
  return bytes;
}

/// Converts a bit list to a value, first bit being the least-significant bit.
int valueFromLsbBits(List<int> bits) {
  var value = 0;
  for (var index = 0; index < bits.length; index++) {
    value |= bits[index] << index;
  }
  return value;
}

/// Converts a bit list to a value, first bit being the most-significant bit.
int valueFromMsbBits(List<int> bits) {
  var value = 0;
  for (final bit in bits) {
    value = (value << 1) | bit;
  }
  return value;
}

void expectValidSignal(IrSignal signal) {
  expect(signal.pattern, isNotEmpty);
  expect(signal.pattern.length.isEven, isTrue);
  expect(signal.pattern.every((duration) => duration > 0), isTrue);
  expect(
    signal.carrierFrequencyHz,
    inInclusiveRange(
      IrSignal.minCarrierFrequencyHz,
      IrSignal.maxCarrierFrequencyHz,
    ),
  );
  expect(signal.protocol, isA<IrProtocol>());
}
