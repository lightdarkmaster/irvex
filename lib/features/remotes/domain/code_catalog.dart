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

  late final Map<DeviceCategory, List<String>> _brandsByCategory = _indexBrands();
  late final Map<(DeviceCategory, String), List<CodeSet>> _codeSetsByBrand =
      _indexCodeSetsByBrand();
  late final Map<String, CodeSet> _codeSetsById = <String, CodeSet>{
    for (final codeSet in codeSets) codeSet.id: codeSet,
  };
  late final Map<DeviceCategory, int> _countsByCategory = <DeviceCategory, int>{
    for (final category in DeviceCategory.values)
      category: codeSets.where((set) => set.category == category).length,
  };

  Map<DeviceCategory, List<String>> _indexBrands() {
    final brands = <DeviceCategory, Set<String>>{
      for (final category in DeviceCategory.values) category: <String>{},
    };
    for (final codeSet in codeSets) {
      brands[codeSet.category]!.add(codeSet.brand);
    }
    return <DeviceCategory, List<String>>{
      for (final entry in brands.entries)
        entry.key: List<String>.unmodifiable(
          entry.value.toList()
            ..sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase())),
        ),
    };
  }

  Map<(DeviceCategory, String), List<CodeSet>> _indexCodeSetsByBrand() {
    final grouped = <(DeviceCategory, String), List<CodeSet>>{};
    for (final codeSet in codeSets) {
      grouped
          .putIfAbsent((codeSet.category, codeSet.brand), () => <CodeSet>[])
          .add(codeSet);
    }
    return <(DeviceCategory, String), List<CodeSet>>{
      for (final entry in grouped.entries)
        entry.key: List<CodeSet>.unmodifiable(entry.value),
    };
  }

  /// Brands that have at least one code set in [category], sorted A–Z.
  List<String> brandsFor(DeviceCategory category) =>
      _brandsByCategory[category] ?? const <String>[];

  /// Popular brands for [category], filtered to brands that have codes.
  List<String> popularBrandsFor(DeviceCategory category) {
    final available = brandsFor(category).toSet();
    return <String>[
      for (final brand in _popularBrandNames[category] ?? const <String>[])
        if (available.contains(brand)) brand,
    ];
  }

  /// Code sets for a brand inside [category], in database order.
  List<CodeSet> codeSetsFor(DeviceCategory category, String brand) =>
      _codeSetsByBrand[(category, brand)] ?? const <CodeSet>[];

  CodeSet? codeSetById(String id) => _codeSetsById[id];

  bool hasCodesFor(DeviceCategory category) =>
      (_countsByCategory[category] ?? 0) > 0;

  int codeSetCountFor(DeviceCategory category) =>
      _countsByCategory[category] ?? 0;
}
