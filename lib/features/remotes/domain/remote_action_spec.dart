import 'package:material_ui/material_ui.dart';

/// Data describing one logical remote action, independent of its IR code.
///
/// A layout references actions by [id]; availability is resolved from the
/// selected code set's action map so controls without a verified code can be
/// hidden or disabled.
@immutable
class RemoteActionSpec {
  const RemoteActionSpec({
    required this.id,
    required this.label,
    required this.semanticLabel,
    this.icon,
    this.repeatable = false,
  });

  final String id;

  /// Short visible label, also used for digit buttons.
  final String label;

  /// Full screen-reader label, for example "Volume up".
  final String semanticLabel;

  /// Null for text-only buttons such as digits.
  final IconData? icon;

  /// Whether holding the button repeats the action (volume, channel, D-pad).
  final bool repeatable;
}
