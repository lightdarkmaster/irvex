import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/asset_code_catalog_repository.dart';
import '../domain/code_catalog.dart';
import '../domain/code_set.dart';
import '../domain/device_category.dart';

/// Repository that loads the bundled offline code database.
final codeCatalogRepositoryProvider = Provider<CodeCatalogRepository>(
  (ref) => const AssetSampleCodeCatalogRepository(),
);

/// Code set IDs confirmed by the user on a real device during this run.
/// Imported codes stay marked untested in the catalog until confirmed.
class ConfirmedCodeSetsController extends Notifier<Set<String>> {
  @override
  Set<String> build() => const <String>{};

  void confirm(String codeSetId) {
    if (state.contains(codeSetId)) {
      return;
    }
    state = <String>{...state, codeSetId};
  }
}

final confirmedCodeSetsProvider =
    NotifierProvider<ConfirmedCodeSetsController, Set<String>>(
      ConfirmedCodeSetsController.new,
    );

/// The local code catalog index. Brand lists and test code-set counts come
/// from this provider; individual code-set files are parsed on demand.
final codeCatalogProvider = FutureProvider<CodeCatalog>((ref) async {
  final repository = ref.watch(codeCatalogRepositoryProvider);
  if (repository is LazyCodeCatalogRepository) {
    return repository.loadIndex();
  }
  return repository.load();
  // Database/malformed-asset errors are shown with a Retry button instead of
  // Riverpod's automatic background retry loop.
}, retry: (retryCount, error) => null);

/// Loads the complete code sets for one category/brand pair on demand.
///
/// If the catalog provider was overridden with an already eager catalog (as in
/// widget tests), those loaded sets are returned without reading assets again.
final brandCodeSetsProvider = FutureProvider.autoDispose
    .family<List<CodeSet>, ({DeviceCategory category, String brand})>((
      ref,
      key,
    ) async {
      final catalog = await ref.watch(codeCatalogProvider.future);
      final all = catalog.codeSetsFor(key.category, key.brand);
      final loaded = catalog.loadedCodeSetsFor(key.category, key.brand);
      if (loaded.isNotEmpty && loaded.length == all.length) {
        return loaded;
      }
      final repository = ref.watch(codeCatalogRepositoryProvider);
      if (repository is LazyCodeCatalogRepository) {
        final fetched = await repository.loadCodeSetsForBrand(
          key.category,
          key.brand,
        );
        if (fetched.isNotEmpty) {
          return fetched;
        }
      }
      return all;
    });

/// Resolves one code set by its stable ID, loading it from the manifest when it
/// is only a metadata stub in the startup index. Used when opening saved
/// remotes and running macros.
final codeSetByIdProvider = FutureProvider.autoDispose.family<CodeSet?, String>(
  (ref, id) async {
    final catalog = await ref.watch(codeCatalogProvider.future);
    final direct = catalog.codeSetById(id);
    if (direct != null && !direct.isMetadataOnly) {
      return direct;
    }
    final repository = ref.watch(codeCatalogRepositoryProvider);
    if (repository is LazyCodeCatalogRepository) {
      final loaded = await repository.loadCodeSetById(id);
      if (loaded != null) {
        return loaded;
      }
    }
    return direct;
  },
);

/// Returns a catalog with the code sets referenced by saved remotes loaded.
/// [idsKey] is a stable, sorted list of code-set IDs joined by `|`.
final catalogForRemotesProvider = FutureProvider.autoDispose
    .family<CodeCatalog, String>((ref, idsKey) async {
      final catalog = await ref.watch(codeCatalogProvider.future);
      final repository = ref.watch(codeCatalogRepositoryProvider);
      final loaded = <CodeSet>[];
      if (idsKey.isNotEmpty) {
        for (final id in idsKey.split('|')) {
          if (id.isEmpty) {
            continue;
          }
          final direct = catalog.codeSetById(id);
          if (direct != null && !direct.isMetadataOnly) {
            continue;
          }
          if (repository is LazyCodeCatalogRepository) {
            final fetched = await repository.loadCodeSetById(id);
            if (fetched != null) {
              loaded.add(fetched);
            }
          }
        }
      }
      return loaded.isEmpty ? catalog : catalog.withLoadedCodeSets(loaded);
    });
