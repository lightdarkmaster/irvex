import 'package:flutter_test/flutter_test.dart';
import 'package:irvex/core/ir/encoders/samsung_encoder.dart';
import 'package:irvex/core/ir/ir_protocol.dart';
import 'package:irvex/core/ir/ir_signal.dart';

import '../../../helpers/ir_engine_test_helpers.dart';

DecodedPulseDistanceFrame _decodeSamsung(
  IrSignal signal, {
  int startIndex = 0,
}) {
  return readPulseDistanceFrame(
    signal,
    startIndex: startIndex,
    bitCount: 32,
    leaderMarkUs: SamsungEncoder.leaderMarkUs,
    leaderSpaceUs: SamsungEncoder.leaderSpaceUs,
    bitMarkUs: SamsungEncoder.bitMarkUs,
    zeroSpaceUs: SamsungEncoder.zeroSpaceUs,
    oneSpaceUs: SamsungEncoder.oneSpaceUs,
    stopMarkUs: SamsungEncoder.stopMarkUs,
  );
}

void main() {
  test('encodes standard Samsung32 address 0x07 command 0x02', () {
    final signal = SamsungEncoder.encode(address: 0x07, command: 0x02);

    expectValidSignal(signal);
    expect(signal.carrierFrequencyHz, 38000);
    expect(signal.protocol, IrProtocol.samsung);
    expect(signal.pattern.sublist(0, 2), [4500, 4500]);
    expect(signal.pattern.length, 68);
    expect(signal.totalDurationMicroseconds, 108000);

    final frame = _decodeSamsung(signal);
    expect(frame.nextIndex, signal.pattern.length);
    expect(bytesFromLsbBits(frame.bits), [0x07, 0x07, 0x02, 0xFD]);
    // Byte 0x07 LSB-first begins 1,1,1.
    expect(signal.pattern.sublist(2, 8), [560, 1690, 560, 1690, 560, 1690]);
    // 14 ones (3 + 3 + 1 + 7) and 18 zeros in the payload, plus stop mark.
    expect(
      frame.trailingGapUs,
      108000 - 9000 - 32 * 560 - 14 * 1690 - 18 * 560 - 560,
    );
    expect(frame.trailingGapUs, 46780);
  });

  test('encodes a 16-bit address as low byte then high byte', () {
    final signal = SamsungEncoder.encode(address: 0x1234, command: 0x56);
    final frame = _decodeSamsung(signal);

    expect(bytesFromLsbBits(frame.bits), [0x34, 0x12, 0x56, 0xA9]);
    expect(signal.totalDurationMicroseconds, 108000);
  });

  test('always complements the command byte', () {
    final signal = SamsungEncoder.encode(address: 0x00, command: 0xFF);
    final frame = _decodeSamsung(signal);
    expect(bytesFromLsbBits(frame.bits), [0x00, 0x00, 0xFF, 0x00]);
  });

  test('repeats complete frames at 108 ms boundaries', () {
    final signal = SamsungEncoder.encode(
      address: 0x07,
      command: 0x02,
      repeats: 1,
    );

    expect(signal.pattern.length, 136);
    expect(signal.totalDurationMicroseconds, 216000);

    final first = _decodeSamsung(signal);
    final second = _decodeSamsung(signal, startIndex: first.nextIndex);
    expect(first.nextIndex, 68);
    expect(second.nextIndex, signal.pattern.length);
    expect(bytesFromLsbBits(first.bits), [0x07, 0x07, 0x02, 0xFD]);
    expect(second.bits, first.bits);
    expect(second.trailingGapUs, first.trailingGapUs);
  });

  test('rejects values outside the field widths', () {
    expect(
      () => SamsungEncoder.encode(address: 0x10000, command: 0),
      throwsRangeError,
    );
    expect(
      () => SamsungEncoder.encode(address: 0, command: 0x100),
      throwsRangeError,
    );
    expect(
      () => SamsungEncoder.encode(address: 0, command: 0, repeats: -1),
      throwsRangeError,
    );
  });
}
