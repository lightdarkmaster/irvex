import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:irvex/core/ir/ir_bridge.dart';
import 'package:irvex/core/ir/ir_bridge_provider.dart';
import 'package:irvex/features/ir_test/application/ir_test_controller.dart';
import 'package:irvex/features/ir_test/domain/diagnostic_burst.dart';

import '../../helpers/fake_ir_bridge.dart';

const _supported = IrCapabilities(
  hasEmitter: true,
  ranges: <CarrierRange>[CarrierRange(minHz: 30000, maxHz: 40000)],
);

FakeIrBridge _bridge({
  IrCapabilities capabilities = _supported,
  Future<void> Function(int frequencyHz, List<int> pattern)? onTransmit,
}) {
  return FakeIrBridge(capabilities: capabilities, onTransmit: onTransmit);
}

ProviderContainer _container(FakeIrBridge bridge) {
  final container = ProviderContainer(
    overrides: [irBridgeProvider.overrideWithValue(bridge)],
  );
  addTearDown(container.dispose);
  return container;
}

Future<IrTestState> _load(ProviderContainer container) {
  return container.read(irTestControllerProvider.future);
}

void main() {
  test('loads capabilities from the bridge', () async {
    final bridge = _bridge();
    final container = _container(bridge);

    final state = await _load(container);

    expect(state.capabilities.hasEmitter, isTrue);
    expect(state.capabilities.ranges, _supported.ranges);
    expect(state.selectedFrequencyHz, defaultTestFrequencyHz);
    expect(state.isSending, isFalse);
    expect(state.lastOutcome, isNull);
    expect(bridge.capabilityRequests, 1);
  });

  test('exposes a probe failure as an async error', () async {
    final bridge = _bridge();
    bridge.capabilitiesError = const IrException(
      kind: IrFailureKind.unavailable,
      message: 'IR service unavailable.',
    );
    final container = _container(bridge);

    await expectLater(
      _load(container),
      throwsA(
        isA<IrException>().having(
          (e) => e.message,
          'message',
          'IR service unavailable.',
        ),
      ),
    );
    expect(container.read(irTestControllerProvider).hasError, isTrue);
  });

  test('sends the diagnostic burst at the selected frequency', () async {
    final bridge = _bridge();
    final container = _container(bridge);
    await _load(container);

    await container.read(irTestControllerProvider.notifier).sendTestBurst();
    final state = container.read(irTestControllerProvider).requireValue;

    expect(bridge.transmissions, hasLength(1));
    expect(bridge.transmissions.single.frequencyHz, 38000);
    expect(bridge.transmissions.single.pattern, DiagnosticBurst.pattern);
    expect(bridge.transmissions.single.pattern, hasLength(40));
    expect(state.isSending, isFalse);
    expect(state.lastOutcome?.isSuccess, isTrue);
    expect(state.lastOutcome?.frequencyHz, 38000);
    expect(state.lastOutcome?.elapsedMs, isNotNull);
  });

  test(
    'selecting a frequency updates state and clears the old result',
    () async {
      final bridge = _bridge();
      final container = _container(bridge);
      await _load(container);
      final notifier = container.read(irTestControllerProvider.notifier);
      await notifier.sendTestBurst();
      expect(
        container.read(irTestControllerProvider).requireValue.lastOutcome,
        isNotNull,
      );

      notifier.selectFrequency(40000);
      await notifier.sendTestBurst();

      final state = container.read(irTestControllerProvider).requireValue;
      expect(state.selectedFrequencyHz, 40000);
      expect(bridge.transmissions.last.frequencyHz, 40000);
      expect(state.lastOutcome?.frequencyHz, 40000);
    },
  );

  test('shows an unsupported-frequency failure returned by the bridge', () async {
    final bridge = _bridge(
      onTransmit: (frequencyHz, _) async {
        throw IrException(
          kind: IrFailureKind.unsupportedFrequency,
          message:
              "This phone's IR emitter does not support $frequencyHz Hz. Supported ranges: 30000-40000 Hz.",
          frequencyHz: frequencyHz,
          supportedRanges: _supported.ranges,
        );
      },
    );
    final container = _container(bridge);
    await _load(container);
    final notifier = container.read(irTestControllerProvider.notifier);
    notifier.selectFrequency(56000);

    await notifier.sendTestBurst();
    final state = container.read(irTestControllerProvider).requireValue;

    expect(state.isSending, isFalse);
    expect(state.lastOutcome?.isSuccess, isFalse);
    expect(state.lastOutcome?.failureKind, IrFailureKind.unsupportedFrequency);
    expect(state.lastOutcome?.message, contains('does not support 56000 Hz'));
    expect(state.lastOutcome?.frequencyHz, 56000);
  });

  test(
    'converts unexpected transmission errors into an unknown failure',
    () async {
      final bridge = _bridge(
        onTransmit: (_, _) async => throw StateError('driver exploded'),
      );
      final container = _container(bridge);
      await _load(container);

      await container.read(irTestControllerProvider.notifier).sendTestBurst();
      final outcome = container
          .read(irTestControllerProvider)
          .requireValue
          .lastOutcome;

      expect(outcome?.isSuccess, isFalse);
      expect(outcome?.failureKind, IrFailureKind.unknown);
      expect(outcome?.message, contains('driver exploded'));
    },
  );

  test('refuses to transmit when no emitter is present', () async {
    final bridge = _bridge(capabilities: const IrCapabilities.noEmitter());
    final container = _container(bridge);
    await _load(container);

    await container.read(irTestControllerProvider.notifier).sendTestBurst();
    final state = container.read(irTestControllerProvider).requireValue;

    expect(bridge.transmissions, isEmpty);
    expect(state.lastOutcome?.isSuccess, isFalse);
    expect(state.lastOutcome?.failureKind, IrFailureKind.noEmitter);
    expect(state.lastOutcome?.message, contains('no IR emitter'));
  });

  test('ignores frequency changes while a burst is in flight', () async {
    final gate = Completer<void>();
    final bridge = _bridge(onTransmit: (_, _) => gate.future);
    final container = _container(bridge);
    await _load(container);
    final notifier = container.read(irTestControllerProvider.notifier);

    final send = notifier.sendTestBurst();
    await Future<void>.delayed(Duration.zero);
    expect(
      container.read(irTestControllerProvider).requireValue.isSending,
      isTrue,
    );

    notifier.selectFrequency(40000);
    expect(
      container.read(irTestControllerProvider).requireValue.selectedFrequencyHz,
      38000,
    );

    gate.complete();
    await send;
    expect(
      container.read(irTestControllerProvider).requireValue.isSending,
      isFalse,
    );
  });
}
