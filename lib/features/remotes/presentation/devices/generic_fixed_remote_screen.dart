import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/settings/ui_settings.dart';
import '../../application/ir_transmitter.dart';
import '../../application/saved_remotes_controller.dart';
import '../../domain/code_set.dart';
import '../../domain/device_category.dart';
import '../../domain/remote_template.dart';
import '../../domain/room_presets.dart';
import '../../domain/saved_remote.dart';
import '../shared/glass.dart';
import '../shared/ir_hardware_banner.dart';
import '../shared/remote_screen_chrome.dart';
import '../shared/remote_screen_support.dart';
import '../shared/setup_step_indicator.dart';
import '../tv/tv_remote_slab.dart';
import 'fixed_remote_pad.dart';

/// Shared data-driven screen for fixed-action device types (fan, lights,
/// set-top box, projector, speaker, DVD). Each type has its own thin screen
/// class and template data; this widget renders the shared physical remote.
class GenericFixedRemoteScreen extends ConsumerStatefulWidget {
  const GenericFixedRemoteScreen({
    super.key,
    required this.codeSet,
    required this.template,
    this.savedRemote,
    this.offerSave = false,
    this.heroTag,
  });

  final CodeSet codeSet;
  final RemoteTemplate template;
  final SavedRemote? savedRemote;
  final bool offerSave;
  final Object? heroTag;

  @override
  ConsumerState<GenericFixedRemoteScreen> createState() =>
      _GenericFixedRemoteScreenState();
}

class _GenericFixedRemoteScreenState
    extends ConsumerState<GenericFixedRemoteScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _led;
  bool _isSending = false;
  String? _sendingActionId;
  String? _sendError;

  String get _defaultName =>
      '${widget.codeSet.brand} ${widget.template.category.shortLabel}';

  @override
  void initState() {
    super.initState();
    _led = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 560),
    );
    if (widget.offerSave && widget.savedRemote == null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          _openSaveSheet();
        }
      });
    }
  }

  @override
  void dispose() {
    _led.dispose();
    super.dispose();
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

  Future<void> _sendAction(String actionId) async {
    if (_isSending) {
      return;
    }
    final signal = widget.codeSet.signalFor(actionId);
    final canSend = ref.read(irHasEmitterProvider);
    if (signal == null || !canSend) {
      return;
    }
    _led.stop();
    _led.forward(from: 0);
    setState(() {
      _isSending = true;
      _sendingActionId = actionId;
      _sendError = null;
    });
    try {
      await ref.read(irTransmitterProvider).send(signal);
    } on IrSendException catch (error) {
      if (mounted) {
        setState(() => _sendError = error.message);
      }
    } on Object {
      if (mounted) {
        setState(() {
          _sendError = 'The IR emitter could not send the signal.';
        });
      }
    } finally {
      if (mounted) {
        setState(() {
          _isSending = false;
          _sendingActionId = null;
        });
      }
    }
  }

  Future<void> _openSaveSheet() async {
    await openSaveRemoteFlow(
      context: context,
      ref: ref,
      existing: _resolveSaved(watch: false),
      fallbackId: 'remote-${DateTime.now().microsecondsSinceEpoch}',
      defaultName: _defaultName,
      category: widget.codeSet.category,
      brand: widget.codeSet.brand,
      model: widget.codeSet.model,
      codeSetId: widget.codeSet.id,
      initialRoom: roomPresets.first,
    );
  }

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(uiSettingsProvider);
    final theme = Theme.of(context);
    final dark = theme.brightness == Brightness.dark;
    final codeSet = widget.codeSet;
    final template = widget.template;
    final category = codeSet.category;
    final accent = category.accent;
    final currentSaved = _resolveSaved(watch: true);
    final displayName = currentSaved?.name ?? _defaultName;
    final canSend = ref.watch(irHasEmitterProvider);
    final showSetupStep = widget.offerSave && widget.savedRemote == null;
    final bottomInset = MediaQuery.paddingOf(context).bottom;
    final topInset = MediaQuery.paddingOf(context).top + kToolbarHeight + 8;
    final missing = <String>[
      for (final actionId in template.actions.keys)
        if (!template.isAvailable(codeSet, actionId))
          template.specFor(actionId).label,
    ];
    final isLight = category == DeviceCategory.light;
    final glowAccent = isLight ? const Color(0xFFFACC15) : accent;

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
        ),
        onEdit: _openSaveSheet,
      ),
      body: Stack(
        children: [
          Positioned.fill(
            child: RepaintBoundary(
              child: CustomPaint(
                painter: AmbientBackdropPainter(
                  accentColor: glowAccent,
                  dark: dark,
                  flatMode: settings.flatMode,
                ),
              ),
            ),
          ),
          SafeArea(
            top: false,
            child: Column(
              children: [
                Expanded(
                  child: ListView(
                    padding: EdgeInsets.fromLTRB(12, topInset, 12, 24),
                    children: [
                      if (showSetupStep)
                        Padding(
                          padding: const EdgeInsets.fromLTRB(8, 2, 8, 10),
                          child: SetupStepIndicator(
                            currentStep: 3,
                            accentColor: accent,
                          ),
                        ),
                      RemoteDeviceHeader(
                        category: category,
                        displayName: displayName,
                        subtitle: '${codeSet.brand} · ${codeSet.model}',
                        meta: currentSaved != null
                            ? currentSaved.room
                            : 'Tested code set · not saved yet',
                        accent: accent,
                        isSending: _isSending,
                        heroTag: widget.heroTag,
                        heroEnabled: settings.motionEnabled,
                      ),
                      const SizedBox(height: 10),
                      const IrHardwareBanner(),
                      if (_sendError != null) ...[
                        const SizedBox(height: 10),
                        RemoteSendErrorCard(
                          key: const Key('device-send-error'),
                          message: _sendError!,
                        ),
                      ],
                      const SizedBox(height: 12),
                      Center(
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 360),
                          child: TvRemoteSlab(
                            brand: codeSet.brand,
                            accentColor: glowAccent,
                            ledBlink: _led,
                            flatMode: settings.flatMode,
                            child: FixedRemotePad(
                              codeSet: codeSet,
                              template: template,
                              accentColor: accent,
                              canSend: canSend,
                              sendingActionId: _sendingActionId,
                              onSend: _sendAction,
                            ),
                          ),
                        ),
                      ),
                      if (missing.isNotEmpty) ...[
                        const SizedBox(height: 12),
                        RemoteLimitedCodeSetNote(missing: missing),
                      ],
                    ],
                  ),
                ),
                if (currentSaved == null)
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
                            foregroundColor: category.onAccent,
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
