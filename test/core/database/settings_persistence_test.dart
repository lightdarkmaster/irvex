import 'dart:ffi';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:irvex/app/theme/theme_mode_provider.dart';
import 'package:irvex/core/database/app_database.dart';
import 'package:irvex/core/settings/ui_settings.dart';
import 'package:irvex/core/settings/ui_settings_repository.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:sqlite3/open.dart' as sqlite_open;

void main() {
  if (Platform.isWindows) {
    sqlite_open.open.overrideFor(
      sqlite_open.OperatingSystem.windows,
      () => DynamicLibrary.open('winsqlite3.dll'),
    );
  }
  sqfliteFfiInit();

  late AppDatabase database;

  setUp(() {
    database = AppDatabase(
      factory: databaseFactoryFfi,
      databasePath: inMemoryDatabasePath,
    );
  });

  tearDown(() async {
    await database.close();
  });

  test('concurrent database requests share one open connection', () async {
    final opened = await Future.wait([
      database.database,
      database.database,
      database.database,
    ]);
    expect(identical(opened[0], opened[1]), isTrue);
    expect(identical(opened[1], opened[2]), isTrue);
  });

  test('UI settings and theme mode round-trip through SQLite', () async {
    final repository = SqliteUiSettingsRepository(database);

    final defaults = await repository.load();
    expect(defaults.uiSettings, const UiSettings());
    expect(defaults.themeMode, ThemeMode.dark);

    await repository.saveUiSettings(
      const UiSettings(reduceMotion: true, flatMode: true),
    );
    await repository.saveThemeMode(ThemeMode.light);

    final restored = await repository.load();
    expect(restored.uiSettings.reduceMotion, isTrue);
    expect(restored.uiSettings.flatMode, isTrue);
    expect(restored.themeMode, ThemeMode.light);
  });

  test(
    'settings controllers start from persisted preferences and save changes',
    () async {
      final repository = _RecordingRepository(
        const AppPreferences(
          uiSettings: UiSettings(reduceMotion: true),
          themeMode: ThemeMode.light,
        ),
      );
      final container = ProviderContainer(
        overrides: [
          initialPreferencesProvider.overrideWithValue(
            const AppPreferences(
              uiSettings: UiSettings(reduceMotion: true),
              themeMode: ThemeMode.light,
            ),
          ),
          uiSettingsRepositoryProvider.overrideWithValue(repository),
        ],
      );
      addTearDown(container.dispose);

      expect(container.read(uiSettingsProvider).reduceMotion, isTrue);
      expect(container.read(uiSettingsProvider).flatMode, isFalse);

      container.read(uiSettingsProvider.notifier).setFlatMode(true);
      expect(container.read(uiSettingsProvider).flatMode, isTrue);
      await Future<void>.delayed(Duration.zero);
      expect(repository.savedUiSettings?.flatMode, isTrue);

      container.read(themeModeProvider.notifier).toggle();
      expect(container.read(themeModeProvider), ThemeMode.dark);
      await Future<void>.delayed(Duration.zero);
      expect(repository.savedThemeMode, ThemeMode.dark);
    },
  );
}

class _RecordingRepository implements UiSettingsRepository {
  _RecordingRepository(this._preferences);

  final AppPreferences _preferences;
  UiSettings? savedUiSettings;
  ThemeMode? savedThemeMode;

  @override
  Future<AppPreferences> load() async => _preferences;

  @override
  Future<void> saveUiSettings(UiSettings settings) async {
    savedUiSettings = settings;
  }

  @override
  Future<void> saveThemeMode(ThemeMode mode) async {
    savedThemeMode = mode;
  }
}
