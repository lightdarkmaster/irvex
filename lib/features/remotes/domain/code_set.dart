import '../../../core/ir/ac/ac_profile.dart';
import '../../../core/ir/ir_signal.dart';
import 'device_category.dart';

/// Whether a code set has been confirmed on a real device yet.
enum CodeVerificationStatus {
  untested('untested', 'Untested · confirm on your device'),
  confirmed('confirmed', 'Confirmed on a device');

  const CodeVerificationStatus(this.id, this.label);

  final String id;
  final String label;

  static CodeVerificationStatus fromId(String? id) {
    for (final status in values) {
      if (status.id == id) {
        return status;
      }
    }
    return CodeVerificationStatus.untested;
  }
}

/// One code set from the local IR database: a brand/model remote with a map of
/// logical action IDs to transmit-ready IR signals.
///
/// Air-conditioner entries may carry an [acProfile] instead of fixed actions
/// because their commands are generated from the full AC state. Imported raw
/// AC remotes with a fixed set of buttons leave [acProfile] null.
class CodeSet {
  CodeSet({
    required this.id,
    required this.category,
    required this.brand,
    required this.model,
    required this.sourcePath,
    required this.sourceUrl,
    required Map<String, IrSignal> actions,
    this.layoutVariant,
    this.acProfile,
    this.verificationStatus = CodeVerificationStatus.untested,
    this.source,
    this.isMetadataOnly = false,
  }) : actions = Map<String, IrSignal>.unmodifiable(actions);

  final String id;
  final DeviceCategory category;
  final String brand;
  final String model;

  /// Path or protocol reference in the source database.
  final String sourcePath;
  final String sourceUrl;

  /// Only actions with a verified, importable code are present.
  final Map<String, IrSignal> actions;

  /// Optional layout variant from the database (for example `24_key` or
  /// `44_key` for LED controllers).
  final String? layoutVariant;

  /// Non-null for stateful air-conditioner code sets.
  final AcProfile? acProfile;

  /// Imported source code sets start as [CodeVerificationStatus.untested]
  /// until confirmed on a real device.
  final CodeVerificationStatus verificationStatus;

  /// Human-readable source database name, when known.
  final String? source;

  /// True for catalog-index placeholder entries whose source file has not been
  /// parsed yet (on-demand loading).
  final bool isMetadataOnly;

  bool get isAc => acProfile != null;
  bool get isUntested => verificationStatus == CodeVerificationStatus.untested;
  bool get isVerified => verificationStatus == CodeVerificationStatus.confirmed;

  String get displayName => '$brand $model';

  bool hasAction(String actionId) => actions.containsKey(actionId);

  IrSignal? signalFor(String actionId) => actions[actionId];
}
