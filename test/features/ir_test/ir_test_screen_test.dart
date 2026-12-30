import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:irvex/app/theme/app_theme.dart';
import 'package:irvex/core/ir/ir_bridge.dart';
import 'package:irvex/core/ir/ir_bridge_provider.dart';
import 'package:irvex/features/ir_test/application/ir_test_controller.dart';
import 'package:irvex/features/ir_test/domain/diagnostic_burst.dart';
import 'package:irvex/features/ir_test/presentation/ir_test_screen.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers/fake_ir_bridge.dart';

const _supported = IrCapabilities(
  hasEmitter: true,
  ranges: <CarrierRange>[
    CarrierRange(minHz: 30000, maxHz: 30000),
    CarrierRange(minHz: 36000, maxHz: 40000),
  ],
);

Future<ProviderContainer> _pumpApp(
  WidgetTester tester,
  FakeIrBridge bridge,
) async {
  final container = ProviderContainer(
    overrides: [irBridgeProvider.overrideWithValue(bridge)],
  );
  addTearDown(container.dispose);
  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: AppTheme.dark,
        home: const IrTestScreen(),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return container;
}

FilledButton _sendButton(WidgetTester tester) {
  return tester.widget<FilledButton>(find.byKey(const Key('send-test-burst')));
}

void main() {
  testWidgets('shows supported carrier ranges and sends a test burst', (
    tester,
  ) async {
    final bridge = FakeIrBridge(capabilities: _supported);
    final container = await _pumpApp(tester, bridge);

    expect(find.text('IR bridge test'), findsOneWidget);
    expect(find.text('Available'), findsOneWidget);
    expect(find.text('30 kHz – 30 kHz'), findsOneWidget);
    expect(find.text('36 kHz – 40 kHz'), findsOneWidget);
    expect(find.byKey(const Key('no-ir-banner')), findsNothing);
    expect(_sendButton(tester).onPressed, isNotNull);

    await tester.ensureVisible(find.byKey(const Key('send-test-burst')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('send-test-burst')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('ir-test-result')), findsOneWidget);
    expect(find.text('Burst sent at 38 kHz'), findsOneWidget);
    expect(
      find.text('Android accepted the burst for transmission.'),
      findsOneWidget,
    );
    expect(bridge.transmissions, hasLength(1));
    expect(bridge.transmissions.single.frequencyHz, 38000);
    expect(bridge.transmissions.single.pattern, DiagnosticBurst.pattern);
    expect(
      container
          .read(irTestControllerProvider)
          .requireValue
          .lastOutcome
          ?.isSuccess,
      isTrue,
    );
  });

  testWidgets('explains a missing emitter and disables sending', (
    tester,
  ) async {
    final bridge = FakeIrBridge(capabilities: const IrCapabilities.noEmitter());
    final container = await _pumpApp(tester, bridge);

    expect(find.byKey(const Key('no-ir-banner')), findsOneWidget);
    expect(find.text('No IR emitter detected'), findsOneWidget);
    expect(
      find.textContaining('Android reports no infrared blaster'),
      findsOneWidget,
    );
    expect(find.text('Not found'), findsOneWidget);
    expect(find.byKey(const Key('carrier-ranges')), findsNothing);
    expect(_sendButton(tester).onPressed, isNull);

    // Even if invoked directly, the controller never touches the bridge.
    await container.read(irTestControllerProvider.notifier).sendTestBurst();
    await tester.pumpAndSettle();
    expect(bridge.transmissions, isEmpty);
    expect(find.text('No IR emitter'), findsOneWidget);
  });

  testWidgets('selecting 56 kHz shows the warning and native rejection', (
    tester,
  ) async {
    final bridge = FakeIrBridge(
      capabilities: _supported,
      onTransmit: (frequencyHz, _) async {
        if (frequencyHz == 56000) {
          throw const IrException(
            kind: IrFailureKind.unsupportedFrequency,
            message: "This phone's IR emitter does not support 56000 Hz. Supported ranges: 30000-30000 Hz, 36000-40000 Hz.",
            frequencyHz: 56000,
          );
        }
      },
    );
    await _pumpApp(tester, bridge);

    await tester.tap(find.byKey(const Key('ir-frequency-dropdown')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('56 kHz').last);
    await tester.pumpAndSettle();

    expect(
      find.textContaining('Not in the ranges reported by this phone'),
      findsOneWidget,
    );
    expect(find.text('Send test burst · 56 kHz'), findsOneWidget);

    await tester.ensureVisible(find.byKey(const Key('send-test-burst')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('send-test-burst')));
    await tester.pumpAndSettle();

    expect(bridge.transmissions.single.frequencyHz, 56000);
    expect(find.byKey(const Key('ir-test-result')), findsOneWidget);
    expect(find.text('Frequency not supported'), findsOneWidget);
    expect(find.textContaining('does not support 56000 Hz'), findsOneWidget);
  });

  testWidgets('treats unreported ranges as unknown rather than unsupported', (
    tester,
  ) async {
    final bridge = FakeIrBridge(
      capabilities: const IrCapabilities(hasEmitter: true, ranges: []),
    );
    await _pumpApp(tester, bridge);

    expect(find.text('Available'), findsOneWidget);
    expect(
      find.textContaining('did not report any carrier frequency ranges'),
      findsOneWidget,
    );
    expect(
      find.textContaining('Within the carrier ranges reported'),
      findsNothing,
    );
    expect(find.textContaining('Not in the ranges reported'), findsNothing);
    expect(_sendButton(tester).onPressed, isNotNull);
  });

  testWidgets('shows a probe error and can retry', (tester) async {
    final bridge = FakeIrBridge(capabilities: _supported)
      ..capabilitiesError = const IrException(
        kind: IrFailureKind.unavailable,
        message: 'IR service unavailable.',
      );
    await _pumpApp(tester, bridge);

    expect(find.byKey(const Key('ir-probe-error')), findsOneWidget);
    expect(find.text('IR service unavailable.'), findsOneWidget);

    bridge.capabilitiesError = null;
    await tester.tap(find.byKey(const Key('retry-ir-probe')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('ir-probe-error')), findsNothing);
    expect(find.text('IR bridge test'), findsOneWidget);
    expect(find.text('Available'), findsOneWidget);
    expect(bridge.capabilityRequests, 2);
  });
}
