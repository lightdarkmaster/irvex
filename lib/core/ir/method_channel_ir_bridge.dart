import 'package:flutter/services.dart';

import 'ir_bridge.dart';

/// [IrBridge] backed by the Kotlin `ConsumerIrManager` MethodChannel.
class MethodChannelIrBridge implements IrBridge {
  const MethodChannelIrBridge([
    this._channel = const MethodChannel(channelName),
  ]);

  static const String channelName = 'dev.irvex/ir';

  final MethodChannel _channel;

  @override
  Future<IrCapabilities> getCapabilities() async {
    try {
      final hasEmitter =
          await _channel.invokeMethod<bool>('hasIrEmitter') ?? false;
      if (!hasEmitter) {
        return const IrCapabilities.noEmitter();
      }

      final rawRanges =
          await _channel.invokeMethod<List<Object?>>('getCarrierFrequencies') ??
          const <Object?>[];
      final ranges = <CarrierRange>[];
      for (final rawRange in rawRanges) {
        ranges.add(CarrierRange.fromPlatform(rawRange));
      }
      ranges.sort((a, b) => a.minHz.compareTo(b.minHz));
      return IrCapabilities(
        hasEmitter: true,
        ranges: List<CarrierRange>.unmodifiable(ranges),
      );
    } on PlatformException catch (error) {
      throw _mapPlatformException(error);
    } on MissingPluginException catch (error) {
      throw IrException(
        kind: IrFailureKind.unavailable,
        message: 'The native IR bridge is unavailable. Run IRVEX on an Android phone.',
        cause: error,
      );
    } on FormatException catch (error) {
      throw IrException(
        kind: IrFailureKind.unknown,
        message: 'Android returned an unreadable IR capability response.',
        cause: error,
      );
    }
  }

  @override
  Future<void> transmit({
    required int frequencyHz,
    required List<int> pattern,
  }) async {
    if (frequencyHz <= 0 || frequencyHz > IrPattern.maxMicroseconds) {
      throw IrException(
        kind: IrFailureKind.invalidRequest,
        message: 'Carrier frequency must be a positive 32-bit integer.',
        frequencyHz: frequencyHz,
      );
    }
    IrPattern.validate(pattern);

    try {
      await _channel.invokeMethod<void>('transmit', <String, Object>{
        'frequency': frequencyHz,
        'pattern': pattern,
      });
    } on PlatformException catch (error) {
      throw _mapPlatformException(error, frequencyHz: frequencyHz);
    } on MissingPluginException catch (error) {
      throw IrException(
        kind: IrFailureKind.unavailable,
        message: 'The native IR bridge is unavailable. Run IRVEX on an Android phone.',
        frequencyHz: frequencyHz,
        cause: error,
      );
    }
  }

  IrException _mapPlatformException(
    PlatformException error, {
    int? frequencyHz,
  }) {
    final kind = switch (error.code) {
      IrErrorCode.noIrEmitter => IrFailureKind.noEmitter,
      IrErrorCode.unsupportedFrequency => IrFailureKind.unsupportedFrequency,
      IrErrorCode.invalidArguments => IrFailureKind.invalidRequest,
      IrErrorCode.permissionDenied => IrFailureKind.permissionDenied,
      IrErrorCode.transmitFailed => IrFailureKind.transmitFailed,
      IrErrorCode.irUnavailable => IrFailureKind.unavailable,
      _ => IrFailureKind.unknown,
    };

    final details = error.details;
    var reportedFrequency = frequencyHz;
    final ranges = <CarrierRange>[];
    if (details is Map) {
      final rawFrequency = details['frequency'];
      if (rawFrequency is int) {
        reportedFrequency = rawFrequency;
      }
      final rawRanges = details['ranges'];
      if (rawRanges is List) {
        for (final rawRange in rawRanges) {
          try {
            ranges.add(CarrierRange.fromPlatform(rawRange));
          } on FormatException {
            // Ignore malformed range details; the error itself is still useful.
          }
        }
      }
    }

    return IrException(
      kind: kind,
      message:
          error.message ??
          'The IR emitter could not complete the request (${error.code}).',
      frequencyHz: reportedFrequency,
      supportedRanges: List<CarrierRange>.unmodifiable(ranges),
      cause: error,
    );
  }
}
