import 'package:irvex/core/ir/ir_bridge.dart';

/// A recorded call to [FakeIrBridge.transmit].
class TransmittedBurst {
  const TransmittedBurst({required this.frequencyHz, required this.pattern});

  final int frequencyHz;
  final List<int> pattern;
}

/// Configurable in-memory [IrBridge] for controller and widget tests.
class FakeIrBridge implements IrBridge {
  FakeIrBridge({required this.capabilities, this.onTransmit});

  IrCapabilities capabilities;
  Future<void> Function(int frequencyHz, List<int> pattern)? onTransmit;
  Object? capabilitiesError;

  final List<TransmittedBurst> transmissions = <TransmittedBurst>[];
  int capabilityRequests = 0;

  @override
  Future<IrCapabilities> getCapabilities() async {
    capabilityRequests++;
    final error = capabilitiesError;
    if (error != null) {
      throw error;
    }
    return capabilities;
  }

  @override
  Future<void> transmit({
    required int frequencyHz,
    required List<int> pattern,
  }) async {
    transmissions.add(
      TransmittedBurst(
        frequencyHz: frequencyHz,
        pattern: List<int>.unmodifiable(pattern),
      ),
    );
    final handler = onTransmit;
    if (handler != null) {
      await handler(frequencyHz, pattern);
    }
  }
}
