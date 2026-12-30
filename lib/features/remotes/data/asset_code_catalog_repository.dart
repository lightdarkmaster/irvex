import 'dart:convert';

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

/// Reads the bundled sample catalog manifest and parses its Flipper `.ir`
/// files into transmit-ready [CodeSet]s.
///
/// The asset files are copied verbatim from a pinned Flipper-IRDB commit; see
/// `assets/irdb/sample_catalog.json` for provenance and licence metadata.
class AssetSampleCodeCatalogRepository implements CodeCatalogRepository {
  const AssetSampleCodeCatalogRepository([this._bundle]);

  static const String manifestAsset = 'assets/irdb/sample_catalog.json';

  final AssetBundle? _bundle;

  AssetBundle get _assets => _bundle ?? rootBundle;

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

  @override
  Future<CodeCatalog> load() async {
    // Do not cache the assets: the catalog is loaded once per app run, and
    // cached rootBundle futures outlive widget-test fake-async zones.
    final rawManifest = await _loadText(manifestAsset);
    final decoded = jsonDecode(rawManifest);
    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('IR catalog manifest is not a JSON object.');
    }

    final databaseMap = _asMap(decoded['database'], 'database');
    final database = CodeDatabaseInfo(
      name: _asString(databaseMap['name'], 'database.name'),
      repository: _asString(databaseMap['repository'], 'database.repository'),
      commit: _asString(databaseMap['commit'], 'database.commit'),
      license: _asString(databaseMap['license'], 'database.license'),
      licenseNotice: _asString(
        databaseMap['licenseNotice'],
        'database.licenseNotice',
      ),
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
    final codeSets = await Future.wait<CodeSet>([
      for (final rawCodeSet in rawCodeSets)
        _loadCodeSet(_asMap(rawCodeSet, 'codeSets[]')),
    ]);

    return CodeCatalog(
      database: database,
      codeSets: codeSets,
      popularBrandNames: popularBrands,
    );
  }

  Future<CodeSet> _loadCodeSet(Map<String, dynamic> entry) async {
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
      );
    }

    final asset = _asString(entry['asset'], '$id.asset');

    final source = await _loadText(asset);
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
