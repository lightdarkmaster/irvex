import 'package:material_ui/material_ui.dart';

import '../../../../core/ir/importers/flipper_ir_importer.dart';
import '../../../../core/ir/importers/ir_import_exception.dart';
import '../../domain/custom_remote.dart';

/// Sheet for importing a pasted Flipper `.ir` file into a custom remote.
class FlipperImportSheet extends StatefulWidget {
  const FlipperImportSheet({super.key});

  @override
  State<FlipperImportSheet> createState() => _FlipperImportSheetState();
}

class _FlipperImportSheetState extends State<FlipperImportSheet> {
  final _source = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _source.dispose();
    super.dispose();
  }

  void _submit() {
    try {
      final parsed = FlipperIrImporter.parse(_source.text);
      final base = DateTime.now().microsecondsSinceEpoch;
      final buttons = <CustomRemoteButton>[
        for (var i = 0; i < parsed.buttons.length; i++)
          CustomRemoteButton(
            id: 'import-$base-$i',
            label: parsed.buttons[i].name,
            signal: parsed.buttons[i].signal,
          ),
      ];
      if (buttons.isEmpty) {
        setState(() => _error = 'The file contains no usable buttons.');
        return;
      }
      Navigator.of(context).pop(buttons);
    } on IrImportException catch (error) {
      setState(() => _error = error.toString());
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final bottomInset = MediaQuery.paddingOf(context).bottom;
    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(20, 6, 20, 22 + bottomInset),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Import Flipper .ir',
            style: theme.textTheme.titleLarge?.copyWith(
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'Paste the contents of a Flipper IR signals file. Supported parsed protocols: NEC, NECext, Samsung32, SIRC, RC5, RC6 and Kaseikyo, plus raw timings.',
            style: theme.textTheme.bodySmall?.copyWith(
              color: colors.onSurfaceVariant,
              height: 1.35,
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            key: const Key('custom-ir-input'),
            controller: _source,
            maxLines: 8,
            style: const TextStyle(fontFamily: 'monospace', fontSize: 12),
            decoration: const InputDecoration(
              labelText: 'Flipper .ir file contents',
              hintText: 'Filetype: IR signals file\nVersion: 1\n...',
              alignLabelWithHint: true,
            ),
          ),
          if (_error != null) ...[
            const SizedBox(height: 12),
            Container(
              key: const Key('custom-ir-error'),
              width: double.infinity,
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
          const SizedBox(height: 14),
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
                  key: const Key('custom-ir-submit'),
                  onPressed: _submit,
                  icon: const Icon(Icons.download_done_rounded),
                  label: const Text('Import buttons'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
