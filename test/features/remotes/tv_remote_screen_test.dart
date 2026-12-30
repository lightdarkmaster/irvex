import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:irvex/app/theme/app_theme.dart';
import 'package:irvex/core/ir/ir_bridge.dart';
import 'package:irvex/core/ir/ir_bridge_provider.dart';
import 'package:irvex/core/settings/ui_settings.dart';
import 'package:irvex/features/remotes/data/asset_code_catalog_repository.dart';
import 'package:irvex/features/remotes/domain/code_catalog.dart';
import 'package:irvex/features/remotes/domain/code_set.dart';
import 'package:irvex/features/remotes/presentation/shared/remote_button.dart';
import 'package:irvex/features/remotes/presentation/tv/tv_remote_controls.dart';
import 'package:irvex/features/remotes/presentation/tv/tv_remote_screen.dart';
import 'package:irvex/features/remotes/presentation/tv/tv_remote_slab.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers/fake_ir_bridge.dart';

const _supported = IrCapabilities(
  hasEmitter: true,
  ranges: <CarrierRange>[CarrierRange(minHz: 30000, maxHz: 60000)],
);

Future<void> _usePhoneSize(
  WidgetTester tester, [
  Size size = const Size(430, 932),
]) async {
  await tester.binding.setSurfaceSize(size);
  addTearDown(() => tester.binding.setSurfaceSize(null));
}

TvRemoteBodyPainter _bodyPainter(WidgetTester tester) {
  final paint = tester.widget<CustomPaint>(
    find.byKey(const Key('tv-remote-body')),
  );
  return paint.painter! as TvRemoteBodyPainter;
}

Future<ProviderContainer> _pumpRemote(
  WidgetTester tester,
  CodeSet codeSet,
  FakeIrBridge bridge, {
  bool offerSave = false,
  Size size = const Size(430, 932),
}) async {
  await _usePhoneSize(tester, size);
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
        home: TvRemoteScreen(codeSet: codeSet, offerSave: offerSave),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return container;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late CodeCatalog catalog;

  setUpAll(() async {
    catalog = await const AssetSampleCodeCatalogRepository().load();
  });

  testWidgets(
    'renders main TV controls, sends real codes and opens More sheet',
    (tester) async {
      final codeSet = catalog.codeSetById('tv-samsung-bn59-01301a')!;
      final bridge = FakeIrBridge(capabilities: _supported);
      await _pumpRemote(tester, codeSet, bridge);

      expect(find.text('Samsung TV'), findsWidgets);
      expect(find.text('Samsung · BN59-01301A'), findsOneWidget);
      expect(find.byKey(const Key('remote-limited-note')), findsNothing);

      for (final actionId in <String>[
        'power',
        'input',
        'mute',
        'volumeUp',
        'volumeDown',
        'channelUp',
        'channelDown',
        'dpadUp',
        'dpadDown',
        'dpadLeft',
        'dpadRight',
        'ok',
        'back',
        'home',
      ]) {
        expect(
          find.byKey(Key('tv-action-$actionId')),
          findsOneWidget,
          reason: actionId,
        );
      }
      expect(find.byKey(const Key('tv-action-menu')), findsNothing);
      expect(find.byKey(const Key('tv-action-digit5')), findsNothing);
      expect(find.byKey(const Key('tv-more-button')), findsOneWidget);
      expect(find.byKey(const Key('save-remote-bar')), findsOneWidget);

      // Every main control keeps a 48dp+ touch target.
      for (final actionId in <String>[
        'power',
        'volumeUp',
        'volumeDown',
        'dpadUp',
        'ok',
        'home',
      ]) {
        final size = tester.getSize(find.byKey(Key('tv-action-$actionId')));
        expect(size.width, greaterThanOrEqualTo(48), reason: actionId);
        expect(size.height, greaterThanOrEqualTo(48), reason: actionId);
      }

      final powerSignal = codeSet.signalFor('power')!;
      await tester.tap(find.byKey(const Key('tv-action-power')));
      await tester.pumpAndSettle();
      expect(bridge.transmissions, hasLength(1));
      expect(
        bridge.transmissions.single.frequencyHz,
        powerSignal.carrierFrequencyHz,
      );
      expect(bridge.transmissions.single.pattern, powerSignal.pattern);

      await tester.tap(find.byKey(const Key('tv-action-volumeUp')));
      await tester.pumpAndSettle();
      expect(
        bridge.transmissions.last.pattern,
        codeSet.signalFor('volumeUp')!.pattern,
      );

      // "More" opens the less-used controls bottom sheet.
      await tester.tap(find.byKey(const Key('tv-more-button')));
      await tester.pumpAndSettle();
      expect(find.text('More controls'), findsOneWidget);
      expect(find.byKey(const Key('sheet-action-menu')), findsOneWidget);
      expect(find.byKey(const Key('sheet-action-digit5')), findsOneWidget);
      expect(find.byKey(const Key('sheet-action-digit0')), findsOneWidget);

      await tester.tap(find.byKey(const Key('sheet-action-digit5')));
      await tester.pumpAndSettle();
      expect(
        bridge.transmissions.last.pattern,
        codeSet.signalFor('digit5')!.pattern,
      );
      expect(
        bridge.transmissions.last.frequencyHz,
        codeSet.signalFor('digit5')!.carrierFrequencyHz,
      );

      await tester.tap(find.byKey(const Key('sheet-action-menu')));
      await tester.pumpAndSettle();
      expect(
        bridge.transmissions.last.pattern,
        codeSet.signalFor('menu')!.pattern,
      );
    },
  );

  testWidgets('sends instantly and blinks the IR LED on every transmission', (
    tester,
  ) async {
    final codeSet = catalog.codeSetById('tv-samsung-bn59-01301a')!;
    final bridge = FakeIrBridge(capabilities: _supported);
    await _pumpRemote(tester, codeSet, bridge);

    final gate = Completer<void>();
    bridge.onTransmit = (_, _) => gate.future;
    expect(_bodyPainter(tester).ledIntensity, 0);

    await tester.tap(find.byKey(const Key('tv-action-power')));
    // The native send already started; nothing waited for the press spring.
    expect(bridge.transmissions, hasLength(1));

    await tester.pump();
    await tester.pump(const Duration(milliseconds: 90));
    expect(_bodyPainter(tester).ledIntensity, greaterThan(0.2));

    // The LED pulse is short; the queued native completion still shows the
    // sending indicator until the bridge answers.
    await tester.pump(const Duration(milliseconds: 600));
    expect(_bodyPainter(tester).ledIntensity, 0);
    expect(find.byKey(const Key('remote-sending-indicator')), findsOneWidget);

    gate.complete();
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('remote-sending-indicator')), findsNothing);

    // A second transmission starts a new blink.
    bridge.onTransmit = null;
    await tester.tap(find.byKey(const Key('tv-action-mute')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 90));
    expect(_bodyPainter(tester).ledIntensity, greaterThan(0.2));
    await tester.pumpAndSettle();
    expect(bridge.transmissions, hasLength(2));
  });

  testWidgets('uses bounded blur layers and repaints controls in isolation', (
    tester,
  ) async {
    final codeSet = catalog.codeSetById('tv-samsung-bn59-01301a')!;
    await _pumpRemote(tester, codeSet, FakeIrBridge(capabilities: _supported));

    // Glass app bar, glass device header and glass save bar only.
    expect(find.byType(BackdropFilter), findsNWidgets(3));
    final controls =
        find.byType(RemoteButton).evaluate().length +
        find.byType(MetallicDpad).evaluate().length +
        find.byType(RockerSwitch).evaluate().length;
    final boundaries = find.byType(RepaintBoundary).evaluate().length;
    expect(controls, 9); // 6 RemoteButtons + D-pad + 2 rockers
    expect(boundaries, greaterThanOrEqualTo(controls + 2));
  });

  testWidgets('settings sheet toggles reduced motion and flat low-power mode', (
    tester,
  ) async {
    final codeSet = catalog.codeSetById('tv-samsung-bn59-01301a')!;
    final bridge = FakeIrBridge(capabilities: _supported);
    final container = await _pumpRemote(tester, codeSet, bridge);

    expect(find.byType(TvRemoteSlab), findsOneWidget);
    var slab = tester.widget<TvRemoteSlab>(find.byType(TvRemoteSlab));
    expect(slab.tilt, isNotNull);
    expect(_bodyPainter(tester).flatMode, isFalse);

    await tester.tap(find.byKey(const Key('remote-settings-button')));
    await tester.pumpAndSettle();
    expect(find.text('Remote feel'), findsOneWidget);
    expect(find.byKey(const Key('setting-reduce-motion')), findsOneWidget);
    expect(find.byKey(const Key('setting-flat-mode')), findsOneWidget);

    // Reduce motion: tilt/springs/stagger stop, glass stays.
    await tester.tap(find.byKey(const Key('setting-reduce-motion')));
    await tester.pumpAndSettle();
    expect(container.read(uiSettingsProvider).reduceMotion, isTrue);
    slab = tester.widget<TvRemoteSlab>(find.byType(TvRemoteSlab));
    expect(slab.tilt, isNull);
    expect(find.byType(BackdropFilter), findsAtLeastNWidgets(2));

    // Flat mode: no BackdropFilter, shader, tilt or bevel shadows.
    await tester.tap(find.byKey(const Key('setting-flat-mode')));
    await tester.pumpAndSettle();
    expect(container.read(uiSettingsProvider).flatMode, isTrue);
    expect(find.byType(BackdropFilter), findsNothing);
    slab = tester.widget<TvRemoteSlab>(find.byType(TvRemoteSlab));
    expect(slab.tilt, isNull);
    expect(slab.shader, isNull);
    expect(_bodyPainter(tester).flatMode, isTrue);

    await tester.tap(find.byKey(const Key('settings-done')));
    await tester.pumpAndSettle();
    expect(find.text('Remote feel'), findsNothing);

    // Sending still works immediately in flat mode.
    await tester.tap(find.byKey(const Key('tv-action-power')));
    expect(bridge.transmissions, hasLength(1));
    await tester.pumpAndSettle();
    expect(_bodyPainter(tester).flatMode, isTrue);
  });

  testWidgets('shows the IR sending indicator while a signal is in flight', (
    tester,
  ) async {
    final codeSet = catalog.codeSetById('tv-samsung-bn59-01301a')!;
    final bridge = FakeIrBridge(capabilities: _supported);
    await _pumpRemote(tester, codeSet, bridge);

    final gate = Completer<void>();
    bridge.onTransmit = (_, _) => gate.future;

    expect(find.byKey(const Key('remote-sending-indicator')), findsNothing);
    await tester.tap(find.byKey(const Key('tv-action-mute')));
    await tester.pump();

    expect(find.byKey(const Key('remote-sending-indicator')), findsOneWidget);
    expect(find.text('IR sending'), findsOneWidget);

    gate.complete();
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('remote-sending-indicator')), findsNothing);
    expect(find.text('IR sending'), findsNothing);
    expect(bridge.transmissions, hasLength(1));
  });

  testWidgets('hides controls that have no code for a limited code set', (
    tester,
  ) async {
    final sharp = catalog.codeSetById('tv-sharp-lc-42lb261u')!;
    final bridge = FakeIrBridge(capabilities: _supported);
    await _pumpRemote(tester, sharp, bridge);

    expect(find.byKey(const Key('tv-action-power')), findsOneWidget);
    expect(find.byKey(const Key('tv-action-volumeUp')), findsOneWidget);
    expect(find.byKey(const Key('tv-action-volumeDown')), findsOneWidget);
    expect(find.byKey(const Key('tv-action-channelUp')), findsOneWidget);
    expect(find.byKey(const Key('tv-action-mute')), findsOneWidget);

    expect(find.byKey(const Key('tv-action-input')), findsNothing);
    expect(find.byKey(const Key('tv-action-dpadUp')), findsNothing);
    expect(find.byKey(const Key('tv-action-ok')), findsNothing);
    expect(find.byKey(const Key('tv-action-home')), findsNothing);
    expect(find.byKey(const Key('tv-action-back')), findsNothing);
    expect(find.byKey(const Key('tv-more-button')), findsNothing);
    expect(find.byKey(const Key('remote-limited-note')), findsOneWidget);
    expect(find.textContaining('D-pad'), findsOneWidget);

    await tester.tap(find.byKey(const Key('tv-action-power')));
    await tester.pumpAndSettle();
    expect(bridge.transmissions, hasLength(1));
    expect(
      bridge.transmissions.single.pattern,
      sharp.signalFor('power')!.pattern,
    );
  });

  testWidgets('TCL code set hides channel, menu and digit controls', (
    tester,
  ) async {
    final tcl = catalog.codeSetById('tv-tcl-50s423')!;
    await _pumpRemote(tester, tcl, FakeIrBridge(capabilities: _supported));

    expect(find.byKey(const Key('tv-action-channelUp')), findsNothing);
    expect(find.byKey(const Key('tv-action-input')), findsNothing);
    expect(find.byKey(const Key('tv-more-button')), findsNothing);
    expect(find.byKey(const Key('tv-action-ok')), findsOneWidget);
    expect(find.byKey(const Key('tv-action-volumeUp')), findsOneWidget);
    expect(find.textContaining('Not in this code set'), findsOneWidget);
    expect(find.textContaining('Channel, Menu, Number pad'), findsOneWidget);
  });

  testWidgets(
    'disables all sending with a friendly banner when no emitter exists',
    (tester) async {
      final codeSet = catalog.codeSetById('tv-samsung-bn59-01301a')!;
      final bridge = FakeIrBridge(
        capabilities: const IrCapabilities.noEmitter(),
      );
      await _pumpRemote(tester, codeSet, bridge);

      expect(find.byKey(const Key('no-ir-emitter-banner')), findsOneWidget);
      expect(find.text('No IR emitter detected'), findsOneWidget);

      final powerButton = tester.widget<RemoteButton>(
        find.byKey(const Key('tv-action-power')),
      );
      expect(powerButton.onPressed, isNull);

      await tester.tap(find.byKey(const Key('tv-action-power')));
      await tester.pumpAndSettle();
      expect(bridge.transmissions, isEmpty);
    },
  );

  testWidgets(
    'fits a narrow 320dp phone without overflow and keeps 48dp targets',
    (tester) async {
      final codeSet = catalog.codeSetById('tv-samsung-bn59-01301a')!;
      await _pumpRemote(
        tester,
        codeSet,
        FakeIrBridge(capabilities: _supported),
        size: const Size(320, 720),
      );

      expect(tester.takeException(), isNull);
      for (final actionId in <String>[
        'power',
        'volumeUp',
        'volumeDown',
        'channelUp',
        'dpadUp',
        'ok',
        'dpadRight',
      ]) {
        final size = tester.getSize(find.byKey(Key('tv-action-$actionId')));
        expect(size.width, greaterThanOrEqualTo(48), reason: actionId);
        expect(size.height, greaterThanOrEqualTo(48), reason: actionId);
      }
      // Main controls are inside the scrollable body even if the phone is short.
      await tester.ensureVisible(find.byKey(const Key('tv-action-home')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('tv-action-home')), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('shows an inline error when the emitter rejects a signal', (
    tester,
  ) async {
    final codeSet = catalog.codeSetById('tv-samsung-bn59-01301a')!;
    final bridge = FakeIrBridge(
      capabilities: _supported,
      onTransmit: (_, _) async {
        throw const IrException(
          kind: IrFailureKind.unsupportedFrequency,
          message: '38 kHz is not supported by this emitter.',
        );
      },
    );
    await _pumpRemote(tester, codeSet, bridge);

    await tester.tap(find.byKey(const Key('tv-action-power')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('remote-send-error')), findsOneWidget);
    expect(find.textContaining('not supported by this emitter'), findsWidgets);
    expect(find.byKey(const Key('remote-sending-indicator')), findsNothing);
  });
}
