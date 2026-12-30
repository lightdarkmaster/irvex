import 'package:flutter_test/flutter_test.dart';
import 'package:irvex/core/ir/encoders/nec_encoder.dart';
import 'package:irvex/core/ir/importers/flipper_ir_importer.dart';
import 'package:irvex/core/ir/importers/ir_import_exception.dart';
import 'package:irvex/core/ir/ir_protocol.dart';

import '../../../helpers/ir_engine_test_helpers.dart';

Matcher _throwsImport(Object messageMatcher, {int? line}) {
  return throwsA(
    isA<IrImportException>()
        .having((error) => error.message, 'message', messageMatcher)
        .having((error) => error.line, 'line', line),
  );
}

String _parsedFile(
  List<({String name, String protocol, String address, String command})>
  entries,
) {
  final buffer = StringBuffer('Filetype: IR signals file\nVersion: 1\n');
  for (final entry in entries) {
    buffer
      ..writeln('#')
      ..writeln('name: ${entry.name}')
      ..writeln('type: parsed')
      ..writeln('protocol: ${entry.protocol}')
      ..writeln('address: ${entry.address}')
      ..writeln('command: ${entry.command}');
  }
  return buffer.toString();
}

void main() {
  group('FlipperIrImporter', () {
    test('parses the official Flipper documentation sample', () {
      // From the Flipper developer docs "Infrared File Format".
      const source = '''
Filetype: IR signals file
Version: 1
#
name: Button_1
type: parsed
protocol: NECext
address: EE 87 00 00
command: 5D A0 00 00
#
name: Button_2
type: raw
frequency: 38000
duty_cycle: 0.330000
data: 504 3432 502 483 500 484 510 502 502 482 501 485 509 1452 504 1458 509 1452 504 481 501 474 509 3420 503
#
name: Button_3
type: parsed
protocol: SIRC
address: 01 00 00 00
command: 15 00 00 00
''';
      final file = FlipperIrImporter.parse(source);
      expect(file.buttons, hasLength(3));

      final button1 = file.buttons[0];
      expect(button1.name, 'Button_1');
      expect(button1.kind, FlipperSignalKind.parsed);
      expect(button1.signal.protocol, IrProtocol.necExtended);
      expect(button1.signal.carrierFrequencyHz, 38000);
      expect(button1.signal.totalDurationMicroseconds, 110000);
      final frame1 = readPulseDistanceFrame(
        button1.signal,
        bitCount: 32,
        leaderMarkUs: NecEncoder.leaderMarkUs,
        leaderSpaceUs: NecEncoder.leaderSpaceUs,
        bitMarkUs: NecEncoder.bitMarkUs,
        zeroSpaceUs: NecEncoder.zeroSpaceUs,
        oneSpaceUs: NecEncoder.oneSpaceUs,
        stopMarkUs: NecEncoder.stopMarkUs,
      );
      // Flipper stores the 4 payload bytes least-significant byte first.
      expect(bytesFromLsbBits(frame1.bits), [0xEE, 0x87, 0x5D, 0xA0]);

      final button2 = file.buttons[1];
      expect(button2.name, 'Button_2');
      expect(button2.kind, FlipperSignalKind.raw);
      expect(button2.signal.protocol, IrProtocol.raw);
      expect(button2.signal.carrierFrequencyHz, 38000);
      expect(button2.dutyCycle, 0.33);
      // 25 captured timings (ends on a mark); the importer appends an off gap.
      expect(button2.signal.pattern, hasLength(26));
      expect(button2.signal.pattern.sublist(0, 25), const <int>[
        504,
        3432,
        502,
        483,
        500,
        484,
        510,
        502,
        502,
        482,
        501,
        485,
        509,
        1452,
        504,
        1458,
        509,
        1452,
        504,
        481,
        501,
        474,
        509,
        3420,
        503,
      ]);
      expect(button2.signal.pattern.last, 10000);

      final button3 = file.buttons[2];
      expect(button3.name, 'Button_3');
      expect(button3.kind, FlipperSignalKind.parsed);
      expect(button3.signal.protocol, IrProtocol.sirc);
      expect(button3.signal.carrierFrequencyHz, 40000);
      expect(button3.signal.pattern, hasLength(78)); // 3 frames × 26 entries
      expect(button3.signal.totalDurationMicroseconds, 135000);
    });

    test('accepts CRLF line endings and "IR library file" headers', () {
      const source =
          'Filetype: IR library file\r\n'
          'Version: 1\r\n'
          'name: Power\r\n'
          'type: parsed\r\n'
          'protocol: NEC\r\n'
          'address: 04 00 00 00\r\n'
          'command: 08 00 00 00\r\n';
      final file = FlipperIrImporter.parse(source);
      expect(file.buttons, hasLength(1));
      expect(file.buttons.single.signal.protocol, IrProtocol.nec);
      expect(file.buttons.single.signal.pattern, hasLength(68));
    });

    test('maps every supported parsed protocol to the right encoder', () {
      final file = FlipperIrImporter.parse(
        _parsedFile([
          (
            name: 'Nec',
            protocol: 'NEC',
            address: '04 00 00 00',
            command: '08 00 00 00',
          ),
          (
            name: 'NecExt',
            protocol: 'NECext',
            address: 'EE 87 00 00',
            command: '5D A0 00 00',
          ),
          (
            name: 'Samsung',
            protocol: 'Samsung32',
            address: '07 00 00 00',
            command: '02 00 00 00',
          ),
          (
            name: 'Sirc',
            protocol: 'SIRC',
            address: '11 00 00 00',
            command: '38 00 00 00',
          ),
          (
            name: 'Sirc15',
            protocol: 'SIRC15',
            address: 'AB 00 00 00',
            command: '55 00 00 00',
          ),
          (
            name: 'Sirc20',
            protocol: 'SIRC20',
            address: 'BC 1A 00 00',
            command: '7F 00 00 00',
          ),
          (
            name: 'Rc5',
            protocol: 'RC5',
            address: '05 00 00 00',
            command: '35 00 00 00',
          ),
          (
            name: 'Rc5x',
            protocol: 'RC5X',
            address: '11 00 00 00',
            command: '75 00 00 00',
          ),
          (
            name: 'Rc6',
            protocol: 'RC6',
            address: 'F1 00 00 00',
            command: '76 00 00 00',
          ),
          (
            name: 'Kaseikyo',
            protocol: 'Kaseikyo',
            address: '80 02 20 00',
            command: 'D0 03 00 00',
          ),
        ]),
      );

      expect(file.buttons.map((b) => b.name), [
        'Nec',
        'NecExt',
        'Samsung',
        'Sirc',
        'Sirc15',
        'Sirc20',
        'Rc5',
        'Rc5x',
        'Rc6',
        'Kaseikyo',
      ]);
      expect(file.buttons.map((b) => b.signal.protocol), [
        IrProtocol.nec,
        IrProtocol.necExtended,
        IrProtocol.samsung,
        IrProtocol.sirc,
        IrProtocol.sirc15,
        IrProtocol.sirc20,
        IrProtocol.rc5,
        IrProtocol.rc5x,
        IrProtocol.rc6,
        IrProtocol.kaseikyo,
      ]);
      expect(file.buttons.map((b) => b.signal.carrierFrequencyHz), [
        38000,
        38000,
        38000,
        40000,
        40000,
        40000,
        36000,
        36000,
        36000,
        37000,
      ]);
      for (final button in file.buttons) {
        expect(button.kind, FlipperSignalKind.parsed);
        expectValidSignal(button.signal);
      }
    });

    test('Kaseikyo Flipper fields produce the IRDB Panasonic Power frame', () {
      // TVs/Panasonic/N2QAYB001109.ir, Power button.
      final file = FlipperIrImporter.parse(
        'Filetype: IR signals file\n'
        'Version: 1\n'
        'name: Power\n'
        'type: parsed\n'
        'protocol: Kaseikyo\n'
        'address: 80 02 20 00\n'
        'command: D0 03 00 00\n',
      );
      final signal = file.buttons.single.signal;
      final frame = readPulseDistanceFrame(
        signal,
        bitCount: 48,
        leaderMarkUs: 3456,
        leaderSpaceUs: 1728,
        bitMarkUs: 432,
        zeroSpaceUs: 432,
        oneSpaceUs: 1296,
        stopMarkUs: 432,
      );
      expect(bytesFromLsbBits(frame.bits), [
        0x02,
        0x20,
        0x80,
        0x00,
        0x3D,
        0xBD,
      ]);
    });

    test('preserves even-length raw captures without appending a gap', () {
      const source = '''
Filetype: IR signals file
Version: 1
name: Learned
type: raw
frequency: 40000
duty_cycle: 0.5
data: 9000 4500 560 560
''';
      final file = FlipperIrImporter.parse(source);
      final button = file.buttons.single;
      expect(button.dutyCycle, 0.5);
      expect(button.signal.carrierFrequencyHz, 40000);
      expect(button.signal.pattern, [9000, 4500, 560, 560]);
    });

    test('rejects unsupported file types and versions', () {
      expect(
        () => FlipperIrImporter.parse(
          'Filetype: Something else\nVersion: 1\nname: A\ntype: raw\n',
        ),
        _throwsImport(contains('Unsupported Flipper Filetype')),
      );
      expect(
        () => FlipperIrImporter.parse(
          'Filetype: IR signals file\nVersion: 2\nname: A\ntype: raw\n',
        ),
        _throwsImport(contains('Only version 1 is supported')),
      );
    });

    test(
      'rejects missing headers, empty files and header fields after signals',
      () {
        expect(
          () => FlipperIrImporter.parse('name: A\ntype: raw\n'),
          _throwsImport(
            contains('Filetype and Version headers must appear'),
            line: 1,
          ),
        );
        expect(
          () => FlipperIrImporter.parse(
            'Version: 1\nFiletype: IR signals file\n',
          ),
          _throwsImport('The file contains no IR signals.'),
        );
        expect(
          () => FlipperIrImporter.parse('Version: 1\n'),
          _throwsImport('Missing Filetype header.'),
        );
        expect(
          () => FlipperIrImporter.parse('Filetype: IR signals file\n'),
          _throwsImport('Missing Version header.'),
        );
        expect(
          () => FlipperIrImporter.parse(
            'Filetype: IR signals file\nVersion: 1\n'
            'name: A\ntype: raw\nVersion: 1\n',
          ),
          _throwsImport(
            contains('Header field "version" must appear before any signal'),
            line: 5,
          ),
        );
      },
    );

    test(
      'rejects unsupported parsed protocols instead of inventing a mapping',
      () {
        expect(
          () => FlipperIrImporter.parse(
            'Filetype: IR signals file\nVersion: 1\n'
            'name: Weird\ntype: parsed\nprotocol: NEC42\n'
            'address: 00 00 00 00\ncommand: 00 00 00 00\n',
          ),
          _throwsImport(
            contains('Unsupported Flipper parsed protocol "NEC42"'),
            line: 3,
          ),
        );
      },
    );

    test(
      'reports malformed and out-of-range parsed fields with the signal line',
      () {
        expect(
          () => FlipperIrImporter.parse(
            'Filetype: IR signals file\nVersion: 1\n'
            'name: BadAddr\ntype: parsed\nprotocol: NEC\n'
            'address: 04 00 00\ncommand: 08 00 00 00\n',
          ),
          _throwsImport(contains('exactly four hex bytes'), line: 6),
        );
        expect(
          () => FlipperIrImporter.parse(
            'Filetype: IR signals file\nVersion: 1\n'
            'name: BadHex\ntype: parsed\nprotocol: NEC\n'
            'address: 0G 00 00 00\ncommand: 08 00 00 00\n',
          ),
          _throwsImport(contains('Invalid hex byte "0G"'), line: 6),
        );
        expect(
          () => FlipperIrImporter.parse(
            'Filetype: IR signals file\nVersion: 1\n'
            'name: Wide\ntype: parsed\nprotocol: NEC\n'
            'address: 04 00 00 00\ncommand: 100 00 00 00\n',
          ),
          _throwsImport(contains('Invalid hex byte "100"'), line: 7),
        );
        expect(
          () => FlipperIrImporter.parse(
            'Filetype: IR signals file\nVersion: 1\n'
            'name: TooWide\ntype: parsed\nprotocol: NEC\n'
            'address: 04 01 00 00\ncommand: 08 00 00 00\n',
          ),
          _throwsImport(
            contains('Invalid NEC value in signal "TooWide"'),
            line: 3,
          ),
        );
        expect(
          () => FlipperIrImporter.parse(
            'Filetype: IR signals file\nVersion: 1\n'
            'name: Rc5TooWide\ntype: parsed\nprotocol: RC5\n'
            'address: 05 00 00 00\ncommand: 75 00 00 00\n',
          ),
          _throwsImport(
            contains('Invalid RC5 value in signal "Rc5TooWide"'),
            line: 3,
          ),
        );
        expect(
          () => FlipperIrImporter.parse(
            'Filetype: IR signals file\nVersion: 1\n'
            'name: MissingCommand\ntype: parsed\nprotocol: NEC\n'
            'address: 04 00 00 00\n',
          ),
          _throwsImport(contains('missing the "command" field'), line: 3),
        );
        expect(
          () => FlipperIrImporter.parse(
            'Filetype: IR signals file\nVersion: 1\n'
            'name: SamsungWide\ntype: parsed\nprotocol: Samsung32\n'
            'address: 34 12 00 00\ncommand: 02 00 00 00\n',
          ),
          _throwsImport(
            contains('Invalid Samsung32 value in signal "SamsungWide"'),
            line: 3,
          ),
        );
      },
    );

    test('reports malformed and out-of-range raw fields', () {
      expect(
        () => FlipperIrImporter.parse(
          'Filetype: IR signals file\nVersion: 1\n'
          'name: NoData\ntype: raw\nfrequency: 38000\nduty_cycle: 0.33\n',
        ),
        _throwsImport(contains('missing the "data" field'), line: 3),
      );
      expect(
        () => FlipperIrImporter.parse(
          'Filetype: IR signals file\nVersion: 1\n'
          'name: BadDuty\ntype: raw\nfrequency: 38000\nduty_cycle: 1.2\n'
          'data: 560 560\n',
        ),
        _throwsImport(contains('Invalid duty_cycle "1.2"'), line: 6),
      );
      expect(
        () => FlipperIrImporter.parse(
          'Filetype: IR signals file\nVersion: 1\n'
          'name: BadFreq\ntype: raw\nfrequency: 5000\nduty_cycle: 0.33\n'
          'data: 560 560\n',
        ),
        _throwsImport(contains('Invalid raw signal "BadFreq"'), line: 3),
      );
      expect(
        () => FlipperIrImporter.parse(
          'Filetype: IR signals file\nVersion: 1\n'
          'name: BadTiming\ntype: raw\nfrequency: 38000\nduty_cycle: 0.33\n'
          'data: 560 nope 560\n',
        ),
        _throwsImport(contains('Invalid timing "nope"'), line: 7),
      );
      expect(
        () => FlipperIrImporter.parse(
          'Filetype: IR signals file\nVersion: 1\n'
          'name: ZeroTiming\ntype: raw\nfrequency: 38000\nduty_cycle: 0.33\n'
          'data: 560 0 560\n',
        ),
        _throwsImport(contains('Invalid raw signal "ZeroTiming"'), line: 3),
      );
    });

    test('rejects too many raw timings (Flipper maximum is 1024)', () {
      final data = List<String>.filled(1025, '560').join(' ');
      expect(
        () => FlipperIrImporter.parse(
          'Filetype: IR signals file\nVersion: 1\n'
          'name: TooLong\ntype: raw\nfrequency: 38000\nduty_cycle: 0.33\n'
          'data: $data\n',
        ),
        _throwsImport(contains('at most 1024'), line: 7),
      );
    });

    test('rejects unknown, duplicate and wrong-type fields', () {
      expect(
        () => FlipperIrImporter.parse(
          'Filetype: IR signals file\nVersion: 1\n'
          'name: A\ntype: raw\nfrequency: 38000\nduty_cycle: 0.33\n'
          'data: 560 560\nbogus: 1\n',
        ),
        _throwsImport(contains('Unknown signal field "bogus"'), line: 8),
      );
      expect(
        () => FlipperIrImporter.parse(
          'Filetype: IR signals file\nVersion: 1\n'
          'name: A\ntype: raw\nfrequency: 38000\nfrequency: 38000\n',
        ),
        _throwsImport(contains('Duplicate field "frequency"'), line: 6),
      );
      expect(
        () => FlipperIrImporter.parse(
          'Filetype: IR signals file\nVersion: 1\n'
          'name: A\ntype: parsed\nprotocol: NEC\naddress: 04 00 00 00\n'
          'command: 08 00 00 00\nfrequency: 38000\n',
        ),
        _throwsImport(contains('not valid for a parsed signal'), line: 8),
      );
      expect(
        () => FlipperIrImporter.parse(
          'Filetype: IR signals file\nVersion: 1\n'
          'name: A\ntype: raw\nfrequency: 38000\nduty_cycle: 0.33\n'
          'data: 560 560\nprotocol: NEC\n',
        ),
        _throwsImport(contains('not valid for a raw signal'), line: 8),
      );
      expect(
        () => FlipperIrImporter.parse(
          'Filetype: IR signals file\nVersion: 1\nname: A\ntype: other\n',
        ),
        _throwsImport(contains('unsupported type "other"'), line: 3),
      );
    });
  });
}
