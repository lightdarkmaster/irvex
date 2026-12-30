import 'package:flutter_test/flutter_test.dart';
import 'package:irvex/core/ir/encoders/raw_encoder.dart';
import 'package:irvex/core/ir/ir_bridge.dart';
import 'package:irvex/features/macros/application/macro_runner.dart';
import 'package:irvex/features/macros/domain/macro.dart';
import 'package:irvex/features/remotes/application/ir_transmitter.dart';
import 'package:irvex/features/remotes/data/asset_code_catalog_repository.dart';
import 'package:irvex/features/remotes/domain/code_catalog.dart';
import 'package:irvex/features/remotes/domain/custom_remote.dart';
import 'package:irvex/features/remotes/domain/device_category.dart';
import 'package:irvex/features/remotes/domain/saved_remote.dart';

import '../../helpers/fake_ir_bridge.dart';

const _supported = IrCapabilities(
  hasEmitter: true,
  ranges: <CarrierRange>[CarrierRange(minHz: 30000, maxHz: 60000)],
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late CodeCatalog catalog;

  setUpAll(() async {
    catalog = await const AssetSampleCodeCatalogRepository().load();
  });

  final tv = const SavedRemote(
    id: 'tv',
    name: 'Living TV',
    category: DeviceCategory.tv,
    brand: 'Samsung',
    model: 'BN59-01301A',
    codeSetId: 'tv-samsung-bn59-01301a',
    room: 'Living Room',
    isFavorite: false,
  );

  final custom = SavedRemote(
    id: 'custom',
    name: 'Desk buttons',
    category: DeviceCategory.custom,
    brand: 'Custom',
    model: '2 buttons',
    codeSetId: 'custom',
    room: 'Office',
    isFavorite: false,
    customButtons: <CustomRemoteButton>[
      CustomRemoteButton(
        id: 'btn-a',
        label: 'A',
        signal: RawEncoder.encode(
          carrierFrequencyHz: 38000,
          timings: const <int>[9000, 4500, 560],
        ),
      ),
      CustomRemoteButton(
        id: 'btn-b',
        label: 'B',
        signal: RawEncoder.encode(
          carrierFrequencyHz: 40000,
          timings: const <int>[3000, 1500, 400],
        ),
      ),
    ],
  );

  final ac = const SavedRemote(
    id: 'ac',
    name: 'Bedroom AC',
    category: DeviceCategory.airConditioner,
    brand: 'Midea',
    model: 'Midea 48-bit AC',
    codeSetId: 'ac-midea-48bit',
    room: 'Bedroom',
    isFavorite: false,
  );

  test('lists fixed-template and custom actions, but excludes AC remotes', () {
    final tvActions = macroActionsForRemote(tv, catalog);
    expect(
      tvActions.map((option) => option.actionId),
      containsAll(<String>['power', 'volumeUp', 'mute']),
    );
    expect(tvActions.every((option) => option.remoteId == 'tv'), isTrue);

    final customActions = macroActionsForRemote(custom, catalog);
    expect(customActions.map((option) => option.actionId), <String>[
      'btn-a',
      'btn-b',
    ]);
    expect(customActions.first.label, 'A');

    expect(macroActionsForRemote(ac, catalog), isEmpty);

    final light = catalog.codeSetById('led-generic-44-key')!;
    final lightRemote = SavedRemote(
      id: 'light',
      name: 'Desk light',
      category: DeviceCategory.light,
      brand: light.brand,
      model: light.model,
      codeSetId: light.id,
      room: 'Office',
      isFavorite: false,
    );
    final lightActions = macroActionsForRemote(lightRemote, catalog);
    expect(lightActions.map((option) => option.actionId), contains('power'));
    expect(
      lightActions.map((option) => option.actionId),
      contains('colorPink'),
    );
    // Controls missing from the code set are not offered as macro steps.
    expect(
      lightActions.map((option) => option.actionId),
      isNot(contains('on')),
    );
    expect(
      lightActions.map((option) => option.actionId),
      isNot(contains('off')),
    );
    expect(
      lightActions.map((option) => option.actionId),
      isNot(contains('effectStrobe')),
    );
  });

  test(
    'runs steps in order, waits delays, and sends the real signals',
    () async {
      final bridge = FakeIrBridge(capabilities: _supported);
      final delays = <Duration>[];
      final seenSteps = <String>[];
      final macro = const Macro(
        id: 'm1',
        name: 'Movie night',
        steps: <MacroStep>[
          MacroStep(
            remoteId: 'tv',
            actionId: 'power',
            label: 'Living TV · Power',
            delayMs: 0,
          ),
          MacroStep(
            remoteId: 'custom',
            actionId: 'btn-a',
            label: 'Desk buttons · A',
            delayMs: 250,
          ),
          MacroStep(
            remoteId: 'tv',
            actionId: 'volumeUp',
            label: 'Living TV · Volume +',
            delayMs: 1000,
          ),
        ],
      );

      await MacroRunner(
        transmitter: IrTransmitter(bridge),
        delay: (duration) async => delays.add(duration),
      ).run(
        macro,
        remotes: <SavedRemote>[tv, custom, ac],
        catalog: catalog,
        onStep: (index, step) => seenSteps.add('$index:${step.actionId}'),
      );

      final tvSet = catalog.codeSetById('tv-samsung-bn59-01301a')!;
      final power = tvSet.signalFor('power')!;
      final volumeUp = tvSet.signalFor('volumeUp')!;
      final buttonA = custom.customButtons.first.signal;

      expect(delays, const <Duration>[
        Duration(milliseconds: 250),
        Duration(milliseconds: 1000),
      ]);
      expect(seenSteps, <String>['0:power', '1:btn-a', '2:volumeUp']);
      expect(bridge.transmissions, hasLength(3));
      expect(bridge.transmissions[0].pattern, power.pattern);
      expect(bridge.transmissions[0].frequencyHz, power.carrierFrequencyHz);
      expect(bridge.transmissions[1].pattern, buttonA.pattern);
      expect(bridge.transmissions[1].frequencyHz, 38000);
      expect(bridge.transmissions[2].pattern, volumeUp.pattern);
    },
  );

  test('validates every step before sending anything', () async {
    final bridge = FakeIrBridge(capabilities: _supported);
    final runner = MacroRunner(transmitter: IrTransmitter(bridge));
    final remotes = <SavedRemote>[tv, custom, ac];

    Future<void> expectRejected(Macro macro, Object messageMatcher) async {
      await expectLater(
        runner.run(macro, remotes: remotes, catalog: catalog),
        throwsA(
          isA<MacroRunException>().having(
            (error) => error.message,
            'message',
            messageMatcher,
          ),
        ),
      );
      expect(bridge.transmissions, isEmpty);
    }

    await expectRejected(
      const Macro(id: 'empty', name: 'Empty', steps: <MacroStep>[]),
      contains('no steps'),
    );
    await expectRejected(
      const Macro(
        id: 'missing-remote',
        name: 'Gone',
        steps: <MacroStep>[
          MacroStep(
            remoteId: 'deleted',
            actionId: 'power',
            label: 'Old TV · Power',
            delayMs: 0,
          ),
        ],
      ),
      contains('deleted'),
    );
    await expectRejected(
      const Macro(
        id: 'missing-action',
        name: 'Bad action',
        steps: <MacroStep>[
          MacroStep(
            remoteId: 'tv',
            actionId: 'doesNotExist',
            label: 'Living TV · Mystery',
            delayMs: 0,
          ),
        ],
      ),
      contains('not available'),
    );
    await expectRejected(
      const Macro(
        id: 'ac-step',
        name: 'AC step',
        steps: <MacroStep>[
          MacroStep(
            remoteId: 'ac',
            actionId: 'power',
            label: 'Bedroom AC · Power',
            delayMs: 0,
          ),
        ],
      ),
      contains('Air-conditioner'),
    );
    await expectRejected(
      const Macro(
        id: 'partial',
        name: 'Partial',
        steps: <MacroStep>[
          MacroStep(
            remoteId: 'tv',
            actionId: 'power',
            label: 'Living TV · Power',
            delayMs: 0,
          ),
          MacroStep(
            remoteId: 'tv',
            actionId: 'doesNotExist',
            label: 'Living TV · Mystery',
            delayMs: 0,
          ),
        ],
      ),
      contains('not available'),
    );

    // A removed custom button is reported before sending.
    final withoutButtons = <SavedRemote>[
      SavedRemote(
        id: custom.id,
        name: custom.name,
        category: custom.category,
        brand: custom.brand,
        model: custom.model,
        codeSetId: custom.codeSetId,
        room: custom.room,
        isFavorite: custom.isFavorite,
      ),
    ];
    await expectLater(
      runner.run(
        const Macro(
          id: 'custom-gone',
          name: 'Gone button',
          steps: <MacroStep>[
            MacroStep(
              remoteId: 'custom',
              actionId: 'btn-a',
              label: 'Desk buttons · A',
              delayMs: 0,
            ),
          ],
        ),
        remotes: withoutButtons,
        catalog: catalog,
      ),
      throwsA(
        isA<MacroRunException>().having(
          (error) => error.message,
          'message',
          contains('no longer exists'),
        ),
      ),
    );
    expect(bridge.transmissions, isEmpty);
  });

  test('can be stopped while waiting between steps', () async {
    final bridge = FakeIrBridge(capabilities: _supported);
    var cancel = false;
    final runner = MacroRunner(
      transmitter: IrTransmitter(bridge),
      isCancelled: () => cancel,
      delay: (duration) async {
        // The user taps Stop while the macro is waiting for step two.
        cancel = true;
      },
    );
    const macro = Macro(
      id: 'stoppable',
      name: 'Stoppable',
      steps: <MacroStep>[
        MacroStep(
          remoteId: 'tv',
          actionId: 'power',
          label: 'Living TV · Power',
          delayMs: 0,
        ),
        MacroStep(
          remoteId: 'tv',
          actionId: 'mute',
          label: 'Living TV · Mute',
          delayMs: 500,
        ),
      ],
    );

    await expectLater(
      runner.run(macro, remotes: <SavedRemote>[tv], catalog: catalog),
      throwsA(isA<MacroCancelledException>()),
    );
    expect(bridge.transmissions, hasLength(1));
  });

  test('wraps transmitter failures with the failing step label', () async {
    final bridge = FakeIrBridge(
      capabilities: _supported,
      onTransmit: (_, _) async {
        throw const IrException(
          kind: IrFailureKind.transmitFailed,
          message: 'emitter busy',
        );
      },
    );
    const macro = Macro(
      id: 'failing',
      name: 'Failing',
      steps: <MacroStep>[
        MacroStep(
          remoteId: 'tv',
          actionId: 'power',
          label: 'Living TV · Power',
          delayMs: 0,
        ),
      ],
    );

    await expectLater(
      MacroRunner(transmitter: IrTransmitter(bridge))
          .run(macro, remotes: <SavedRemote>[tv], catalog: catalog),
      throwsA(
        isA<MacroRunException>()
            .having((error) => error.message, 'message', contains('Step 1'))
            .having((error) => error.message, 'message', contains('Living TV'))
            .having(
              (error) => error.message,
              'message',
              contains('emitter busy'),
            ),
      ),
    );
  });
}
