import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/database/app_database.dart';
import '../data/saved_remotes_repository.dart';
import '../data/sqlite_saved_remotes_repository.dart';
import '../domain/saved_remote.dart';

/// Storage for saved remotes. Production uses SQLite; tests override this with
/// [InMemorySavedRemotesRepository].
final savedRemotesRepositoryProvider = Provider<SavedRemotesRepository>(
  (ref) => SqliteSavedRemotesRepository(ref.watch(appDatabaseProvider)),
);

/// Saved remotes, shared by Home, the remote screen and the save sheet.
final savedRemotesProvider =
    AsyncNotifierProvider<SavedRemotesController, List<SavedRemote>>(
      SavedRemotesController.new,
      retry: (retryCount, error) => null,
    );

class SavedRemotesController extends AsyncNotifier<List<SavedRemote>> {
  SavedRemotesRepository get _repository =>
      ref.read(savedRemotesRepositoryProvider);

  @override
  Future<List<SavedRemote>> build() {
    return ref.watch(savedRemotesRepositoryProvider).loadAll();
  }

  /// Inserts or updates [remote], then refreshes the list.
  Future<void> saveRemote(SavedRemote remote) async {
    await _repository.upsert(remote);
    await _refresh();
  }

  /// Inserts or updates several remotes in one transaction and one UI refresh.
  Future<void> saveRemotes(Iterable<SavedRemote> remotes) async {
    await _repository.upsertAll(remotes);
    await _refresh();
  }

  /// Flips the favorite flag for the saved remote with [id].
  Future<void> toggleFavorite(String id) async {
    final remotes = state.value ?? const <SavedRemote>[];
    SavedRemote? remote;
    for (final candidate in remotes) {
      if (candidate.id == id) {
        remote = candidate;
        break;
      }
    }
    if (remote == null) {
      return;
    }
    await _repository.upsert(remote.copyWith(isFavorite: !remote.isFavorite));
    await _refresh();
  }

  Future<void> deleteRemote(String id) async {
    await _repository.delete(id);
    await _refresh();
  }

  Future<void> _refresh() async {
    final remotes = await _repository.loadAll();
    state = AsyncData(remotes);
  }
}
