import '../encoders/kaseikyo_encoder.dart';
import '../encoders/nec_encoder.dart';
import '../encoders/rc5_encoder.dart';
import '../encoders/rc6_encoder.dart';
import '../encoders/raw_encoder.dart';
import '../encoders/samsung_encoder.dart';
import '../encoders/sirc_encoder.dart';
import '../ir_signal.dart';
import 'ir_import_exception.dart';

/// The two signal kinds defined by Flipper's `.ir` format.
enum FlipperSignalKind { parsed, raw }

/// One button imported from a Flipper `.ir` file.
class FlipperIrButton {
  const FlipperIrButton({
    required this.name,
    required this.kind,
    required this.signal,
    this.dutyCycle,
  });

  final String name;
  final FlipperSignalKind kind;

  /// Transmit-ready signal. For parsed signals this is produced by the matching
  /// protocol encoder; for raw signals the captured timings are preserved
  /// (with an off gap appended only if the capture had an odd count).
  final IrSignal signal;

  /// Raw-signal duty cycle from the file. ConsumerIrManager does not expose
  /// duty-cycle control, so this is kept as metadata only.
  final double? dutyCycle;
}

/// The result of parsing a Flipper `.ir` file.
class FlipperIrFile {
  const FlipperIrFile({required this.buttons});

  final List<FlipperIrButton> buttons;
}

/// Parser for Flipper Zero `.ir` files (both "IR signals file" and
/// "IR library file", version 1).
///
/// Supported parsed protocols: NEC, NECext, Samsung32, SIRC, SIRC15, SIRC20,
/// RC5, RC5X, RC6 and Kaseikyo. Raw signals of 1-1024 timings are supported.
/// Other Flipper protocols (NEC42, NEC42ext, RCA, Pioneer) are rejected with a
/// clear error rather than guessed.
///
/// Format reference:
/// https://developer.flipper.net/flipperzero/doxygen/infrared_file_format.html
abstract final class FlipperIrImporter {
  static const Set<String> _headerKeys = <String>{'filetype', 'version'};
  static const Set<String> _parsedKeys = <String>{
    'name',
    'type',
    'protocol',
    'address',
    'command',
  };
  static const Set<String> _rawKeys = <String>{
    'name',
    'type',
    'frequency',
    'duty_cycle',
    'data',
  };
  static const Set<String> _allEntryKeys = <String>{
    'name',
    'type',
    'protocol',
    'address',
    'command',
    'frequency',
    'duty_cycle',
    'data',
  };
  static const int _maxRawTimings = 1024;

  static FlipperIrFile parse(String source) {
    final lines = source.split(RegExp(r'\r\n|\n|\r'));
    final header = <String, String>{};
    final rawEntries = <_RawEntry>[];
    _RawEntry? current;
    var signalSeen = false;

    void finishCurrent() {
      if (current != null) {
        rawEntries.add(current!);
        current = null;
        signalSeen = true;
      }
    }

    for (var index = 0; index < lines.length; index++) {
      final lineNumber = index + 1;
      final rawLine = lines[index];
      final trimmed = rawLine.trim();
      if (trimmed.isEmpty) {
        continue;
      }
      if (trimmed.startsWith('#')) {
        finishCurrent();
        continue;
      }

      final colon = rawLine.indexOf(':');
      if (colon < 0) {
        throw IrImportException(
          'Expected a "key: value" line.',
          line: lineNumber,
        );
      }
      final key = rawLine.substring(0, colon).trim().toLowerCase();
      final value = rawLine.substring(colon + 1).trim();
      if (key.isEmpty) {
        throw IrImportException('Missing field name.', line: lineNumber);
      }

      if (current == null) {
        if (_headerKeys.contains(key)) {
          if (signalSeen) {
            throw IrImportException(
              'Header field "$key" must appear before any signal.',
              line: lineNumber,
            );
          }
          if (header.containsKey(key)) {
            throw IrImportException(
              'Duplicate header field "$key".',
              line: lineNumber,
            );
          }
          header[key] = value;
          continue;
        }

        if (key == 'name') {
          if (!header.containsKey('filetype') ||
              !header.containsKey('version')) {
            throw IrImportException(
              'Filetype and Version headers must appear before the first '
              'signal.',
              line: lineNumber,
            );
          }
          if (value.isEmpty) {
            throw IrImportException(
              'Signal name must not be empty.',
              line: lineNumber,
            );
          }
          current = _RawEntry(
            lineNumber: lineNumber,
            fields: <String, String>{'name': value},
            fieldLines: <String, int>{'name': lineNumber},
          );
          continue;
        }

        throw IrImportException(
          'Unexpected field "$key" before the first signal.',
          line: lineNumber,
        );
      }

      // We are inside a signal block.
      if (_headerKeys.contains(key)) {
        throw IrImportException(
          'Header field "$key" must appear before any signal.',
          line: lineNumber,
        );
      }
      if (key == 'name') {
        finishCurrent();
        if (value.isEmpty) {
          throw IrImportException(
            'Signal name must not be empty.',
            line: lineNumber,
          );
        }
        current = _RawEntry(
          lineNumber: lineNumber,
          fields: <String, String>{'name': value},
          fieldLines: <String, int>{'name': lineNumber},
        );
        continue;
      }
      if (!_allEntryKeys.contains(key)) {
        throw IrImportException(
          'Unknown signal field "$key".',
          line: lineNumber,
        );
      }
      if (current!.fields.containsKey(key)) {
        throw IrImportException(
          'Duplicate field "$key" in signal "${current!.fields['name']}".',
          line: lineNumber,
        );
      }
      current!.fields[key] = value;
      current!.fieldLines[key] = lineNumber;
    }
    finishCurrent();

    final filetype = header['filetype'];
    if (filetype == null) {
      throw const IrImportException('Missing Filetype header.');
    }
    final normalizedFiletype = filetype.toLowerCase();
    if (normalizedFiletype != 'ir signals file' &&
        normalizedFiletype != 'ir library file') {
      throw IrImportException(
        'Unsupported Flipper Filetype "$filetype". Expected '
        '"IR signals file" or "IR library file".',
      );
    }
    final version = header['version'];
    if (version == null) {
      throw const IrImportException('Missing Version header.');
    }
    if (version != '1') {
      throw IrImportException(
        'Unsupported Flipper .ir version "$version". Only version 1 is '
        'supported.',
      );
    }
    if (rawEntries.isEmpty) {
      throw const IrImportException('The file contains no IR signals.');
    }

    final buttons = <FlipperIrButton>[
      for (final entry in rawEntries) _buildButton(entry),
    ];
    return FlipperIrFile(buttons: List<FlipperIrButton>.unmodifiable(buttons));
  }

  static FlipperIrButton _buildButton(_RawEntry entry) {
    final name = entry.fields['name']!;
    final type = entry.fields['type'];
    if (type == null || type.isEmpty) {
      throw IrImportException(
        'Signal "$name" is missing the "type" field.',
        line: entry.lineNumber,
      );
    }

    switch (type.toLowerCase()) {
      case 'parsed':
        return _buildParsedButton(entry, name);
      case 'raw':
        return _buildRawButton(entry, name);
      default:
        throw IrImportException(
          'Signal "$name" has unsupported type "$type". Expected "parsed" '
          'or "raw".',
          line: entry.lineNumber,
        );
    }
  }

  static FlipperIrButton _buildParsedButton(_RawEntry entry, String name) {
    _rejectExtraFields(entry, _parsedKeys, 'parsed');

    final protocolName = _requireField(entry, 'protocol');
    final address = _parseLittleEndianBytes(entry, 'address');
    final command = _parseLittleEndianBytes(entry, 'command');

    final IrSignal signal;
    try {
      if (protocolName == 'RC5' && command > 0x3F) {
        throw RangeError.range(command, 0, 0x3F, 'command');
      }
      // Flipper's Samsung32 is an 8-bit-address protocol. Do not silently
      // reinterpret higher address bytes that Flipper itself would truncate.
      if (protocolName == 'Samsung32' && address > 0xFF) {
        throw RangeError.range(address, 0, 0xFF, 'address');
      }
      signal = switch (protocolName) {
        'NEC' => NecEncoder.encode(address: address, command: command),
        'NECext' => NecEncoder.encodeExtended(
          address: address,
          command: command,
          sixteenBitCommand: true,
        ),
        'Samsung32' => SamsungEncoder.encode(
          address: address,
          command: command,
        ),
        'SIRC' => SircEncoder.encode(
          address: address,
          command: command,
          bits: 12,
        ),
        'SIRC15' => SircEncoder.encode(
          address: address,
          command: command,
          bits: 15,
        ),
        'SIRC20' => SircEncoder.encode(
          address: address,
          command: command,
          bits: 20,
        ),
        'RC5' ||
        'RC5X' => Rc5Encoder.encode(address: address, command: command),
        'RC6' => Rc6Encoder.encode(address: address, command: command),
        'Kaseikyo' => KaseikyoEncoder.encodeFlipper(
          address: address,
          command: command,
        ),
        _ => throw IrImportException(
          'Unsupported Flipper parsed protocol "$protocolName" in signal '
          '"$name". Supported protocols: NEC, NECext, Samsung32, SIRC, '
          'SIRC15, SIRC20, RC5, RC5X, RC6 and Kaseikyo.',
          line: entry.lineNumber,
        ),
      };
    } on IrImportException {
      rethrow;
    } on RangeError catch (error) {
      throw IrImportException(
        'Invalid $protocolName value in signal "$name": ${error.message}',
        line: entry.lineNumber,
      );
    }

    return FlipperIrButton(
      name: name,
      kind: FlipperSignalKind.parsed,
      signal: signal,
    );
  }

  static FlipperIrButton _buildRawButton(_RawEntry entry, String name) {
    _rejectExtraFields(entry, _rawKeys, 'raw');

    final frequencyRaw = _requireField(entry, 'frequency');
    final dutyRaw = _requireField(entry, 'duty_cycle');
    final dataRaw = _requireField(entry, 'data');

    final frequency = int.tryParse(frequencyRaw);
    if (frequency == null) {
      throw IrImportException(
        'Invalid frequency "$frequencyRaw" in signal "$name".',
        line: entry.fieldLines['frequency'] ?? entry.lineNumber,
      );
    }
    final dutyCycle = double.tryParse(dutyRaw);
    if (dutyCycle == null ||
        !dutyCycle.isFinite ||
        dutyCycle <= 0 ||
        dutyCycle > 1) {
      throw IrImportException(
        'Invalid duty_cycle "$dutyRaw" in signal "$name". Expected a number '
        'greater than 0 and at most 1.',
        line: entry.fieldLines['duty_cycle'] ?? entry.lineNumber,
      );
    }

    final tokens = dataRaw.trim().isEmpty
        ? const <String>[]
        : dataRaw.trim().split(RegExp(r'\s+'));
    if (tokens.isEmpty) {
      throw IrImportException(
        'Raw signal "$name" has no data timings.',
        line: entry.fieldLines['data'] ?? entry.lineNumber,
      );
    }
    if (tokens.length > _maxRawTimings) {
      throw IrImportException(
        'Raw signal "$name" has ${tokens.length} timings; the Flipper format '
        'allows at most $_maxRawTimings.',
        line: entry.fieldLines['data'] ?? entry.lineNumber,
      );
    }
    final timings = <int>[];
    for (var index = 0; index < tokens.length; index++) {
      final value = int.tryParse(tokens[index]);
      if (value == null) {
        throw IrImportException(
          'Invalid timing "${tokens[index]}" at data position $index in '
          'signal "$name".',
          line: entry.fieldLines['data'] ?? entry.lineNumber,
        );
      }
      timings.add(value);
    }

    final IrSignal signal;
    try {
      signal = RawEncoder.encode(
        carrierFrequencyHz: frequency,
        timings: timings,
      );
    } on ArgumentError catch (error) {
      throw IrImportException(
        'Invalid raw signal "$name": ${error.message}',
        line: entry.lineNumber,
      );
    }

    return FlipperIrButton(
      name: name,
      kind: FlipperSignalKind.raw,
      signal: signal,
      dutyCycle: dutyCycle,
    );
  }

  static void _rejectExtraFields(
    _RawEntry entry,
    Set<String> allowed,
    String type,
  ) {
    for (final key in entry.fields.keys) {
      if (!allowed.contains(key)) {
        throw IrImportException(
          'Field "$key" is not valid for a $type signal '
          '"${entry.fields['name']}".',
          line: entry.fieldLines[key] ?? entry.lineNumber,
        );
      }
    }
  }

  static String _requireField(_RawEntry entry, String key) {
    final value = entry.fields[key];
    if (value == null || value.isEmpty) {
      throw IrImportException(
        'Signal "${entry.fields['name']}" is missing the "$key" field.',
        line: entry.lineNumber,
      );
    }
    return value;
  }

  /// Parses four hex bytes, least-significant byte first, into a 32-bit value.
  static int _parseLittleEndianBytes(_RawEntry entry, String key) {
    final raw = _requireField(entry, key);
    final line = entry.fieldLines[key] ?? entry.lineNumber;
    final tokens = raw.trim().split(RegExp(r'\s+'));
    if (tokens.length != 4) {
      throw IrImportException(
        '"$key" must contain exactly four hex bytes '
        '(for example "04 00 00 00").',
        line: line,
      );
    }
    var value = 0;
    for (var index = 0; index < 4; index++) {
      final token = tokens[index];
      if (!RegExp(r'^[0-9a-fA-F]{2}$').hasMatch(token)) {
        throw IrImportException(
          'Invalid hex byte "$token" in "$key"; expected two hex digits.',
          line: line,
        );
      }
      final byte = int.parse(token, radix: 16);
      value |= byte << (8 * index);
    }
    return value;
  }
}

class _RawEntry {
  _RawEntry({
    required this.lineNumber,
    required this.fields,
    required this.fieldLines,
  });

  final int lineNumber;
  final Map<String, String> fields;
  final Map<String, int> fieldLines;
}
