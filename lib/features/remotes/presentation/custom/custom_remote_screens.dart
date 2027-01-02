import 'dart:ui' as ui;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/ir/encoders/raw_encoder.dart';
import '../../../../core/ir/importers/flipper_ir_importer.dart';
import '../../../../core/ir/importers/ir_import_exception.dart';
import '../../../../core/ir/importers/pronto_hex_importer.dart';
import '../../../../core/ir/ir_signal.dart';
import '../../../../app/theme/design_tokens.dart';
import '../../../../core/settings/ui_settings.dart';
import '../../application/ir_transmitter.dart';
import '../../application/saved_remotes_controller.dart';
import '../../domain/custom_remote.dart';
import '../../domain/device_category.dart';
import '../../domain/room_presets.dart';
import '../../domain/saved_remote.dart';
import '../shared/category_visuals.dart';
import '../shared/glass.dart';
import '../shared/ir_hardware_banner.dart';
import '../shared/remote_button.dart';
import '../shared/remote_settings_sheet.dart';
import '../shared/save_remote_sheet.dart';

/// Blank-grid custom remote builder. It starts empty and only sends signals
/// the user supplied through Pronto Hex, raw timings or a Flipper `.ir` file.
class CustomRemoteScreen extends ConsumerStatefulWidget {
  const CustomRemoteScreen({super.key, this.savedRemote});

  final SavedRemote? savedRemote;

  @override
  ConsumerState<CustomRemoteScreen> createState() => _CustomRemoteScreenState();
}

class _CustomRemoteScreenState extends ConsumerState<CustomRemoteScreen> {
  late SavedRemote _draft;
  late List<CustomRemoteButton> _buttons;
  bool _isSending = false;
  String? _sendError;
  String? _sendingButtonId;

  bool get _isNew => widget.savedRemote == null;

  @override
  void initState() {
    super.initState();
    _draft =
        widget.savedRemote ??
        SavedRemote(
          id: 'remote-${DateTime.now().microsecondsSinceEpoch}',
          name: 'Custom remote',
          category: DeviceCategory.custom,
          brand: 'Custom',
          model: 'Blank grid',
          codeSetId: 'custom',
          room: roomPresets.first,
          isFavorite: false,
        );
    _buttons = List<CustomRemoteButton>.of(_draft.customButtons);
  }

  SavedRemote? _resolveSaved({required bool watch}) {
    final initial = widget.savedRemote;
    if (initial == null) {
      return null;
    }
    final AsyncValue<List<SavedRemote>> async = watch
        ? ref.watch(savedRemotesProvider)
        : ref.read(savedRemotesProvider);
    final remotes = async.value;
    if (remotes == null) {
      return initial;
    }
    for (final remote in remotes) {
      if (remote.id == initial.id) {
        return remote;
      }
    }
    return initial;
  }

  Future<void> _persistButtons() async {
    _draft = _draft.copyWith(
      customButtons: List<CustomRemoteButton>.unmodifiable(_buttons),
      model: _buttons.isEmpty ? 'Blank grid' : '${_buttons.length} buttons',
    );
    if (!_isNew) {
      try {
        await ref.read(savedRemotesProvider.notifier).saveRemote(_draft);
      } catch (error) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Couldn’t save custom buttons: $error')),
          );
        }
      }
    }
  }

  Future<void> _addButton() async {
    final button = await showGlassSheet<CustomRemoteButton>(
      context: context,
      builder: (_) => const CustomButtonSheet(),
    );
    if (button == null || !mounted) {
      return;
    }
    setState(() => _buttons = <CustomRemoteButton>[..._buttons, button]);
    await _persistButtons();
  }

  Future<void> _importFlipperFile() async {
    final imported = await showGlassSheet<List<CustomRemoteButton>>(
      context: context,
      builder: (_) => const FlipperImportSheet(),
    );
    if (imported == null || imported.isEmpty || !mounted) {
      return;
    }
    setState(() => _buttons = <CustomRemoteButton>[..._buttons, ...imported]);
    await _persistButtons();
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Imported ${imported.length} buttons.')),
      );
    }
  }

  Future<void> _openEditor() async {
    final updated = await Navigator.of(context).push<List<CustomRemoteButton>>(
      MaterialPageRoute<List<CustomRemoteButton>>(
        builder: (_) => CustomRemoteEditorScreen(buttons: _buttons),
      ),
    );
    if (updated == null || !mounted) {
      return;
    }
    setState(() => _buttons = updated);
    await _persistButtons();
  }

  Future<void> _sendButton(CustomRemoteButton button) async {
    if (_isSending) {
      return;
    }
    final canSend = ref.read(irCapabilitiesProvider).value?.hasEmitter ?? false;
    if (!canSend) {
      return;
    }
    setState(() {
      _isSending = true;
      _sendingButtonId = button.id;
      _sendError = null;
    });
    try {
      await ref.read(irTransmitterProvider).send(button.signal);
    } on IrSendException catch (error) {
      if (mounted) {
        setState(() => _sendError = error.message);
      }
    } catch (error) {
      if (mounted) {
        setState(() => _sendError = 'The IR emitter could not send: $error');
      }
    } finally {
      if (mounted) {
        setState(() {
          _isSending = false;
          _sendingButtonId = null;
        });
      }
    }
  }

  Future<void> _toggleFavorite(SavedRemote remote) async {
    try {
      await ref.read(savedRemotesProvider.notifier).toggleFavorite(remote.id);
      if (mounted) {
        setState(
          () => _draft = _draft.copyWith(isFavorite: !remote.isFavorite),
        );
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Couldn’t update favorites: $error')),
        );
      }
    }
  }

  Future<void> _openSaveSheet() async {
    final existing = _resolveSaved(watch: false);
    final result = await showGlassSheet<SaveRemoteResult>(
      context: context,
      builder: (_) => SaveRemoteSheet(
        initialName: _draft.name,
        initialRoom: _draft.room,
        initialFavorite: existing?.isFavorite ?? _draft.isFavorite,
        accentColor: DeviceCategory.custom.accent,
        brand: 'Custom remote',
        model: _buttons.isEmpty ? 'Blank grid' : '${_buttons.length} buttons',
        isEditing: existing != null,
      ),
    );
    if (result == null || !mounted) {
      return;
    }
    final remote = SavedRemote(
      id: _draft.id,
      name: result.name,
      category: DeviceCategory.custom,
      brand: 'Custom',
      model: _buttons.isEmpty ? 'Blank grid' : '${_buttons.length} buttons',
      codeSetId: 'custom',
      room: result.room,
      isFavorite: result.isFavorite,
      customButtons: List<CustomRemoteButton>.unmodifiable(_buttons),
    );
    try {
      await ref.read(savedRemotesProvider.notifier).saveRemote(remote);
      if (!mounted) {
        return;
      }
      final messenger = ScaffoldMessenger.of(context);
      Navigator.of(context).popUntil((route) => route.isFirst);
      messenger.showSnackBar(
        SnackBar(content: Text('Saved “${remote.name}” in ${remote.room}.')),
      );
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Couldn’t save remote: $error')));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final dark = theme.brightness == Brightness.dark;
    final flatMode = ref.watch(
      uiSettingsProvider.select((settings) => settings.flatMode),
    );
    final currentSaved = _resolveSaved(watch: true);
    final displayName = currentSaved?.name ?? _draft.name;
    final canSend =
        ref.watch(irCapabilitiesProvider).value?.hasEmitter ?? false;
    final bottomInset = MediaQuery.paddingOf(context).bottom;
    final topInset = MediaQuery.paddingOf(context).top + kToolbarHeight + 8;
    final accent = DeviceCategory.custom.accent;
    final glassFill = flatMode
        ? AppColors.flatGlassFill(theme.brightness)
        : AppColors.glassFill(theme.brightness);

    return Scaffold(
      extendBodyBehindAppBar: true,
      backgroundColor: Colors.transparent,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        leading: const BackButton(),
        title: Text(
          displayName,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: theme.textTheme.titleLarge?.copyWith(
            fontWeight: FontWeight.w800,
            color: colors.onSurface,
          ),
        ),
        flexibleSpace: ClipRect(
          child: flatMode
              ? Container(color: glassFill)
              : BackdropFilter.grouped(
                  filter: ui.ImageFilter.blur(
                    sigmaX: AppEffects.glassBlur,
                    sigmaY: AppEffects.glassBlur,
                    tileMode: TileMode.mirror,
                  ),
                  child: Container(color: glassFill),
                ),
        ),
        actions: [
          if (currentSaved != null) ...[
            IconButton(
              key: const Key('remote-favorite-button'),
              tooltip: currentSaved.isFavorite
                  ? 'Remove from favorites'
                  : 'Add to favorites',
              onPressed: () => _toggleFavorite(currentSaved),
              icon: Icon(
                currentSaved.isFavorite
                    ? Icons.star_rounded
                    : Icons.star_outline_rounded,
                color: currentSaved.isFavorite ? AppColors.accent : null,
              ),
            ),
            IconButton(
              key: const Key('remote-edit-button'),
              tooltip: 'Edit name and room',
              onPressed: _openSaveSheet,
              icon: const Icon(Icons.edit_rounded),
            ),
          ],
          IconButton(
            key: const Key('remote-settings-button'),
            tooltip: 'Remote settings',
            onPressed: () => showRemoteSettingsSheet(context),
            icon: const Icon(Icons.tune_rounded),
          ),
          const SizedBox(width: AppSpacing.s8),
        ],
      ),
      body: Stack(
        children: [
          Positioned.fill(
            child: CustomPaint(
              painter: AmbientBackdropPainter(
                accentColor: accent,
                dark: dark,
                flatMode: flatMode,
              ),
            ),
          ),
          SafeArea(
            top: false,
            child: Column(
              children: [
                Expanded(
                  child: ListView(
                    padding: EdgeInsets.fromLTRB(AppSpacing.s16, topInset, AppSpacing.s16, AppSpacing.s24),
                    children: [
                      GlassPanel(
                        padding: const EdgeInsets.all(AppSpacing.s16),
                        child: Row(
                          children: [
                            const CategoryIconBubble(
                              category: DeviceCategory.custom,
                              size: AppSizes.iconContainerMd,
                              filled: true,
                            ),
                            const SizedBox(width: AppSpacing.s16),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    displayName,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: theme.textTheme.titleLarge?.copyWith(
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                  const SizedBox(height: AppSpacing.s8),
                                  Text(
                                    _buttons.isEmpty
                                        ? 'Blank grid · add your own buttons'
                                        : '${_buttons.length} custom ${_buttons.length == 1 ? 'button' : 'buttons'}',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: theme.textTheme.bodySmall?.copyWith(
                                      color: colors.onSurfaceVariant,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  if (currentSaved != null)
                                    Text(
                                      currentSaved.room,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: theme.textTheme.labelSmall
                                          ?.copyWith(
                                            color: colors.onSurfaceVariant,
                                          ),
                                    ),
                                ],
                              ),
                            ),
                            if (_isSending)
                              Container(
                                key: const Key('remote-sending-indicator'),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: AppSpacing.s8,
                                  vertical: AppSpacing.s8,
                                ),
                                decoration: BoxDecoration(
                                  color: accent,
                                  borderRadius: BorderRadius.circular(
                                    AppRadii.pill,
                                  ),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    SizedBox(
                                      width: AppSizes.iconContainerSm * 0.32,
                                      height: AppSizes.iconContainerSm * 0.32,
                                      child: const CircularProgressIndicator(
                                        strokeWidth: 2,
                                        color: Color(0xFF11141B),
                                      ),
                                    ),
                                    const SizedBox(width: AppSpacing.s8),
                                    Text(
                                      'IR sending',
                                      style: theme.textTheme.labelMedium
                                          ?.copyWith(
                                            color: const Color(0xFF11141B),
                                            fontWeight: FontWeight.w800,
                                          ),
                                    ),
                                  ],
                                ),
                              ),
                          ],
                        ),
                      ),
                      const SizedBox(height: AppSpacing.s8),
                      const IrHardwareBanner(),
                      if (_sendError != null) ...[
                        const SizedBox(height: AppSpacing.s8),
                        Container(
                          key: const Key('custom-send-error'),
                          padding: const EdgeInsets.all(AppSpacing.s16),
                          decoration: BoxDecoration(
                            color: colors.errorContainer,
                            borderRadius: BorderRadius.circular(AppRadii.sm),
                          ),
                          child: Text(
                            _sendError!,
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: colors.onErrorContainer,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                      const SizedBox(height: AppSpacing.s16),
                      Wrap(
                        alignment: WrapAlignment.center,
                        spacing: 10,
                        runSpacing: 10,
                        children: [
                          FilledButton.tonalIcon(
                            key: const Key('custom-add-button'),
                            onPressed: _addButton,
                            icon: const Icon(Icons.add_rounded),
                            label: const Text('Add button'),
                          ),
                          OutlinedButton.icon(
                            key: const Key('custom-import-ir'),
                            onPressed: _importFlipperFile,
                            icon: const Icon(Icons.file_download_outlined),
                            label: const Text('Import .ir'),
                          ),
                          if (_buttons.isNotEmpty)
                            OutlinedButton.icon(
                              key: const Key('custom-edit-layout'),
                              onPressed: _openEditor,
                              icon: const Icon(Icons.reorder_rounded),
                              label: const Text('Arrange / rename'),
                            ),
                        ],
                      ),
                      const SizedBox(height: AppSpacing.s16),
                      if (_buttons.isEmpty)
                        GlassPanel(
                          key: const Key('custom-blank-grid'),
                          padding: const EdgeInsets.all(AppSpacing.s24),
                          child: Column(
                            children: [
                              SizedBox(
                                height: AppSizes.blankGridPreviewHeight,
                                width: double.infinity,
                                child: CustomPaint(
                                  painter: _BlankGridPainter(
                                    accentColor: accent,
                                    dark: dark,
                                  ),
                                  child: Center(
                                    child: Icon(
                                      Icons.grid_view_rounded,
                                      size: 38,
                                      color: colors.onSurfaceVariant.withValues(
                                        alpha: 0.65,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(height: AppSpacing.s16),
                              Text(
                                'Your blank grid is ready',
                                style: theme.textTheme.titleMedium?.copyWith(
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              const SizedBox(height: AppSpacing.s8),
                              Text(
                                'Add a button with a Pronto Hex code or raw timings, or import a Flipper .ir file. Every code comes from you — IRVEX never invents one.',
                                textAlign: TextAlign.center,
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: colors.onSurfaceVariant,
                                  height: 1.4,
                                ),
                              ),
                            ],
                          ),
                        )
                      else
                        Center(
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 380),
                            child: GlassPanel(
                              padding: const EdgeInsets.all(AppSpacing.s16),
                              borderRadius: 28,
                              child: Wrap(
                                alignment: WrapAlignment.center,
                                spacing: 12,
                                runSpacing: 12,
                                children: [
                                  for (final button in _buttons)
                                    RemoteButton(
                                      key: Key('custom-action-${button.id}'),
                                      label: button.label,
                                      semanticLabel: button.label,
                                      icon: Icons.touch_app_rounded,
                                      accentColor: accent,
                                      size: 78,
                                      borderRadius: 22,
                                      finish: RemoteButtonFinish.glass,
                                      isBusy: _sendingButtonId == button.id,
                                      onPressed: canSend
                                          ? () => _sendButton(button)
                                          : null,
                                    ),
                                ],
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                if (_isNew)
                  Padding(
                    padding: EdgeInsets.fromLTRB(
                      AppSpacing.s16,
                      AppSpacing.s8,
                      AppSpacing.s16,
                      AppSpacing.s8 + bottomInset,
                    ),
                    child: GlassPanel(
                      padding: const EdgeInsets.all(AppSpacing.s8),
                      child: SizedBox(
                        width: double.infinity,
                        height: AppSizes.touchTarget,
                        child: FilledButton.icon(
                          key: const Key('save-remote-bar'),
                          onPressed: _openSaveSheet,
                          style: FilledButton.styleFrom(
                            backgroundColor: accent,
                            foregroundColor: DeviceCategory.custom.onAccent,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(AppRadii.md),
                            ),
                          ),
                          icon: const Icon(Icons.bookmark_add_rounded),
                          label: const Text('Save remote'),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _BlankGridPainter extends CustomPainter {
  _BlankGridPainter({required this.accentColor, required this.dark});

  final Color accentColor;
  final bool dark;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1
      ..color = (dark ? Colors.white : Colors.black).withValues(alpha: 0.09);
    const cells = 4;
    final cellW = size.width / cells;
    final cellH = size.height / 4;
    for (var i = 0; i <= cells; i++) {
      canvas.drawLine(
        Offset(i * cellW, 0),
        Offset(i * cellW, size.height),
        paint,
      );
      canvas.drawLine(
        Offset(0, i * cellH),
        Offset(size.width, i * cellH),
        paint,
      );
    }
    // Dashed highlight around the centre cell.
    final highlight = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4
      ..color = accentColor.withValues(alpha: 0.55);
    final cell = RRect.fromRectAndRadius(
      Rect.fromLTWH(cellW, cellH, cellW, cellH).deflate(5),
      const Radius.circular(12),
    );
    final path = Path()..addRRect(cell);
    for (final metric in path.computeMetrics()) {
      var distance = 0.0;
      while (distance < metric.length) {
        canvas.drawPath(metric.extractPath(distance, distance + 6), highlight);
        distance += 11;
      }
    }
  }

  @override
  bool shouldRepaint(covariant _BlankGridPainter oldDelegate) =>
      oldDelegate.accentColor != accentColor || oldDelegate.dark != dark;
}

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
    final media = MediaQuery.of(context);
    final bottomInset = media.viewInsets.bottom > media.padding.bottom
        ? media.viewInsets.bottom
        : media.padding.bottom;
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
            'Add custom button',
            style: theme.textTheme.titleLarge?.copyWith(
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: AppSpacing.s8),
          Text(
            'Import a real code you already have. IRVEX will encode the timing pattern, not invent a code.',
            style: theme.textTheme.bodySmall?.copyWith(
              color: colors.onSurfaceVariant,
              height: 1.35,
            ),
          ),
          const SizedBox(height: AppSpacing.s16),
          TextField(
            key: const Key('custom-button-name'),
            controller: _name,
            textCapitalization: TextCapitalization.words,
            decoration: const InputDecoration(
              labelText: 'Button name',
              prefixIcon: Icon(Icons.label_outline_rounded),
            ),
          ),
          const SizedBox(height: AppSpacing.s16),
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
          const SizedBox(height: AppSpacing.s16),
          if (!_rawMode)
            TextField(
              key: const Key('custom-pronto-input'),
              controller: _pronto,
              maxLines: 4,
              style: AppTypography.label.copyWith(fontFamily: 'monospace'),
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
            const SizedBox(height: AppSpacing.s8),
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
            const SizedBox(height: AppSpacing.s8),
            Text(
              'An odd number of timings gets a 10 ms trailing off gap so Android can transmit it.',
              style: theme.textTheme.bodySmall?.copyWith(
                color: colors.onSurfaceVariant,
              ),
            ),
          ],
          if (_error != null) ...[
            const SizedBox(height: AppSpacing.s16),
            Container(
              key: const Key('custom-button-error'),
              width: double.infinity,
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
    final media = MediaQuery.of(context);
    final bottomInset = media.viewInsets.bottom > media.padding.bottom
        ? media.viewInsets.bottom
        : media.padding.bottom;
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
            'Import Flipper .ir',
            style: theme.textTheme.titleLarge?.copyWith(
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: AppSpacing.s8),
          Text(
            'Paste the contents of a Flipper IR signals file. Supported parsed protocols: NEC, NECext, Samsung32, SIRC, RC5, RC6 and Kaseikyo, plus raw timings.',
            style: theme.textTheme.bodySmall?.copyWith(
              color: colors.onSurfaceVariant,
              height: 1.35,
            ),
          ),
          const SizedBox(height: AppSpacing.s16),
          TextField(
            key: const Key('custom-ir-input'),
            controller: _source,
            maxLines: 8,
            style: AppTypography.label.copyWith(fontFamily: 'monospace'),
            decoration: const InputDecoration(
              labelText: 'Flipper .ir file contents',
              hintText: 'Filetype: IR signals file\nVersion: 1\n...',
              alignLabelWithHint: true,
            ),
          ),
          if (_error != null) ...[
            const SizedBox(height: AppSpacing.s16),
            Container(
              key: const Key('custom-ir-error'),
              width: double.infinity,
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
      scrollable: true,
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
          const SizedBox(width: AppSpacing.s8),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(AppSpacing.s16),
            child: LayoutBuilder(
              builder: (context, constraints) {
                final add = FilledButton.tonalIcon(
                  key: const Key('custom-editor-add'),
                  onPressed: _addButton,
                  icon: const Icon(Icons.add_rounded),
                  label: const Text(
                    'Add button',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                );
                final import = OutlinedButton.icon(
                  key: const Key('custom-editor-import'),
                  onPressed: _importFlipper,
                  icon: const Icon(Icons.file_download_outlined),
                  label: const Text(
                    'Import .ir',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                );
                final stacked =
                    constraints.maxWidth < 300 ||
                    MediaQuery.textScalerOf(context).scale(14) > 18;
                if (stacked) {
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      add,
                      const SizedBox(height: AppSpacing.s8),
                      import,
                    ],
                  );
                }
                return Row(
                  children: [
                    Expanded(child: add),
                    const SizedBox(width: AppSpacing.s8),
                    Expanded(child: import),
                  ],
                );
              },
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
                    padding: const EdgeInsets.fromLTRB(AppSpacing.s16, AppSpacing.s8, AppSpacing.s16, AppSpacing.s24),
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
                        margin: const EdgeInsets.symmetric(vertical: AppSpacing.s8),
                        child: ListTile(
                          leading: const Icon(Icons.drag_handle_rounded),
                          title: Text(
                            button.label,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          subtitle: Text(
                            '${button.signal.protocol.label} · ${button.signal.carrierFrequencyHz} Hz · ${button.signal.pattern.length} timings',
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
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
