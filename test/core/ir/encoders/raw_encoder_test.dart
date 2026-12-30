import 'package:flutter_test/flutter_test.dart';
import 'package:irvex/core/ir/encoders/raw_encoder.dart';
import 'package:irvex/core/ir/ir_protocol.dart';

import '../../../helpers/ir_engine_test_helpers.dart';

void main() {
  group('RawEncoder', () {
    test('preserves an even-length mark/space capture exactly', () {
      const timings = <int>[9000, 4500, 560, 1690, 560, 560];
      final signal = RawEncoder.encode(
        carrierFrequencyHz: 38000,
        timings: timings,
      );

      expectValidSignal(signal);
      expect(signal.carrierFrequencyHz, 38000);
      expect(signal.protocol, IrProtocol.raw);
      expect(signal.pattern, timings);
      expect(signal.totalDurationMicroseconds, 16870);
    });

    test('appends a default trailing off gap to an odd-length capture', () {
      const timings = <int>[9000, 4500, 560];
      final signal = RawEncoder.encode(
        carrierFrequencyHz: 38000,
        timings: timings,
      );

      expect(signal.pattern, [
        9000,
        4500,
        560,
        RawEncoder.defaultTrailingGapUs,
      ]);
      expect(signal.pattern.length.isEven, isTrue);
      expect(signal.pattern.last, 10000);
    });

    test('supports a custom trailing gap without mutating the input list', () {
      final timings = <int>[2400, 600, 1200];
      final signal = RawEncoder.encode(
        carrierFrequencyHz: 40000,
        timings: timings,
        trailingGapUs: 45000,
      );

      expect(signal.pattern, [2400, 600, 1200, 45000]);
      expect(timings, [2400, 600, 1200]);
    });

    test('the returned pattern is unmodifiable', () {
      final signal = RawEncoder.encode(
        carrierFrequencyHz: 38000,
        timings: const <int>[600, 600],
      );
      expect(() => signal.pattern.add(1), throwsUnsupportedError);
      expect(() => signal.pattern[0] = 1, throwsUnsupportedError);
    });

    test('rejects empty, zero, negative and too-large timings', () {
      expect(
        () => RawEncoder.encode(carrierFrequencyHz: 38000, timings: const []),
        throwsArgumentError,
      );
      expect(
        () => RawEncoder.encode(
          carrierFrequencyHz: 38000,
          timings: const [560, 0],
        ),
        throwsArgumentError,
      );
      expect(
        () => RawEncoder.encode(
          carrierFrequencyHz: 38000,
          timings: const [560, -600],
        ),
        throwsArgumentError,
      );
      expect(
        () => RawEncoder.encode(
          carrierFrequencyHz: 38000,
          timings: const [0x80000000, 560],
        ),
        throwsArgumentError,
      );
    });

    test('rejects invalid trailing gaps', () {
      expect(
        () => RawEncoder.encode(
          carrierFrequencyHz: 38000,
          timings: const [560],
          trailingGapUs: 0,
        ),
        throwsRangeError,
      );
      expect(
        () => RawEncoder.encode(
          carrierFrequencyHz: 38000,
          timings: const [560],
          trailingGapUs: -1,
        ),
        throwsRangeError,
      );
    });

    test('rejects carrier frequencies outside the supported range', () {
      expect(
        () => RawEncoder.encode(
          carrierFrequencyHz: 9000,
          timings: const [560, 560],
        ),
        throwsRangeError,
      );
      expect(
        () => RawEncoder.encode(
          carrierFrequencyHz: 1000001,
          timings: const [560, 560],
        ),
        throwsRangeError,
      );
    });
  });
}
