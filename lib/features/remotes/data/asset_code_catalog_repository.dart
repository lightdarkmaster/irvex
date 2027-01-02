import 'dart:convert';
import 'dart:isolate';

import 'package:flutter/foundation.dart' show kDebugMode;
import 'package:flutter/services.dart';

import '../../../core/ir/ac/ac_profile.dart';
import '../../../core/ir/importers/flipper_ir_importer.dart';
import '../../../core/ir/ir_signal.dart';
import '../domain/code_catalog.dart';
import '../domain/code_set.dart';
import '../domain/device_category.dart';

/// Loads the local code catalog. Overridden in tests when needed.
abstract interface class CodeCatalogRepository {
  Future<CodeCatalog> load();
}

/// Optional on-demand loading API implemented by the bundled asset catalog.
///
/// Keeping this separate from [CodeCatalogRepository] lets lightweight test
/// fakes keep implementing only [CodeCatalogRepository].
abstract interface class LazyCodeCatalogRepository
    implements CodeCatalogRepository {
  /// Fast startup index: brand lists and counts are available immediately,
  /// while newly imported code sets remain metadata stubs until requested.
  Future<CodeCatalog> loadIndex();

  /// Parses and returns every code set for one category/brand pair.
  Future<List<CodeSet>> loadCodeSetsForBrand(
    DeviceCategory category,
    String brand,
  );

  /// Parses one code set by its stable ID (for saved remotes and macros).
  Future<CodeSet?> loadCodeSetById(String id);
}

/// Reads the bundled catalog manifest and parses its Flipper `.ir` files into
/// transmit-ready [CodeSet]s.
///
/// Source files are copied verbatim from pinned open IR database commits; see
/// `assets/irdb/sample_catalog.json`, `docs/brand-coverage.md` and
/// `THIRD_PARTY_NOTICES.md` for provenance and licence metadata.
class AssetSampleCodeCatalogRepository implements LazyCodeCatalogRepository {
  const AssetSampleCodeCatalogRepository([this._bundle, bool? offloadParsing])
    : _offloadParsing = offloadParsing;

  static const String manifestAsset = 'assets/irdb/sample_catalog.json';

  final AssetBundle? _bundle;

  /// Optional override for tests; production offloads parsing outside debug
  /// builds so startup does not block the UI thread.
  final bool? _offloadParsing;

  bool get _shouldOffload => _offloadParsing ?? !kDebugMode;

  AssetBundle get _assets => _bundle ?? rootBundle;

  /// Decoded manifest cache. The manifest is immutable for a given asset
  /// bundle; caching it avoids re-reading and JSON-decoding the ~1 MB catalog
  /// index every time a brand or saved remote opens.
  static final Expando<_ManifestData> _manifestCache =
      Expando<_ManifestData>('irvex-catalog-manifest');

  /// Reads an asset as UTF-8 text without [AssetBundle.loadString].
  ///
  /// `loadString` hands large assets to an isolate to decode, which stalls in
  /// widget-test fake-async zones. Reading bytes and decoding here keeps the
  /// catalog load deterministic and fast for both the app and tests.
  Future<String> _loadText(String asset) async {
    final data = await _assets.load(asset);
    return utf8.decode(
      data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes),
    );
  }

  Future<_ManifestData> _readManifest() async {
    final cached = _manifestCache[this];
    if (cached != null) {
      return cached;
    }
    final rawManifest = await _loadText(manifestAsset);
    final decoded = jsonDecode(rawManifest);
    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('IR catalog manifest is not a JSON object.');
    }

    final databaseMap = _asMap(decoded['database'], 'database');
    final rawSources = decoded['sources'];
    final sources = <CodeDatabaseSource>[];
    if (rawSources is List) {
      for (final rawSource in rawSources) {
        if (rawSource is! Map) {
          continue;
        }
        final map = Map<String, dynamic>.from(rawSource);
        sources.add(
          CodeDatabaseSource(
            name: _asString(map['name'], 'sources[].name'),
            repository: _asString(map['repository'], 'sources[].repository'),
            commit: _asString(map['commit'], 'sources[].commit'),
            license: _asString(map['license'], 'sources[].license'),
            licenseNotice: _asString(
              map['licenseNotice'],
              'sources[].licenseNotice',
            ),
            licenseFile: map['licenseFile'] as String?,
            attribution: map['attribution'] as String?,
          ),
        );
      }
    }
    final database = CodeDatabaseInfo(
      name: _asString(databaseMap['name'], 'database.name'),
      repository: _asString(databaseMap['repository'], 'database.repository'),
      commit: _asString(databaseMap['commit'], 'database.commit'),
      license: _asString(databaseMap['license'], 'database.license'),
      licenseNotice: _asString(
        databaseMap['licenseNotice'],
        'database.licenseNotice',
      ),
      sources: List<CodeDatabaseSource>.unmodifiable(sources),
    );

    final popularBrands = <DeviceCategory, List<String>>{};
    final rawPopular = decoded['popularBrands'];
    if (rawPopular is Map<String, dynamic>) {
      for (final entry in rawPopular.entries) {
        final category = DeviceCategory.tryFromId(entry.key);
        final brands = entry.value;
        if (category != null && brands is List) {
          popularBrands[category] = <String>[
            for (final brand in brands)
              if (brand is String) brand,
          ];
        }
      }
    }

    final rawCodeSets = decoded['codeSets'];
    if (rawCodeSets is! List) {
      throw const FormatException('IR catalog manifest has no codeSets list.');
    }
    final entries = <Map<String, dynamic>>[
      for (final rawCodeSet in rawCodeSets) _asMap(rawCodeSet, 'codeSets[]'),
    ];
    final manifestData = _ManifestData(
      database: database,
      popularBrands: popularBrands,
      entries: entries,
    );
    _manifestCache[this] = manifestData;
    return manifestData;
  }

  @override
  Future<CodeCatalog> load() async {
    // Do not cache the assets: the catalog is loaded once per app run, and
    // cached rootBundle futures outlive widget-test fake-async zones.
    final manifest = await _readManifest();
    final codeSets = await _loadCodeSets(manifest.entries);

    return CodeCatalog(
      database: manifest.database,
      codeSets: codeSets,
      popularBrandNames: manifest.popularBrands,
    );
  }

  @override
  Future<CodeCatalog> loadIndex() async {
    final manifest = await _readManifest();
    // Legacy entries (those shipped before the open-database expansion) stay
    // eagerly parsed so existing saved remotes and tests keep working without
    // an extra async hop. Newly imported code sets are parsed on demand only.
    final legacyEntries = <Map<String, dynamic>>[
      for (final entry in manifest.entries)
        if (entry['addedBy'] == null) entry,
    ];
    final legacySets = await _loadCodeSets(legacyEntries);
    final parsedById = <String, CodeSet>{
      for (final codeSet in legacySets) codeSet.id: codeSet,
    };
    final codeSets = <CodeSet>[
      for (final entry in manifest.entries)
        parsedById[_asString(entry['id'], 'codeSet.id')] ??
            _metadataCodeSet(entry),
    ];
    return CodeCatalog(
      database: manifest.database,
      codeSets: codeSets,
      popularBrandNames: manifest.popularBrands,
    );
  }

  @override
  Future<List<CodeSet>> loadCodeSetsForBrand(
    DeviceCategory category,
    String brand,
  ) async {
    final manifest = await _readManifest();
    final entries = <Map<String, dynamic>>[
      for (final entry in manifest.entries)
        if (entry['categoryId'] == category.id && entry['brand'] == brand)
          entry,
    ];
    if (entries.isEmpty) {
      return const <CodeSet>[];
    }
    return _loadCodeSets(entries);
  }

  @override
  Future<CodeSet?> loadCodeSetById(String id) async {
    final manifest = await _readManifest();
    for (final entry in manifest.entries) {
      if (entry['id'] == id) {
        return _loadCodeSet(entry);
      }
    }
    return null;
  }

  Future<List<CodeSet>> _loadCodeSets(
    List<Map<String, dynamic>> entries,
  ) async {
    if (entries.isEmpty) {
      return const <CodeSet>[];
    }
    if (!_shouldOffload) {
      return Future.wait<CodeSet>([
        for (final entry in entries) _loadCodeSet(entry),
      ]);
    }

    // Load all bundled source files asynchronously on the UI isolate, then do
    // the CPU-heavy UTF-8/Flipper parsing once in a background isolate.
    final assetPaths = <String>{
      for (final entry in entries)
        if (entry['acProfile'] == null) _assetForEntry(entry),
    };
    final sources = <String, String>{};
    await Future.wait<void>([
      for (final asset in assetPaths)
        _loadText(asset).then((source) => sources[asset] = source),
    ]);
    final payload = <Map<String, Object?>>[
      for (final entry in entries)
        <String, Object?>{
          'entry': entry,
          'source': entry['acProfile'] == null
              ? sources[_assetForEntry(entry)]
              : null,
        },
    ];
    return Isolate.run(
      () => AssetSampleCodeCatalogRepository._parseCodeSetBatch(payload),
    );
  }

  static String _assetForEntry(Map<String, dynamic> entry) {
    final id = _asString(entry['id'], 'codeSet.id');
    return _asString(entry['asset'], '$id.asset');
  }

  static List<CodeSet> _parseCodeSetBatch(List<Map<String, Object?>> payload) {
    return <CodeSet>[
      for (final item in payload)
        _parseCodeSet(
          Map<String, dynamic>.from(item['entry']! as Map),
          item['source'] as String?,
        ),
    ];
  }

  Future<CodeSet> _loadCodeSet(Map<String, dynamic> entry) async {
    if (entry['acProfile'] != null) {
      return _parseCodeSet(entry, null);
    }
    final asset = _assetForEntry(entry);
    final source = await _loadText(asset);
    return _parseCodeSet(entry, source);
  }

  static CodeSet _metadataCodeSet(Map<String, dynamic> entry) {
    final id = _asString(entry['id'], 'codeSet.id');
    final categoryId = _asString(entry['categoryId'], '$id.categoryId');
    final category = DeviceCategory.tryFromId(categoryId);
    if (category == null) {
      throw FormatException(
        'Code set "$id" has unknown category "$categoryId".',
      );
    }
    return CodeSet(
      id: id,
      category: category,
      brand: _asString(entry['brand'], '$id.brand'),
      model: _asString(entry['model'], '$id.model'),
      sourcePath: _asString(entry['sourcePath'], '$id.sourcePath'),
      sourceUrl: _asString(entry['sourceUrl'], '$id.sourceUrl'),
      actions: const <String, IrSignal>{},
      layoutVariant: entry['layoutVariant'] as String?,
      verificationStatus: CodeVerificationStatus.fromId(
        entry['verificationStatus'] as String?,
      ),
      source: entry['source'] as String?,
      isMetadataOnly: true,
    );
  }

  static CodeSet _parseCodeSet(Map<String, dynamic> entry, String? source) {
    final id = _asString(entry['id'], 'codeSet.id');
    final categoryId = _asString(entry['categoryId'], '$id.categoryId');
    final category = DeviceCategory.tryFromId(categoryId);
    if (category == null) {
      throw FormatException(
        'Code set "$id" has unknown category "$categoryId".',
      );
    }
    final brand = _asString(entry['brand'], '$id.brand');
    final model = _asString(entry['model'], '$id.model');
    final sourcePath = _asString(entry['sourcePath'], '$id.sourcePath');
    final sourceUrl = _asString(entry['sourceUrl'], '$id.sourceUrl');
    final verificationStatus = CodeVerificationStatus.fromId(
      entry['verificationStatus'] as String?,
    );
    final sourceName = entry['source'] as String?;
    final rawActions = _asMap(entry['actions'], '$id.actions');
    final rawProfile = entry['acProfile'];
    final layoutVariant = entry['layoutVariant'] as String?;

    if (rawProfile != null) {
      final profileId = rawProfile is String ? rawProfile : '$rawProfile';
      final profile = AcProfile.tryFromId(profileId);
      if (profile == null) {
        throw FormatException(
          'Code set "$id" has unknown AC profile "$profileId".',
        );
      }
      return CodeSet(
        id: id,
        category: category,
        brand: brand,
        model: model,
        sourcePath: sourcePath,
        sourceUrl: sourceUrl,
        actions: const <String, IrSignal>{},
        layoutVariant: layoutVariant,
        acProfile: profile,
        verificationStatus: verificationStatus,
        source: sourceName,
      );
    }

    final asset = _asString(entry['asset'], '$id.asset');
    if (source == null) {
      throw FormatException('Missing source text for "$asset".');
    }
    final FlipperIrFile parsed;
    try {
      parsed = FlipperIrImporter.parse(source);
    } on Exception catch (error) {
      throw FormatException('Could not import "$asset": $error');
    }
    final buttonsByName = <String, FlipperIrButton>{
      for (final button in parsed.buttons) button.name: button,
    };

    final actions = <String, IrSignal>{};
    for (final action in rawActions.entries) {
      final sourceButtonName = _asString(
        action.value,
        '$id.actions.${action.key}',
      );
      final button = buttonsByName[sourceButtonName];
      if (button == null) {
        throw FormatException(
          'Code set "$id" maps "${action.key}" to missing button '
          '"$sourceButtonName" in $asset.',
        );
      }
      actions[action.key] = button.signal;
    }

    return CodeSet(
      id: id,
      category: category,
      brand: brand,
      model: model,
      sourcePath: sourcePath,
      sourceUrl: sourceUrl,
      actions: actions,
      layoutVariant: layoutVariant,
      verificationStatus: verificationStatus,
      source: sourceName,
    );
  }

  static Map<String, dynamic> _asMap(Object? value, String field) {
    if (value is Map<String, dynamic>) {
      return value;
    }
    if (value is Map) {
      return Map<String, dynamic>.from(value);
    }
    throw FormatException('IR catalog field "$field" must be an object.');
  }

  static String _asString(Object? value, String field) {
    if (value is String && value.isNotEmpty) {
      return value;
    }
    throw FormatException('IR catalog field "$field" must be a string.');
  }
}

class _ManifestData {
  const _ManifestData({
    required this.database,
    required this.popularBrands,
    required this.entries,
  });

  final CodeDatabaseInfo database;
  final Map<DeviceCategory, List<String>> popularBrands;
  final List<Map<String, dynamic>> entries;
}
