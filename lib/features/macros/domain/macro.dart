import 'package:flutter/foundation.dart';

/// One delayed action inside a macro.
@immutable
class MacroStep {
  const MacroStep({
    required this.remoteId,
    required this.actionId,
    required this.label,
    required this.delayMs,
  });

  final String remoteId;
  final String actionId;

  /// Display label captured when the step was added.
  final String label;

  /// Wait before sending this step, in milliseconds.
  final int delayMs;

  MacroStep copyWith({String? label, int? delayMs, String? actionId}) {
    return MacroStep(
      remoteId: remoteId,
      actionId: actionId ?? this.actionId,
      label: label ?? this.label,
      delayMs: delayMs ?? this.delayMs,
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
    'remoteId': remoteId,
    'actionId': actionId,
    'label': label,
    'delayMs': delayMs,
  };

  factory MacroStep.fromJson(Map<String, dynamic> json) {
    final remoteId = json['remoteId'];
    final actionId = json['actionId'];
    final label = json['label'];
    final delayMs = json['delayMs'];
    if (remoteId is! String ||
        actionId is! String ||
        label is! String ||
        delayMs is! int ||
        delayMs < 0) {
      throw const FormatException('Invalid macro step.');
    }
    return MacroStep(
      remoteId: remoteId,
      actionId: actionId,
      label: label,
      delayMs: delayMs,
    );
  }
}

/// A named sequence of saved-remote actions with per-step delays.
@immutable
class Macro {
  const Macro({required this.id, required this.name, required this.steps});

  final String id;
  final String name;
  final List<MacroStep> steps;

  Macro copyWith({String? name, List<MacroStep>? steps}) {
    return Macro(id: id, name: name ?? this.name, steps: steps ?? this.steps);
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
    'id': id,
    'name': name,
    'steps': steps.map((step) => step.toJson()).toList(),
  };

  factory Macro.fromJson(Map<String, dynamic> json) {
    final id = json['id'];
    final name = json['name'];
    final rawSteps = json['steps'];
    if (id is! String ||
        id.isEmpty ||
        name is! String ||
        name.isEmpty ||
        rawSteps is! List) {
      throw const FormatException('Invalid macro.');
    }
    return Macro(
      id: id,
      name: name,
      steps: <MacroStep>[
        for (final step in rawSteps)
          if (step is Map) MacroStep.fromJson(Map<String, dynamic>.from(step)),
      ],
    );
  }
}
