import 'code_set.dart';
import 'device_category.dart';

/// Provenance for the bundled IR code database.
class CodeDatabaseInfo {
  const CodeDatabaseInfo({
    required this.name,
    required this.repository,
    required this.commit,
    required this.license,
    required this.licenseNotice,
  });

  final String name;
  final String repository;
  final String commit;
  final String license;
  final String licenseNotice;
}

/// The local, offline code database available to the app.
///
/// Brand lists are always derived from the code sets that actually exist, so a
/// brand can never appear without at least one code set.
class CodeCatalog {
  CodeCatalog({
    required this.database,
    required List<CodeSet> codeSets,
    Map<DeviceCategory, List<String>> popularBrandNames = const {},
  }) : codeSets = List<CodeSet>.unmodifiable(codeSets),
       _popularBrandNames = Map<DeviceCategory, List<String>>.unmodifiable({
         for (final entry in popularBrandNames.entries)
           entry.key: List<String>.unmodifiable(entry.value),
       });

  final CodeDatabaseInfo database;
  final List<CodeSet> codeSets;
  final Map<DeviceCategory, List<String>> _popularBrandNames;

  /// Brands that have at least one code set in [category], sorted A–Z.
  List<String> brandsFor(DeviceCategory category) {
    final brands = <String>{};
    for (final codeSet in codeSets) {
      if (codeSet.category == category) {
        brands.add(codeSet.brand);
      }
    }
    return brands.toList()
      ..sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));
  }

  /// Popular brands for [category], filtered to brands that have codes.
  List<String> popularBrandsFor(DeviceCategory category) {
    final available = brandsFor(category).toSet();
    return <String>[
      for (final brand in _popularBrandNames[category] ?? const <String>[])
        if (available.contains(brand)) brand,
    ];
  }

  /// Code sets for a brand inside [category], in database order.
  List<CodeSet> codeSetsFor(DeviceCategory category, String brand) {
    return <CodeSet>[
      for (final codeSet in codeSets)
        if (codeSet.category == category && codeSet.brand == brand) codeSet,
    ];
  }

  CodeSet? codeSetById(String id) {
    for (final codeSet in codeSets) {
      if (codeSet.id == id) {
        return codeSet;
      }
    }
    return null;
  }

  bool hasCodesFor(DeviceCategory category) =>
      codeSets.any((codeSet) => codeSet.category == category);

  int codeSetCountFor(DeviceCategory category) =>
      codeSets.where((codeSet) => codeSet.category == category).length;
}
