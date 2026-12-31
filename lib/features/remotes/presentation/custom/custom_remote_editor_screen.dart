import 'package:material_ui/material_ui.dart';

import '../../domain/custom_remote.dart';
import '../shared/glass.dart';
import 'custom_button_sheet.dart';
import 'flipper_import_sheet.dart';

/// Owns its text controller so it lives until the dialog route is disposed,
/// including while the dialog is closing.
class _RenameButtonDialog extends StatefulWidget {
  const _RenameButtonDialog({required this.initialName});

  final String initialName;

  @override
  State<_RenameButtonDialog> createState() => _RenameButtonDialogState();
}

class _RenameButtonDialogState extends State<_RenameButtonDialog> {
  late final TextEditingController _controller;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.initialName);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Rename button'),
      content: TextField(
        key: const Key('custom-rename-input'),
        controller: _controller,
        autofocus: true,
        decoration: const InputDecoration(labelText: 'Button name'),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(
          key: const Key('custom-rename-save'),
          onPressed: () => Navigator.of(context).pop(_controller.text.trim()),
          child: const Text('Rename'),
        ),
      ],
    );
  }
}

/// Editor for renaming, arranging and deleting custom buttons.
class CustomRemoteEditorScreen extends StatefulWidget {
  const CustomRemoteEditorScreen({super.key, required this.buttons});

  final List<CustomRemoteButton> buttons;

  @override
  State<CustomRemoteEditorScreen> createState() =>
      _CustomRemoteEditorScreenState();
}

class _CustomRemoteEditorScreenState extends State<CustomRemoteEditorScreen> {
  late List<CustomRemoteButton> _buttons;

  @override
  void initState() {
    super.initState();
    _buttons = List<CustomRemoteButton>.of(widget.buttons);
  }

  Future<void> _addButton() async {
    final button = await showGlassSheet<CustomRemoteButton>(
      context: context,
      builder: (_) => const CustomButtonSheet(),
    );
    if (button != null && mounted) {
      setState(() => _buttons.add(button));
    }
  }

  Future<void> _importFlipper() async {
    final imported = await showGlassSheet<List<CustomRemoteButton>>(
      context: context,
      builder: (_) => const FlipperImportSheet(),
    );
    if (imported != null && mounted) {
      setState(() => _buttons.addAll(imported));
    }
  }

  Future<void> _rename(CustomRemoteButton button) async {
    final name = await showDialog<String>(
      context: context,
      builder: (_) => _RenameButtonDialog(initialName: button.label),
    );
    if (name != null && name.isNotEmpty && mounted) {
      setState(() {
        final index = _buttons.indexWhere((b) => b.id == button.id);
        if (index >= 0) {
          _buttons[index] = _buttons[index].copyWith(label: name);
        }
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Arrange buttons'),
        actions: [
          TextButton.icon(
            key: const Key('custom-editor-save'),
            onPressed: () => Navigator.of(context).pop(_buttons),
            icon: const Icon(Icons.check_rounded),
            label: const Text('Done'),
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
            child: Row(
              children: [
                Expanded(
                  child: FilledButton.tonalIcon(
                    key: const Key('custom-editor-add'),
                    onPressed: _addButton,
                    icon: const Icon(Icons.add_rounded),
                    label: const Text('Add button'),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: OutlinedButton.icon(
                    key: const Key('custom-editor-import'),
                    onPressed: _importFlipper,
                    icon: const Icon(Icons.file_download_outlined),
                    label: const Text('Import .ir'),
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: _buttons.isEmpty
                ? Center(
                    child: Text(
                      'No buttons yet. Add one above.',
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  )
                : ReorderableListView.builder(
                    key: const Key('custom-editor-list'),
                    padding: const EdgeInsets.fromLTRB(12, 4, 12, 24),
                    itemCount: _buttons.length,
                    onReorderItem: (oldIndex, newIndex) {
                      setState(() {
                        final button = _buttons.removeAt(oldIndex);
                        _buttons.insert(newIndex, button);
                      });
                    },
                    itemBuilder: (context, index) {
                      final button = _buttons[index];
                      return Card(
                        key: ValueKey<String>(button.id),
                        margin: const EdgeInsets.symmetric(vertical: 5),
                        child: ListTile(
                          leading: const Icon(Icons.drag_handle_rounded),
                          title: Text(button.label),
                          subtitle: Text(
                            '${button.signal.protocol.label} · ${button.signal.carrierFrequencyHz} Hz · ${button.signal.pattern.length} timings',
                          ),
                          trailing: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              IconButton(
                                key: Key('custom-editor-rename-${button.id}'),
                                tooltip: 'Rename ${button.label}',
                                onPressed: () => _rename(button),
                                icon: const Icon(Icons.edit_rounded),
                              ),
                              IconButton(
                                key: Key('custom-editor-delete-${button.id}'),
                                tooltip: 'Delete ${button.label}',
                                onPressed: () => setState(
                                  () => _buttons.removeWhere(
                                    (candidate) => candidate.id == button.id,
                                  ),
                                ),
                                icon: const Icon(Icons.delete_outline_rounded),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}
