import 'package:flutter_test/flutter_test.dart';
import 'package:irvex/core/ir/ac/ac_state.dart';
import 'package:irvex/core/ir/encoders/midea_ac_encoder.dart';
import 'package:irvex/core/ir/ir_protocol.dart';
import 'package:irvex/core/ir/ir_signal.dart';

import '../../../helpers/ir_engine_test_helpers.dart';

class _DecodedMideaMessage {
  const _DecodedMideaMessage({
    required this.bytes,
    required this.nextIndex,
    required this.trailingGapUs,
  });

  final List<int> bytes;
  final int nextIndex;
  final int trailingGapUs;
}

_DecodedMideaMessage _decodeMessage(
  IrSignal signal, {
  int startIndex = 0,
  bool inverted = false,
}) {
  final pattern = signal.pattern;
  var i = startIndex;

  List<int> readFrame() {
    expect(pattern[i++], MideaAcEncoder.headerMarkUs);
    expect(pattern[i++], MideaAcEncoder.headerSpaceUs);
    final bytes = <int>[];
    for (var byteIndex = 0; byteIndex < 6; byteIndex++) {
      var value = 0;
      for (var bit = 0; bit < 8; bit++) {
        expect(pattern[i++], MideaAcEncoder.bitMarkUs);
        final space = pattern[i++];
        if (space == MideaAcEncoder.oneSpaceUs) {
          value = (value << 1) | 1;
        } else if (space == MideaAcEncoder.zeroSpaceUs) {
          value = value << 1;
        } else {
          fail('Unexpected Midea bit space $space us');
        }
      }
      bytes.add(value);
    }
    expect(pattern[i++], MideaAcEncoder.bitMarkUs); // footer mark
    return bytes;
  }

  final normal = readFrame();
  expect(pattern[i++], MideaAcEncoder.interFrameGapUs);
  final invertedFrame = readFrame();
  final gap = pattern[i++];
  expect(gap, MideaAcEncoder.messageGapUs);
  expect(invertedFrame, normal.map((b) => b ^ 0xFF).toList());

  final result = inverted ? invertedFrame : normal;
  return _DecodedMideaMessage(bytes: result, nextIndex: i, trailingGapUs: gap);
}

void main() {
  group('Midea full-state bytes', () {
    test('checksum matches captured real-remote frames', () {
      // Captured frames quoted in IRremoteESP8266 issue #1342:
      // 0xA1A368FFFF45 and 0xA18368FFFF65 (wire bytes B5..B1 + checksum B0).
      expect(
        MideaAcEncoder.checksumForBytes(const [0xA1, 0xA3, 0x68, 0xFF, 0xFF]),
        0x45,
      );
      expect(
        MideaAcEncoder.checksumForBytes(const [0xA1, 0x83, 0x68, 0xFF, 0xFF]),
        0x65,
      );
    });

    test('encodes power on, auto mode, fan auto, 25 C', () {
      const state = AcState(
        power: true,
        mode: AcMode.auto,
        temperatureC: 25,
        fan: AcFanSpeed.auto,
        swing: false,
        timerHours: 0,
        sleep: false,
        turbo: false,
      );
      expect(MideaAcEncoder.stateBytes(state), [
        0xA1,
        0x82,
        0x48,
        0x7F,
        0xFF,
        0xD4,
      ]);
    });

    test('encodes power off and each mode/fan/temperature field', () {
      const base = AcState(
        power: true,
        mode: AcMode.cool,
        temperatureC: 21,
        fan: AcFanSpeed.auto,
        swing: false,
        timerHours: 0,
        sleep: false,
        turbo: false,
      );
      expect(MideaAcEncoder.stateBytes(base), [
        0xA1,
        0x80,
        0x44,
        0x7F,
        0xFF,
        0xDA,
      ]);
      expect(MideaAcEncoder.stateBytes(base.copyWith(power: false)), [
        0xA1,
        0x00,
        0x44,
        0x7F,
        0xFF,
        0x3A,
      ]);

      for (final entry in <AcMode, int>{
        AcMode.cool: 0,
        AcMode.dry: 1,
        AcMode.auto: 2,
        AcMode.fan: 4,
      }.entries) {
        final bytes = MideaAcEncoder.stateBytes(base.copyWith(mode: entry.key));
        expect(bytes[1] & 0x07, entry.value, reason: entry.key.label);
      }
      for (final entry in <AcFanSpeed, int>{
        AcFanSpeed.auto: 0,
        AcFanSpeed.low: 1,
        AcFanSpeed.medium: 2,
        AcFanSpeed.high: 3,
      }.entries) {
        final bytes = MideaAcEncoder.stateBytes(base.copyWith(fan: entry.key));
        expect((bytes[1] >> 3) & 0x03, entry.value, reason: entry.key.name);
      }
      expect(
        MideaAcEncoder.stateBytes(base.copyWith(temperatureC: 30))[2],
        0x4D, // (30 - 17) | 0x40
      );
      expect(
        MideaAcEncoder.stateBytes(base.copyWith(temperatureC: 17))[2],
        0x40,
      );
    });

    test('encodes sleep, off timer and keeps the checksum valid', () {
      const state = AcState(
        power: true,
        mode: AcMode.cool,
        temperatureC: 22,
        fan: AcFanSpeed.medium,
        swing: false,
        timerHours: 4,
        sleep: true,
        turbo: false,
      );
      final bytes = MideaAcEncoder.stateBytes(state);
      expect(bytes[1], 0xD0); // power | sleep | medium fan | cool
      expect(bytes[2], 0x45); // 22 - 17 | fixed 0x40
      expect(bytes[3], 0x11); // 4 h = 8 half-hours in bits 1..6, bit 0 = 1
      expect(bytes[4], 0xFF);
      expect(bytes[5], MideaAcEncoder.checksumForBytes(bytes.sublist(0, 5)));

      final noTimer = MideaAcEncoder.stateBytes(state.copyWith(timerHours: 0));
      expect(noTimer[3], 0x7F);
      expect(
        noTimer[5],
        MideaAcEncoder.checksumForBytes(noTimer.sublist(0, 5)),
      );
    });

    test('rejects temperature and timer values outside the protocol', () {
      AcState raw({required int temp, int timer = 0}) => AcState(
        power: false,
        mode: AcMode.cool,
        temperatureC: temp,
        fan: AcFanSpeed.auto,
        swing: false,
        timerHours: timer,
        sleep: false,
        turbo: false,
      );
      expect(() => MideaAcEncoder.stateBytes(raw(temp: 16)), throwsRangeError);
      expect(() => MideaAcEncoder.stateBytes(raw(temp: 31)), throwsRangeError);
      expect(
        () => MideaAcEncoder.stateBytes(raw(temp: 24, timer: 3)),
        throwsArgumentError,
      );
      // copyWith clamps UI edits to the safe range.
      expect(
        const AcState.initial().copyWith(temperatureC: 99).temperatureC,
        30,
      );
    });
  });

  group('Midea IR framing', () {
    test('sends normal and inverted 48-bit frames at 38 kHz', () {
      const state = AcState(
        power: true,
        mode: AcMode.cool,
        temperatureC: 21,
        fan: AcFanSpeed.auto,
        swing: false,
        timerHours: 0,
        sleep: false,
        turbo: false,
      );
      final signal = MideaAcEncoder.encode(state);
      expectValidSignal(signal);
      expect(signal.carrierFrequencyHz, 38000);
      expect(signal.protocol, IrProtocol.mideaAc);
      expect(
        signal.pattern.length,
        200,
      ); // two frames × (header + 96 bits + footer + gap)

      final normal = _decodeMessage(signal, inverted: false);
      expect(normal.bytes, [0xA1, 0x80, 0x44, 0x7F, 0xFF, 0xDA]);
      expect(normal.nextIndex, signal.pattern.length);
      expect(normal.trailingGapUs, MideaAcEncoder.messageGapUs);
    });

    test('appends swing and turbo toggle frames only when they change', () {
      const initial = AcState.initial();
      final on = initial.copyWith(power: true);

      // No toggles: state frame only.
      final stateOnly = MideaAcEncoder.encode(on, previousState: initial);
      expect(stateOnly.pattern.length, 200);

      // Swing toggled on: state pair + special swing pair.
      final withSwing = MideaAcEncoder.encode(
        on.copyWith(swing: true),
        previousState: initial,
      );
      expect(withSwing.pattern.length, 400);
      final first = _decodeMessage(withSwing);
      final swing = _decodeMessage(withSwing, startIndex: first.nextIndex);
      expect(first.bytes, MideaAcEncoder.stateBytes(on.copyWith(swing: true)));
      expect(swing.bytes, MideaAcEncoder.swingToggleBytes);
      expect(swing.bytes, [0xA2, 0x01, 0xFF, 0xFF, 0xFF, 0x7C]);

      // Swing + turbo toggled together: three pairs in a single pattern.
      final withBoth = MideaAcEncoder.encode(
        on.copyWith(swing: true, turbo: true),
        previousState: initial,
      );
      expect(withBoth.pattern.length, 600);
      final a = _decodeMessage(withBoth);
      final b = _decodeMessage(withBoth, startIndex: a.nextIndex);
      final c = _decodeMessage(withBoth, startIndex: b.nextIndex);
      expect(b.bytes, MideaAcEncoder.swingToggleBytes);
      expect(c.bytes, MideaAcEncoder.turboToggleBytes);
      expect(c.bytes, [0xA2, 0x09, 0xFF, 0xFF, 0xFF, 0x74]);
      expect(c.nextIndex, withBoth.pattern.length);

      // Turning them off also appends the matching toggle frames.
      final offAgain = MideaAcEncoder.encode(
        on,
        previousState: on.copyWith(swing: true, turbo: true),
      );
      expect(offAgain.pattern.length, 600);
      final d = _decodeMessage(offAgain);
      final e = _decodeMessage(offAgain, startIndex: d.nextIndex);
      final f = _decodeMessage(offAgain, startIndex: e.nextIndex);
      expect(e.bytes, MideaAcEncoder.swingToggleBytes);
      expect(f.bytes, MideaAcEncoder.turboToggleBytes);

      // Unchanged flags do not resend toggle frames.
      final unchanged = MideaAcEncoder.encode(
        on.copyWith(swing: true, turbo: true),
        previousState: on.copyWith(swing: true, turbo: true),
      );
      expect(unchanged.pattern.length, 200);
    });

    test(
      'uses the initial state as baseline when previousState is omitted',
      () {
        final signal = MideaAcEncoder.encode(
          const AcState.initial().copyWith(power: true, turbo: true),
        );
        expect(signal.pattern.length, 400);
        final state = _decodeMessage(signal);
        final turbo = _decodeMessage(signal, startIndex: state.nextIndex);
        expect(turbo.bytes, MideaAcEncoder.turboToggleBytes);
      },
    );
  });
}
