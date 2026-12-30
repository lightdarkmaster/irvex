import '../ir_protocol.dart';
import '../ir_signal.dart';
import 'encoder_validation.dart';
import 'waveform_builder.dart';

/// Sony SIRC (SIRCS) encoder for the 12, 15 and 20-bit variants.
///
/// The frame starts with a 2400 us mark and 600 us space. Every bit is a mark
/// (600 us for 0, 1200 us for 1) followed by a 600 us space. Bits are
/// transmitted LSB-first: 7 command bits, then 5, 8 or 13 address bits.
/// Frames start every 45 ms. Sony receivers normally need at least three
/// frames, so [frames] defaults to 3.
///
/// References:
///  - SB-Projects, Sony SIRC protocol
///  - Flipper firmware, `infrared_protocol_sirc_i.h` (45 ms period, 3 frames)
///  - Righto.com, "Understanding Sony IR remote codes" (STOP example
///    command 0x38, device 0x11, 12-bit)
abstract final class SircEncoder {
  static const int defaultCarrierFrequencyHz = 40000;
  static const int leaderMarkUs = 2400;
  static const int leaderSpaceUs = 600;
  static const int zeroMarkUs = 600;
  static const int oneMarkUs = 1200;
  static const int spaceUs = 600;
  static const int framePeriodUs = 45000;
  static const int commandBits = 7;
  static const int defaultFrames = 3;
  static const Set<int> supportedBitCounts = <int>{12, 15, 20};

  /// Encodes a SIRC signal.
  ///
  /// [bits] selects SIRC-12, SIRC-15 or SIRC-20. [address] must fit in
  /// 5, 8 or 13 bits respectively; [command] is always 7 bits. [frames] is
  /// the total number of complete frames, including the first one.
  static IrSignal encode({
    required int address,
    required int command,
    int bits = 12,
    int frames = defaultFrames,
    int carrierFrequencyHz = defaultCarrierFrequencyHz,
  }) {
    if (!supportedBitCounts.contains(bits)) {
      throw RangeError.value(bits, 'bits', 'Must be 12, 15 or 20.');
    }
    RangeError.checkValueInInterval(
      frames,
      1,
      EncoderValidation.maxRepeats,
      'frames',
    );
    final addressBits = bits - commandBits;
    EncoderValidation.unsignedBits(address, addressBits, 'address');
    EncoderValidation.unsignedBits(command, commandBits, 'command');

    final protocol = switch (bits) {
      12 => IrProtocol.sirc,
      15 => IrProtocol.sirc15,
      20 => IrProtocol.sirc20,
      _ => throw StateError('Unreachable SIRC bit count $bits'),
    };

    final builder = IrWaveformBuilder();
    for (var frame = 0; frame < frames; frame++) {
      final frameStart = builder.totalDurationMicroseconds;
      builder.addMark(leaderMarkUs);
      builder.addSpace(leaderSpaceUs);

      for (var bit = 0; bit < commandBits; bit++) {
        _addBit(builder, (command >> bit) & 1);
      }
      for (var bit = 0; bit < addressBits; bit++) {
        _addBit(builder, (address >> bit) & 1);
      }

      // The final bit space is included in totalDuration, so padToTotal
      // extends it into the inter-frame gap.
      builder.padToTotal(frameStart + framePeriodUs);
    }

    return builder.build(
      carrierFrequencyHz: carrierFrequencyHz,
      protocol: protocol,
    );
  }

  static void _addBit(IrWaveformBuilder builder, int bit) {
    builder.addMark(bit == 1 ? oneMarkUs : zeroMarkUs);
    builder.addSpace(spaceUs);
  }
}
