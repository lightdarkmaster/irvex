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
/// brand can never appear without at least one code set. All lookups are
/// indexed once at construction so UI builds and macros never rescan the full
/// catalog.
class CodeCatalog {
  CodeCatalog({
    required this.database,
    required List<CodeSet> codeSets,
    Map<DeviceCategory, List<String>> popularBrandNames = const {},
  }) : codeSets = List<CodeSet>.unmodifiable(codeSets) {
    final brandsByCategory = <DeviceCategory, Set<String>>{};
    final codeSetsByCategory = <DeviceCategory, List<CodeSet>>{};
    final codeSetsByCategoryBrand =
        <DeviceCategory, Map<String, List<CodeSet>>>{};
    final codeSetById = <String, CodeSet>{};

    for (final codeSet in this.codeSets) {
      codeSetById.putIfAbsent(codeSet.id, () => codeSet);
      brandsByCategory
          .putIfAbsent(codeSet.category, () => <String>{})
          .add(codeSet.brand);
      codeSetsByCategory
          .putIfAbsent(codeSet.category, () => <CodeSet>[])
          .add(codeSet);
      codeSetsByCategoryBrand
          .putIfAbsent(codeSet.category, () => <String, List<CodeSet>>{})
          .putIfAbsent(codeSet.brand, () => <CodeSet>[])
          .add(codeSet);
    }

    _brandsByCategory = <DeviceCategory, List<String>>{
      for (final entry in brandsByCategory.entries)
        entry.key: List<String>.unmodifiable(
          entry.value.toList()
            ..sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase())),
        ),
    };
    _codeSetsByCategory = <DeviceCategory, List<CodeSet>>{
      for (final entry in codeSetsByCategory.entries)
        entry.key: List<CodeSet>.unmodifiable(entry.value),
    };
    _codeSetsByCategoryBrand = <DeviceCategory, Map<String, List<CodeSet>>>{
      for (final categoryEntry in codeSetsByCategoryBrand.entries)
        categoryEntry.key: Map<String, List<CodeSet>>.unmodifiable({
          for (final brandEntry in categoryEntry.value.entries)
            brandEntry.key: List<CodeSet>.unmodifiable(brandEntry.value),
        }),
    };
    _codeSetById = Map<String, CodeSet>.unmodifiable(codeSetById);
    _popularBrandsByCategory = <DeviceCategory, List<String>>{
      for (final entry in popularBrandNames.entries)
        entry.key: List<String>.unmodifiable(<String>[
          for (final brand in entry.value)
            if (brandsByCategory[entry.key]?.contains(brand) ?? false) brand,
        ]),
    };
  }

  final CodeDatabaseInfo database;
  final List<CodeSet> codeSets;

  late final Map<DeviceCategory, List<String>> _brandsByCategory;
  late final Map<DeviceCategory, List<CodeSet>> _codeSetsByCategory;
  late final Map<DeviceCategory, Map<String, List<CodeSet>>>
  _codeSetsByCategoryBrand;
  late final Map<String, CodeSet> _codeSetById;
  late final Map<DeviceCategory, List<String>> _popularBrandsByCategory;

  /// Brands that have at least one code set in [category], sorted A–Z.
  List<String> brandsFor(DeviceCategory category) =>
      _brandsByCategory[category] ?? const <String>[];

  /// Popular brands for [category], filtered to brands that have codes.
  List<String> popularBrandsFor(DeviceCategory category) =>
      _popularBrandsByCategory[category] ?? const <String>[];

  /// Code sets for a brand inside [category], in database order.
  List<CodeSet> codeSetsFor(DeviceCategory category, String brand) =>
      _codeSetsByCategoryBrand[category]?[brand] ?? const <CodeSet>[];

  CodeSet? codeSetById(String id) => _codeSetById[id];

  bool hasCodesFor(DeviceCategory category) =>
      _codeSetsByCategory[category]?.isNotEmpty ?? false;

  int codeSetCountFor(DeviceCategory category) =>
      _codeSetsByCategory[category]?.length ?? 0;
}
