import 'package:flutter_test/flutter_test.dart';
import 'package:irvex/core/ir/encoders/rc6_encoder.dart';
import 'package:irvex/core/ir/ir_protocol.dart';
import 'package:irvex/core/ir/ir_signal.dart';

import '../../../helpers/ir_engine_test_helpers.dart';

class _Rc6Decoded {
  const _Rc6Decoded({
    required this.startBit,
    required this.mode,
    required this.toggle,
    required this.address,
    required this.command,
  });

  final int startBit;
  final int mode;
  final bool toggle;
  final int address;
  final int command;
}

/// Decodes an RC6 mode-0 frame from its half-bit levels, opposite to RC5:
/// 1 = mark then space, 0 = space then mark. The trailer is four half-units
/// long (2T+2T) instead of two.
_Rc6Decoded _decodeRc6(IrSignal signal) {
  const unit = Rc6Encoder.unitUs;
  final pattern = signal.pattern;
  expect(pattern[0], Rc6Encoder.leaderMarkUs);
  expect(pattern[1], Rc6Encoder.leaderSpaceUs);

  // RC6 has 20 normal bit-pairs and one double-width trailer: 44 half-units
  // after the leader. The trailing signal-free time may be merged into the
  // final off run.
  final levels = <int>[];
  var index = 2;
  while (levels.length < 44) {
    expect(index, lessThan(pattern.length), reason: 'RC6 frame too short');
    final duration = pattern[index];
    final isMark = index.isEven;
    final units = duration ~/ unit;
    expect(units, greaterThan(0), reason: 'RC6 run at $index shorter than 1T');
    final needed = 44 - levels.length;
    final take = units < needed ? units : needed;
    levels.addAll(List<int>.filled(take, isMark ? 1 : 0));
    index++;
  }

  int readNormalBit(int levelIndex) {
    final first = levels[levelIndex];
    final second = levels[levelIndex + 1];
    if (first == 1 && second == 0) {
      return 1;
    }
    if (first == 0 && second == 1) {
      return 0;
    }
    fail('Invalid RC6 Manchester pair at half-bit $levelIndex: $first$second');
  }

  final headerBits = <int>[
    readNormalBit(0),
    readNormalBit(2),
    readNormalBit(4),
    readNormalBit(6),
  ];
  // Trailer: two halves for the first half of the bit, then two for the rest.
  final trailerFirst = levels.sublist(8, 10);
  final trailerSecond = levels.sublist(10, 12);
  expect(trailerFirst.toSet(), hasLength(1));
  expect(trailerSecond.toSet(), hasLength(1));
  expect(trailerFirst.first, isNot(trailerSecond.first));
  final trailerBit = trailerFirst.first == 1 ? 1 : 0;

  final payload = <int>[
    for (var levelIndex = 12; levelIndex < 44; levelIndex += 2)
      readNormalBit(levelIndex),
  ];
  expect(payload, hasLength(16));

  return _Rc6Decoded(
    startBit: headerBits[0],
    mode: valueFromMsbBits(headerBits.sublist(1)),
    toggle: trailerBit == 1,
    address: valueFromMsbBits(payload.sublist(0, 8)),
    command: valueFromMsbBits(payload.sublist(8, 16)),
  );
}

void main() {
  test('encodes mode 0 header, address and command at 36 kHz', () {
    final signal = Rc6Encoder.encode(address: 0xF1, command: 0x76);

    expectValidSignal(signal);
    expect(signal.carrierFrequencyHz, 36000);
    expect(signal.protocol, IrProtocol.rc6);
    expect(signal.pattern[0], 2664); // 6T leader mark
    expect(signal.pattern[1], 888); // 2T leader space
    expect(signal.pattern.last, greaterThanOrEqualTo(2664)); // 6T silence
    expect(signal.totalDurationMicroseconds, 52 * 444 + 6 * 444);

    final decoded = _decodeRc6(signal);
    expect(decoded.startBit, 1);
    expect(decoded.mode, 0);
    expect(decoded.toggle, isFalse);
    expect(decoded.address, 0xF1);
    expect(decoded.command, 0x76);
  });

  test('encodes all-zero data with the expected Manchester runs', () {
    final signal = Rc6Encoder.encode(
      address: 0x00,
      command: 0x00,
      toggle: false,
    );

    // Leader mark/space, start bit 1 (mark, space), first mode bit 0 merges
    // its leading space with the start bit's space => 2T space.
    expect(signal.pattern.sublist(0, 4), [2664, 888, 444, 888]);
    expect(signal.totalDurationMicroseconds, 25752);
    final decoded = _decodeRc6(signal);
    expect(decoded.address, 0x00);
    expect(decoded.command, 0x00);
    expect(decoded.toggle, isFalse);
  });

  test('encodes MSB-first address and command with toggle trailer', () {
    final cases = <({int address, int command, bool toggle})>[
      (address: 0xFF, command: 0xFF, toggle: true),
      (address: 0xA5, command: 0x5A, toggle: true),
      (address: 0x01, command: 0x80, toggle: false),
      (address: 0x80, command: 0x01, toggle: true),
    ];

    for (final testCase in cases) {
      final signal = Rc6Encoder.encode(
        address: testCase.address,
        command: testCase.command,
        toggle: testCase.toggle,
      );
      expect(signal.totalDurationMicroseconds, 25752);
      final decoded = _decodeRc6(signal);
      expect(decoded.startBit, 1);
      expect(decoded.mode, 0);
      expect(decoded.toggle, testCase.toggle);
      expect(decoded.address, testCase.address);
      expect(decoded.command, testCase.command);
    }
  });

  test('toggle trailer is double width and merges into 3T runs', () {
    final toggleZero = Rc6Encoder.encode(
      address: 0x00,
      command: 0x00,
      toggle: false,
    );
    final toggleOne = Rc6Encoder.encode(
      address: 0x00,
      command: 0x00,
      toggle: true,
    );

    // Leader mark/space, start bit 1, mode bits 000.
    const headerPrefix = <int>[2664, 888, 444, 888, 444, 444, 444, 444];
    // Toggle 0: 2T space + 2T mark, then address zero bits (T space/T mark).
    expect(toggleZero.pattern.sublist(0, 11), [
      ...headerPrefix,
      444, // third mode bit's mark
      888, // 2T trailer space
      888, // 2T trailer mark
    ]);
    // Toggle 1: 2T mark merges with the preceding T mark (3T = 1332 us),
    // and its 2T space merges with the following address zero's T space.
    expect(toggleOne.pattern.sublist(0, 11), [
      ...headerPrefix,
      1332, // 3T mark (mode bit mark + trailer mark)
      1332, // 3T space (trailer space + first address space)
      444, // first address mark
    ]);
    expect(toggleOne.totalDurationMicroseconds, 25752);
    expect(_decodeRc6(toggleZero).toggle, isFalse);
    expect(_decodeRc6(toggleOne).toggle, isTrue);
  });

  test('rejects values outside the 8-bit address/command fields', () {
    expect(
      () => Rc6Encoder.encode(address: 0x100, command: 0),
      throwsRangeError,
    );
    expect(() => Rc6Encoder.encode(address: 0, command: -1), throwsRangeError);
  });
}
