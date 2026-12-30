import '../ir_protocol.dart';
import '../ir_signal.dart';
import 'encoder_validation.dart';
import 'waveform_builder.dart';

/// Kaseikyo encoder, including the Panasonic variant (vendor ID 0x2002).
///
/// A frame is 48 bits at 37 kHz: 3456 us leader mark, 1728 us leader space,
/// 48 pulse-distance bits LSB-first (432 us mark; 1296 us space for 1, 432 us
/// space for 0), a 432 us stop mark, and an idle gap to a 130 ms frame period.
///
/// The six on-wire bytes are:
///   0-1: 16-bit vendor ID, low byte first
///   2:   low nibble vendor parity, high nibble genre1
///   3:   low nibble genre2, high nibble data[3:0]
///   4:   low 6 bits data[9:4], high 2 bits id
///   5:   XOR of bytes 2, 3 and 4
///
/// Vendor parity is the XOR of the four nibbles of the vendor ID. This field
/// layout matches Flipper's parsed `Kaseikyo` address/command packing and the
/// Panasonic 12-bit address + 8-bit command convention used by
/// Arduino-IRremote.
///
/// References:
///  - Arduino-IRremote `ir_Kaseikyo.hpp`
///  - Flipper firmware `infrared_decoder_kaseikyo.c` / encoder
///  - hifi-remote.com Panasonic / Kaseikyo IRP notation
abstract final class KaseikyoEncoder {
  static const int defaultCarrierFrequencyHz = 37000;
  static const int defaultVendorId = 0x2002; // Panasonic
  static const int unitUs = 432;
  static const int leaderMarkUs = 8 * unitUs; // 3456
  static const int leaderSpaceUs = 4 * unitUs; // 1728
  static const int bitMarkUs = unitUs;
  static const int zeroSpaceUs = unitUs;
  static const int oneSpaceUs = 3 * unitUs; // 1296
  static const int stopMarkUs = unitUs;
  static const int framePeriodUs = 130000;

  /// Encodes a generic Kaseikyo frame from its decoded fields.
  ///
  /// [vendorId] is 16 bits, [genre1] and [genre2] are 4 bits each, [id] is
  /// 2 bits and [data] is 10 bits. [repeats] appends complete frames at the
  /// 130 ms frame period.
  static IrSignal encode({
    required int vendorId,
    required int data,
    int genre1 = 0,
    int genre2 = 0,
    int id = 0,
    int repeats = 0,
    int carrierFrequencyHz = defaultCarrierFrequencyHz,
  }) {
    EncoderValidation.unsignedBits(vendorId, 16, 'vendorId');
    EncoderValidation.unsignedBits(genre1, 4, 'genre1');
    EncoderValidation.unsignedBits(genre2, 4, 'genre2');
    EncoderValidation.unsignedBits(id, 2, 'id');
    EncoderValidation.unsignedBits(data, 10, 'data');
    EncoderValidation.repeats(repeats);

    final vendorLow = vendorId & 0xFF;
    final vendorHigh = (vendorId >> 8) & 0xFF;
    final vendorXor = vendorLow ^ vendorHigh;
    final vendorParity = (vendorXor ^ (vendorXor >> 4)) & 0x0F;

    final byte2 = (vendorParity & 0x0F) | ((genre1 & 0x0F) << 4);
    final byte3 = (genre2 & 0x0F) | ((data & 0x0F) << 4);
    final byte4 = ((id & 0x03) << 6) | ((data >> 4) & 0x3F);
    final byte5 = byte2 ^ byte3 ^ byte4;

    final payloadBytes = <int>[
      vendorLow,
      vendorHigh,
      byte2,
      byte3,
      byte4,
      byte5,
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
      protocol: IrProtocol.kaseikyo,
    );
  }

  /// Encodes the Flipper `.ir` parsed `Kaseikyo` address and command packing.
  ///
  /// [address] is 26 bits: `(id << 24) | (vendorId << 8) | (genre1 << 4) |
  /// genre2`. [command] is the 10-bit data field. Flipper stores both as four
  /// little-endian bytes in `.ir` files.
  static IrSignal encodeFlipper({
    required int address,
    required int command,
    int repeats = 0,
    int carrierFrequencyHz = defaultCarrierFrequencyHz,
  }) {
    EncoderValidation.unsignedBits(address, 26, 'address');
    EncoderValidation.unsignedBits(command, 10, 'command');
    return encode(
      vendorId: (address >> 8) & 0xFFFF,
      genre1: (address >> 4) & 0x0F,
      genre2: address & 0x0F,
      id: (address >> 24) & 0x03,
      data: command,
      repeats: repeats,
      carrierFrequencyHz: carrierFrequencyHz,
    );
  }

  /// Encodes Panasonic using its 12-bit Kaseikyo [address], 8-bit [command]
  /// and vendor ID 0x2002.
  ///
  /// The 12-bit address packs the 4-bit genre1/genre2 fields and four data
  /// bits; the command supplies the other six data bits and the 2-bit id. The
  /// layout is compatible with Arduino-IRremote `sendKaseikyo(address,
  /// command, vendorCode)`.
  static IrSignal encodePanasonic({
    required int address,
    required int command,
    int vendorId = defaultVendorId,
    int repeats = 0,
    int carrierFrequencyHz = defaultCarrierFrequencyHz,
  }) {
    EncoderValidation.unsignedBits(address, 12, 'address');
    EncoderValidation.unsignedBits(command, 8, 'command');
    EncoderValidation.unsignedBits(vendorId, 16, 'vendorId');

    final genre1 = address & 0x0F;
    final genre2 = (address >> 4) & 0x0F;
    final data = ((address >> 8) & 0x0F) | ((command & 0x3F) << 4);
    final id = (command >> 6) & 0x03;

    return encode(
      vendorId: vendorId,
      genre1: genre1,
      genre2: genre2,
      id: id,
      data: data,
      repeats: repeats,
      carrierFrequencyHz: carrierFrequencyHz,
    );
  }
}
