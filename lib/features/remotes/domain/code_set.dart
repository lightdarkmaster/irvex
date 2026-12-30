import '../../../core/ir/ac/ac_profile.dart';
import '../../../core/ir/ir_signal.dart';
import 'device_category.dart';

/// One tested code set from the local IR database: a brand/model remote with a
/// map of logical action IDs to transmit-ready IR signals.
///
/// Air-conditioner entries carry an [acProfile] instead of fixed actions because
/// their commands are generated from the full AC state.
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

  bool get isAc => acProfile != null;

  String get displayName => '$brand $model';

  bool hasAction(String actionId) => actions.containsKey(actionId);

  IrSignal? signalFor(String actionId) => actions[actionId];
}
