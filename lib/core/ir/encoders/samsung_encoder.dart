import '../ir_protocol.dart';
import '../ir_signal.dart';
import 'encoder_validation.dart';
import 'waveform_builder.dart';

/// Samsung32 encoder.
///
/// Frame: 4.5 ms leader mark, 4.5 ms leader space, 32 pulse-distance bits
/// LSB-first, 560 us stop mark, idle gap to a 108 ms frame period.
///
/// Byte order: address low, address high (the address byte repeated when
/// [address] is 8-bit), command, inverted command.
///
/// References:
///  - Arduino-IRremote `ir_Samsung.hpp`
///  - Flipper firmware Samsung32 protocol description
///  - Flipper `.ir` format protocol table (Samsung32)
abstract final class SamsungEncoder {
  static const int defaultCarrierFrequencyHz = 38000;
  static const int leaderMarkUs = 4500;
  static const int leaderSpaceUs = 4500;
  static const int bitMarkUs = 560;
  static const int zeroSpaceUs = 560;
  static const int oneSpaceUs = 1690;
  static const int stopMarkUs = 560;
  static const int framePeriodUs = 108000;

  /// Encodes a Samsung32 frame.
  ///
  /// An 8-bit [address] is transmitted twice, as Samsung TVs expect. A 16-bit
  /// address is split into low and high bytes. [command] is always 8 bits
  /// followed by its inverse. [repeats] appends full retransmissions, each
  /// starting at the next 108 ms frame boundary.
  static IrSignal encode({
    required int address,
    required int command,
    int repeats = 0,
    int carrierFrequencyHz = defaultCarrierFrequencyHz,
  }) {
    EncoderValidation.unsignedBits(address, 16, 'address');
    EncoderValidation.unsignedBits(command, 8, 'command');
    EncoderValidation.repeats(repeats);

    final addressLow = address & 0xFF;
    final addressHigh = address <= 0xFF ? address : (address >> 8) & 0xFF;
    final payloadBytes = <int>[
      addressLow,
      addressHigh,
      command,
      command ^ 0xFF,
    ];

    final builder = IrWaveformBuilder();
    for (var frame = 0; frame <= repeats; frame++) {
      final frameStart = builder.totalDurationMicroseconds;
      builder.addMark(leaderMarkUs);
      builder.addSpace(leaderSpaceUs);
      for (final byte in payloadBytes) {
        for (var bit = 0; bit < 8; bit++) {
          builder.addMark(bitMarkUs);
          builder.addSpace(((byte >> bit) & 1) == 1 ? oneSpaceUs : zeroSpaceUs);
        }
      }
      builder.addMark(stopMarkUs);
      builder.padToTotal(frameStart + framePeriodUs);
    }

    return builder.build(
      carrierFrequencyHz: carrierFrequencyHz,
      protocol: IrProtocol.samsung,
    );
  }
}
