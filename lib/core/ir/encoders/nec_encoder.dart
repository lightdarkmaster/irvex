import '../ir_protocol.dart';
import '../ir_signal.dart';
import 'encoder_validation.dart';
import 'waveform_builder.dart';

/// NEC and extended NEC encoder.
///
/// Standard NEC sends four bytes least-significant bit first:
/// address, inverted address, command, inverted command.
///
/// Extended NEC uses the second byte as the high address byte (16-bit
/// address, 8-bit command, inverted command). Flipper's `NECext` format uses
/// an arbitrary 16-bit fourth byte instead; set [sixteenBitCommand] to `true`
/// for that variant.
///
/// References:
///  - Renesas AN-1184, "Remote Control IR Receiver/Decoder"
///  - SB-Projects, NEC protocol
///  - Flipper firmware, NEC encoder timing constants (110 ms period)
abstract final class NecEncoder {
  static const int defaultCarrierFrequencyHz = 38000;
  static const int leaderMarkUs = 9000;
  static const int leaderSpaceUs = 4500;
  static const int bitMarkUs = 560;
  static const int zeroSpaceUs = 560;
  static const int oneSpaceUs = 1690;
  static const int stopMarkUs = 560;
  static const int repeatSpaceUs = 2250;
  static const int framePeriodUs = 110000;

  /// Encodes standard NEC: 8-bit [address] and 8-bit [command].
  ///
  /// [repeats] appends that many dedicated NEC repeat frames (9 ms mark,
  /// 2.25 ms space, 560 us mark) at the 110 ms frame period.
  static IrSignal encode({
    required int address,
    required int command,
    int repeats = 0,
    int carrierFrequencyHz = defaultCarrierFrequencyHz,
  }) {
    EncoderValidation.unsignedBits(address, 8, 'address');
    EncoderValidation.unsignedBits(command, 8, 'command');
    EncoderValidation.repeats(repeats);

    return _encodePayloadBytes(
      <int>[address, address ^ 0xFF, command, command ^ 0xFF],
      repeats: repeats,
      carrierFrequencyHz: carrierFrequencyHz,
      protocol: IrProtocol.nec,
    );
  }

  /// Encodes extended NEC with a 16-bit [address].
  ///
  /// With [sixteenBitCommand] false (default), [command] is 8 bits followed by
  /// its inverse, matching the standard extended NEC protocol. With
  /// [sixteenBitCommand] true, all 16 bits of [command] are sent verbatim in
  /// bytes 3 and 4 (low byte first), matching Flipper's `NECext`.
  static IrSignal encodeExtended({
    required int address,
    required int command,
    bool sixteenBitCommand = false,
    int repeats = 0,
    int carrierFrequencyHz = defaultCarrierFrequencyHz,
  }) {
    EncoderValidation.unsignedBits(address, 16, 'address');
    EncoderValidation.repeats(repeats);

    final int commandLow;
    final int commandHigh;
    if (sixteenBitCommand) {
      EncoderValidation.unsignedBits(command, 16, 'command');
      commandLow = command & 0xFF;
      commandHigh = (command >> 8) & 0xFF;
    } else {
      EncoderValidation.unsignedBits(command, 8, 'command');
      commandLow = command;
      commandHigh = command ^ 0xFF;
    }

    return _encodePayloadBytes(
      <int>[address & 0xFF, (address >> 8) & 0xFF, commandLow, commandHigh],
      repeats: repeats,
      carrierFrequencyHz: carrierFrequencyHz,
      protocol: IrProtocol.necExtended,
    );
  }

  static IrSignal _encodePayloadBytes(
    List<int> payloadBytes, {
    required int repeats,
    required int carrierFrequencyHz,
    required IrProtocol protocol,
  }) {
    final builder = IrWaveformBuilder();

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

    for (var repeat = 0; repeat < repeats; repeat++) {
      final repeatStart = builder.totalDurationMicroseconds;
      builder.addMark(leaderMarkUs);
      builder.addSpace(repeatSpaceUs);
      builder.addMark(bitMarkUs);
      builder.padToTotal(repeatStart + framePeriodUs);
    }

    return builder.build(
      carrierFrequencyHz: carrierFrequencyHz,
      protocol: protocol,
    );
  }
}
