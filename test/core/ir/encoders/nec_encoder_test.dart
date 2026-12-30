import 'package:flutter_test/flutter_test.dart';
import 'package:irvex/core/ir/encoders/nec_encoder.dart';
import 'package:irvex/core/ir/ir_protocol.dart';
import 'package:irvex/core/ir/ir_signal.dart';

import '../../../helpers/ir_engine_test_helpers.dart';

DecodedPulseDistanceFrame _decodeNec(IrSignal signal, {int startIndex = 0}) {
  return readPulseDistanceFrame(
    signal,
    startIndex: startIndex,
    bitCount: 32,
    leaderMarkUs: NecEncoder.leaderMarkUs,
    leaderSpaceUs: NecEncoder.leaderSpaceUs,
    bitMarkUs: NecEncoder.bitMarkUs,
    zeroSpaceUs: NecEncoder.zeroSpaceUs,
    oneSpaceUs: NecEncoder.oneSpaceUs,
    stopMarkUs: NecEncoder.stopMarkUs,
  );
}

void main() {
  group('standard NEC', () {
    test('encodes the SB-Projects example address 0x59 command 0x16', () {
      // Address 0x59, command 0x16 is the worked example in the ad-notam /
      // Renesas NEC protocol descriptions.
      final signal = NecEncoder.encode(address: 0x59, command: 0x16);

      expectValidSignal(signal);
      expect(signal.carrierFrequencyHz, 38000);
      expect(signal.protocol, IrProtocol.nec);
      expect(signal.pattern.length, 68);
      expect(signal.totalDurationMicroseconds, 110000);
      expect(signal.pattern.sublist(0, 2), [9000, 4500]);
      expect(signal.pattern.sublist(2, 4), [560, 1690]);

      final frame = _decodeNec(signal);
      expect(frame.nextIndex, signal.pattern.length);
      expect(frame.bits, const <int>[
        // 0x59 LSB-first
        1, 0, 0, 1, 1, 0, 1, 0,
        // 0xA6 (~address) LSB-first
        0, 1, 1, 0, 0, 1, 0, 1,
        // 0x16 LSB-first
        0, 1, 1, 0, 1, 0, 0, 0,
        // 0xE9 (~command) LSB-first
        1, 0, 0, 1, 0, 1, 1, 1,
      ]);
      expect(bytesFromLsbBits(frame.bits), [0x59, 0xA6, 0x16, 0xE9]);
      // Leader + 32 marks + 16 one-spaces + 16 zero-spaces + stop = 67,980 us.
      expect(frame.trailingGapUs, 110000 - 67980);
      expect(frame.trailingGapUs, 42020);
    });

    test('uses 560 us space for zero and 1690 us space for one', () {
      final signal = NecEncoder.encode(address: 0x00, command: 0x00);
      final frame = _decodeNec(signal);

      expect(frame.bits.take(8), everyElement(0));
      expect(frame.bits.skip(8).take(8), everyElement(1));
      expect(frame.bits.skip(16).take(8), everyElement(0));
      expect(frame.bits.skip(24).take(8), everyElement(1));
      expect(bytesFromLsbBits(frame.bits), [0x00, 0xFF, 0x00, 0xFF]);
      expect(frame.trailingGapUs, 42020);
    });

    test('all-ones payload still fits the 110 ms frame period', () {
      final signal = NecEncoder.encode(address: 0xFF, command: 0x00);
      // bytes FF 00 00 FF: 16 ones, 16 zeros.
      final frame = _decodeNec(signal);
      expect(frame.trailingGapUs, greaterThan(0));
      expect(signal.totalDurationMicroseconds, 110000);
    });

    test('supports a carrier-frequency override', () {
      final signal = NecEncoder.encode(
        address: 0x04,
        command: 0x08,
        carrierFrequencyHz: 40000,
      );
      expect(signal.carrierFrequencyHz, 40000);
    });

    test('appends dedicated repeat frames at 110 ms spacing', () {
      final signal = NecEncoder.encode(
        address: 0x00,
        command: 0x00,
        repeats: 2,
      );

      expect(signal.pattern.length, 68 + 4 * 2);
      expect(signal.totalDurationMicroseconds, 330000);
      // stop mark, first gap, repeat mark/space/mark, repeat gap, ...
      expect(signal.pattern.sublist(66), [
        560,
        42020,
        9000,
        2250,
        560,
        98190,
        9000,
        2250,
        560,
        98190,
      ]);
    });

    test('rejects fields wider than their protocol slots', () {
      expect(
        () => NecEncoder.encode(address: 0x100, command: 0),
        throwsRangeError,
      );
      expect(
        () => NecEncoder.encode(address: 0, command: 0x100),
        throwsRangeError,
      );
      expect(
        () => NecEncoder.encode(address: 0, command: 0, repeats: -1),
        throwsRangeError,
      );
      expect(
        () => NecEncoder.encode(address: 0, command: 0, repeats: 101),
        throwsRangeError,
      );
    });
  });

  group('extended NEC', () {
    test('sends a 16-bit address with an 8-bit command and inverse', () {
      final signal = NecEncoder.encodeExtended(address: 0x1234, command: 0x56);

      expect(signal.protocol, IrProtocol.necExtended);
      expect(signal.carrierFrequencyHz, 38000);
      expect(signal.totalDurationMicroseconds, 110000);

      final frame = _decodeNec(signal);
      expect(frame.nextIndex, signal.pattern.length);
      expect(bytesFromLsbBits(frame.bits), [0x34, 0x12, 0x56, 0xA9]);
    });

    test('supports the Flipper NECext 16-bit command variant', () {
      // Flipper documentation example: address EE 87 00 00, command 5D A0 00 00.
      final signal = NecEncoder.encodeExtended(
        address: 0x87EE,
        command: 0xA05D,
        sixteenBitCommand: true,
      );

      expect(signal.protocol, IrProtocol.necExtended);
      final frame = _decodeNec(signal);
      expect(bytesFromLsbBits(frame.bits), [0xEE, 0x87, 0x5D, 0xA0]);
      expect(signal.totalDurationMicroseconds, 110000);
    });

    test('rejects values outside the extended field widths', () {
      expect(
        () => NecEncoder.encodeExtended(address: 0x10000, command: 0),
        throwsRangeError,
      );
      expect(
        () => NecEncoder.encodeExtended(address: 0, command: 0x100),
        throwsRangeError,
      );
      expect(
        () => NecEncoder.encodeExtended(
          address: 0,
          command: 0x10000,
          sixteenBitCommand: true,
        ),
        throwsRangeError,
      );
    });
  });
}
