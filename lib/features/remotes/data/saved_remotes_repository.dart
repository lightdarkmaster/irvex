import '../domain/device_category.dart';
import '../domain/saved_remote.dart';

/// Storage boundary for saved remotes.
///
/// Phase 3 ships an in-memory implementation so the clickable flow can be
/// reviewed quickly; the SQLite implementation will replace it in Phase 4
/// without changing controllers or screens.
abstract interface class SavedRemotesRepository {
  Future<List<SavedRemote>> loadAll();

  Future<void> upsert(SavedRemote remote);

  /// Inserts or updates several remotes as one operation (used by restore).
  Future<void> upsertAll(Iterable<SavedRemote> remotes);

  Future<void> delete(String id);
}

/// Seed remotes used on first launch of the Phase 3 sample.
const List<SavedRemote> sampleSavedRemotes = <SavedRemote>[
  SavedRemote(
    id: 'sample-living-room-tv',
    name: 'Living Room TV',
    category: DeviceCategory.tv,
    brand: 'Samsung',
    model: 'BN59-01301A',
    codeSetId: 'tv-samsung-bn59-01301a',
    room: 'Living Room',
    isFavorite: true,
  ),
  SavedRemote(
    id: 'sample-bedroom-tv',
    name: 'Bedroom TV',
    category: DeviceCategory.tv,
    brand: 'LG',
    model: '24LJ4840',
    codeSetId: 'tv-lg-24lj4840',
    room: 'Bedroom',
    isFavorite: false,
  ),
  SavedRemote(
    id: 'sample-kitchen-tv',
    name: 'Kitchen TV',
    category: DeviceCategory.tv,
    brand: 'TCL',
    model: '50S423',
    codeSetId: 'tv-tcl-50s423',
    room: 'Kitchen',
    isFavorite: false,
  ),
];

/// Session-only saved-remotes store for the Phase 3 sample flow.
class InMemorySavedRemotesRepository implements SavedRemotesRepository {
  InMemorySavedRemotesRepository({Iterable<SavedRemote> initial = const []})
    : _remotes = <String, SavedRemote>{
        for (final remote in initial) remote.id: remote,
      };

  factory InMemorySavedRemotesRepository.seeded() =>
      InMemorySavedRemotesRepository(initial: sampleSavedRemotes);

  final Map<String, SavedRemote> _remotes;

  @override
  Future<List<SavedRemote>> loadAll() async =>
      List<SavedRemote>.unmodifiable(_remotes.values);

  @override
  Future<void> upsert(SavedRemote remote) async {
    _remotes[remote.id] = remote;
  }

  @override
  Future<void> upsertAll(Iterable<SavedRemote> remotes) async {
    for (final remote in remotes) {
      _remotes[remote.id] = remote;
    }
  }

  @override
  Future<void> delete(String id) async {
    _remotes.remove(id);
  }
}
