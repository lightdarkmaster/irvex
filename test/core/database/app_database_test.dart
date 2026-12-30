import 'dart:ffi';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:irvex/core/database/app_database.dart';
import 'package:irvex/core/ir/encoders/raw_encoder.dart';
import 'package:irvex/features/macros/data/macro_repository.dart';
import 'package:irvex/features/macros/domain/macro.dart';
import 'package:irvex/features/remotes/application/saved_remotes_controller.dart';
import 'package:irvex/features/remotes/data/sqlite_saved_remotes_repository.dart';
import 'package:irvex/features/remotes/domain/custom_remote.dart';
import 'package:irvex/features/remotes/domain/device_category.dart';
import 'package:irvex/features/remotes/domain/saved_remote.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:sqlite3/open.dart' as sqlite_open;

SavedRemote _customRemote({String id = 'custom-1', String name = 'My remote'}) {
  return SavedRemote(
    id: id,
    name: name,
    category: DeviceCategory.custom,
    brand: 'Custom',
    model: '2 buttons',
    codeSetId: 'custom',
    room: 'Living Room',
    isFavorite: true,
    customButtons: <CustomRemoteButton>[
      CustomRemoteButton(
        id: 'btn-1',
        label: 'Lights on',
        signal: RawEncoder.encode(
          carrierFrequencyHz: 38000,
          timings: const <int>[9000, 4500, 560, 560],
        ),
      ),
      CustomRemoteButton(
        id: 'btn-2',
        label: 'Lights off',
        signal: RawEncoder.encode(
          carrierFrequencyHz: 40000,
          timings: const <int>[3000, 1500, 400, 800],
        ),
      ),
    ],
  );
}

Macro _macro({String id = 'macro-1'}) {
  return Macro(
    id: id,
    name: 'Movie night',
    steps: const <MacroStep>[
      MacroStep(
        remoteId: 'sample-living-room-tv',
        actionId: 'power',
        label: 'Living Room TV · Power',
        delayMs: 0,
      ),
      MacroStep(
        remoteId: 'custom-1',
        actionId: 'btn-1',
        label: 'My remote · Lights on',
        delayMs: 750,
      ),
    ],
  );
}

void main() {
  // Use the SQLite library bundled with Windows for host-side tests. The
  // sqflite_common_ffi hook-built DLL can be blocked by application control
  // policies on developer machines, while winsqlite3.dll ships with Windows.
  if (Platform.isWindows) {
    sqlite_open.open.overrideFor(
      sqlite_open.OperatingSystem.windows,
      () => DynamicLibrary.open('winsqlite3.dll'),
    );
  }
  sqfliteFfiInit();

  late AppDatabase database;
  late SqliteSavedRemotesRepository remotes;
  late SqliteMacroRepository macros;

  setUp(() {
    database = AppDatabase(
      factory: databaseFactoryFfi,
      databasePath: inMemoryDatabasePath,
    );
    remotes = SqliteSavedRemotesRepository(database);
    macros = SqliteMacroRepository(database);
  });

  tearDown(() async {
    await database.close();
  });

  test('first open seeds the three sample remotes', () async {
    final loaded = await remotes.loadAll();
    expect(loaded, hasLength(3));
    expect(loaded.map((remote) => remote.id), <String>[
      'sample-living-room-tv',
      'sample-bedroom-tv',
      'sample-kitchen-tv',
    ]);
    expect(
      loaded.where((remote) => remote.isFavorite).single.id,
      'sample-living-room-tv',
    );
    expect(await macros.loadAll(), isEmpty);
  });

  test('custom remotes round-trip their buttons and update in place', () async {
    await remotes.upsert(_customRemote());
    final loaded = await remotes.loadAll();
    expect(loaded, hasLength(4));
    final saved = loaded.firstWhere((remote) => remote.id == 'custom-1');
    expect(saved.category, DeviceCategory.custom);
    expect(saved.isCustom, isTrue);
    expect(saved.isFavorite, isTrue);
    expect(saved.room, 'Living Room');
    expect(saved.customButtons, hasLength(2));
    expect(saved.customButtons[0].label, 'Lights on');
    expect(saved.customButtons[0].signal.carrierFrequencyHz, 38000);
    expect(saved.customButtons[0].signal.pattern, <int>[9000, 4500, 560, 560]);
    expect(saved.customButtons[1].label, 'Lights off');
    expect(saved.customButtons[1].signal.carrierFrequencyHz, 40000);

    await remotes.upsert(_customRemote(name: 'Renamed remote'));
    final updated = await remotes.loadAll();
    expect(updated, hasLength(4));
    expect(
      updated.firstWhere((remote) => remote.id == 'custom-1').name,
      'Renamed remote',
    );

    await remotes.delete('custom-1');
    expect(await remotes.loadAll(), hasLength(3));
  });

  test('macros round-trip their ordered steps and delays', () async {
    await macros.upsert(_macro());
    final loaded = await macros.loadAll();
    expect(loaded, hasLength(1));
    final macro = loaded.single;
    expect(macro.name, 'Movie night');
    expect(macro.steps, hasLength(2));
    expect(macro.steps[0].actionId, 'power');
    expect(macro.steps[0].delayMs, 0);
    expect(macro.steps[1].remoteId, 'custom-1');
    expect(macro.steps[1].actionId, 'btn-1');
    expect(macro.steps[1].delayMs, 750);
    expect(macro.steps[1].label, 'My remote · Lights on');

    await macros.upsert(
      _macro().copyWith(
        name: 'Short night',
        steps: const <MacroStep>[
          MacroStep(
            remoteId: 'custom-1',
            actionId: 'btn-2',
            label: 'My remote · Lights off',
            delayMs: 120,
          ),
        ],
      ),
    );
    final updated = await macros.loadAll();
    expect(updated, hasLength(1));
    expect(updated.single.name, 'Short night');
    expect(updated.single.steps.single.delayMs, 120);

    await macros.delete('macro-1');
    expect(await macros.loadAll(), isEmpty);
  });

  test('controllers persist through the SQLite providers', () async {
    final container = ProviderContainer(
      overrides: [appDatabaseProvider.overrideWithValue(database)],
    );
    addTearDown(container.dispose);

    expect(await container.read(savedRemotesProvider.future), hasLength(3));
    expect(await container.read(macrosProvider.future), isEmpty);

    await container
        .read(savedRemotesProvider.notifier)
        .saveRemote(_customRemote());
    await container.read(macrosProvider.notifier).saveMacro(_macro());

    expect(container.read(savedRemotesProvider).requireValue, hasLength(4));
    expect(container.read(macrosProvider).requireValue, hasLength(1));

    // A second read sees the persisted rows, not just in-memory controller state.
    expect(await remotes.loadAll(), hasLength(4));
    expect(await macros.loadAll(), hasLength(1));
  });
}
