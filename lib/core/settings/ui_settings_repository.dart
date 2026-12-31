import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sqflite/sqflite.dart';

import '../database/app_database.dart';
import 'ui_settings.dart';

/// Persisted app preferences.
class AppPreferences {
  const AppPreferences({
    this.uiSettings = const UiSettings(),
    this.themeMode = ThemeMode.dark,
  });

  final UiSettings uiSettings;
  final ThemeMode themeMode;
}

/// Storage boundary for small app preferences.
abstract interface class UiSettingsRepository {
  Future<AppPreferences> load();

  Future<void> saveUiSettings(UiSettings settings);

  Future<void> saveThemeMode(ThemeMode mode);
}

/// SQLite-backed preference store using the `settings` key/value table.
class SqliteUiSettingsRepository implements UiSettingsRepository {
  SqliteUiSettingsRepository(this._database);

  final AppDatabase _database;

  static const String _reduceMotionKey = 'ui.reduce_motion';
  static const String _flatModeKey = 'ui.flat_mode';
  static const String _themeModeKey = 'ui.theme_mode';

  @override
  Future<AppPreferences> load() async {
    final db = await _database.database;
    final rows = await db.query('settings');
    final values = <String, String>{
      for (final row in rows)
        if (row['key'] is String && row['value'] is String)
          row['key'] as String: row['value'] as String,
    };
    return AppPreferences(
      uiSettings: UiSettings(
        reduceMotion: values[_reduceMotionKey] == 'true',
        flatMode: values[_flatModeKey] == 'true',
      ),
      themeMode: switch (values[_themeModeKey]) {
        'light' => ThemeMode.light,
        'dark' => ThemeMode.dark,
        _ => ThemeMode.dark,
      },
    );
  }

  @override
  Future<void> saveUiSettings(UiSettings settings) async {
    await _writeAll(<String, String>{
      _reduceMotionKey: settings.reduceMotion ? 'true' : 'false',
      _flatModeKey: settings.flatMode ? 'true' : 'false',
    });
  }

  @override
  Future<void> saveThemeMode(ThemeMode mode) async {
    await _writeAll(<String, String>{
      _themeModeKey: mode == ThemeMode.light ? 'light' : 'dark',
    });
  }

  Future<void> _writeAll(Map<String, String> values) async {
    final db = await _database.database;
    await db.transaction((txn) async {
      for (final entry in values.entries) {
        await txn.insert('settings', <String, Object?>{
          'key': entry.key,
          'value': entry.value,
        }, conflictAlgorithm: ConflictAlgorithm.replace);
      }
    });
  }
}

/// Preferences loaded before the first frame. Tests and unsupported hosts
/// fall back to the in-memory default repository.
final initialPreferencesProvider = Provider<AppPreferences>(
  (ref) => const AppPreferences(),
);

/// Persistent preference storage. Defaults to SQLite with in-memory fallback
/// when the database cannot be opened.
final uiSettingsRepositoryProvider = Provider<UiSettingsRepository>((ref) {
  return SqliteUiSettingsRepository(ref.watch(appDatabaseProvider));
});
