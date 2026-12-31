import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'app/app.dart';
import 'core/database/app_database.dart';
import 'core/settings/ui_settings_repository.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final database = AppDatabase();
  final preferences = await _loadPreferences(database);
  runApp(
    ProviderScope(
      overrides: [
        initialPreferencesProvider.overrideWithValue(preferences),
        appDatabaseProvider.overrideWithValue(database),
      ],
      child: const IrvexApp(),
    ),
  );
}

/// Reads persisted UI and theme preferences before the first frame so the app
/// never flashes the wrong theme. Database failures fall back to defaults.
Future<AppPreferences> _loadPreferences(AppDatabase database) async {
  try {
    return await SqliteUiSettingsRepository(database).load();
  } on Object {
    await database.close().catchError((Object _) {});
    return const AppPreferences();
  }
}
