import 'package:sqflite/sqflite.dart';

import '../../../core/database/app_database.dart';
import '../domain/custom_remote.dart';
import '../domain/device_category.dart';
import '../domain/saved_remote.dart';
import 'saved_remotes_repository.dart';

/// SQLite-backed saved remotes. IDs are stable, so backup restore simply
/// upserts rows.
class SqliteSavedRemotesRepository implements SavedRemotesRepository {
  SqliteSavedRemotesRepository(this._appDatabase);

  final AppDatabase _appDatabase;

  @override
  Future<List<SavedRemote>> loadAll() async {
    final db = await _appDatabase.database;
    final rows = await db.query('remotes', orderBy: 'updated_at ASC');
    return <SavedRemote>[for (final row in rows) ?_fromRow(row)];
  }

  @override
  Future<void> upsert(SavedRemote remote) async {
    final db = await _appDatabase.database;
    await db.insert(
      'remotes',
      _toRow(remote, DateTime.now().millisecondsSinceEpoch),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  @override
  Future<void> upsertAll(Iterable<SavedRemote> remotes) async {
    final list = remotes.toList(growable: false);
    if (list.isEmpty) {
      return;
    }
    final db = await _appDatabase.database;
    final base = DateTime.now().millisecondsSinceEpoch;
    await db.transaction((txn) async {
      for (var index = 0; index < list.length; index++) {
        await txn.insert(
          'remotes',
          _toRow(list[index], base + index),
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
      }
    });
  }

  @override
  Future<void> delete(String id) async {
    final db = await _appDatabase.database;
    await db.delete('remotes', where: 'id = ?', whereArgs: <Object?>[id]);
  }

  Map<String, Object?> _toRow(SavedRemote remote, int updatedAt) {
    return <String, Object?>{
      'id': remote.id,
      'name': remote.name,
      'category_id': remote.category.id,
      'brand': remote.brand,
      'model': remote.model,
      'code_set_id': remote.codeSetId,
      'room': remote.room,
      'is_favorite': remote.isFavorite ? 1 : 0,
      'custom_buttons_json': customButtonsToJsonString(remote.customButtons),
      'updated_at': updatedAt,
    };
  }

  SavedRemote? _fromRow(Map<String, Object?> row) {
    final id = row['id'];
    final name = row['name'];
    final categoryId = row['category_id'];
    final brand = row['brand'];
    final model = row['model'];
    final codeSetId = row['code_set_id'];
    final room = row['room'];
    if (id is! String ||
        name is! String ||
        categoryId is! String ||
        brand is! String ||
        model is! String ||
        codeSetId is! String ||
        room is! String) {
      return null;
    }
    final category =
        DeviceCategory.tryFromId(categoryId) ?? DeviceCategory.custom;
    final favorite = row['is_favorite'];
    final customButtonsJson = row['custom_buttons_json'];
    return SavedRemote(
      id: id,
      name: name,
      category: category,
      brand: brand,
      model: model,
      codeSetId: codeSetId,
      room: room,
      isFavorite: favorite is int && favorite != 0,
      customButtons: customButtonsFromJsonString(
        customButtonsJson is String ? customButtonsJson : null,
      ),
    );
  }
}
