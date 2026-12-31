import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/ir/ir_bridge.dart';
import '../../../core/ir/ir_bridge_provider.dart';
import '../domain/diagnostic_burst.dart';

/// Carrier frequencies offered by the Phase 1 hardware test screen.
const List<int> commonTestFrequenciesHz = <int>[36000, 38000, 40000, 56000];

const int defaultTestFrequencyHz = 38000;

/// The result of the most recent test transmission.
class IrTestOutcome {
  const IrTestOutcome.success({
    required this.frequencyHz,
    required this.elapsedMs,
  }) : isSuccess = true,
       message = 'Android accepted the burst for transmission.',
       failureKind = null;

  const IrTestOutcome.failure({
    required this.frequencyHz,
    required this.message,
    required IrFailureKind this.failureKind,
  }) : isSuccess = false,
       elapsedMs = null;

  final bool isSuccess;
  final int frequencyHz;
  final String message;
  final int? elapsedMs;
  final IrFailureKind? failureKind;
}

/// State for the native IR bridge test screen.
class IrTestState {
  const IrTestState({
    required this.capabilities,
    this.selectedFrequencyHz = defaultTestFrequencyHz,
    this.isSending = false,
    this.lastOutcome,
  });

  final IrCapabilities capabilities;
  final int selectedFrequencyHz;
  final bool isSending;
  final IrTestOutcome? lastOutcome;

  IrTestState copyWith({
    IrCapabilities? capabilities,
    int? selectedFrequencyHz,
    bool? isSending,
    IrTestOutcome? lastOutcome,
    bool clearOutcome = false,
  }) {
    return IrTestState(
      capabilities: capabilities ?? this.capabilities,
      selectedFrequencyHz: selectedFrequencyHz ?? this.selectedFrequencyHz,
      isSending: isSending ?? this.isSending,
      lastOutcome: clearOutcome ? null : (lastOutcome ?? this.lastOutcome),
    );
  }
}

/// Loads hardware capabilities and sends the diagnostic test burst.
class IrTestController extends AsyncNotifier<IrTestState> {
  @override
  Future<IrTestState> build() async {
    final bridge = ref.watch(irBridgeProvider);
    final capabilities = await bridge.getCapabilities();
    return IrTestState(capabilities: capabilities);
  }

  void selectFrequency(int frequencyHz) {
    final current = state.value;
    if (current == null || current.isSending) {
      return;
    }
    state = AsyncData(
      current.copyWith(selectedFrequencyHz: frequencyHz, clearOutcome: true),
    );
  }

  Future<void> sendTestBurst() async {
    final current = state.value;
    if (current == null || current.isSending) {
      return;
    }

    final frequencyHz = current.selectedFrequencyHz;
    if (!current.capabilities.hasEmitter) {
      state = AsyncData(
        current.copyWith(
          lastOutcome: IrTestOutcome.failure(
            frequencyHz: frequencyHz,
            message: 'This phone has no IR emitter reported by Android, so nothing was sent.',
            failureKind: IrFailureKind.noEmitter,
          ),
        ),
      );
      return;
    }

    state = AsyncData(current.copyWith(isSending: true, clearOutcome: true));
    final stopwatch = Stopwatch()..start();

    IrTestOutcome outcome;
    try {
      await ref
          .read(irBridgeProvider)
          .transmit(frequencyHz: frequencyHz, pattern: DiagnosticBurst.pattern);
      stopwatch.stop();
      outcome = IrTestOutcome.success(
        frequencyHz: frequencyHz,
        elapsedMs: stopwatch.elapsedMilliseconds,
      );
    } on IrException catch (error) {
      outcome = IrTestOutcome.failure(
        frequencyHz: frequencyHz,
        message: error.message,
        failureKind: error.kind,
      );
    } catch (error) {
      // This is the dedicated hardware diagnostic screen; keeping the raw
      // error text helps developers distinguish bridge/plugin failures.
      outcome = IrTestOutcome.failure(
        frequencyHz: frequencyHz,
        message: 'Unexpected error while transmitting: $error',
        failureKind: IrFailureKind.unknown,
      );
    }

    final latest = state.value;
    if (latest == null) {
      return;
    }
    state = AsyncData(latest.copyWith(isSending: false, lastOutcome: outcome));
  }
}

final irTestControllerProvider =
    AsyncNotifierProvider<IrTestController, IrTestState>(
      IrTestController.new,
      // Hardware probes are user-triggered. Riverpod 3 retries failing
      // providers by default; that would silently hammer the IR service.
      retry: (retryCount, error) => null,
    );
