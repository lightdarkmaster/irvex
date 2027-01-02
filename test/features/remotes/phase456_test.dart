import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:irvex/app/app.dart';
import 'package:irvex/app/theme/app_theme.dart';
import 'package:irvex/core/ir/encoders/raw_encoder.dart';
import 'package:irvex/core/ir/importers/pronto_hex_importer.dart';
import 'package:irvex/core/ir/ir_bridge.dart';
import 'package:irvex/core/ir/ir_bridge_provider.dart';
import 'package:irvex/features/backup/backup_service.dart';
import 'package:irvex/features/macros/data/macro_repository.dart';
import 'package:irvex/features/macros/domain/macro.dart';
import 'package:irvex/features/remotes/application/code_catalog_providers.dart';
import 'package:irvex/features/remotes/application/saved_remotes_controller.dart';
import 'package:irvex/features/remotes/data/asset_code_catalog_repository.dart';
import 'package:irvex/features/remotes/data/saved_remotes_repository.dart';
import 'package:irvex/features/remotes/domain/code_catalog.dart';
import 'package:irvex/features/remotes/domain/custom_remote.dart';
import 'package:irvex/features/remotes/domain/device_category.dart';
import 'package:irvex/features/remotes/domain/saved_remote.dart';
import 'package:irvex/features/remotes/presentation/ac/ac_remote_screen.dart';
import 'package:irvex/features/remotes/presentation/devices/fixed_device_screens.dart';
import 'package:irvex/features/remotes/presentation/remote_destination.dart';
import 'package:irvex/features/remotes/presentation/shared/remote_button.dart';
import 'package:irvex/features/remotes/presentation/tv/tv_remote_screen.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers/fake_ir_bridge.dart';

const _supported = IrCapabilities(
  hasEmitter: true,
  ranges: <CarrierRange>[CarrierRange(minHz: 30000, maxHz: 60000)],
);

// From Arduino-IRremote examples/SendProntoDemo (raw 0000 Pronto format).
const _prontoSample = '''
0000 006C 0022 0002 015B 00AD
0016 0016 0016 0041 0016 0016 0016 0041 0016 0041 0016 0041 0016 0041 0016 0016
0016 0041 0016 0016 0016 0041 0016 0016 0016 0016 0016 0016 0016 0016 0016 0041
0016 0041 0016 0041 0016 0016 0016 0041 0016 0041 0016 0016 0016 0016 0016 0016
0016 0016 0016 0016 0016 0041 0016 0016 0016 0016 0016 0041 0016 0041 0016 0041 0016 05F7
015B 0057 0016 0E6C
''';

// From the Flipper developer docs "Infrared File Format".
const _flipperSample = '''
Filetype: IR signals file
Version: 1
#
name: Button_1
type: parsed
protocol: NECext
address: EE 87 00 00
command: 5D A0 00 00
#
name: Button_2
type: raw
frequency: 38000
duty_cycle: 0.330000
data: 504 3432 502 483 500 484 510 502 502 482 501 485 509 1452 504 1458 509 1452 504 481 501 474 509 3420 503
''';

class _Harness {
  _Harness({
    required this.container,
    required this.bridge,
    required this.remotesRepo,
    required this.macroRepo,
  });

  final ProviderContainer container;
  final FakeIrBridge bridge;
  final InMemorySavedRemotesRepository remotesRepo;
  final InMemoryMacroRepository macroRepo;

  CodeCatalog get catalog => container.read(codeCatalogProvider).requireValue;
}

Future<_Harness> _pumpApp(
  WidgetTester tester, {
  FakeIrBridge? bridge,
  Iterable<SavedRemote> initialRemotes = const <SavedRemote>[],
  Iterable<Macro> initialMacros = const <Macro>[],
  Size size = const Size(430, 932),
}) async {
  await tester.binding.setSurfaceSize(size);
  addTearDown(() => tester.binding.setSurfaceSize(null));
  final fakeBridge = bridge ?? FakeIrBridge(capabilities: _supported);
  final remotesRepo = InMemorySavedRemotesRepository(initial: initialRemotes);
  final macroRepo = InMemoryMacroRepository(initial: initialMacros);
  final container = ProviderContainer(
    overrides: [
      irBridgeProvider.overrideWithValue(fakeBridge),
      savedRemotesRepositoryProvider.overrideWithValue(remotesRepo),
      macroRepositoryProvider.overrideWithValue(macroRepo),
    ],
  );
  addTearDown(container.dispose);
  await tester.pumpWidget(
    UncontrolledProviderScope(container: container, child: const IrvexApp()),
  );
  await tester.pumpAndSettle();
  return _Harness(
    container: container,
    bridge: fakeBridge,
    remotesRepo: remotesRepo,
    macroRepo: macroRepo,
  );
}

Future<void> _tapVisible(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

Finder _buttonLabelled(String label) => find.byWidgetPredicate(
  (widget) => widget is RemoteButton && widget.label == label,
);

SavedRemote _customSeedRemote() {
  return SavedRemote(
    id: 'desk-custom',
    name: 'Desk buttons',
    category: DeviceCategory.custom,
    brand: 'Custom',
    model: '2 buttons',
    codeSetId: 'custom',
    room: 'Office',
    isFavorite: false,
    customButtons: <CustomRemoteButton>[
      CustomRemoteButton(
        id: 'btn-on',
        label: 'Desk on',
        signal: RawEncoder.encode(
          carrierFrequencyHz: 38000,
          timings: const <int>[9000, 4500, 560],
        ),
      ),
      CustomRemoteButton(
        id: 'btn-off',
        label: 'Desk off',
        signal: RawEncoder.encode(
          carrierFrequencyHz: 38000,
          timings: const <int>[9000, 4500, 1100],
        ),
      ),
    ],
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late CodeCatalog catalog;

  setUpAll(() async {
    catalog = await const AssetSampleCodeCatalogRepository().load();
  });

  test('remote factory picks the device screen for every category', () {
    Widget screenFor(DeviceCategory category, {String? id}) {
      final set = id != null
          ? catalog.codeSetById(id)!
          : catalog.codeSets.firstWhere((set) => set.category == category);
      return buildRemoteScreenFor(codeSet: set);
    }

    expect(screenFor(DeviceCategory.tv), isA<TvRemoteScreen>());
    expect(
      screenFor(DeviceCategory.airConditioner, id: 'ac-midea-48bit'),
      isA<AcRemoteScreen>(),
    );
    final fixedAc = catalog.codeSets.firstWhere(
      (set) => set.category == DeviceCategory.airConditioner && !set.isAc,
    );
    expect(
      buildRemoteScreenFor(codeSet: fixedAc),
      isA<FixedAirConditionerRemoteScreen>(),
    );
    expect(screenFor(DeviceCategory.light), isA<LightRemoteScreen>());
    expect(screenFor(DeviceCategory.fan), isA<FanRemoteScreen>());
    expect(screenFor(DeviceCategory.setTopBox), isA<SetTopBoxRemoteScreen>());
    expect(screenFor(DeviceCategory.projector), isA<ProjectorRemoteScreen>());
    expect(screenFor(DeviceCategory.speaker), isA<SpeakerRemoteScreen>());
    expect(screenFor(DeviceCategory.dvd), isA<DvdRemoteScreen>());
    expect(
      buildRemoteScreenFor(codeSet: catalog.codeSetById('led-lethe-24-key')!),
      isA<LightRemoteScreen>(),
    );
  });

  testWidgets(
    'AC flow tests Midea states, sends full-state commands and saves the remote',
    (tester) async {
      final bridge = FakeIrBridge(capabilities: _supported);
      final harness = await _pumpApp(tester, bridge: bridge);

      await _tapVisible(tester, find.byKey(const Key('add-remote-button')));
      await _tapVisible(
        tester,
        find.byKey(const Key('category-card-air_conditioner')),
      );
      expect(find.text('Step 2 of 4'), findsOneWidget);
      expect(find.byKey(const Key('brand-tile-Midea')), findsOneWidget);
      expect(find.byKey(const Key('brand-tile-Generic')), findsOneWidget);

      await _tapVisible(tester, find.byKey(const Key('brand-tile-Midea')));
      expect(find.text('Test Power'), findsOneWidget);
      expect(find.textContaining('Code set 1 of '), findsOneWidget);

      // Power test sends a full off -> on state frame.
      await _tapVisible(tester, find.byKey(const Key('test-send-button')));
      expect(find.text('Did your device respond?'), findsOneWidget);
      await _tapVisible(tester, find.byKey(const Key('test-answer-yes')));
      expect(find.text('One more check'), findsOneWidget);
      expect(find.text('Test Temp +'), findsOneWidget);

      // Confirmation test sends a full state at 25 C.
      await _tapVisible(tester, find.byKey(const Key('test-send-button')));
      await _tapVisible(tester, find.byKey(const Key('test-answer-yes')));

      expect(bridge.transmissions, hasLength(2));
      expect(bridge.transmissions.every((b) => b.frequencyHz == 38000), isTrue);
      expect(
        bridge.transmissions[0].pattern,
        isNot(bridge.transmissions[1].pattern),
      );

      // Step 4 opens the AC remote with the Save sheet on top.
      expect(find.text('Save your remote'), findsOneWidget);
      expect(find.byKey(const Key('ac-lcd')), findsOneWidget);
      await _tapVisible(tester, find.byKey(const Key('save-remote-later')));
      expect(find.text('Save your remote'), findsNothing);

      // The tested state carries into the remote: ON, Cool, 25 C.
      expect(find.text('ON'), findsOneWidget);
      expect(find.text('COOL'), findsOneWidget);
      expect(find.text('25°'), findsWidgets);

      // Every control sends the complete updated state.
      final beforeTemp = bridge.transmissions.last.pattern;
      await _tapVisible(tester, find.byKey(const Key('ac-temp-down')));
      expect(bridge.transmissions, hasLength(3));
      expect(bridge.transmissions.last.pattern, isNot(beforeTemp));
      expect(find.text('24°'), findsWidgets);

      await _tapVisible(tester, find.byKey(const Key('ac-mode-dry')));
      expect(bridge.transmissions, hasLength(4));
      expect(find.text('DRY'), findsOneWidget);

      await _tapVisible(tester, find.byKey(const Key('ac-fan-high')));
      expect(bridge.transmissions, hasLength(5));
      expect(find.text('High'), findsWidgets);

      await _tapVisible(tester, find.byKey(const Key('ac-swing')));
      await _tapVisible(tester, find.byKey(const Key('ac-sleep')));
      await _tapVisible(tester, find.byKey(const Key('ac-turbo')));
      await _tapVisible(tester, find.byKey(const Key('ac-timer')));
      expect(bridge.transmissions, hasLength(9));
      expect(find.text('Timer 1h'), findsWidgets);
      for (final burst in bridge.transmissions) {
        expect(burst.frequencyHz, 38000);
        expect(burst.pattern.length.isEven, isTrue);
        expect(burst.pattern.every((value) => value > 0), isTrue);
      }

      // Save the AC remote and open it again from Home without a save prompt.
      await _tapVisible(tester, find.byKey(const Key('save-remote-bar')));
      expect(find.text('Save your remote'), findsOneWidget);
      await tester.enterText(
        find.byKey(const Key('save-remote-name')),
        'Bedroom AC',
      );
      await tester.pump();
      await _tapVisible(tester, find.byKey(const Key('save-room-Bedroom')));
      await _tapVisible(tester, find.byKey(const Key('save-remote-submit')));

      expect(find.text('Remotes'), findsOneWidget);
      final saved = harness.container.read(savedRemotesProvider).requireValue;
      expect(saved, hasLength(1));
      expect(saved.single.name, 'Bedroom AC');
      expect(saved.single.category, DeviceCategory.airConditioner);
      expect(saved.single.codeSetId, 'ac-midea-48bit');
      expect(saved.single.room, 'Bedroom');

      await _tapVisible(tester, find.text('Bedroom AC'));
      expect(find.byKey(const Key('ac-lcd')), findsOneWidget);
      expect(find.byKey(const Key('save-remote-submit')), findsNothing);
      expect(find.byKey(const Key('save-remote-bar')), findsNothing);
      expect(find.text('Bedroom'), findsWidgets);
    },
  );

  testWidgets(
    'light flow hides missing buttons, sends a colour code and shows limits',
    (tester) async {
      final bridge = FakeIrBridge(capabilities: _supported);
      final harness = await _pumpApp(tester, bridge: bridge);

      await _tapVisible(tester, find.byKey(const Key('add-remote-button')));
      await _tapVisible(tester, find.byKey(const Key('category-card-light')));
      await _tapVisible(tester, find.byKey(const Key('brand-tile-Generic')));
      expect(find.text('Test Power'), findsOneWidget);

      await _tapVisible(tester, find.byKey(const Key('test-send-button')));
      await _tapVisible(tester, find.byKey(const Key('test-answer-yes')));
      expect(find.text('Test Bright +'), findsOneWidget);
      await _tapVisible(tester, find.byKey(const Key('test-send-button')));
      await _tapVisible(tester, find.byKey(const Key('test-answer-yes')));

      expect(find.text('Save your remote'), findsOneWidget);
      await _tapVisible(tester, find.byKey(const Key('save-remote-later')));

      // The curated 44-key controller exposes only the actions it has codes for.
      expect(find.byKey(const Key('device-action-power')), findsOneWidget);
      expect(find.byKey(const Key('device-action-colorPink')), findsOneWidget);
      expect(find.byKey(const Key('device-action-colorRed')), findsOneWidget);
      expect(find.byKey(const Key('device-action-on')), findsNothing);
      expect(find.byKey(const Key('device-action-off')), findsNothing);
      expect(find.byKey(const Key('device-action-effectStrobe')), findsNothing);

      final scrollable = find.byType(Scrollable).first;
      await tester.scrollUntilVisible(
        find.byKey(const Key('remote-limited-note')),
        250,
        scrollable: scrollable,
      );
      expect(find.byKey(const Key('remote-limited-note')), findsOneWidget);
      expect(find.textContaining('Not in this code set:'), findsOneWidget);
      expect(find.textContaining('Strobe'), findsWidgets);

      await _tapVisible(
        tester,
        find.byKey(const Key('device-action-colorPink')),
      );
      expect(bridge.transmissions, hasLength(3));
      final set = harness.catalog.codeSetById('led-generic-44-key')!;
      final pink = set.signalFor('colorPink')!;
      expect(bridge.transmissions.last.pattern, pink.pattern);
      expect(bridge.transmissions.last.frequencyHz, pink.carrierFrequencyHz);
    },
  );

  testWidgets(
    '44-key light remote fits a narrow 320dp phone without overflow',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(320, 640));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final container = ProviderContainer(
        overrides: [
          irBridgeProvider.overrideWithValue(
            FakeIrBridge(capabilities: _supported),
          ),
          savedRemotesRepositoryProvider.overrideWithValue(
            InMemorySavedRemotesRepository(),
          ),
        ],
      );
      addTearDown(container.dispose);
      final set = catalog.codeSetById('led-generic-44-key')!;
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp(
            theme: AppTheme.dark,
            home: LightRemoteScreen(codeSet: set),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      final scrollable = find.byType(Scrollable).first;
      await tester.scrollUntilVisible(
        find.byKey(const Key('remote-limited-note')),
        200,
        scrollable: scrollable,
      );
      expect(find.byKey(const Key('remote-limited-note')), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'custom remote builder adds Pronto/raw/imported buttons, edits and saves',
    (tester) async {
      final bridge = FakeIrBridge(capabilities: _supported);
      final harness = await _pumpApp(tester, bridge: bridge);

      await _tapVisible(tester, find.byKey(const Key('add-remote-button')));
      await _tapVisible(tester, find.byKey(const Key('category-card-custom')));
      expect(find.text('Build a custom remote'), findsOneWidget);
      await _tapVisible(tester, find.byKey(const Key('start-custom-remote')));

      // No auto-save sheet: the user starts on a blank grid.
      expect(find.byKey(const Key('custom-blank-grid')), findsOneWidget);
      expect(find.text('Save your remote'), findsNothing);

      // Validation error for an unusable Pronto code.
      await _tapVisible(tester, find.byKey(const Key('custom-add-button')));
      await tester.enterText(
        find.byKey(const Key('custom-button-name')),
        'Broken',
      );
      await tester.enterText(
        find.byKey(const Key('custom-pronto-input')),
        'zzzz',
      );
      await _tapVisible(tester, find.byKey(const Key('custom-button-submit')));
      expect(find.byKey(const Key('custom-button-error')), findsOneWidget);
      await _tapVisible(tester, find.text('Cancel'));
      expect(find.byKey(const Key('custom-blank-grid')), findsOneWidget);

      // Add a Pronto button.
      await _tapVisible(tester, find.byKey(const Key('custom-add-button')));
      await tester.enterText(
        find.byKey(const Key('custom-button-name')),
        'Lights on',
      );
      await tester.enterText(
        find.byKey(const Key('custom-pronto-input')),
        _prontoSample,
      );
      await _tapVisible(tester, find.byKey(const Key('custom-button-submit')));
      expect(_buttonLabelled('Lights on'), findsOneWidget);

      // Add a raw-timing button.
      await _tapVisible(tester, find.byKey(const Key('custom-add-button')));
      await tester.enterText(
        find.byKey(const Key('custom-button-name')),
        'Raw test',
      );
      await _tapVisible(tester, find.byKey(const Key('custom-source-raw')));
      await tester.enterText(
        find.byKey(const Key('custom-raw-timings')),
        '9000, 4500, 560, 560',
      );
      await _tapVisible(tester, find.byKey(const Key('custom-button-submit')));
      expect(_buttonLabelled('Raw test'), findsOneWidget);

      // Import two buttons from a Flipper .ir file.
      await _tapVisible(tester, find.byKey(const Key('custom-import-ir')));
      await tester.enterText(
        find.byKey(const Key('custom-ir-input')),
        _flipperSample,
      );
      await _tapVisible(tester, find.byKey(const Key('custom-ir-submit')));
      expect(_buttonLabelled('Button_1'), findsOneWidget);
      expect(_buttonLabelled('Button_2'), findsOneWidget);
      expect(find.text('Imported 2 buttons.'), findsOneWidget);

      // Arrange/rename editor: rename, delete and save the layout.
      await _tapVisible(tester, find.byKey(const Key('custom-edit-layout')));
      expect(find.text('Arrange buttons'), findsOneWidget);
      await tester.tap(find.byTooltip('Rename Lights on'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const Key('custom-rename-input')),
        'Lamp on',
      );
      await tester.tap(find.byKey(const Key('custom-rename-save')));
      await tester.pumpAndSettle();
      expect(find.text('Lamp on'), findsOneWidget);
      await tester.tap(find.byTooltip('Delete Raw test'));
      await tester.pumpAndSettle();
      expect(find.text('Raw test'), findsNothing);
      await tester.tap(find.byKey(const Key('custom-editor-save')));
      await tester.pumpAndSettle();

      expect(_buttonLabelled('Lamp on'), findsOneWidget);
      expect(_buttonLabelled('Raw test'), findsNothing);
      expect(_buttonLabelled('Button_1'), findsOneWidget);
      expect(_buttonLabelled('Button_2'), findsOneWidget);

      // The Pronto button sends the exact imported timing pattern.
      final prontoSignal = ProntoHexImporter.parse(_prontoSample).signal;
      await _tapVisible(tester, _buttonLabelled('Lamp on'));
      expect(bridge.transmissions, hasLength(1));
      expect(
        bridge.transmissions.single.frequencyHz,
        prontoSignal.carrierFrequencyHz,
      );
      expect(bridge.transmissions.single.pattern, prontoSignal.pattern);

      // Let the import SnackBar clear so it no longer overlays the save bar.
      await tester.pump(const Duration(seconds: 4));
      await tester.pumpAndSettle();

      // Save to Home and reopen the persisted custom remote.
      await _tapVisible(tester, find.byKey(const Key('save-remote-bar')));
      await tester.enterText(
        find.byKey(const Key('save-remote-name')),
        'Desk remote',
      );
      await tester.pump();
      await _tapVisible(tester, find.byKey(const Key('save-room-Office')));
      await _tapVisible(tester, find.byKey(const Key('save-remote-submit')));

      expect(find.text('Remotes'), findsOneWidget);
      final saved = harness.container.read(savedRemotesProvider).requireValue;
      expect(saved, hasLength(1));
      expect(saved.single.name, 'Desk remote');
      expect(saved.single.isCustom, isTrue);
      expect(saved.single.room, 'Office');
      expect(saved.single.customButtons.map((button) => button.label), <String>[
        'Lamp on',
        'Button_1',
        'Button_2',
      ]);

      await _tapVisible(tester, find.text('Desk remote'));
      expect(find.byKey(const Key('custom-blank-grid')), findsNothing);
      expect(find.byKey(const Key('save-remote-bar')), findsNothing);
      expect(_buttonLabelled('Lamp on'), findsOneWidget);
      expect(_buttonLabelled('Button_1'), findsOneWidget);
      expect(_buttonLabelled('Button_2'), findsOneWidget);
    },
  );

  testWidgets('macro editor creates, runs, edits and deletes a macro', (
    tester,
  ) async {
    final bridge = FakeIrBridge(capabilities: _supported);
    final harness = await _pumpApp(
      tester,
      bridge: bridge,
      initialRemotes: <SavedRemote>[
        sampleSavedRemotes.first,
        _customSeedRemote(),
      ],
    );

    await _tapVisible(tester, find.byKey(const Key('open-macros')));
    expect(find.text('Macros'), findsOneWidget);
    expect(find.byKey(const Key('macros-empty')), findsOneWidget);

    await _tapVisible(tester, find.byKey(const Key('add-macro-empty')));
    expect(find.text('New macro'), findsOneWidget);

    // Saving without a name or steps explains what is missing.
    await _tapVisible(tester, find.byKey(const Key('macro-save')));
    expect(find.text('Give the macro a name.'), findsOneWidget);

    await tester.enterText(find.byKey(const Key('macro-name')), 'Movie night');
    await _tapVisible(tester, find.byKey(const Key('macro-save')));
    expect(find.text('Add at least one step.'), findsOneWidget);

    // Step 1: Living Room TV · Power, sent immediately.
    await _tapVisible(tester, find.byKey(const Key('macro-add-step')));
    expect(find.text('Add macro step'), findsOneWidget);
    await tester.enterText(find.byKey(const Key('macro-step-delay')), '0');
    await _tapVisible(tester, find.byKey(const Key('macro-step-add')));
    expect(find.text('1. Living Room TV · Power'), findsOneWidget);

    // Step 2: custom remote button with a longer delay.
    await _tapVisible(tester, find.byKey(const Key('macro-add-step')));
    await tester.tap(
      find.byKey(
        const ValueKey<String>('macro-step-remote-sample-living-room-tv'),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Desk buttons').last);
    await tester.pumpAndSettle();
    expect(find.text('Desk on'), findsWidgets);
    await tester.enterText(find.byKey(const Key('macro-step-delay')), '25');
    await _tapVisible(tester, find.byKey(const Key('macro-step-add')));
    expect(find.text('2. Desk buttons · Desk on'), findsOneWidget);

    // Edit the delay of step 2.
    await _tapVisible(tester, find.byKey(const Key('macro-step-edit-1')));
    await tester.enterText(
      find.byKey(const Key('macro-step-delay-input')),
      '40',
    );
    await tester.tap(find.byKey(const Key('macro-step-delay-save')));
    await tester.pumpAndSettle();
    expect(find.text('Delay before sending · 40 ms'), findsOneWidget);

    await _tapVisible(tester, find.byKey(const Key('macro-save')));
    expect(find.text('Movie night'), findsOneWidget);
    var macro = harness.container.read(macrosProvider).requireValue.single;
    expect(macro.steps.map((step) => step.actionId), <String>[
      'power',
      'btn-on',
    ]);
    expect(macro.steps.map((step) => step.delayMs), <int>[0, 40]);

    // Run the macro: both real signals are sent in order.
    await _tapVisible(tester, find.byKey(Key('run-macro-${macro.id}')));
    expect(bridge.transmissions, hasLength(2));
    final tv = harness.catalog.codeSetById('tv-samsung-bn59-01301a')!;
    expect(bridge.transmissions[0].pattern, tv.signalFor('power')!.pattern);
    expect(
      bridge.transmissions[1].pattern,
      _customSeedRemote().customButtons.first.signal.pattern,
    );
    expect(find.textContaining('finished'), findsOneWidget);

    // Edit: remove the TV step and keep the custom button step.
    await _tapVisible(tester, find.byKey(Key('edit-macro-${macro.id}')));
    expect(find.text('Edit macro'), findsOneWidget);
    await _tapVisible(tester, find.byKey(const Key('macro-step-delete-0')));
    expect(find.text('1. Desk buttons · Desk on'), findsOneWidget);
    await _tapVisible(tester, find.byKey(const Key('macro-save')));
    macro = harness.container.read(macrosProvider).requireValue.single;
    expect(macro.steps, hasLength(1));
    expect(macro.steps.single.actionId, 'btn-on');

    // Delete with confirmation.
    await _tapVisible(tester, find.byKey(Key('delete-macro-${macro.id}')));
    expect(find.text('Delete macro?'), findsOneWidget);
    await _tapVisible(tester, find.byKey(const Key('confirm-delete-macro')));
    expect(harness.container.read(macrosProvider).requireValue, isEmpty);
    expect(find.byKey(const Key('macros-empty')), findsOneWidget);
  });

  testWidgets('macro screen explains a missing IR emitter instead of sending', (
    tester,
  ) async {
    final bridge = FakeIrBridge(capabilities: const IrCapabilities.noEmitter());
    const macro = Macro(
      id: 'm1',
      name: 'TV night',
      steps: <MacroStep>[
        MacroStep(
          remoteId: 'sample-living-room-tv',
          actionId: 'power',
          label: 'Living Room TV · Power',
          delayMs: 0,
        ),
      ],
    );
    await _pumpApp(
      tester,
      bridge: bridge,
      initialRemotes: <SavedRemote>[sampleSavedRemotes.first],
      initialMacros: <Macro>[macro],
    );
    await _tapVisible(tester, find.byKey(const Key('open-macros')));
    expect(find.byKey(const Key('no-ir-emitter-banner')), findsOneWidget);
    await _tapVisible(tester, find.byKey(const Key('run-macro-m1')));
    expect(find.byKey(const Key('macro-run-error')), findsOneWidget);
    expect(find.textContaining('No IR emitter is available'), findsOneWidget);
    expect(bridge.transmissions, isEmpty);
  });

  testWidgets(
    'backup screen exports, copies, pastes and merges a restored backup',
    (tester) async {
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      String? clipboardText;
      messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
        if (call.method == 'Clipboard.setData') {
          final args = Map<String, dynamic>.from(call.arguments as Map);
          clipboardText = args['text'] as String?;
          return null;
        }
        if (call.method == 'Clipboard.getData') {
          return clipboardText == null
              ? null
              : <String, dynamic>{'text': clipboardText};
        }
        return null;
      });
      addTearDown(
        () => messenger.setMockMethodCallHandler(SystemChannels.platform, null),
      );

      const existingMacro = Macro(
        id: 'existing-macro',
        name: 'Existing macro',
        steps: <MacroStep>[
          MacroStep(
            remoteId: 'sample-living-room-tv',
            actionId: 'power',
            label: 'Living Room TV · Power',
            delayMs: 0,
          ),
        ],
      );

      final harness = await _pumpApp(
        tester,
        initialRemotes: <SavedRemote>[sampleSavedRemotes.first],
        initialMacros: const <Macro>[existingMacro],
      );

      await _tapVisible(tester, find.byKey(const Key('open-backup')));
      expect(find.text('Backup & restore'), findsOneWidget);
      expect(find.textContaining('1 remote · 0 custom'), findsOneWidget);

      // Export includes saved remotes and macros.
      await _tapVisible(tester, find.byKey(const Key('backup-export')));
      final exportFinder = find.byKey(const Key('backup-export-json'));
      expect(exportFinder, findsOneWidget);
      final exportedText = tester.widget<SelectableText>(exportFinder).data!;
      final exported = BackupService.parseJson(exportedText);
      expect(exported.remotes.single.name, 'Living Room TV');
      expect(exported.macros.single.name, 'Existing macro');

      // Copy puts the exact backup JSON on the clipboard.
      await _tapVisible(tester, find.byKey(const Key('backup-copy')));
      expect(clipboardText, exportedText);
      expect(find.text('Backup JSON copied to the clipboard.'), findsOneWidget);
      // Let the floating SnackBar clear before the lower controls are tapped.
      await tester.pump(const Duration(seconds: 4));
      await tester.pumpAndSettle();

      // Paste fills the import field.
      final importField = find.byKey(const Key('backup-import-input'));
      final scrollable = find.byType(Scrollable).first;
      await tester.scrollUntilVisible(importField, 250, scrollable: scrollable);
      await tester.enterText(importField, '');
      await tester.scrollUntilVisible(
        find.byKey(const Key('backup-paste')),
        120,
        scrollable: scrollable,
      );
      await _tapVisible(tester, find.byKey(const Key('backup-paste')));
      expect(
        tester.widget<TextField>(importField).controller!.text,
        exportedText,
      );

      // Restore a different backup: it merges by ID and keeps existing items.
      final newRemote = SavedRemote(
        id: 'restored-lamp',
        name: 'Restored lamp',
        category: DeviceCategory.light,
        brand: 'Lethe',
        model: '24-key RGB LED controller',
        codeSetId: 'led-lethe-24-key',
        room: 'Office',
        isFavorite: true,
      );
      final newMacro = Macro(
        id: 'restored-macro',
        name: 'Restored macro',
        steps: <MacroStep>[
          MacroStep(
            remoteId: 'restored-lamp',
            actionId: 'on',
            label: 'Restored lamp · On',
            delayMs: 100,
          ),
        ],
      );
      final importJson = BackupService.exportJson(
        remotes: <SavedRemote>[newRemote],
        macros: <Macro>[newMacro],
      );
      await tester.enterText(importField, importJson);
      await tester.scrollUntilVisible(
        find.byKey(const Key('backup-restore')),
        120,
        scrollable: scrollable,
      );
      await _tapVisible(tester, find.byKey(const Key('backup-restore')));

      final savedRemotes = harness.container
          .read(savedRemotesProvider)
          .requireValue;
      expect(
        savedRemotes.map((remote) => remote.id),
        containsAll(<String>['sample-living-room-tv', 'restored-lamp']),
      );
      final savedMacros = harness.container.read(macrosProvider).requireValue;
      expect(
        savedMacros.map((macro) => macro.id),
        containsAll(<String>['existing-macro', 'restored-macro']),
      );
      await tester.scrollUntilVisible(
        find.byKey(const Key('backup-import-success')),
        120,
        scrollable: scrollable,
      );
      expect(
        find.textContaining('Restored 1 remote and 1 macro.'),
        findsOneWidget,
      );

      // Invalid JSON shows a friendly error and changes nothing.
      await tester.scrollUntilVisible(
        importField,
        -120,
        scrollable: scrollable,
      );
      await tester.enterText(importField, 'not json');
      await tester.scrollUntilVisible(
        find.byKey(const Key('backup-restore')),
        120,
        scrollable: scrollable,
      );
      await _tapVisible(tester, find.byKey(const Key('backup-restore')));
      await tester.scrollUntilVisible(
        find.byKey(const Key('backup-import-error')),
        120,
        scrollable: scrollable,
      );
      expect(find.byKey(const Key('backup-import-error')), findsOneWidget);
      expect(find.textContaining('not valid JSON'), findsOneWidget);
      expect(
        harness.container.read(savedRemotesProvider).requireValue,
        hasLength(2),
      );
      expect(harness.container.read(macrosProvider).requireValue, hasLength(2));
    },
  );
}
