import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../remotes/application/code_catalog_providers.dart';
import '../../remotes/application/saved_remotes_controller.dart';
import '../../remotes/domain/device_category.dart';
import '../../remotes/presentation/shared/status_views.dart';
import '../application/macro_runner.dart';
import '../domain/macro.dart';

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
    final step = await showModalBottomSheet<MacroStep>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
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
    final catalogAsync = ref.watch(codeCatalogProvider);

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
          const SizedBox(width: 4),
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
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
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
              const SizedBox(height: 14),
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
              const SizedBox(height: 6),
              Text(
                'Each step waits its delay, then sends the button’s IR code. Reorder steps with the handle.',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: colors.onSurfaceVariant,
                  height: 1.35,
                ),
              ),
              if (options.isEmpty) ...[
                const SizedBox(height: 14),
                Container(
                  key: const Key('macro-no-actions'),
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: colors.surfaceContainerLow,
                    borderRadius: BorderRadius.circular(18),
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
                const SizedBox(height: 8),
                Text(
                  'Not available in macros: ${excludedAc.map((r) => r.name).join(', ')}.',
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: colors.onSurfaceVariant,
                  ),
                ),
              ],
              const SizedBox(height: 12),
              if (_steps.isEmpty)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 22,
                  ),
                  decoration: BoxDecoration(
                    color: colors.surfaceContainerLow,
                    borderRadius: BorderRadius.circular(20),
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
                      margin: const EdgeInsets.only(bottom: 8),
                      child: ListTile(
                        contentPadding: const EdgeInsets.only(
                          left: 12,
                          right: 2,
                        ),
                        title: Text(
                          '${index + 1}. ${step.label}',
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                        subtitle: Text(
                          'Delay before sending · ${step.delayMs} ms',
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
                const SizedBox(height: 12),
                Container(
                  key: const Key('macro-editor-error'),
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: colors.errorContainer,
                    borderRadius: BorderRadius.circular(14),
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
              const SizedBox(height: 16),
              SizedBox(
                height: 52,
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
          const SizedBox(height: 12),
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
    final bottomInset = MediaQuery.paddingOf(context).bottom;
    final actions = _optionsFor(_selectedRemoteId);

    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(20, 6, 20, 22 + bottomInset),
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
          const SizedBox(height: 4),
          Text(
            'Pick a saved remote, one of its buttons and how long to wait before pressing it.',
            style: theme.textTheme.bodySmall?.copyWith(
              color: colors.onSurfaceVariant,
              height: 1.35,
            ),
          ),
          const SizedBox(height: 14),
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
          const SizedBox(height: 12),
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
          const SizedBox(height: 12),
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
            const SizedBox(height: 10),
            Text(
              _error!,
              key: const Key('macro-step-error'),
              style: theme.textTheme.bodySmall?.copyWith(
                color: colors.error,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: () => Navigator.of(context).pop(),
                  child: const Text('Cancel'),
                ),
              ),
              const SizedBox(width: 10),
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
