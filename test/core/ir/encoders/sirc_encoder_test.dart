import 'package:flutter_test/flutter_test.dart';
import 'package:irvex/core/ir/encoders/sirc_encoder.dart';
import 'package:irvex/core/ir/ir_protocol.dart';
import 'package:irvex/core/ir/ir_signal.dart';

import '../../../helpers/ir_engine_test_helpers.dart';

/// Decodes every SIRC frame in [signal] from mark widths.
List<List<int>> _decodeSirc(
  IrSignal signal, {
  required int bits,
  required int frames,
}) {
  final pattern = signal.pattern;
  final entriesPerFrame = 2 + bits * 2;
  expect(pattern.length, entriesPerFrame * frames);
  final result = <List<int>>[];

  for (var frame = 0; frame < frames; frame++) {
    final offset = frame * entriesPerFrame;
    expect(pattern[offset], SircEncoder.leaderMarkUs);
    expect(pattern[offset + 1], SircEncoder.leaderSpaceUs);

    final frameBits = <int>[];
    for (var bit = 0; bit < bits; bit++) {
      final mark = pattern[offset + 2 + bit * 2];
      if (mark == SircEncoder.zeroMarkUs) {
        frameBits.add(0);
      } else if (mark == SircEncoder.oneMarkUs) {
        frameBits.add(1);
      } else {
        fail('Frame $frame bit $bit has unexpected mark width $mark us.');
      }
      if (bit != bits - 1) {
        expect(pattern[offset + 3 + bit * 2], SircEncoder.spaceUs);
      } else {
        // Every frame's final bit space is extended into the inter-frame gap.
        expect(pattern[offset + 3 + bit * 2], greaterThan(SircEncoder.spaceUs));
      }
    }
    result.add(frameBits);
  }
  return result;
}

List<int> _expectedChronologicalBits(int address, int command, int bits) {
  final commandBits = [for (var bit = 0; bit < 7; bit++) (command >> bit) & 1];
  final addressBits = [
    for (var bit = 0; bit < bits - 7; bit++) (address >> bit) & 1,
  ];
  return [...commandBits, ...addressBits];
}

void main() {
  test('encodes the Righto STOP example for 12-bit SIRC (device 0x11, command 0x38)', () {
    // Righto.com's CD STOP example: 12 transmitted bits are 000111010001
    // (device 17, command 56), sent at 40 kHz.
    final signal = SircEncoder.encode(
      address: 0x11,
      command: 0x38,
      bits: 12,
      frames: 1,
    );

    expectValidSignal(signal);
    expect(signal.carrierFrequencyHz, 40000);
    expect(signal.protocol, IrProtocol.sirc);
    expect(signal.totalDurationMicroseconds, 45000);
    expect(signal.pattern.length, 26);
    expect(signal.pattern.sublist(0, 2), [2400, 600]);

    final frames = _decodeSirc(signal, bits: 12, frames: 1);
    expect(frames.single, const <int>[0, 0, 0, 1, 1, 1, 0, 1, 0, 0, 0, 1]);
    expect(frames.single, _expectedChronologicalBits(0x11, 0x38, 12));
    expect(valueFromMsbBits(frames.single), 0x1D1);
    // 5 one-marks at 1200 us, 7 zero-marks at 600 us.
    expect(signal.pattern.sublist(0, 25), <int>[
      2400,
      600,
      600,
      600,
      600,
      600,
      600,
      600,
      1200,
      600,
      1200,
      600,
      1200,
      600,
      600,
      600,
      1200,
      600,
      600,
      600,
      600,
      600,
      600,
      600,
      1200,
    ]);
    // Frame active time = 20,400 us; remaining idle 24,600 us merges with
    // the last bit's 600 us space, so the final off run is 25,200 us.
    expect(signal.pattern.last, 25200);
  });

  test('defaults to three frames of 45 ms each', () {
    final signal = SircEncoder.encode(address: 0x11, command: 0x38);

    expect(signal.totalDurationMicroseconds, 135000);
    expect(signal.pattern.length, 78);
    final frames = _decodeSirc(signal, bits: 12, frames: 3);
    expect(frames, hasLength(3));
    for (final frame in frames) {
      expect(frame, frames.first);
    }
    // Each frame starts at the next 45 ms boundary.
    for (var frameOffset = 0; frameOffset < 3; frameOffset++) {
      expect(signal.pattern[frameOffset * 26], 2400);
    }
  });

  test('encodes 15-bit SIRC with an 8-bit address', () {
    final signal = SircEncoder.encode(
      address: 0xAB,
      command: 0x55,
      bits: 15,
      frames: 1,
    );

    expect(signal.protocol, IrProtocol.sirc15);
    expect(signal.totalDurationMicroseconds, 45000);
    expect(signal.pattern.length, 32);
    final frames = _decodeSirc(signal, bits: 15, frames: 1);
    expect(frames.single, _expectedChronologicalBits(0xAB, 0x55, 15));
  });

  test('encodes 20-bit SIRC with a 13-bit address', () {
    final signal = SircEncoder.encode(
      address: 0x1ABC,
      command: 0x7F,
      bits: 20,
      frames: 1,
    );

    expect(signal.protocol, IrProtocol.sirc20);
    expect(signal.totalDurationMicroseconds, 45000);
    expect(signal.pattern.length, 42);
    final frames = _decodeSirc(signal, bits: 20, frames: 1);
    expect(frames.single, _expectedChronologicalBits(0x1ABC, 0x7F, 20));
    expect(valueFromLsbBits(frames.single.skip(7).toList()), 0x1ABC);
    expect(valueFromLsbBits(frames.single.take(7).toList()), 0x7F);
  });

  test('all-ones 20-bit frame still fits the 45 ms period', () {
    final signal = SircEncoder.encode(
      address: 0x1FFF,
      command: 0x7F,
      bits: 20,
      frames: 1,
    );
    expect(signal.totalDurationMicroseconds, 45000);
    expect(signal.pattern.last, 6600); // 600 us bit space + 6000 us idle.
  });

  test('rejects invalid bit counts, addresses, commands and frame counts', () {
    expect(
      () => SircEncoder.encode(address: 0, command: 0, bits: 13),
      throwsRangeError,
    );
    expect(
      () => SircEncoder.encode(address: 0x20, command: 0, bits: 12),
      throwsRangeError,
    );
    expect(
      () => SircEncoder.encode(address: 0x100, command: 0, bits: 15),
      throwsRangeError,
    );
    expect(
      () => SircEncoder.encode(address: 0x2000, command: 0, bits: 20),
      throwsRangeError,
    );
    expect(
      () => SircEncoder.encode(address: 0, command: 0x80, bits: 12),
      throwsRangeError,
    );
    expect(
      () => SircEncoder.encode(address: 0, command: 0, frames: 0),
      throwsRangeError,
    );
    expect(
      () => SircEncoder.encode(address: 0, command: 0, frames: 101),
      throwsRangeError,
    );
  });
}
