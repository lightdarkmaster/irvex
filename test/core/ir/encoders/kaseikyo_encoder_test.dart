import 'package:flutter_test/flutter_test.dart';
import 'package:irvex/core/ir/encoders/kaseikyo_encoder.dart';
import 'package:irvex/core/ir/ir_protocol.dart';
import 'package:irvex/core/ir/ir_signal.dart';

import '../../../helpers/ir_engine_test_helpers.dart';

DecodedPulseDistanceFrame _decodeKaseikyo(
  IrSignal signal, {
  int startIndex = 0,
}) {
  return readPulseDistanceFrame(
    signal,
    startIndex: startIndex,
    bitCount: 48,
    leaderMarkUs: KaseikyoEncoder.leaderMarkUs,
    leaderSpaceUs: KaseikyoEncoder.leaderSpaceUs,
    bitMarkUs: KaseikyoEncoder.bitMarkUs,
    zeroSpaceUs: KaseikyoEncoder.zeroSpaceUs,
    oneSpaceUs: KaseikyoEncoder.oneSpaceUs,
    stopMarkUs: KaseikyoEncoder.stopMarkUs,
  );
}

void main() {
  test('encodes the Panasonic reference address 0xFF1 command 0x76', () {
    // Worked example in Arduino-IRremote ir_Kaseikyo.hpp: vendor 0x2002,
    // address 0xFF1, command 0x76, chronological bytes 02 20 10 FF 76 99.
    final signal = KaseikyoEncoder.encodePanasonic(
      address: 0xFF1,
      command: 0x76,
    );

    expectValidSignal(signal);
    expect(signal.carrierFrequencyHz, 37000);
    expect(signal.protocol, IrProtocol.kaseikyo);
    expect(signal.pattern.length, 100);
    expect(signal.pattern.sublist(0, 2), [3456, 1728]);
    expect(signal.totalDurationMicroseconds, 130000);

    final frame = _decodeKaseikyo(signal);
    expect(frame.nextIndex, signal.pattern.length);
    expect(bytesFromLsbBits(frame.bits), [0x02, 0x20, 0x10, 0xFF, 0x76, 0x99]);
    final bytes = bytesFromLsbBits(frame.bits);
    expect(bytes[5], bytes[2] ^ bytes[3] ^ bytes[4]);
  });

  test('encodes the Flipper-IRDB Panasonic N2QAYB001109 Power signal', () {
    // Flipper-IRDB TVs/Panasonic/N2QAYB001109.ir:
    //   protocol: Kaseikyo, address: 80 02 20 00, command: D0 03 00 00
    // Address bytes 80 02 20 00 decode to 0x00200280, command to 0x3D0.
    final signal = KaseikyoEncoder.encodeFlipper(
      address: 0x00200280,
      command: 0x3D0,
    );

    final frame = _decodeKaseikyo(signal);
    expect(bytesFromLsbBits(frame.bits), [0x02, 0x20, 0x80, 0x00, 0x3D, 0xBD]);
    expect(signal.carrierFrequencyHz, 37000);
  });

  test('computes non-zero vendor parity and data fields from raw fields', () {
    // vendor 0x5AAA has byte 5A / AA XOR = F0, nibble XOR = F.
    // genre1=A, genre2=5, data=0x2AA, id=2.
    final signal = KaseikyoEncoder.encode(
      vendorId: 0x5AAA,
      genre1: 0xA,
      genre2: 0x5,
      id: 0x2,
      data: 0x2AA,
    );

    final frame = _decodeKaseikyo(signal);
    final bytes = bytesFromLsbBits(frame.bits);
    // b2 = genre1(A) << 4 | parity(F), b3 = data[3:0](A) << 4 | genre2(5),
    // b4 = id(2) << 6 | data[9:4](0x2A), b5 = b2 ^ b3 ^ b4.
    expect(bytes, [0xAA, 0x5A, 0xAF, 0xA5, 0xAA, 0xA0]);
    expect(bytes[5], bytes[2] ^ bytes[3] ^ bytes[4]);
  });

  test('repeats full 48-bit frames at 130 ms boundaries', () {
    final signal = KaseikyoEncoder.encodeFlipper(
      address: 0x00200280,
      command: 0x3D0,
      repeats: 1,
    );

    expect(signal.pattern.length, 200);
    expect(signal.totalDurationMicroseconds, 260000);

    final first = _decodeKaseikyo(signal);
    final second = _decodeKaseikyo(signal, startIndex: first.nextIndex);
    expect(first.nextIndex, 100);
    expect(second.nextIndex, signal.pattern.length);
    expect(second.bits, first.bits);
    expect(second.trailingGapUs, first.trailingGapUs);
  });

  test('rejects fields outside their bit widths', () {
    expect(
      () => KaseikyoEncoder.encode(vendorId: 0x10000, data: 0),
      throwsRangeError,
    );
    expect(
      () => KaseikyoEncoder.encode(vendorId: 0, data: 0x400),
      throwsRangeError,
    );
    expect(
      () => KaseikyoEncoder.encode(vendorId: 0, data: 0, genre1: 0x10),
      throwsRangeError,
    );
    expect(
      () => KaseikyoEncoder.encode(vendorId: 0, data: 0, genre2: 0x10),
      throwsRangeError,
    );
    expect(
      () => KaseikyoEncoder.encode(vendorId: 0, data: 0, id: 0x4),
      throwsRangeError,
    );
    expect(
      () => KaseikyoEncoder.encodeFlipper(address: 1 << 26, command: 0),
      throwsRangeError,
    );
    expect(
      () => KaseikyoEncoder.encodeFlipper(address: 0, command: 0x400),
      throwsRangeError,
    );
    expect(
      () => KaseikyoEncoder.encodePanasonic(address: 0x1000, command: 0),
      throwsRangeError,
    );
    expect(
      () => KaseikyoEncoder.encodePanasonic(address: 0, command: 0x100),
      throwsRangeError,
    );
    expect(
      () => KaseikyoEncoder.encode(vendorId: 0, data: 0, repeats: 101),
      throwsRangeError,
    );
  });
}
