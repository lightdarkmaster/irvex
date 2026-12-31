import 'package:flutter/foundation.dart';

/// Native error codes returned by the Android `ConsumerIrManager` bridge.
abstract final class IrErrorCode {
  static const noIrEmitter = 'NO_IR_EMITTER';
  static const unsupportedFrequency = 'UNSUPPORTED_FREQUENCY';
  static const invalidArguments = 'INVALID_ARGUMENTS';
  static const permissionDenied = 'PERMISSION_DENIED';
  static const transmitFailed = 'TRANSMIT_FAILED';
  static const irUnavailable = 'IR_UNAVAILABLE';
}

/// Why an IR operation could not be completed.
enum IrFailureKind {
  /// Android reports that this device has no consumer IR emitter.
  noEmitter,

  /// The requested carrier frequency is outside the emitter's supported ranges.
  unsupportedFrequency,

  /// The frequency or timing pattern failed validation before transmission.
  invalidRequest,

  /// Android denied the IR transmission (for example, a vendor restriction).
  permissionDenied,

  /// The emitter driver rejected the transmission.
  transmitFailed,

  /// The native bridge or Android IR service is not available.
  unavailable,

  /// An unexpected platform error occurred.
  unknown,
}

/// A carrier frequency range reported by `ConsumerIrManager`.
@immutable
class CarrierRange {
  const CarrierRange({required this.minHz, required this.maxHz});

  /// Builds a range from the map sent by the Kotlin bridge.
  factory CarrierRange.fromPlatform(Object? value) {
    if (value is! Map) {
      throw const FormatException('Carrier range is not a map.');
    }
    final min = value['min'];
    final max = value['max'];
    if (min is! int || max is! int || min <= 0 || max < min) {
      throw FormatException('Invalid carrier range: $value');
    }
    return CarrierRange(minHz: min, maxHz: max);
  }

  final int minHz;
  final int maxHz;

  bool contains(int frequencyHz) =>
      frequencyHz >= minHz && frequencyHz <= maxHz;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is CarrierRange && other.minHz == minHz && other.maxHz == maxHz;

  @override
  int get hashCode => Object.hash(minHz, maxHz);

  @override
  String toString() => 'CarrierRange($minHz..$maxHz Hz)';
}

/// The IR hardware capabilities reported by Android.
@immutable
class IrCapabilities {
  const IrCapabilities({required this.hasEmitter, required this.ranges});

  const IrCapabilities.noEmitter()
    : hasEmitter = false,
      ranges = const <CarrierRange>[];

  final bool hasEmitter;

  /// Carrier ranges sorted by [CarrierRange.minHz]. May be empty when Android
  /// has an emitter but its driver does not publish any ranges.
  final List<CarrierRange> ranges;

  /// Whether Android positively reported that [frequencyHz] is unsupported.
  ///
  /// An empty range list means "unknown", not "unsupported", so the frequency
  /// is left for the driver to validate during transmission.
  bool isKnownUnsupported(int frequencyHz) =>
      hasEmitter &&
      ranges.isNotEmpty &&
      !ranges.any((r) => r.contains(frequencyHz));
}

/// A typed failure raised by [IrBridge].
class IrException implements Exception {
  const IrException({
    required this.kind,
    required this.message,
    this.frequencyHz,
    this.supportedRanges = const <CarrierRange>[],
    this.cause,
  });

  final IrFailureKind kind;
  final String message;
  final int? frequencyHz;
  final List<CarrierRange> supportedRanges;
  final Object? cause;

  @override
  String toString() => 'IrException($kind): $message';
}

/// The boundary between Flutter and the Android IR hardware.
abstract interface class IrBridge {
  /// Queries whether an emitter exists and which carrier ranges it supports.
  Future<IrCapabilities> getCapabilities();

  /// Transmits an alternating on/off timing [pattern] in microseconds at
  /// [frequencyHz].
  ///
  /// [pattern] must be non-empty, have an even number of entries, and contain
  /// only positive microsecond durations.
  Future<void> transmit({required int frequencyHz, required List<int> pattern});
}

/// Shared timing-pattern validation used before calling the native bridge.
abstract final class IrPattern {
  static const int maxMicroseconds = 0x7fffffff;

  /// Upper bound on a single transmit pattern. Real protocols stay far below
  /// this; the cap prevents corrupted imports or backups from exhausting
  /// memory or blocking the emitter for an unreasonable duration.
  static const int maxLength = 4096;

  /// Throws [IrException] with [IrFailureKind.invalidRequest] if [pattern] is
  /// not a valid ConsumerIrManager pattern.
  static void validate(List<int> pattern) {
    if (pattern.isEmpty) {
      throw const IrException(
        kind: IrFailureKind.invalidRequest,
        message: 'The IR timing pattern is empty.',
      );
    }
    if (pattern.length > maxLength) {
      throw IrException(
        kind: IrFailureKind.invalidRequest,
        message: 'The IR timing pattern has more than $maxLength entries.',
      );
    }
    if (pattern.length.isOdd) {
      throw const IrException(
        kind: IrFailureKind.invalidRequest,
        message: 'The IR timing pattern must contain an even number of on/off durations.',
      );
    }
    for (final duration in pattern) {
      if (duration <= 0 || duration > maxMicroseconds) {
        throw IrException(
          kind: IrFailureKind.invalidRequest,
          message:
              'IR timing durations must be between 1 and $maxMicroseconds microseconds.',
        );
      }
    }
  }
}
