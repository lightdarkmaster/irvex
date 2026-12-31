import 'package:material_ui/material_ui.dart';

import '../../../../core/ir/encoders/raw_encoder.dart';
import '../../../../core/ir/importers/ir_import_exception.dart';
import '../../../../core/ir/importers/pronto_hex_importer.dart';
import '../../../../core/ir/ir_signal.dart';
import '../../domain/custom_remote.dart';

/// Sheet for adding one custom button from a Pronto Hex code or raw timings.
class CustomButtonSheet extends StatefulWidget {
  const CustomButtonSheet({super.key});

  @override
  State<CustomButtonSheet> createState() => _CustomButtonSheetState();
}

class _CustomButtonSheetState extends State<CustomButtonSheet> {
  final _name = TextEditingController();
  final _pronto = TextEditingController();
  final _frequency = TextEditingController(text: '38000');
  final _timings = TextEditingController();
  bool _rawMode = false;
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    _pronto.dispose();
    _frequency.dispose();
    _timings.dispose();
    super.dispose();
  }

  void _submit() {
    final name = _name.text.trim();
    if (name.isEmpty) {
      setState(() => _error = 'Give the button a name.');
      return;
    }
    try {
      final IrSignal signal;
      if (_rawMode) {
        final frequency = int.tryParse(_frequency.text.trim());
        if (frequency == null) {
          throw const FormatException(
            'Carrier frequency must be a whole number in Hz.',
          );
        }
        final tokens = _timings.text
            .trim()
            .split(RegExp(r'[\s,]+'))
            .where((token) => token.isNotEmpty)
            .toList();
        final timings = <int>[];
        for (final token in tokens) {
          final value = int.tryParse(token);
          if (value == null) {
            throw FormatException(
              '"$token" is not a whole number of microseconds.',
            );
          }
          timings.add(value);
        }
        signal = RawEncoder.encode(
          carrierFrequencyHz: frequency,
          timings: timings,
        );
      } else {
        signal = ProntoHexImporter.parse(_pronto.text).signal;
      }
      Navigator.of(context).pop(
        CustomRemoteButton(
          id: 'btn-${DateTime.now().microsecondsSinceEpoch}',
          label: name,
          signal: signal,
        ),
      );
    } on IrImportException catch (error) {
      setState(() => _error = error.toString());
    } on FormatException catch (error) {
      setState(() => _error = error.message);
    } on ArgumentError catch (error) {
      setState(() => _error = error.message?.toString() ?? '$error');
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
            'Add custom button',
            style: theme.textTheme.titleLarge?.copyWith(
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'Import a real code you already have. IRVEX will encode the timing pattern, not invent a code.',
            style: theme.textTheme.bodySmall?.copyWith(
              color: colors.onSurfaceVariant,
              height: 1.35,
            ),
          ),
          const SizedBox(height: 14),
          TextField(
            key: const Key('custom-button-name'),
            controller: _name,
            textCapitalization: TextCapitalization.words,
            decoration: const InputDecoration(
              labelText: 'Button name',
              prefixIcon: Icon(Icons.label_outline_rounded),
            ),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            children: [
              ChoiceChip(
                key: const Key('custom-source-pronto'),
                label: const Text('Pronto Hex'),
                selected: !_rawMode,
                onSelected: (_) => setState(() {
                  _rawMode = false;
                  _error = null;
                }),
              ),
              ChoiceChip(
                key: const Key('custom-source-raw'),
                label: const Text('Raw timings'),
                selected: _rawMode,
                onSelected: (_) => setState(() {
                  _rawMode = true;
                  _error = null;
                }),
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (!_rawMode)
            TextField(
              key: const Key('custom-pronto-input'),
              controller: _pronto,
              maxLines: 4,
              style: const TextStyle(fontFamily: 'monospace', fontSize: 12.5),
              decoration: const InputDecoration(
                labelText: 'Pronto Hex (raw 0000 format)',
                hintText: '0000 006D 0022 0000 0157 00AC ...',
                alignLabelWithHint: true,
              ),
            )
          else ...[
            TextField(
              key: const Key('custom-raw-frequency'),
              controller: _frequency,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(
                labelText: 'Carrier frequency (Hz)',
                hintText: '38000',
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              key: const Key('custom-raw-timings'),
              controller: _timings,
              maxLines: 4,
              keyboardType: TextInputType.multiline,
              decoration: const InputDecoration(
                labelText: 'Mark/space timings in microseconds',
                hintText: '9000, 4500, 560, 560, 560, 1690, ...',
                alignLabelWithHint: true,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'An odd number of timings gets a 10 ms trailing off gap so Android can transmit it.',
              style: theme.textTheme.bodySmall?.copyWith(
                color: colors.onSurfaceVariant,
              ),
            ),
          ],
          if (_error != null) ...[
            const SizedBox(height: 12),
            Container(
              key: const Key('custom-button-error'),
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
                  key: const Key('custom-button-submit'),
                  onPressed: _submit,
                  icon: const Icon(Icons.check_rounded),
                  label: const Text('Add button'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
