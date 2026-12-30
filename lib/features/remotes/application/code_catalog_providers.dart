import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/asset_code_catalog_repository.dart';
import '../domain/code_catalog.dart';

/// Repository that loads the bundled offline code database.
final codeCatalogRepositoryProvider = Provider<CodeCatalogRepository>(
  (ref) => const AssetSampleCodeCatalogRepository(),
);

/// The parsed local code catalog. Brand lists and test code sets are derived
/// from this provider, never from a separate hard-coded brand list.
final codeCatalogProvider = FutureProvider<CodeCatalog>(
  (ref) => ref.watch(codeCatalogRepositoryProvider).load(),
  // Database/malformed-asset errors are shown with a Retry button instead of
  // Riverpod's automatic background retry loop.
  retry: (retryCount, error) => null,
);
