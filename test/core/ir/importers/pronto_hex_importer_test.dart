import 'package:flutter_test/flutter_test.dart';
import 'package:irvex/core/ir/importers/ir_import_exception.dart';
import 'package:irvex/core/ir/importers/pronto_hex_importer.dart';
import 'package:irvex/core/ir/ir_protocol.dart';

Matcher _throwsImport(Object messageMatcher, {int? wordIndex}) {
  return throwsA(
    isA<IrImportException>()
        .having((error) => error.message, 'message', messageMatcher)
        .having((error) => error.wordIndex, 'wordIndex', wordIndex),
  );
}

void main() {
  group('ProntoHexImporter', () {
    test('parses the Arduino SendProntoDemo Yamaha NEC code with a repeat sequence', () {
      // From Arduino-IRremote examples/SendProntoDemo/SendProntoDemo.ino.
      const source = '''
0000 006C 0022 0002 015B 00AD
0016 0016 0016 0041 0016 0016 0016 0041 0016 0041 0016 0041 0016 0041 0016 0016
0016 0041 0016 0016 0016 0041 0016 0016 0016 0016 0016 0016 0016 0016 0016 0041
0016 0041 0016 0041 0016 0016 0016 0041 0016 0041 0016 0016 0016 0016 0016 0016
0016 0016 0016 0016 0016 0041 0016 0016 0016 0016 0016 0041 0016 0041 0016 0041 0016 05F7
015B 0057 0016 0E6C
''';
      final code = ProntoHexImporter.parse(source);

      expect(code.carrierFrequencyHz, 38381); // 1e6 / (0x6C * 0.241246)
      expect(code.oncePairCount, 0x22);
      expect(code.repeatPairCount, 0x02);
      expect(code.signal.protocol, IrProtocol.raw);
      expect(code.signal.carrierFrequencyHz, 38381);
      expect(code.signal.pattern, hasLength(68)); // 34 pairs
      expect(code.repeatPattern, isNotNull);
      expect(code.repeatPattern, hasLength(4)); // 2 pairs

      // First burst: 0x015B mark, 0x00AD space at 26.054568 us per period.
      expect(code.signal.pattern.sublist(0, 4), [9041, 4507, 573, 573]);
      // Last once pair: 000 us? stop bit mark 0x0016, trailing off 0x05F7.
      expect(code.signal.pattern.sublist(66, 68), [573, 39785]);
      // Repeat sequence: 015B 0057 0016 0E6C.
      expect(code.repeatPattern, [9041, 2267, 573, 96193]);
      expect(code.signal.pattern.every((d) => d > 0), isTrue);
    });

    test('parses a long-form NEC code with an empty repeat sequence', () {
      // Metacpan Protocol::IR::Format::Pronto example (0000 006D ...).
      const source = '''
0000 006D 0022 0000 0157 00AC 0015 0015 0015 0015 0015 0015 0015 0015
0015 0040 0015 0015 0015 0015 0015 0015 0015 0040 0015 0040 0015 0040
0015 0040 0015 0015 0015 0040 0015 0040 0015 0040 0015 0015 0015 0015
0015 0015 0015 0015 0015 0015 0015 0015 0015 0015 0015 0015 0015 0040
0015 0040 0015 0040 0015 0040 0015 0040 0015 0040 0015 0040 0015 0040
0015 0689
''';
      final code = ProntoHexImporter.parse(source);

      expect(code.carrierFrequencyHz, 38029);
      expect(code.oncePairCount, 34);
      expect(code.repeatPairCount, 0);
      expect(code.repeatPattern, isNull);
      expect(code.signal.pattern, hasLength(68));
      // 0x0157 / 0x00AC at 26.295814 us per carrier period.
      expect(code.signal.pattern.sublist(0, 2), [9019, 4523]);
      // Last pair 0x0015 / 0x0689: final mark and trailing off gap.
      expect(code.signal.pattern.sublist(66, 68), [552, 43993]);
    });

    test('uses the Pronto carrier formula for 0x70 (37 kHz class)', () {
      final code = ProntoHexImporter.parse('0000 0070 0001 0000 0080 0040');
      expect(code.carrierFrequencyHz, 37010); // 1e6 / (112 * 0.241246)
      // 128 and 64 carrier periods at 27.019552 us each.
      expect(code.signal.pattern, [3459, 1729]);
    });

    test('uses the repeat sequence as the signal when once is empty', () {
      final code = ProntoHexImporter.parse('0000 006D 0000 0001 0015 0689');
      expect(code.oncePairCount, 0);
      expect(code.repeatPairCount, 1);
      expect(code.signal.pattern, [552, 43993]);
      expect(code.repeatPattern, [552, 43993]);
    });

    test('accepts commas and lowercase hex digits', () {
      final code = ProntoHexImporter.parse('0000,006d,0001,0000,0080,0040');
      expect(code.carrierFrequencyHz, 38029);
      // 128 and 64 carrier periods at 26.295814 us each.
      expect(code.signal.pattern, [3366, 1683]);
    });

    test('rejects empty, short and malformed word lists', () {
      expect(
        () => ProntoHexImporter.parse('   '),
        _throwsImport('Pronto Hex input is empty.'),
      );
      expect(
        () => ProntoHexImporter.parse('0000 006D 0000'),
        _throwsImport(contains('at least four header words')),
      );
      expect(
        () => ProntoHexImporter.parse('0000 006D ZZZZ 0000'),
        _throwsImport(contains('Invalid Pronto word "ZZZZ"'), wordIndex: 2),
      );
      expect(
        () => ProntoHexImporter.parse('000 006D 0000 0001 0015 0689'),
        _throwsImport(contains('Invalid Pronto word "000"'), wordIndex: 0),
      );
    });

    test('rejects unsupported Pronto formats', () {
      expect(
        () => ProntoHexImporter.parse('0100 006D 0001 0000 0015 0015'),
        _throwsImport(contains('0100 (unmodulated)'), wordIndex: 0),
      );
      expect(
        () => ProntoHexImporter.parse('900A 006D 0000 0001 874E 39C6'),
        _throwsImport(contains('Unsupported Pronto format 900A'), wordIndex: 0),
      );
    });

    test(
      'rejects zero frequency divisors and implausible carrier frequencies',
      () {
        expect(
          () => ProntoHexImporter.parse('0000 0000 0001 0000 0015 0015'),
          _throwsImport(
            contains('divisor must be greater than zero'),
            wordIndex: 1,
          ),
        );
        expect(
          () => ProntoHexImporter.parse('0000 FFFF 0001 0000 0015 0015'),
          _throwsImport(contains('outside the supported range'), wordIndex: 1),
        );
      },
    );

    test('rejects mismatched burst counts and zero timing words', () {
      expect(
        () => ProntoHexImporter.parse('0000 006D 0000 0000'),
        _throwsImport(contains('declares no once or repeat burst pairs')),
      );
      expect(
        () => ProntoHexImporter.parse('0000 006D 0002 0000 0015 0015'),
        _throwsImport(contains('needs 8 words, but only 6 were provided')),
      );
      expect(
        () => ProntoHexImporter.parse('0000 006D 0001 0000 0015 0015 0015'),
        _throwsImport(contains('1 extra words were provided')),
      );
      expect(
        () => ProntoHexImporter.parse('0000 006D 0001 0000 0000 0015'),
        _throwsImport(contains('timings must be positive'), wordIndex: 4),
      );
      expect(
        () => ProntoHexImporter.parse('0000 006D 0001 0000 0015 0000'),
        _throwsImport(contains('timings must be positive'), wordIndex: 5),
      );
    });
  });
}
