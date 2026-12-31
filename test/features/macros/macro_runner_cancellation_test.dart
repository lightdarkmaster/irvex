import 'package:flutter_test/flutter_test.dart';
import 'package:irvex/core/ir/encoders/raw_encoder.dart';
import 'package:irvex/core/ir/ir_bridge.dart';
import 'package:irvex/features/macros/application/macro_runner.dart';
import 'package:irvex/features/macros/domain/macro.dart';
import 'package:irvex/features/remotes/application/ir_transmitter.dart';
import 'package:irvex/features/remotes/domain/code_catalog.dart';
import 'package:irvex/features/remotes/domain/custom_remote.dart';
import 'package:irvex/features/remotes/domain/device_category.dart';
import 'package:irvex/features/remotes/domain/saved_remote.dart';

import '../../helpers/fake_ir_bridge.dart';

final CodeCatalog _catalog = CodeCatalog(
  database: const CodeDatabaseInfo(
    name: 'test',
    repository: 'test',
    commit: 'test',
    license: 'test',
    licenseNotice: 'test',
  ),
  codeSets: const [],
);

void main() {
  test('default delay stops promptly when cancellation is requested', () async {
    final bridge = FakeIrBridge(
      capabilities: const IrCapabilities(hasEmitter: true, ranges: []),
    );
    final custom = SavedRemote(
      id: 'custom',
      name: 'Desk',
      category: DeviceCategory.custom,
      brand: 'Custom',
      model: '1 button',
      codeSetId: 'custom',
      room: 'Office',
      isFavorite: false,
      customButtons: <CustomRemoteButton>[
        CustomRemoteButton(
          id: 'btn',
          label: 'On',
          signal: RawEncoder.encode(
            carrierFrequencyHz: 38000,
            timings: const <int>[9000, 4500, 560],
          ),
        ),
      ],
    );
    const macro = Macro(
      id: 'macro',
      name: 'Long pause',
      steps: <MacroStep>[
        MacroStep(
          remoteId: 'custom',
          actionId: 'btn',
          label: 'Desk · On',
          delayMs: 0,
        ),
        MacroStep(
          remoteId: 'custom',
          actionId: 'btn',
          label: 'Desk · On',
          delayMs: 5000,
        ),
      ],
    );
    var cancelled = false;
    final runner = MacroRunner(
      transmitter: IrTransmitter(bridge),
      isCancelled: () => cancelled,
    );

    final stopwatch = Stopwatch()..start();
    final run = runner.run(
      macro,
      remotes: <SavedRemote>[custom],
      catalog: _catalog,
    );
    await Future<void>.delayed(const Duration(milliseconds: 60));
    cancelled = true;

    await expectLater(run, throwsA(isA<MacroCancelledException>()));
    stopwatch.stop();
    expect(stopwatch.elapsedMilliseconds, lessThan(1000));
    expect(bridge.transmissions, hasLength(1));
  });
}
