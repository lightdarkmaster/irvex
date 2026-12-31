import 'dart:convert';

import '../macros/domain/macro.dart';
import '../remotes/domain/custom_remote.dart';
import '../remotes/domain/device_category.dart';
import '../remotes/domain/saved_remote.dart';

/// Everything included in a JSON backup.
class BackupData {
  const BackupData({required this.remotes, required this.macros});

  final List<SavedRemote> remotes;
  final List<Macro> macros;
}

/// Offline JSON export/import for saved remotes (including custom buttons) and
/// macros. Import is a merge by ID: matching IDs are replaced, other existing
/// items are kept.
abstract final class BackupService {
  static const int formatVersion = 1;

  /// Input caps that protect the UI and database from oversized or hostile
  /// clipboard payloads.
  static const int maxBackupCharacters = 4 * 1024 * 1024;
  static const int maxItems = 1000;
  static const int maxStringLength = 240;

  static String exportJson({
    required List<SavedRemote> remotes,
    required List<Macro> macros,
  }) {
    final payload = <String, dynamic>{
      'app': 'IRVEX',
      'version': formatVersion,
      'exportedAt': DateTime.now().toUtc().toIso8601String(),
      'remotes': remotes.map(_remoteToJson).toList(),
      'macros': macros.map((macro) => macro.toJson()).toList(),
    };
    return const JsonEncoder.withIndent('  ').convert(payload);
  }

  static BackupData parseJson(String source) {
    if (source.trim().isEmpty) {
      throw const FormatException('Backup JSON is empty.');
    }
    if (source.length > maxBackupCharacters) {
      throw const FormatException('Backup JSON is too large to import.');
    }
    final Object? decoded;
    try {
      decoded = jsonDecode(source);
    } on FormatException catch (error) {
      throw FormatException('Backup is not valid JSON: ${error.message}');
    }
    if (decoded is! Map) {
      throw const FormatException('Backup must be a JSON object.');
    }
    final map = Map<String, dynamic>.from(decoded);
    final version = map['version'];
    if (version is! int) {
      throw const FormatException('Backup is missing a numeric version.');
    }
    if (version != formatVersion) {
      throw FormatException(
        'Unsupported backup version $version. This app reads version $formatVersion.',
      );
    }
    final rawRemotes = map['remotes'];
    final rawMacros = map['macros'];
    if (rawRemotes is! List) {
      throw const FormatException('Backup has no "remotes" list.');
    }
    if (rawMacros is! List) {
      throw const FormatException('Backup has no "macros" list.');
    }
    if (rawRemotes.length > maxItems) {
      throw FormatException('Backup contains more than $maxItems remotes.');
    }
    if (rawMacros.length > maxItems) {
      throw FormatException('Backup contains more than $maxItems macros.');
    }
    final remotes = <SavedRemote>[];
    for (var index = 0; index < rawRemotes.length; index++) {
      try {
        remotes.add(_remoteFromJson(rawRemotes[index]));
      } on Object catch (error) {
        throw FormatException('Remote ${index + 1} is invalid: $error');
      }
    }
    final macros = <Macro>[];
    for (var index = 0; index < rawMacros.length; index++) {
      try {
        final entry = rawMacros[index];
        if (entry is! Map) {
          throw const FormatException('not an object');
        }
        macros.add(Macro.fromJson(Map<String, dynamic>.from(entry)));
      } on Object catch (error) {
        throw FormatException('Macro ${index + 1} is invalid: $error');
      }
    }
    return BackupData(remotes: remotes, macros: macros);
  }

  static Map<String, dynamic> _remoteToJson(SavedRemote remote) {
    return <String, dynamic>{
      'id': remote.id,
      'name': remote.name,
      'categoryId': remote.category.id,
      'brand': remote.brand,
      'model': remote.model,
      'codeSetId': remote.codeSetId,
      'room': remote.room,
      'isFavorite': remote.isFavorite,
      'customButtons': remote.customButtons
          .map((button) => button.toJson())
          .toList(),
    };
  }

  static bool _validText(String value, {bool allowEmpty = false}) {
    if (!allowEmpty && value.isEmpty) {
      return false;
    }
    return value.length <= maxStringLength;
  }

  static SavedRemote _remoteFromJson(Object? value) {
    if (value is! Map) {
      throw const FormatException('not an object');
    }
    final json = Map<String, dynamic>.from(value);
    final id = json['id'];
    final name = json['name'];
    final categoryId = json['categoryId'];
    final brand = json['brand'];
    final model = json['model'];
    final codeSetId = json['codeSetId'];
    final room = json['room'];
    final isFavorite = json['isFavorite'];
    if (id is! String ||
        !_validText(id) ||
        name is! String ||
        !_validText(name) ||
        categoryId is! String ||
        !_validText(categoryId) ||
        brand is! String ||
        !_validText(brand, allowEmpty: true) ||
        model is! String ||
        !_validText(model, allowEmpty: true) ||
        codeSetId is! String ||
        !_validText(codeSetId) ||
        room is! String ||
        !_validText(room)) {
      throw const FormatException('missing required remote fields');
    }
    final category = DeviceCategory.tryFromId(categoryId);
    if (category == null) {
      throw FormatException('unknown category "$categoryId"');
    }
    final rawButtons = json['customButtons'];
    final buttons = <CustomRemoteButton>[];
    if (rawButtons is List) {
      if (rawButtons.length > maxCustomButtonsPerRemote) {
        throw FormatException(
          'customButtons exceeds $maxCustomButtonsPerRemote buttons',
        );
      }
      for (final rawButton in rawButtons) {
        if (rawButton is! Map) {
          throw const FormatException('custom button is not an object');
        }
        buttons.add(
          CustomRemoteButton.fromJson(Map<String, dynamic>.from(rawButton)),
        );
      }
    } else if (rawButtons != null) {
      throw const FormatException('customButtons must be a list');
    }
    return SavedRemote(
      id: id,
      name: name,
      category: category,
      brand: brand,
      model: model,
      codeSetId: codeSetId,
      room: room,
      isFavorite: isFavorite is bool && isFavorite,
      customButtons: List<CustomRemoteButton>.unmodifiable(buttons),
    );
  }
}
