import '../ir_protocol.dart';
import '../ir_signal.dart';
import 'ir_import_exception.dart';

/// A decoded raw Pronto Hex code.
///
/// Pronto's raw oscillated format (`0000`) can hold an optional once sequence
/// and an optional repeat sequence. [signal] is transmit-ready and contains
/// the once sequence, or the repeat sequence when no once sequence exists.
/// [repeatPattern] preserves the second sequence separately for hold-to-repeat
/// handling; it uses the same carrier frequency as [signal].
class ProntoCode {
  ProntoCode({
    required this.signal,
    required List<int>? repeatPattern,
    required this.oncePairCount,
    required this.repeatPairCount,
  }) : repeatPattern = repeatPattern == null
           ? null
           : List<int>.unmodifiable(repeatPattern);

  final IrSignal signal;
  final List<int>? repeatPattern;
  final int oncePairCount;
  final int repeatPairCount;

  int get carrierFrequencyHz => signal.carrierFrequencyHz;
}

/// Importer for raw Pronto Hex codes in the modulated `0000` format.
///
/// Word layout:
///   0: format (0000)
///   1: carrier frequency divisor; frequency = 1,000,000 / (word * 0.241246)
///   2: number of burst pairs in the once sequence
///   3: number of burst pairs in the repeat sequence
///   4+: mark/space pairs counted in carrier periods
///
/// References:
///  - Remote Central, "The Pronto's IR Code Format"
///  - hifi-remote.com, "Pronto IR Formats"
///  - Arduino-IRremote `SendProntoDemo`
abstract final class ProntoHexImporter {
  static const int _maxSequencePairs = 256;
  static const double _frequencyFactor = 0.241246;
  static const int _minCarrierHz = 10000;
  static const int _maxCarrierHz = 1000000;

  /// Parses one raw Pronto Hex code.
  ///
  /// Throws [IrImportException] for malformed input, unsupported Pronto
  /// variants (unmodulated `0100` or compressed short forms), zero-length
  /// timings, or implausible carrier frequencies.
  static ProntoCode parse(String input) {
    final trimmed = input.trim();
    if (trimmed.isEmpty) {
      throw const IrImportException('Pronto Hex input is empty.');
    }
    final tokens = trimmed
        .split(RegExp(r'[\s,]+'))
        .where((token) => token.isNotEmpty)
        .toList(growable: false);
    if (tokens.length < 4) {
      throw const IrImportException(
        'A Pronto Hex code needs at least four header words.',
      );
    }

    final words = <int>[];
    for (var index = 0; index < tokens.length; index++) {
      final token = tokens[index];
      if (!RegExp(r'^[0-9a-fA-F]{4}$').hasMatch(token)) {
        throw IrImportException(
          'Invalid Pronto word "$token"; expected exactly four hex digits.',
          wordIndex: index,
        );
      }
      words.add(int.parse(token, radix: 16));
    }

    final format = words[0];
    if (format == 0x0100) {
      throw const IrImportException(
        'Pronto 0100 (unmodulated) codes cannot be sent by '
        'ConsumerIrManager, which requires a modulated carrier.',
        wordIndex: 0,
      );
    }
    if (format != 0x0000) {
      throw IrImportException(
        'Unsupported Pronto format '
        '${format.toRadixString(16).toUpperCase().padLeft(4, '0')}. Only raw '
        'modulated 0000 codes are supported; compressed short forms are not.',
        wordIndex: 0,
      );
    }

    final frequencyWord = words[1];
    if (frequencyWord == 0) {
      throw const IrImportException(
        'Pronto carrier frequency divisor must be greater than zero.',
        wordIndex: 1,
      );
    }
    final carrierPeriodUs = frequencyWord * _frequencyFactor;
    final carrierFrequencyHz = (1000000 / carrierPeriodUs).round();
    if (carrierFrequencyHz < _minCarrierHz ||
        carrierFrequencyHz > _maxCarrierHz) {
      throw IrImportException(
        'Pronto carrier frequency $carrierFrequencyHz Hz is outside the '
        'supported range of 10 kHz to 1 MHz.',
        wordIndex: 1,
      );
    }

    final oncePairCount = words[2];
    final repeatPairCount = words[3];
    if (oncePairCount > _maxSequencePairs ||
        repeatPairCount > _maxSequencePairs) {
      throw IrImportException(
        'Pronto burst sequence length exceeds $_maxSequencePairs pairs.',
        wordIndex: oncePairCount > _maxSequencePairs ? 2 : 3,
      );
    }
    final totalPairs = oncePairCount + repeatPairCount;
    if (totalPairs == 0) {
      throw const IrImportException(
        'Pronto code declares no once or repeat burst pairs.',
      );
    }

    final expectedWords = 4 + totalPairs * 2;
    if (words.length < expectedWords) {
      throw IrImportException(
        'Pronto code declares $totalPairs burst pairs and needs '
        '$expectedWords words, but only ${words.length} were provided.',
      );
    }
    if (words.length > expectedWords) {
      throw IrImportException(
        'Pronto code declares $totalPairs burst pairs ($expectedWords words) '
        'but ${words.length - expectedWords} extra words were provided.',
      );
    }

    var wordCursor = 4;
    final oncePattern = oncePairCount == 0
        ? null
        : _decodeSequence(
            words,
            startWordIndex: wordCursor,
            pairCount: oncePairCount,
            carrierPeriodUs: carrierPeriodUs,
          );
    wordCursor += oncePairCount * 2;
    final repeatPattern = repeatPairCount == 0
        ? null
        : _decodeSequence(
            words,
            startWordIndex: wordCursor,
            pairCount: repeatPairCount,
            carrierPeriodUs: carrierPeriodUs,
          );

    final primaryPattern = oncePattern ?? repeatPattern!;
    return ProntoCode(
      signal: IrSignal(
        carrierFrequencyHz: carrierFrequencyHz,
        pattern: primaryPattern,
        protocol: IrProtocol.raw,
      ),
      repeatPattern: repeatPattern,
      oncePairCount: oncePairCount,
      repeatPairCount: repeatPairCount,
    );
  }

  static List<int> _decodeSequence(
    List<int> words, {
    required int startWordIndex,
    required int pairCount,
    required double carrierPeriodUs,
  }) {
    final pattern = <int>[];
    for (var pair = 0; pair < pairCount; pair++) {
      final markIndex = startWordIndex + pair * 2;
      final spaceIndex = markIndex + 1;
      final markWords = words[markIndex];
      final spaceWords = words[spaceIndex];
      if (markWords == 0 || spaceWords == 0) {
        throw IrImportException(
          'Pronto timings must be positive carrier-period counts.',
          wordIndex: markWords == 0 ? markIndex : spaceIndex,
        );
      }
      final markUs = (markWords * carrierPeriodUs).round();
      final spaceUs = (spaceWords * carrierPeriodUs).round();
      if (markUs <= 0 || spaceUs <= 0) {
        throw IrImportException(
          'Pronto timing rounds to zero microseconds.',
          wordIndex: markUs <= 0 ? markIndex : spaceIndex,
        );
      }
      pattern
        ..add(markUs)
        ..add(spaceUs);
    }
    return pattern;
  }
}
