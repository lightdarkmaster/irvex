import 'package:flutter_test/flutter_test.dart';
import 'package:irvex/core/ir/encoders/rc5_encoder.dart';
import 'package:irvex/core/ir/ir_protocol.dart';
import 'package:irvex/core/ir/ir_signal.dart';

import '../../../helpers/ir_engine_test_helpers.dart';

class _Rc5Decoded {
  const _Rc5Decoded({
    required this.s1,
    required this.s2,
    required this.toggle,
    required this.address,
    required this.command,
  });

  final int s1;
  final int s2;
  final bool toggle;
  final int address;
  final int command;
}

/// Reconstructs the 28 Manchester half-bits of a single RC5 frame. RC5 is
/// space-then-mark for 1 and mark-then-space for 0; S1's leading space is
/// implicit, so it is prepended before reading the waveform.
_Rc5Decoded _decodeSingleRc5Frame(IrSignal signal, {int startIndex = 0}) {
  const unit = Rc5Encoder.halfBitUs;
  final levels = <int>[0]; // implicit first half of S1 (space)
  var index = startIndex;
  while (levels.length < 28) {
    expect(
      index,
      lessThan(signal.pattern.length),
      reason: 'RC5 frame too short',
    );
    final duration = signal.pattern[index];
    final isMark = (index - startIndex).isEven;
    final units = duration ~/ unit;
    final remainder = duration % unit;
    final needed = 28 - levels.length;
    if (levels.length + units < 28) {
      expect(
        remainder,
        0,
        reason: 'Unexpected partial half-bit at index $index',
      );
    }
    final take = units < needed ? units : needed;
    levels.addAll(List<int>.filled(take, isMark ? 1 : 0));
    index++;
  }
  expect(levels, hasLength(28));

  final bits = <int>[];
  for (var bit = 0; bit < 14; bit++) {
    final first = levels[bit * 2];
    final second = levels[bit * 2 + 1];
    if (first == 0 && second == 1) {
      bits.add(1);
    } else if (first == 1 && second == 0) {
      bits.add(0);
    } else {
      fail('Invalid Manchester pair at bit $bit: $first$second');
    }
  }
  final s1 = bits[0];
  final s2 = bits[1];
  final toggle = bits[2] == 1;
  final address = valueFromMsbBits(bits.sublist(3, 8));
  var command = valueFromMsbBits(bits.sublist(8, 14));
  if (s2 == 0) {
    command |= 0x40;
  }
  return _Rc5Decoded(
    s1: s1,
    s2: s2,
    toggle: toggle,
    address: address,
    command: command,
  );
}

void main() {
  test('encodes the SB-Projects RC5 example command 0x35 address 0x05', () {
    final signal = Rc5Encoder.encode(address: 0x05, command: 0x35);

    expectValidSignal(signal);
    expect(signal.carrierFrequencyHz, 36000);
    expect(signal.protocol, IrProtocol.rc5);
    expect(signal.totalDurationMicroseconds, 113792);
    expect(signal.pattern.length, 20);
    expect(signal.pattern, const <int>[
      889,
      889,
      1778,
      889,
      889,
      889,
      889,
      1778,
      1778,
      1778,
      889,
      889,
      889,
      889,
      1778,
      1778,
      1778,
      1778,
      889,
      89789,
    ]);

    final decoded = _decodeSingleRc5Frame(signal);
    expect(decoded.s1, 1);
    expect(decoded.s2, 1);
    expect(decoded.toggle, isFalse);
    expect(decoded.address, 0x05);
    expect(decoded.command, 0x35);
  });

  test('toggle changes the transmitted toggle bit without changing period', () {
    final withZero = Rc5Encoder.encode(
      address: 0x05,
      command: 0x35,
      toggle: false,
    );
    final withOne = Rc5Encoder.encode(
      address: 0x05,
      command: 0x35,
      toggle: true,
    );

    expect(withOne.pattern, isNot(withZero.pattern));
    expect(
      withOne.totalDurationMicroseconds,
      withZero.totalDurationMicroseconds,
    );
    expect(_decodeSingleRc5Frame(withZero).toggle, isFalse);
    expect(_decodeSingleRc5Frame(withOne).toggle, isTrue);
    expect(_decodeSingleRc5Frame(withOne).address, 0x05);
    expect(_decodeSingleRc5Frame(withOne).command, 0x35);
  });

  test('supports RC5X with 7-bit command and inverted S2 field bit', () {
    final signal = Rc5Encoder.encode(
      address: 0x11,
      command: 0x75,
      toggle: true,
    );

    expect(signal.protocol, IrProtocol.rc5x);
    expect(signal.totalDurationMicroseconds, 113792);
    final decoded = _decodeSingleRc5Frame(signal);
    expect(decoded.s1, 1);
    expect(decoded.s2, 0);
    expect(decoded.toggle, isTrue);
    expect(decoded.address, 0x11);
    expect(decoded.command, 0x75);
  });

  test('command 0x40 uses RC5X with S2 = 0', () {
    final signal = Rc5Encoder.encode(address: 0x00, command: 0x40);
    expect(signal.protocol, IrProtocol.rc5x);
    final decoded = _decodeSingleRc5Frame(signal);
    expect(decoded.s2, 0);
    expect(decoded.command, 0x40);
  });

  test('repeats complete frames at the 128 half-bit period', () {
    final single = Rc5Encoder.encode(address: 0x00, command: 0x00);
    final repeated = Rc5Encoder.encode(
      address: 0x00,
      command: 0x00,
      repeats: 2,
    );

    expect(repeated.totalDurationMicroseconds, 113792 * 3);
    expect(repeated.pattern.length, single.pattern.length * 3);
    expect(repeated.pattern.sublist(0, single.pattern.length), single.pattern);
    expect(
      repeated.pattern.sublist(
        single.pattern.length,
        single.pattern.length * 2,
      ),
      single.pattern,
    );
    expect(repeated.pattern.sublist(single.pattern.length * 2), single.pattern);
  });

  test('rejects fields outside the RC5 address/command widths', () {
    expect(
      () => Rc5Encoder.encode(address: 0x20, command: 0),
      throwsRangeError,
    );
    expect(
      () => Rc5Encoder.encode(address: 0, command: 0x80),
      throwsRangeError,
    );
    expect(
      () => Rc5Encoder.encode(address: 0, command: 0, repeats: -1),
      throwsRangeError,
    );
  });
}
