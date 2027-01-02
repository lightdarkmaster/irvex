import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/theme/design_tokens.dart';
import '../../../app/widgets/icon_container.dart';
import '../../remotes/application/code_catalog_providers.dart';
import '../../remotes/application/ir_transmitter.dart';
import '../../remotes/application/saved_remotes_controller.dart';
import '../../remotes/domain/code_catalog.dart';
import '../../remotes/domain/device_category.dart';
import '../../remotes/domain/saved_remote.dart';
import '../../remotes/presentation/shared/glass.dart';
import '../../remotes/presentation/shared/ir_hardware_banner.dart';
import '../../remotes/presentation/shared/status_views.dart';
import '../application/macro_runner.dart';
import '../data/macro_repository.dart';
import '../domain/macro.dart';

String _remoteCodeSetIdsKey(List<SavedRemote> remotes) {
  final ids = <String>{
    for (final remote in remotes)
      if (!remote.isCustom &&
          remote.category != DeviceCategory.airConditioner &&
          remote.codeSetId != 'custom')
        remote.codeSetId,
  }.toList()..sort();
  return ids.join('|');
}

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

  Future<void> _runMacro(
    Macro macro,
    List<SavedRemote> remotes,
    CodeCatalog catalog,
  ) async {
    if (_runningMacroId != null) {
      return;
    }
    final canSend = ref.read(irCapabilitiesProvider).value?.hasEmitter ?? false;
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
    } catch (error) {
      if (mounted) {
        setState(() => _runError = 'The macro could not run: $error');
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
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Couldn’t save the macro: $error')),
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
        scrollable: true,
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
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Couldn’t delete the macro: $error')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final macrosAsync = ref.watch(macrosProvider);
    final remotesAsync = ref.watch(savedRemotesProvider);
    final baseCatalogAsync = ref.watch(codeCatalogProvider);
    final idsKey = _remoteCodeSetIdsKey(
      remotesAsync.value ?? const <SavedRemote>[],
    );
    final catalogAsync = idsKey.isEmpty
        ? baseCatalogAsync
        : ref.watch(catalogForRemotesProvider(idsKey));
    final hasEmitter =
        ref.watch(irCapabilitiesProvider).value?.hasEmitter ?? false;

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
          const SizedBox(width: AppSpacing.s8),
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
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.s16,
                AppSpacing.s8,
                AppSpacing.s16,
                AppSpacing.s32,
              ),
              children: [
                Text(
                  'One tap, several buttons',
                  style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.3,
                  ),
                ),
                const SizedBox(height: AppSpacing.s8),
                Text(
                  'Macros send saved remote buttons in order with a delay before each step. Fixed-button remotes and custom buttons can be used; air conditioners are excluded because they always send full state.',
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                    height: 1.4,
                  ),
                ),
                const SizedBox(height: AppSpacing.s16),
                if (!hasEmitter) ...const [
                  IrHardwareBanner(),
                  SizedBox(height: AppSpacing.s16),
                ],
                if (_runError != null) ...[
                  Container(
                    key: const Key('macro-run-error'),
                    padding: const EdgeInsets.all(AppSpacing.s16),
                    decoration: BoxDecoration(
                      color: Theme.of(context).colorScheme.errorContainer,
                      borderRadius: BorderRadius.circular(AppRadii.sm),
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
                  const SizedBox(height: AppSpacing.s16),
                ],
                if (macros.isEmpty)
                  FriendlyEmptyView(
                    key: const Key('macros-empty'),
                    icon: Icons.auto_awesome_motion_rounded,
                    title: 'No macros yet',
                    message: 'Create a macro to turn on the TV, dim the lights or run any sequence of buttons across your saved remotes.',
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.s8,
                      vertical: AppSpacing.s32,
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
                      padding: const EdgeInsets.only(bottom: AppSpacing.s8),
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
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadii.lg),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.s16,
          AppSpacing.s16,
          AppSpacing.s8,
          AppSpacing.s16,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                IconContainer.glyph(
                  icon: Icons.auto_awesome_motion_rounded,
                  size: AppSizes.iconContainerSm,
                  iconColor: colors.primary,
                  backgroundColor: Color.alphaBlend(
                    colors.primary.withValues(alpha: 0.18),
                    colors.surfaceContainerHigh,
                  ),
                ),
                const SizedBox(width: AppSpacing.s16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        macro.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      Text(
                        '${macro.steps.length} ${macro.steps.length == 1 ? 'step' : 'steps'}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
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
            const SizedBox(height: AppSpacing.s8),
            for (var index = 0; index < macro.steps.length; index++)
              Padding(
                padding: const EdgeInsets.only(
                  left: AppSpacing.s8,
                  right: AppSpacing.s8,
                  bottom: AppSpacing.s8,
                ),
                child: Row(
                  children: [
                    SizedBox(
                      width: AppSpacing.s24,
                      child: isRunning && runningStepIndex == index
                          ? SizedBox(
                              width: AppSpacing.s16,
                              height: AppSpacing.s16,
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
                    const SizedBox(width: AppSpacing.s8),
                    Text(
                      '${macro.steps[index].delayMs} ms',
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: colors.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
            const SizedBox(height: AppSpacing.s8),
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
                  const SizedBox(width: AppSpacing.s8),
                  OutlinedButton(
                    key: const Key('stop-macro'),
                    onPressed: onStop,
                    child: const Text('Stop'),
                  ),
                ],
                const SizedBox(width: AppSpacing.s8),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Creates or edits a macro: name, ordered steps and per-step delays.
class MacroEditorScreen extends ConsumerStatefulWidget {
  const MacroEditorScreen({super.key, this.macro});

  final Macro? macro;

  @override
  ConsumerState<MacroEditorScreen> createState() => _MacroEditorScreenState();
}

class _MacroEditorScreenState extends ConsumerState<MacroEditorScreen> {
  late final TextEditingController _name;
  late List<MacroStep> _steps;
  String? _error;

  @override
  void initState() {
    super.initState();
    _name = TextEditingController(text: widget.macro?.name ?? '');
    _steps = List<MacroStep>.of(widget.macro?.steps ?? const <MacroStep>[]);
  }

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _addStep(List<MacroActionOption> options) async {
    final step = await showGlassSheet<MacroStep>(
      context: context,
      builder: (_) => _AddMacroStepSheet(options: options),
    );
    if (step != null && mounted) {
      setState(() {
        _steps = <MacroStep>[..._steps, step];
        _error = null;
      });
    }
  }

  Future<void> _editDelay(int index) async {
    final result = await showDialog<int>(
      context: context,
      builder: (_) => _EditDelayDialog(
        label: _steps[index].label,
        initialDelayMs: _steps[index].delayMs,
      ),
    );
    if (result != null && mounted) {
      setState(() {
        _steps[index] = _steps[index].copyWith(delayMs: result);
      });
    }
  }

  void _save() {
    final name = _name.text.trim();
    if (name.isEmpty) {
      setState(() => _error = 'Give the macro a name.');
      return;
    }
    if (_steps.isEmpty) {
      setState(() => _error = 'Add at least one step.');
      return;
    }
    final macro = Macro(
      id: widget.macro?.id ?? 'macro-${DateTime.now().microsecondsSinceEpoch}',
      name: name,
      steps: List<MacroStep>.unmodifiable(_steps),
    );
    Navigator.of(context).pop(macro);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final remotesAsync = ref.watch(savedRemotesProvider);
    final baseCatalogAsync = ref.watch(codeCatalogProvider);
    final idsKey = _remoteCodeSetIdsKey(
      remotesAsync.value ?? const <SavedRemote>[],
    );
    final catalogAsync = idsKey.isEmpty
        ? baseCatalogAsync
        : ref.watch(catalogForRemotesProvider(idsKey));

    return Scaffold(
      appBar: AppBar(
        title: Text(widget.macro == null ? 'New macro' : 'Edit macro'),
        actions: [
          TextButton.icon(
            key: const Key('macro-save'),
            onPressed: _save,
            icon: const Icon(Icons.check_rounded),
            label: const Text('Save'),
          ),
          const SizedBox(width: AppSpacing.s8),
        ],
      ),
      body: Builder(
        builder: (context) {
          if (remotesAsync.isLoading || catalogAsync.isLoading) {
            return const FriendlyLoadingView(message: 'Loading your remotes…');
          }
          if (remotesAsync.hasError || catalogAsync.hasError) {
            return FriendlyErrorView(
              title: 'Couldn’t load remotes',
              message: 'Saved remotes are needed to build a macro.',
              onRetry: () {
                ref.invalidate(savedRemotesProvider);
                ref.invalidate(codeCatalogProvider);
              },
            );
          }
          final remotes = remotesAsync.requireValue;
          final catalog = catalogAsync.requireValue;
          final options = allMacroActions(remotes, catalog);
          final excludedAc = remotes
              .where(
                (remote) =>
                    remote.category == DeviceCategory.airConditioner ||
                    (!remote.isCustom &&
                        macroActionsForRemote(remote, catalog).isEmpty),
              )
              .toList();

          return ListView(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.s16,
              AppSpacing.s8,
              AppSpacing.s16,
              AppSpacing.s32,
            ),
            children: [
              TextField(
                key: const Key('macro-name'),
                controller: _name,
                textCapitalization: TextCapitalization.sentences,
                decoration: const InputDecoration(
                  labelText: 'Macro name',
                  hintText: 'Movie night',
                  prefixIcon: Icon(Icons.label_outline_rounded),
                ),
              ),
              const SizedBox(height: AppSpacing.s16),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Steps',
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  FilledButton.tonalIcon(
                    key: const Key('macro-add-step'),
                    onPressed: options.isEmpty ? null : () => _addStep(options),
                    icon: const Icon(Icons.add_rounded),
                    label: const Text('Add step'),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.s8),
              Text(
                'Each step waits its delay, then sends the button’s IR code. Reorder steps with the handle.',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: colors.onSurfaceVariant,
                  height: 1.35,
                ),
              ),
              if (options.isEmpty) ...[
                const SizedBox(height: AppSpacing.s16),
                Container(
                  key: const Key('macro-no-actions'),
                  padding: const EdgeInsets.all(AppSpacing.s16),
                  decoration: BoxDecoration(
                    color: colors.surfaceContainerLow,
                    borderRadius: BorderRadius.circular(AppRadii.md),
                    border: Border.all(
                      color: colors.outlineVariant.withValues(alpha: 0.45),
                    ),
                  ),
                  child: Text(
                    'No fixed-button remotes are available yet. Save a TV, fan, light, projector, speaker, set-top box, DVD or custom remote first. Air-conditioner remotes cannot be used as macro steps.',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: colors.onSurfaceVariant,
                      height: 1.4,
                    ),
                  ),
                ),
              ] else if (excludedAc.isNotEmpty) ...[
                const SizedBox(height: AppSpacing.s8),
                Text(
                  'Not available in macros: ${excludedAc.map((r) => r.name).join(', ')}.',
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: colors.onSurfaceVariant,
                  ),
                ),
              ],
              const SizedBox(height: AppSpacing.s16),
              if (_steps.isEmpty)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.s16,
                    vertical: AppSpacing.s24,
                  ),
                  decoration: BoxDecoration(
                    color: colors.surfaceContainerLow,
                    borderRadius: BorderRadius.circular(AppRadii.md),
                    border: Border.all(
                      color: colors.outlineVariant.withValues(alpha: 0.45),
                    ),
                  ),
                  child: Text(
                    'No steps yet. Tap Add step to pick a saved remote and one of its buttons.',
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: colors.onSurfaceVariant,
                      height: 1.4,
                    ),
                  ),
                )
              else
                ReorderableListView.builder(
                  key: const Key('macro-steps-list'),
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  buildDefaultDragHandles: true,
                  itemCount: _steps.length,
                  onReorderItem: (oldIndex, newIndex) {
                    setState(() {
                      final step = _steps.removeAt(oldIndex);
                      _steps.insert(newIndex, step);
                    });
                  },
                  itemBuilder: (context, index) {
                    final step = _steps[index];
                    return Card(
                      key: ValueKey<String>('step-$index-${step.remoteId}'),
                      margin: const EdgeInsets.only(bottom: AppSpacing.s8),
                      child: ListTile(
                        contentPadding: const EdgeInsets.only(
                          left: AppSpacing.s16,
                          right: AppSpacing.s0,
                        ),
                        title: Text(
                          '${index + 1}. ${step.label}',
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                        subtitle: Text(
                          'Delay before sending · ${step.delayMs} ms',
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                        onTap: () => _editDelay(index),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            IconButton(
                              key: Key('macro-step-edit-$index'),
                              tooltip: 'Edit delay for step ${index + 1}',
                              onPressed: () => _editDelay(index),
                              icon: const Icon(Icons.timer_outlined),
                            ),
                            IconButton(
                              key: Key('macro-step-delete-$index'),
                              tooltip: 'Remove step ${index + 1}',
                              onPressed: () =>
                                  setState(() => _steps.removeAt(index)),
                              icon: const Icon(Icons.close_rounded),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              if (_error != null) ...[
                const SizedBox(height: AppSpacing.s16),
                Container(
                  key: const Key('macro-editor-error'),
                  padding: const EdgeInsets.all(AppSpacing.s16),
                  decoration: BoxDecoration(
                    color: colors.errorContainer,
                    borderRadius: BorderRadius.circular(AppRadii.sm),
                  ),
                  child: Text(
                    _error!,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: colors.onErrorContainer,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
              const SizedBox(height: AppSpacing.s16),
              SizedBox(
                height: AppSizes.touchTarget,
                child: FilledButton.icon(
                  key: const Key('macro-save-bottom'),
                  onPressed: _save,
                  icon: const Icon(Icons.check_rounded),
                  label: const Text('Save macro'),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

/// Owns its controller until the dialog route is fully disposed.
class _EditDelayDialog extends StatefulWidget {
  const _EditDelayDialog({required this.label, required this.initialDelayMs});

  final String label;
  final int initialDelayMs;

  @override
  State<_EditDelayDialog> createState() => _EditDelayDialogState();
}

class _EditDelayDialogState extends State<_EditDelayDialog> {
  late final TextEditingController _controller;
  String? _error;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: '${widget.initialDelayMs}');
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _submit() {
    final value = int.tryParse(_controller.text.trim());
    if (value == null || value < 0) {
      setState(() => _error = 'Enter a delay of 0 ms or more.');
      return;
    }
    Navigator.of(context).pop(value);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return AlertDialog(
      scrollable: true,
      title: const Text('Step delay'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Wait before sending “${widget.label}”, in milliseconds.',
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: AppSpacing.s16),
          TextField(
            key: const Key('macro-step-delay-input'),
            controller: _controller,
            keyboardType: TextInputType.number,
            autofocus: true,
            decoration: InputDecoration(
              labelText: 'Delay (ms)',
              errorText: _error,
            ),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(
          key: const Key('macro-step-delay-save'),
          onPressed: _submit,
          child: const Text('Save delay'),
        ),
      ],
    );
  }
}

class _AddMacroStepSheet extends StatefulWidget {
  const _AddMacroStepSheet({required this.options});

  final List<MacroActionOption> options;

  @override
  State<_AddMacroStepSheet> createState() => _AddMacroStepSheetState();
}

class _AddMacroStepSheetState extends State<_AddMacroStepSheet> {
  late final List<String> _remoteIds;
  late String _selectedRemoteId;
  late String _selectedActionId;
  final TextEditingController _delay = TextEditingController(text: '500');
  String? _error;

  @override
  void initState() {
    super.initState();
    _remoteIds = <String>[];
    for (final option in widget.options) {
      if (!_remoteIds.contains(option.remoteId)) {
        _remoteIds.add(option.remoteId);
      }
    }
    _selectedRemoteId = _remoteIds.first;
    _selectedActionId = _optionsFor(_selectedRemoteId).first.actionId;
  }

  @override
  void dispose() {
    _delay.dispose();
    super.dispose();
  }

  List<MacroActionOption> _optionsFor(String remoteId) => widget.options
      .where((option) => option.remoteId == remoteId)
      .toList(growable: false);

  String _remoteName(String remoteId) => _optionsFor(remoteId).first.remoteName;

  void _submit() {
    final delayMs = int.tryParse(_delay.text.trim());
    if (delayMs == null || delayMs < 0 || delayMs > 600000) {
      setState(() {
        _error = 'Enter a delay between 0 and 600000 milliseconds.';
      });
      return;
    }
    MacroActionOption? selected;
    for (final option in _optionsFor(_selectedRemoteId)) {
      if (option.actionId == _selectedActionId) {
        selected = option;
        break;
      }
    }
    if (selected == null) {
      setState(() => _error = 'Pick a button first.');
      return;
    }
    Navigator.of(context).pop(
      MacroStep(
        remoteId: selected.remoteId,
        actionId: selected.actionId,
        label: '${selected.remoteName} · ${selected.label}',
        delayMs: delayMs,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final media = MediaQuery.of(context);
    final bottomInset = media.viewInsets.bottom > media.padding.bottom
        ? media.viewInsets.bottom
        : media.padding.bottom;
    final actions = _optionsFor(_selectedRemoteId);

    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(
        AppSpacing.s16,
        AppSpacing.s8,
        AppSpacing.s16,
        AppSpacing.s16 + bottomInset,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Add macro step',
            style: theme.textTheme.titleLarge?.copyWith(
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: AppSpacing.s8),
          Text(
            'Pick a saved remote, one of its buttons and how long to wait before pressing it.',
            style: theme.textTheme.bodySmall?.copyWith(
              color: colors.onSurfaceVariant,
              height: 1.35,
            ),
          ),
          const SizedBox(height: AppSpacing.s16),
          DropdownButtonFormField<String>(
            key: ValueKey<String>('macro-step-remote-$_selectedRemoteId'),
            initialValue: _selectedRemoteId,
            isExpanded: true,
            decoration: const InputDecoration(
              labelText: 'Saved remote',
              prefixIcon: Icon(Icons.settings_remote_rounded),
            ),
            items: [
              for (final remoteId in _remoteIds)
                DropdownMenuItem<String>(
                  value: remoteId,
                  child: Text(
                    _remoteName(remoteId),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
            ],
            onChanged: (value) {
              if (value == null) {
                return;
              }
              setState(() {
                _selectedRemoteId = value;
                _selectedActionId = _optionsFor(value).first.actionId;
                _error = null;
              });
            },
          ),
          const SizedBox(height: AppSpacing.s16),
          DropdownButtonFormField<String>(
            key: ValueKey<String>(
              'macro-step-action-$_selectedRemoteId-$_selectedActionId',
            ),
            initialValue: _selectedActionId,
            isExpanded: true,
            decoration: const InputDecoration(
              labelText: 'Button',
              prefixIcon: Icon(Icons.touch_app_rounded),
            ),
            items: [
              for (final action in actions)
                DropdownMenuItem<String>(
                  value: action.actionId,
                  child: Text(
                    action.label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
            ],
            onChanged: (value) {
              if (value != null) {
                setState(() {
                  _selectedActionId = value;
                  _error = null;
                });
              }
            },
          ),
          const SizedBox(height: AppSpacing.s16),
          TextField(
            key: const Key('macro-step-delay'),
            controller: _delay,
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(
              labelText: 'Delay before sending (ms)',
              helperText:
                  'For example 500 waits half a second. 0 sends immediately.',
              prefixIcon: Icon(Icons.timer_outlined),
            ),
          ),
          if (_error != null) ...[
            const SizedBox(height: AppSpacing.s8),
            Text(
              _error!,
              key: const Key('macro-step-error'),
              style: theme.textTheme.bodySmall?.copyWith(
                color: colors.error,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
          const SizedBox(height: AppSpacing.s16),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: () => Navigator.of(context).pop(),
                  child: const Text('Cancel'),
                ),
              ),
              const SizedBox(width: AppSpacing.s8),
              Expanded(
                flex: 2,
                child: FilledButton.icon(
                  key: const Key('macro-step-add'),
                  onPressed: _submit,
                  icon: const Icon(Icons.add_rounded),
                  label: const Text('Add step'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
