import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import '../../features/remotes/data/saved_remotes_repository.dart';
import '../../features/remotes/domain/custom_remote.dart';

/// Local SQLite database for saved remotes and macros.
///
/// Version 1 creates the `remotes` and `macros` tables and seeds the three
/// sample remotes on first launch. All data is stored on-device.
class AppDatabase {
  AppDatabase({this.factory, this.databasePath});

  /// Optional factory override; production uses the plugin's [databaseFactory].
  final DatabaseFactory? factory;
  final String? databasePath;
  Database? _database;

  static const int schemaVersion = 1;

  Future<Database> get database async => _database ??= await _open();

  Future<Database> _open() async {
    // Resolve the platform factory lazily so constructing the provider does
    // not require the sqflite plugin to be registered (for example in tests).
    final resolvedFactory = factory ?? databaseFactory;
    final path =
        databasePath ??
        p.join(await resolvedFactory.getDatabasesPath(), 'irvex.db');
    return resolvedFactory.openDatabase(
      path,
      options: OpenDatabaseOptions(
        version: schemaVersion,
        onCreate: (db, version) async {
          await db.execute('''
            CREATE TABLE remotes(
              id TEXT PRIMARY KEY,
              name TEXT NOT NULL,
              category_id TEXT NOT NULL,
              brand TEXT NOT NULL,
              model TEXT NOT NULL,
              code_set_id TEXT NOT NULL,
              room TEXT NOT NULL,
              is_favorite INTEGER NOT NULL DEFAULT 0,
              custom_buttons_json TEXT NOT NULL DEFAULT '[]',
              updated_at INTEGER NOT NULL
            )
          ''');
          await db.execute('''
            CREATE TABLE macros(
              id TEXT PRIMARY KEY,
              name TEXT NOT NULL,
              steps_json TEXT NOT NULL,
              updated_at INTEGER NOT NULL
            )
          ''');
          final base = DateTime.now().millisecondsSinceEpoch;
          for (var index = 0; index < sampleSavedRemotes.length; index++) {
            final remote = sampleSavedRemotes[index];
            await db.insert('remotes', <String, Object?>{
              'id': remote.id,
              'name': remote.name,
              'category_id': remote.category.id,
              'brand': remote.brand,
              'model': remote.model,
              'code_set_id': remote.codeSetId,
              'room': remote.room,
              'is_favorite': remote.isFavorite ? 1 : 0,
              'custom_buttons_json': customButtonsToJsonString(
                remote.customButtons,
              ),
              'updated_at': base + index,
            });
          }
        },
      ),
    );
  }

  Future<void> close() async {
    final db = _database;
    _database = null;
    await db?.close();
  }
}

final appDatabaseProvider = Provider<AppDatabase>((ref) {
  final database = AppDatabase();
  ref.onDispose(database.close);
  return database;
});
