import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import '../../features/remotes/data/saved_remotes_repository.dart';
import '../../features/remotes/domain/custom_remote.dart';

/// Local SQLite database for saved remotes, macros and preferences.
///
/// Version 1 creates the `remotes` and `macros` tables and seeds the three
/// sample remotes on first launch. Version 2 adds the `settings` key/value
/// table used to persist UI and theme preferences. All data is stored
/// on-device.
class AppDatabase {
  AppDatabase({this.factory, this.databasePath});

  /// Optional factory override; production uses the plugin's [databaseFactory].
  final DatabaseFactory? factory;
  final String? databasePath;
  Database? _database;
  Future<Database>? _opening;

  static const int schemaVersion = 2;

  /// Opens the database once, even when several repositories request it
  /// concurrently during startup.
  Future<Database> get database {
    final open = _database;
    if (open != null) {
      return Future<Database>.value(open);
    }
    return _opening ??= _open().then(
      (db) {
        _database = db;
        _opening = null;
        return db;
      },
      onError: (Object error, StackTrace stackTrace) {
        _opening = null;
        Error.throwWithStackTrace(error, stackTrace);
      },
    );
  }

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
          await _createCoreTables(db);
          await db.execute('''
            CREATE TABLE settings(
              key TEXT PRIMARY KEY,
              value TEXT NOT NULL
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
        onUpgrade: (db, oldVersion, newVersion) async {
          if (oldVersion < 2) {
            await db.execute('''
              CREATE TABLE IF NOT EXISTS settings(
                key TEXT PRIMARY KEY,
                value TEXT NOT NULL
              )
            ''');
          }
        },
      ),
    );
  }

  static Future<void> _createCoreTables(Database db) async {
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
  }

  Future<void> close() async {
    final pending = _opening;
    _opening = null;
    final db = _database ?? (pending == null ? null : await pending);
    _database = null;
    await db?.close();
  }
}

final appDatabaseProvider = Provider<AppDatabase>((ref) {
  final database = AppDatabase();
  ref.onDispose(database.close);
  return database;
});
