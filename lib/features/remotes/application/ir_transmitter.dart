import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/ir/ir_bridge.dart';
import '../../../core/ir/ir_bridge_provider.dart';
import '../../../core/ir/ir_signal.dart';

/// A user-presentable failure from sending an IR signal.
class IrSendException implements Exception {
  const IrSendException(this.message, {this.kind});

  final String message;
  final IrFailureKind? kind;

  @override
  String toString() => 'IrSendException(${kind?.name ?? 'unknown'}): $message';
}

/// Sends an encoded [IrSignal] through the native bridge and maps failures to
/// [IrSendException] so screens can show friendly inline errors.
class IrTransmitter {
  const IrTransmitter(this._bridge);

  final IrBridge _bridge;

  Future<void> send(IrSignal signal) async {
    try {
      await _bridge.transmit(
        frequencyHz: signal.carrierFrequencyHz,
        pattern: signal.pattern,
      );
    } on IrException catch (error) {
      throw IrSendException(error.message, kind: error.kind);
    } on Object {
      // Unexpected platform/plugin failures must not leak internal exception
      // details to the UI.
      throw const IrSendException(
        'The IR emitter could not send this command. Check that your phone '
        'has an IR blaster and try again.',
        kind: IrFailureKind.unknown,
      );
    }
  }
}

final irTransmitterProvider = Provider<IrTransmitter>(
  (ref) => IrTransmitter(ref.watch(irBridgeProvider)),
);

/// Cached hardware capability probe used by setup and remote screens.
final irCapabilitiesProvider = FutureProvider<IrCapabilities>(
  (ref) => ref.watch(irBridgeProvider).getCapabilities(),
  retry: (retryCount, error) => null,
);

/// Convenience selector: true only when the emitter probe has succeeded and
/// reported a functional IR blaster.
final irHasEmitterProvider = Provider<bool>((ref) {
  return ref.watch(irCapabilitiesProvider).value?.hasEmitter ?? false;
});
