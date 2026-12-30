import '../ir_protocol.dart';
import '../ir_signal.dart';
import 'encoder_validation.dart';
import 'waveform_builder.dart';

/// Philips RC5 encoder, including the 7-bit RC5X command extension.
///
/// RC5 is Manchester coded at 36 kHz with an 889 us half-bit. A logical 1 is
/// space-then-mark, a logical 0 is mark-then-space. The 14 transmitted bits
/// are S1 (always 1), S2 (1 for RC5, inverted command bit 6 for RC5X), toggle,
/// 5-bit address and 6-bit command, all MSB-first. A full frame repeats about
/// every 113.8 ms while a key is held.
///
/// The initial idle half-bit of S1 is not observable as a mark, so the
/// generated pattern starts at the first mark (S1's second half). When
/// repeated, the mark-to-mark frame spacing is still one 113.8 ms period.
///
/// References:
///  - SB-Projects, Philips RC-5 protocol
///  - Vishay "Data Formats for IR Remote Control", RC5 section
///  - Arduino-IRremote `ir_RC5_RC6.hpp`
abstract final class Rc5Encoder {
  static const int defaultCarrierFrequencyHz = 36000;
  static const int halfBitUs = 889;
  static const int bitsPerFrame = 14;
  static const int framePeriodUs = 113792; // 128 * 889

  /// Encodes an RC5 or RC5X frame.
  ///
  /// [address] is 5 bits. [command] is 6 bits for RC5 or 7 bits for RC5X; when
  /// bit 6 is set, S2 is transmitted as 0 (the inverted seventh command bit).
  /// [toggle] should flip on each new key press and stay constant on repeats.
  /// [repeats] appends that many additional frames at 113.792 ms spacing.
  static IrSignal encode({
    required int address,
    required int command,
    bool toggle = false,
    int repeats = 0,
    int carrierFrequencyHz = defaultCarrierFrequencyHz,
  }) {
    EncoderValidation.unsignedBits(address, 5, 'address');
    EncoderValidation.unsignedBits(command, 7, 'command');
    EncoderValidation.repeats(repeats);

    final protocol = command > 0x3F ? IrProtocol.rc5x : IrProtocol.rc5;
    final builder = IrWaveformBuilder();

    for (var frame = 0; frame <= repeats; frame++) {
      final frameStart = builder.totalDurationMicroseconds;
      _addFrame(builder, address: address, command: command, toggle: toggle);
      builder.padToTotal(frameStart + framePeriodUs);
    }

    return builder.build(
      carrierFrequencyHz: carrierFrequencyHz,
      protocol: protocol,
    );
  }

  static void _addFrame(
    IrWaveformBuilder builder, {
    required int address,
    required int command,
    required bool toggle,
  }) {
    final isRc5x = command > 0x3F;
    final bits = <int>[
      1, // S1
      isRc5x ? 0 : 1, // S2; RC5X reuses it as inverted command bit 6
      toggle ? 1 : 0,
      for (var bit = 4; bit >= 0; bit--) (address >> bit) & 1,
      for (var bit = 5; bit >= 0; bit--) (command >> bit) & 1,
    ];

    // S1 is space-then-mark. Its leading space happens before the first
    // observable mark, so skip exactly that half-bit. Every following half is
    // appended in order and the builder merges equal adjacent levels.
    var skipLeadingSpace = true;
    for (final bit in bits) {
      final firstIsMark = bit == 0;
      for (var half = 0; half < 2; half++) {
        final isMark = half == 0 ? firstIsMark : !firstIsMark;
        if (skipLeadingSpace) {
          skipLeadingSpace = false;
          continue;
        }
        if (isMark) {
          builder.addMark(halfBitUs);
        } else {
          builder.addSpace(halfBitUs);
        }
      }
    }
  }
}
