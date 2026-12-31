import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sqflite/sqflite.dart';

import '../../../core/database/app_database.dart';
import '../domain/macro.dart';

/// Storage boundary for macros.
abstract interface class MacroRepository {
  Future<List<Macro>> loadAll();

  Future<void> upsert(Macro macro);

  /// Inserts or updates several macros as one operation (used by restore).
  Future<void> upsertAll(Iterable<Macro> macros);

  Future<void> delete(String id);
}

/// In-memory macro store for tests and previews.
class InMemoryMacroRepository implements MacroRepository {
  InMemoryMacroRepository({Iterable<Macro> initial = const <Macro>[]})
    : _macros = <String, Macro>{for (final macro in initial) macro.id: macro};

  final Map<String, Macro> _macros;

  @override
  Future<List<Macro>> loadAll() async =>
      List<Macro>.unmodifiable(_macros.values);

  @override
  Future<void> upsert(Macro macro) async {
    _macros[macro.id] = macro;
  }

  @override
  Future<void> upsertAll(Iterable<Macro> macros) async {
    for (final macro in macros) {
      _macros[macro.id] = macro;
    }
  }

  @override
  Future<void> delete(String id) async {
    _macros.remove(id);
  }
}

/// SQLite-backed macro storage.
class SqliteMacroRepository implements MacroRepository {
  SqliteMacroRepository(this._appDatabase);

  final AppDatabase _appDatabase;

  @override
  Future<List<Macro>> loadAll() async {
    final db = await _appDatabase.database;
    final rows = await db.query('macros', orderBy: 'updated_at ASC');
    final macros = <Macro>[];
    for (final row in rows) {
      final id = row['id'];
      final name = row['name'];
      final stepsJson = row['steps_json'];
      if (id is! String || name is! String || stepsJson is! String) {
        continue;
      }
      try {
        final decoded = jsonDecode(stepsJson);
        if (decoded is List) {
          macros.add(
            Macro(
              id: id,
              name: name,
              steps: <MacroStep>[
                for (final step in decoded)
                  if (step is Map)
                    MacroStep.fromJson(Map<String, dynamic>.from(step)),
              ],
            ),
          );
        }
      } on Object {
        // Skip a corrupted macro row rather than failing all macros.
      }
    }
    return macros;
  }

  @override
  Future<void> upsert(Macro macro) async {
    final db = await _appDatabase.database;
    await db.insert(
      'macros',
      _toRow(macro, DateTime.now().millisecondsSinceEpoch),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  @override
  Future<void> upsertAll(Iterable<Macro> macros) async {
    final list = macros.toList(growable: false);
    if (list.isEmpty) {
      return;
    }
    final db = await _appDatabase.database;
    final base = DateTime.now().millisecondsSinceEpoch;
    await db.transaction((txn) async {
      for (var index = 0; index < list.length; index++) {
        await txn.insert(
          'macros',
          _toRow(list[index], base + index),
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
      }
    });
  }

  @override
  Future<void> delete(String id) async {
    final db = await _appDatabase.database;
    await db.delete('macros', where: 'id = ?', whereArgs: <Object?>[id]);
  }

  Map<String, Object?> _toRow(Macro macro, int updatedAt) {
    return <String, Object?>{
      'id': macro.id,
      'name': macro.name,
      'steps_json': jsonEncode(
        macro.steps.map((step) => step.toJson()).toList(),
      ),
      'updated_at': updatedAt,
    };
  }
}

final macroRepositoryProvider = Provider<MacroRepository>(
  (ref) => SqliteMacroRepository(ref.watch(appDatabaseProvider)),
);

final macrosProvider = AsyncNotifierProvider<MacrosController, List<Macro>>(
  MacrosController.new,
  retry: (retryCount, error) => null,
);

class MacrosController extends AsyncNotifier<List<Macro>> {
  MacroRepository get _repository => ref.read(macroRepositoryProvider);

  @override
  Future<List<Macro>> build() => ref.watch(macroRepositoryProvider).loadAll();

  Future<void> saveMacro(Macro macro) async {
    await _repository.upsert(macro);
    await _refresh();
  }

  /// Inserts or updates several macros in one transaction and one UI refresh.
  Future<void> saveMacros(Iterable<Macro> macros) async {
    await _repository.upsertAll(macros);
    await _refresh();
  }

  Future<void> deleteMacro(String id) async {
    await _repository.delete(id);
    await _refresh();
  }

  Future<void> _refresh() async {
    state = AsyncData(await _repository.loadAll());
  }
}
