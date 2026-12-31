import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/settings/ui_settings.dart';
import '../../application/ir_transmitter.dart';
import '../../application/saved_remotes_controller.dart';
import '../../domain/custom_remote.dart';
import '../../domain/device_category.dart';
import '../../domain/room_presets.dart';
import '../../domain/saved_remote.dart';
import '../shared/glass.dart';
import '../shared/ir_hardware_banner.dart';
import '../shared/remote_button.dart';
import '../shared/remote_screen_chrome.dart';
import '../shared/remote_screen_support.dart';
import 'custom_button_sheet.dart';
import 'custom_remote_editor_screen.dart';
import 'flipper_import_sheet.dart';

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
    final async = watch
        ? ref.watch(savedRemotesProvider)
        : ref.read(savedRemotesProvider);
    return resolveSavedRemote(initial, async);
  }

  Future<void> _persistButtons() async {
    _draft = _draft.copyWith(
      customButtons: List<CustomRemoteButton>.unmodifiable(_buttons),
      model: _buttons.isEmpty ? 'Blank grid' : '${_buttons.length} buttons',
    );
    if (!_isNew) {
      try {
        await ref.read(savedRemotesProvider.notifier).saveRemote(_draft);
      } on Object {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Couldn’t save custom buttons. Please try again.'),
            ),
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
    final canSend = ref.read(irHasEmitterProvider);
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
    } on Object {
      if (mounted) {
        setState(() => _sendError = 'The IR emitter could not send.');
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

  Future<void> _openSaveSheet() async {
    final model = _buttons.isEmpty
        ? 'Blank grid'
        : '${_buttons.length} buttons';
    await openSaveRemoteFlow(
      context: context,
      ref: ref,
      existing: _resolveSaved(watch: false),
      fallbackId: _draft.id,
      defaultName: _draft.name,
      category: DeviceCategory.custom,
      brand: 'Custom',
      model: model,
      codeSetId: 'custom',
      sheetBrand: 'Custom remote',
      sheetModel: model,
      initialRoom: _draft.room,
      initialFavorite: _draft.isFavorite,
      customButtons: _buttons,
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final dark = theme.brightness == Brightness.dark;
    final settings = ref.watch(uiSettingsProvider);
    final currentSaved = _resolveSaved(watch: true);
    final displayName = currentSaved?.name ?? _draft.name;
    final canSend = ref.watch(irHasEmitterProvider);
    final bottomInset = MediaQuery.paddingOf(context).bottom;
    final topInset = MediaQuery.paddingOf(context).top + kToolbarHeight + 8;
    final accent = DeviceCategory.custom.accent;

    return Scaffold(
      extendBodyBehindAppBar: true,
      backgroundColor: Colors.transparent,
      appBar: RemoteGlassAppBar(
        title: displayName,
        flatMode: settings.flatMode,
        currentSaved: currentSaved,
        onToggleFavorite: () => toggleRemoteFavorite(
          context: context,
          ref: ref,
          remote: currentSaved!,
          onToggled: (isFavorite) {
            if (mounted) {
              setState(() {
                _draft = _draft.copyWith(isFavorite: isFavorite);
              });
            }
          },
        ),
        onEdit: _openSaveSheet,
      ),
      body: Stack(
        children: [
          Positioned.fill(
            child: CustomPaint(
              painter: AmbientBackdropPainter(
                accentColor: accent,
                dark: dark,
                flatMode: settings.flatMode,
              ),
            ),
          ),
          SafeArea(
            top: false,
            child: Column(
              children: [
                Expanded(
                  child: ListView(
                    padding: EdgeInsets.fromLTRB(16, topInset, 16, 24),
                    children: [
                      RemoteDeviceHeader(
                        category: DeviceCategory.custom,
                        displayName: displayName,
                        subtitle: _buttons.isEmpty
                            ? 'Blank grid · add your own buttons'
                            : '${_buttons.length} custom ${_buttons.length == 1 ? 'button' : 'buttons'}',
                        meta: currentSaved?.room,
                        accent: accent,
                        isSending: _isSending,
                      ),
                      const SizedBox(height: 10),
                      const IrHardwareBanner(),
                      if (_sendError != null) ...[
                        const SizedBox(height: 10),
                        RemoteSendErrorCard(
                          key: const Key('custom-send-error'),
                          message: _sendError!,
                        ),
                      ],
                      const SizedBox(height: 12),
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
                      const SizedBox(height: 16),
                      if (_buttons.isEmpty)
                        GlassPanel(
                          key: const Key('custom-blank-grid'),
                          padding: const EdgeInsets.fromLTRB(18, 20, 18, 22),
                          borderRadius: 26,
                          child: Column(
                            children: [
                              SizedBox(
                                height: 190,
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
                              const SizedBox(height: 16),
                              Text(
                                'Your blank grid is ready',
                                style: theme.textTheme.titleMedium?.copyWith(
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              const SizedBox(height: 5),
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
                              padding: const EdgeInsets.all(16),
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
                    padding: EdgeInsets.fromLTRB(16, 4, 16, 10 + bottomInset),
                    child: GlassPanel(
                      padding: const EdgeInsets.all(7),
                      borderRadius: 26,
                      blur: 18,
                      child: SizedBox(
                        width: double.infinity,
                        height: 54,
                        child: FilledButton.icon(
                          key: const Key('save-remote-bar'),
                          onPressed: _openSaveSheet,
                          style: FilledButton.styleFrom(
                            backgroundColor: accent,
                            foregroundColor: DeviceCategory.custom.onAccent,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(19),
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
