import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../remotes/application/code_catalog_providers.dart';
import '../../remotes/application/ir_transmitter.dart';
import '../../remotes/application/saved_remotes_controller.dart';
import '../../remotes/domain/code_catalog.dart';
import '../../remotes/domain/saved_remote.dart';
import '../../remotes/presentation/shared/ir_hardware_banner.dart';
import '../../remotes/presentation/shared/status_views.dart';
import '../application/macro_runner.dart';
import '../data/macro_repository.dart';
import '../domain/macro.dart';
import 'macro_editor_screen.dart';

/// Lists saved macros, runs them step by step and opens the editor.
class MacrosScreen extends ConsumerStatefulWidget {
  const MacrosScreen({super.key});

  @override
  ConsumerState<MacrosScreen> createState() => _MacrosScreenState();
}

class _MacrosScreenState extends ConsumerState<MacrosScreen> {
  String? _runningMacroId;
  int? _runningStepIndex;
  bool _cancelRequested = false;
  String? _runError;

  @override
  void dispose() {
    // Leaving the screen stops any in-flight macro at the next step boundary.
    _cancelRequested = true;
    super.dispose();
  }

  Future<void> _runMacro(
    Macro macro,
    List<SavedRemote> remotes,
    CodeCatalog catalog,
  ) async {
    if (_runningMacroId != null) {
      return;
    }
    final canSend = ref.read(irHasEmitterProvider);
    if (!canSend) {
      setState(() {
        _runError = 'No IR emitter is available on this phone, so the macro cannot be sent.';
      });
      return;
    }
    setState(() {
      _runningMacroId = macro.id;
      _runningStepIndex = null;
      _cancelRequested = false;
      _runError = null;
    });
    final runner = MacroRunner(
      transmitter: ref.read(irTransmitterProvider),
      isCancelled: () => _cancelRequested,
    );
    String? snackMessage;
    try {
      await runner.run(
        macro,
        remotes: remotes,
        catalog: catalog,
        onStep: (index, _) {
          if (mounted) {
            setState(() => _runningStepIndex = index);
          }
        },
      );
      snackMessage = 'Macro “${macro.name}” finished.';
    } on MacroCancelledException {
      snackMessage = 'Macro stopped.';
    } on MacroRunException catch (error) {
      if (mounted) {
        setState(() => _runError = error.message);
      }
    } on Object {
      if (mounted) {
        setState(() {
          _runError = 'The macro could not be started. Please try again.';
        });
      }
    } finally {
      if (mounted) {
        setState(() {
          _runningMacroId = null;
          _runningStepIndex = null;
          _cancelRequested = false;
        });
      }
    }
    if (snackMessage != null && mounted) {
      // Replace any earlier SnackBar (for example "Saved macro") so the run
      // result is shown immediately instead of waiting in a queue.
      final messenger = ScaffoldMessenger.of(context);
      messenger.hideCurrentSnackBar();
      messenger.showSnackBar(SnackBar(content: Text(snackMessage)));
    }
  }

  Future<void> _openEditor({Macro? macro}) async {
    if (_runningMacroId != null) {
      return;
    }
    final saved = await Navigator.of(context).push<Macro>(
      MaterialPageRoute<Macro>(builder: (_) => MacroEditorScreen(macro: macro)),
    );
    if (saved == null || !mounted) {
      return;
    }
    try {
      await ref.read(macrosProvider.notifier).saveMacro(saved);
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Saved macro “${saved.name}”.')));
      }
    } on Object {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Couldn’t save the macro. Please try again.'),
          ),
        );
      }
    }
  }

  Future<void> _deleteMacro(Macro macro) async {
    if (_runningMacroId != null) {
      return;
    }
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Delete macro?'),
        content: Text(
          '“${macro.name}” and its ${macro.steps.length} ${macro.steps.length == 1 ? 'step' : 'steps'} will be removed. Saved remotes are not affected.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            key: const Key('confirm-delete-macro'),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) {
      return;
    }
    try {
      await ref.read(macrosProvider.notifier).deleteMacro(macro.id);
    } on Object {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Couldn’t delete the macro. Please try again.'),
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final macrosAsync = ref.watch(macrosProvider);
    final remotesAsync = ref.watch(savedRemotesProvider);
    final catalogAsync = ref.watch(codeCatalogProvider);
    final hasEmitter = ref.watch(irHasEmitterProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Macros'),
        actions: [
          IconButton(
            key: const Key('add-macro'),
            tooltip: 'New macro',
            onPressed: _runningMacroId == null ? () => _openEditor() : null,
            icon: const Icon(Icons.add_rounded),
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: SafeArea(
        top: false,
        child: Builder(
          builder: (context) {
            if (macrosAsync.isLoading ||
                remotesAsync.isLoading ||
                catalogAsync.isLoading) {
              return const FriendlyLoadingView(message: 'Loading macros…');
            }
            if (macrosAsync.hasError ||
                remotesAsync.hasError ||
                catalogAsync.hasError) {
              return FriendlyErrorView(
                title: 'Couldn’t load macros',
                message: 'Your saved macros or remotes could not be read from local storage.',
                onRetry: () {
                  ref.invalidate(macrosProvider);
                  ref.invalidate(savedRemotesProvider);
                  ref.invalidate(codeCatalogProvider);
                },
              );
            }
            final macros = macrosAsync.requireValue;
            final remotes = remotesAsync.requireValue;
            final catalog = catalogAsync.requireValue;

            return ListView(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
              children: [
                Text(
                  'One tap, several buttons',
                  style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.3,
                  ),
                ),
                const SizedBox(height: 5),
                Text(
                  'Macros send saved remote buttons in order with a delay before each step. Fixed-button remotes and custom buttons can be used; air conditioners are excluded because they always send full state.',
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                    height: 1.4,
                  ),
                ),
                const SizedBox(height: 14),
                if (!hasEmitter) ...const [
                  IrHardwareBanner(),
                  SizedBox(height: 12),
                ],
                if (_runError != null) ...[
                  Container(
                    key: const Key('macro-run-error'),
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Theme.of(context).colorScheme.errorContainer,
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Text(
                      _runError!,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: Theme.of(context).colorScheme.onErrorContainer,
                        fontWeight: FontWeight.w600,
                        height: 1.35,
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                ],
                if (macros.isEmpty)
                  FriendlyEmptyView(
                    key: const Key('macros-empty'),
                    icon: Icons.auto_awesome_motion_rounded,
                    title: 'No macros yet',
                    message: 'Create a macro to turn on the TV, dim the lights or run any sequence of buttons across your saved remotes.',
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 28,
                    ),
                    action: FilledButton.icon(
                      key: const Key('add-macro-empty'),
                      onPressed: () => _openEditor(),
                      icon: const Icon(Icons.add_rounded),
                      label: const Text('Create macro'),
                    ),
                  )
                else
                  for (final macro in macros)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: _MacroCard(
                        macro: macro,
                        remotes: remotes,
                        isRunning: _runningMacroId == macro.id,
                        runningStepIndex: _runningMacroId == macro.id
                            ? _runningStepIndex
                            : null,
                        anyRunning: _runningMacroId != null,
                        onRun: () => _runMacro(macro, remotes, catalog),
                        onStop: () => setState(() => _cancelRequested = true),
                        onEdit: () => _openEditor(macro: macro),
                        onDelete: () => _deleteMacro(macro),
                      ),
                    ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _MacroCard extends StatelessWidget {
  const _MacroCard({
    required this.macro,
    required this.remotes,
    required this.isRunning,
    required this.runningStepIndex,
    required this.anyRunning,
    required this.onRun,
    required this.onStop,
    required this.onEdit,
    required this.onDelete,
  });

  final Macro macro;
  final List<SavedRemote> remotes;
  final bool isRunning;
  final int? runningStepIndex;
  final bool anyRunning;
  final VoidCallback onRun;
  final VoidCallback onStop;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Card(
      key: Key('macro-card-${macro.id}'),
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 12, 8, 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: Color.alphaBlend(
                      colors.primary.withValues(alpha: 0.18),
                      colors.surfaceContainerHigh,
                    ),
                    borderRadius: BorderRadius.circular(13),
                  ),
                  child: Icon(
                    Icons.auto_awesome_motion_rounded,
                    color: colors.primary,
                    size: 21,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        macro.name,
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      Text(
                        '${macro.steps.length} ${macro.steps.length == 1 ? 'step' : 'steps'}',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: colors.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  key: Key('edit-macro-${macro.id}'),
                  tooltip: 'Edit ${macro.name}',
                  onPressed: anyRunning ? null : onEdit,
                  icon: const Icon(Icons.edit_rounded),
                ),
                IconButton(
                  key: Key('delete-macro-${macro.id}'),
                  tooltip: 'Delete ${macro.name}',
                  onPressed: anyRunning ? null : onDelete,
                  icon: const Icon(Icons.delete_outline_rounded),
                ),
              ],
            ),
            const SizedBox(height: 8),
            for (var index = 0; index < macro.steps.length; index++)
              Padding(
                padding: const EdgeInsets.only(left: 4, right: 6, bottom: 4),
                child: Row(
                  children: [
                    SizedBox(
                      width: 24,
                      child: isRunning && runningStepIndex == index
                          ? SizedBox(
                              width: 14,
                              height: 14,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: colors.primary,
                              ),
                            )
                          : Text(
                              '${index + 1}.',
                              style: theme.textTheme.labelMedium?.copyWith(
                                color: colors.onSurfaceVariant,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                    ),
                    Expanded(
                      child: Text(
                        macro.steps[index].label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodySmall?.copyWith(
                          fontWeight: isRunning && runningStepIndex == index
                              ? FontWeight.w800
                              : FontWeight.w500,
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      '${macro.steps[index].delayMs} ms',
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: colors.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: FilledButton.icon(
                    key: Key('run-macro-${macro.id}'),
                    onPressed: isRunning || anyRunning ? null : onRun,
                    icon: Icon(
                      isRunning
                          ? Icons.hourglass_top_rounded
                          : Icons.play_arrow_rounded,
                    ),
                    label: Text(isRunning ? 'Running…' : 'Run macro'),
                  ),
                ),
                if (isRunning) ...[
                  const SizedBox(width: 8),
                  OutlinedButton(
                    key: const Key('stop-macro'),
                    onPressed: onStop,
                    child: const Text('Stop'),
                  ),
                ],
                const SizedBox(width: 8),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
