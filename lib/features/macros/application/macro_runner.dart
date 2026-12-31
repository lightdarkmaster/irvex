import '../../../core/ir/ir_signal.dart';
import '../../remotes/application/ir_transmitter.dart';
import '../../remotes/domain/code_catalog.dart';
import '../../remotes/domain/device_category.dart';
import '../../remotes/domain/remote_template.dart';
import '../../remotes/domain/saved_remote.dart';
import '../domain/macro.dart';

/// A user-presentable failure while running or building a macro.
class MacroRunException implements Exception {
  const MacroRunException(this.message);

  final String message;

  @override
  String toString() => 'MacroRunException: $message';
}

/// Thrown when a running macro is stopped by the user.
class MacroCancelledException implements Exception {
  const MacroCancelledException();
}

/// One selectable action for a saved remote in the macro editor.
class MacroActionOption {
  const MacroActionOption({
    required this.remoteId,
    required this.actionId,
    required this.label,
    required this.remoteName,
  });

  final String remoteId;
  final String actionId;
  final String label;
  final String remoteName;
}

/// Returns the macro-capable actions of [remote].
///
/// Fixed-action remotes expose the actions that exist in their code set;
/// custom remotes expose their user-supplied buttons. Air conditioners are
/// excluded because their commands always send full state.
List<MacroActionOption> macroActionsForRemote(
  SavedRemote remote,
  CodeCatalog? catalog,
) {
  if (remote.isCustom) {
    return <MacroActionOption>[
      for (final button in remote.customButtons)
        MacroActionOption(
          remoteId: remote.id,
          actionId: button.id,
          label: button.label,
          remoteName: remote.name,
        ),
    ];
  }
  if (remote.category == DeviceCategory.airConditioner) {
    return const <MacroActionOption>[];
  }
  final codeSet = catalog?.codeSetById(remote.codeSetId);
  if (codeSet == null) {
    return const <MacroActionOption>[];
  }
  final RemoteTemplate template;
  try {
    template = RemoteTemplateRegistry.forCategory(remote.category);
  } on ArgumentError {
    return const <MacroActionOption>[];
  }
  return <MacroActionOption>[
    for (final entry in template.actions.entries)
      if (template.isAvailable(codeSet, entry.key))
        MacroActionOption(
          remoteId: remote.id,
          actionId: entry.key,
          label: entry.value.label,
          remoteName: remote.name,
        ),
  ];
}

/// All macro-capable actions across the saved remotes, in saved order.
List<MacroActionOption> allMacroActions(
  List<SavedRemote> remotes,
  CodeCatalog? catalog,
) {
  return <MacroActionOption>[
    for (final remote in remotes) ...macroActionsForRemote(remote, catalog),
  ];
}

/// Resolves the real IR signal for one macro step. Never invents a code.
IrSignal resolveMacroStepSignal({
  required MacroStep step,
  required List<SavedRemote> remotes,
  required CodeCatalog catalog,
}) {
  SavedRemote? remote;
  for (final candidate in remotes) {
    if (candidate.id == step.remoteId) {
      remote = candidate;
      break;
    }
  }
  if (remote == null) {
    throw MacroRunException(
      '“${step.label}” uses a remote that has been deleted. Edit the macro to fix it.',
    );
  }
  if (remote.isCustom) {
    for (final button in remote.customButtons) {
      if (button.id == step.actionId) {
        return button.signal;
      }
    }
    throw MacroRunException(
      'The custom button for “${step.label}” no longer exists on “${remote.name}”.',
    );
  }
  if (remote.category == DeviceCategory.airConditioner) {
    throw MacroRunException(
      'Air-conditioner steps are not supported in macros yet because they send full-state commands.',
    );
  }
  final codeSet = catalog.codeSetById(remote.codeSetId);
  if (codeSet == null) {
    throw MacroRunException(
      'The code set for “${remote.name}” is not in the local database any more.',
    );
  }
  final signal = codeSet.signalFor(step.actionId);
  if (signal == null) {
    throw MacroRunException(
      '“${step.label}” is not available in the code set for “${remote.name}”.',
    );
  }
  return signal;
}

/// Runs a macro's steps in order, waiting each step's delay, then sending its
/// IR signal through [transmitter].
class MacroRunner {
  MacroRunner({
    required this.transmitter,
    Future<void> Function(Duration duration)? delay,
    bool Function()? isCancelled,
  }) : _delayOverride = delay,
       _isCancelled = isCancelled ?? _neverCancelled;

  final IrTransmitter transmitter;
  final Future<void> Function(Duration duration)? _delayOverride;
  final bool Function() _isCancelled;

  static bool _neverCancelled() => false;

  /// Waits [duration], checking for cancellation every 25 ms so the Stop
  /// button responds promptly even during a long inter-step delay.
  Future<void> _wait(Duration duration) async {
    final override = _delayOverride;
    if (override != null) {
      await override(duration);
      return;
    }
    final stopwatch = Stopwatch()..start();
    const slice = Duration(milliseconds: 25);
    while (true) {
      if (_isCancelled()) {
        throw const MacroCancelledException();
      }
      final remaining = duration - stopwatch.elapsed;
      if (remaining <= Duration.zero) {
        return;
      }
      await Future<void>.delayed(remaining < slice ? remaining : slice);
    }
  }

  /// Runs [macro]. Every step is resolved before the first signal is sent so a
  /// stale or unsupported step fails without sending a partial macro.
  Future<void> run(
    Macro macro, {
    required List<SavedRemote> remotes,
    required CodeCatalog catalog,
    void Function(int index, MacroStep step)? onStep,
  }) async {
    if (macro.steps.isEmpty) {
      throw const MacroRunException('This macro has no steps yet.');
    }
    final signals = <IrSignal>[
      for (final step in macro.steps)
        resolveMacroStepSignal(step: step, remotes: remotes, catalog: catalog),
    ];
    for (var index = 0; index < macro.steps.length; index++) {
      final step = macro.steps[index];
      if (_isCancelled()) {
        throw const MacroCancelledException();
      }
      if (step.delayMs > 0) {
        await _wait(Duration(milliseconds: step.delayMs));
      }
      if (_isCancelled()) {
        throw const MacroCancelledException();
      }
      onStep?.call(index, step);
      try {
        await transmitter.send(signals[index]);
      } on IrSendException catch (error) {
        throw MacroRunException(
          'Step ${index + 1} (${step.label}) failed: ${error.message}',
        );
      }
    }
  }
}
