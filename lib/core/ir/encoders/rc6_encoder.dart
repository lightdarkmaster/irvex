import '../ir_protocol.dart';
import '../ir_signal.dart';
import 'encoder_validation.dart';
import 'waveform_builder.dart';

/// Philips RC6 mode 0 encoder.
///
/// RC6 uses Manchester coding with the opposite polarity of RC5 (1 is
/// mark-then-space, 0 is space-then-mark) and a 444 us base unit at 36 kHz.
/// Frame: leader mark 6T, leader space 2T, start bit 1, three mode bits 0,
/// double-width trailer/toggle bit, 8-bit address and 8-bit command (MSB
/// first), then a 6T signal-free time as the trailing off duration.
///
/// References:
///  - SB-Projects, Philips RC-6 protocol (mode 0)
///  - Arduino-IRremote `ir_RC5_RC6.hpp` (T = 444 us, 6T leader and 6T silence)
abstract final class Rc6Encoder {
  static const int defaultCarrierFrequencyHz = 36000;
  static const int unitUs = 444;
  static const int leaderMarkUs = 6 * unitUs;
  static const int leaderSpaceUs = 2 * unitUs;
  static const int trailerHalfUs = 2 * unitUs;
  static const int signalFreeTimeUs = 6 * unitUs;

  /// Encodes one RC6 mode 0 frame.
  ///
  /// [address] and [command] are 8 bits. [toggle] is the double-width trailer
  /// bit; it should flip on each new key press and remain constant on
  /// retransmissions while the key is held.
  static IrSignal encode({
    required int address,
    required int command,
    bool toggle = false,
    int carrierFrequencyHz = defaultCarrierFrequencyHz,
  }) {
    EncoderValidation.unsignedBits(address, 8, 'address');
    EncoderValidation.unsignedBits(command, 8, 'command');

    final builder = IrWaveformBuilder();
    builder.addMark(leaderMarkUs);
    builder.addSpace(leaderSpaceUs);

    // Header: start bit 1, mode bits 000, then the double-width trailer.
    _addBit(builder, 1);
    _addBit(builder, 0);
    _addBit(builder, 0);
    _addBit(builder, 0);
    _addBit(builder, toggle ? 1 : 0, wide: true);

    for (var bit = 7; bit >= 0; bit--) {
      _addBit(builder, (address >> bit) & 1);
    }
    for (var bit = 7; bit >= 0; bit--) {
      _addBit(builder, (command >> bit) & 1);
    }

    builder.addSpace(signalFreeTimeUs);

    return builder.build(
      carrierFrequencyHz: carrierFrequencyHz,
      protocol: IrProtocol.rc6,
    );
  }

  static void _addBit(IrWaveformBuilder builder, int bit, {bool wide = false}) {
    final duration = wide ? trailerHalfUs : unitUs;
    if (bit == 1) {
      builder.addMark(duration);
      builder.addSpace(duration);
    } else {
      builder.addSpace(duration);
      builder.addMark(duration);
    }
  }
}
