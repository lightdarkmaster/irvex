import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:irvex/core/ir/encoders/raw_encoder.dart';
import 'package:irvex/core/ir/ir_bridge.dart';
import 'package:irvex/features/macros/data/macro_repository.dart';
import 'package:irvex/features/remotes/application/ir_transmitter.dart';
import 'package:irvex/features/remotes/application/saved_remotes_controller.dart';
import 'package:irvex/features/remotes/application/setup_controller.dart';
import 'package:irvex/features/remotes/data/saved_remotes_repository.dart';
import 'package:irvex/features/remotes/data/sqlite_saved_remotes_repository.dart';
import 'package:irvex/features/remotes/domain/device_category.dart';
import 'package:irvex/features/remotes/domain/saved_remote.dart';

import '../../helpers/fake_ir_bridge.dart';

SavedRemote _remote({
  String id = 'r1',
  String name = 'Den TV',
  String room = 'Bedroom',
  String codeSetId = 'tv-samsung-bn59-01301a',
  bool favorite = false,
}) {
  return SavedRemote(
    id: id,
    name: name,
    category: DeviceCategory.tv,
    brand: 'Samsung',
    model: 'BN59-01301A',
    codeSetId: codeSetId,
    room: room,
    isFavorite: favorite,
  );
}

void main() {
  group('savedRemotesProvider', () {
    test('starts from an empty repository and adds a saved remote', () async {
      final container = ProviderContainer(
        overrides: [
          savedRemotesRepositoryProvider.overrideWithValue(
            InMemorySavedRemotesRepository(),
          ),
        ],
      );
      addTearDown(container.dispose);

      expect(await container.read(savedRemotesProvider.future), isEmpty);

      await container.read(savedRemotesProvider.notifier).saveRemote(_remote());

      final remotes = container.read(savedRemotesProvider).requireValue;
      expect(remotes, hasLength(1));
      expect(remotes.single.name, 'Den TV');
      expect(remotes.single.room, 'Bedroom');
    });

    test('toggles favorites and updates an existing remote in place', () async {
      final container = ProviderContainer(
        overrides: [
          savedRemotesRepositoryProvider.overrideWithValue(
            InMemorySavedRemotesRepository(initial: [_remote()]),
          ),
        ],
      );
      addTearDown(container.dispose);
      await container.read(savedRemotesProvider.future);
      final notifier = container.read(savedRemotesProvider.notifier);

      await notifier.toggleFavorite('r1');
      expect(
        container.read(savedRemotesProvider).requireValue.single.isFavorite,
        isTrue,
      );

      await notifier.saveRemote(
        _remote(name: 'Living TV', room: 'Living Room', favorite: true),
      );
      final updated = container.read(savedRemotesProvider).requireValue;
      expect(updated, hasLength(1));
      expect(updated.single.name, 'Living TV');
      expect(updated.single.room, 'Living Room');
      expect(updated.single.isFavorite, isTrue);
    });

    test('deletes a saved remote and ignores unknown favorite ids', () async {
      final container = ProviderContainer(
        overrides: [
          savedRemotesRepositoryProvider.overrideWithValue(
            InMemorySavedRemotesRepository(
              initial: [
                _remote(),
                _remote(id: 'r2'),
              ],
            ),
          ),
        ],
      );
      addTearDown(container.dispose);
      await container.read(savedRemotesProvider.future);
      final notifier = container.read(savedRemotesProvider.notifier);

      await notifier.deleteRemote('r1');
      expect(
        container.read(savedRemotesProvider).requireValue.map((r) => r.id),
        ['r2'],
      );
      await notifier.toggleFavorite('missing');
      expect(container.read(savedRemotesProvider).requireValue, hasLength(1));
    });

    test('default providers use SQLite-backed repositories', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      expect(
        container.read(savedRemotesRepositoryProvider),
        isA<SqliteSavedRemotesRepository>(),
      );
      expect(
        container.read(macroRepositoryProvider),
        isA<SqliteMacroRepository>(),
      );
    });
  });

  group('setupControllerProvider', () {
    test('keeps progress when going back to the same category or brand', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      final controller = container.read(setupControllerProvider.notifier);

      expect(container.read(setupControllerProvider).category, isNull);

      controller
        ..selectCategory(DeviceCategory.tv)
        ..selectBrand('Samsung')
        ..setCodeSetIndex(1);
      expect(container.read(setupControllerProvider).codeSetIndex, 1);

      // Back to Category and tap TV again: brand and code-set index survive.
      controller.selectCategory(DeviceCategory.tv);
      var draft = container.read(setupControllerProvider);
      expect(draft.category, DeviceCategory.tv);
      expect(draft.brand, 'Samsung');
      expect(draft.codeSetIndex, 1);

      // Back to Brand and tap Samsung again: code-set index survives.
      controller.selectBrand('Samsung');
      draft = container.read(setupControllerProvider);
      expect(draft.brand, 'Samsung');
      expect(draft.codeSetIndex, 1);

      // Choosing a different brand resets to the first code set.
      controller.selectBrand('LG');
      draft = container.read(setupControllerProvider);
      expect(draft.brand, 'LG');
      expect(draft.codeSetIndex, 0);
    });

    test('changing category clears the previous brand and index', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      final controller = container.read(setupControllerProvider.notifier);

      controller
        ..selectCategory(DeviceCategory.tv)
        ..selectBrand('Samsung')
        ..setCodeSetIndex(3)
        ..selectCategory(DeviceCategory.fan);

      final draft = container.read(setupControllerProvider);
      expect(draft.category, DeviceCategory.fan);
      expect(draft.brand, isNull);
      expect(draft.codeSetIndex, 0);

      controller.reset();
      expect(container.read(setupControllerProvider).category, isNull);
    });

    test('rejects a negative code-set index', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      expect(
        () => container
            .read(setupControllerProvider.notifier)
            .setCodeSetIndex(-1),
        throwsRangeError,
      );
    });
  });

  group('IrTransmitter', () {
    test('forwards the encoded signal to the bridge unchanged', () async {
      final bridge = FakeIrBridge(
        capabilities: const IrCapabilities(hasEmitter: true, ranges: []),
      );
      final signal = RawEncoder.encode(
        carrierFrequencyHz: 38000,
        timings: const [9000, 4500, 560],
      );

      await IrTransmitter(bridge).send(signal);

      expect(bridge.transmissions, hasLength(1));
      expect(bridge.transmissions.single.frequencyHz, 38000);
      expect(bridge.transmissions.single.pattern, [9000, 4500, 560, 10000]);
    });

    test('maps bridge failures to a user-readable IrSendException', () async {
      final bridge = FakeIrBridge(
        capabilities: const IrCapabilities(hasEmitter: true, ranges: []),
        onTransmit: (_, _) async {
          throw const IrException(
            kind: IrFailureKind.unsupportedFrequency,
            message: '56 kHz is not supported on this phone.',
          );
        },
      );
      final signal = RawEncoder.encode(
        carrierFrequencyHz: 56000,
        timings: const [560, 560],
      );

      await expectLater(
        IrTransmitter(bridge).send(signal),
        throwsA(
          isA<IrSendException>()
              .having((e) => e.kind, 'kind', IrFailureKind.unsupportedFrequency)
              .having((e) => e.message, 'message', contains('not supported')),
        ),
      );
    });
  });
}
