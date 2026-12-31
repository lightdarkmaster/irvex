import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/motion/tilt_motion.dart';
import '../../../../core/rendering/remote_shader_provider.dart';
import '../../../../core/settings/ui_settings.dart';
import '../../application/ir_transmitter.dart';
import '../../application/saved_remotes_controller.dart';
import '../../domain/code_set.dart';
import '../../domain/room_presets.dart';
import '../../domain/saved_remote.dart';
import '../../domain/tv_remote_template.dart';
import '../shared/glass.dart';
import '../shared/ir_hardware_banner.dart';
import '../shared/remote_screen_chrome.dart';
import '../shared/remote_screen_support.dart';
import '../shared/setup_step_indicator.dart';
import 'tv_more_sheet.dart';
import 'tv_remote_controls.dart';
import 'tv_remote_slab.dart';

/// Redesigned TV remote: a glass app bar and device header over an ambient
/// gradient, a physical remote slab with a 3D metal D-pad and rocker switches,
/// an IR LED that blinks on every send, and a glass "More" sheet.
///
/// All IR logic, missing-code hiding, hold-to-repeat, save flow and setup
/// behaviour are unchanged from the previous TV remote.
class TvRemoteScreen extends ConsumerStatefulWidget {
  const TvRemoteScreen({
    super.key,
    required this.codeSet,
    this.savedRemote,
    this.offerSave = false,
    this.heroTag,
  });

  final CodeSet codeSet;

  /// Non-null when opened from a saved Home card.
  final SavedRemote? savedRemote;

  /// True when arriving from the setup wizard: offer the save sheet
  /// immediately and show the step 4 indicator.
  final bool offerSave;

  /// Shared Hero tag with the originating Home device card, when opened from
  /// a saved remote. Null for the unsaved setup flow.
  final Object? heroTag;

  @override
  ConsumerState<TvRemoteScreen> createState() => _TvRemoteScreenState();
}

class _TvRemoteScreenState extends ConsumerState<TvRemoteScreen>
    with TickerProviderStateMixin {
  bool _isSending = false;
  String? _sendingActionId;
  String? _sendError;
  String? _lastNotifiedError;

  late final AnimationController _entrance;
  late final AnimationController _led;
  late final TiltMotion _tilt;

  String get _defaultName => '${widget.codeSet.brand} TV';

  @override
  void initState() {
    super.initState();
    final settings = ref.read(uiSettingsProvider);
    _tilt = TiltMotion(enabled: settings.motionEnabled);
    _led = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 560),
    );
    _entrance = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 760),
      value: settings.motionEnabled ? 0 : 1,
    );
    if (settings.motionEnabled) {
      _entrance.forward();
    }
    if (widget.offerSave && widget.savedRemote == null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) {
          return;
        }
        _openSaveSheet();
      });
    }
  }

  @override
  void dispose() {
    _entrance.dispose();
    _led.dispose();
    _tilt.dispose();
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

  void _blinkIrLed() {
    _led.stop();
    _led.forward(from: 0);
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

    // Blink immediately and start the native send without waiting for any
    // animation to finish.
    _blinkIrLed();
    setState(() {
      _isSending = true;
      _sendingActionId = actionId;
      _sendError = null;
    });

    try {
      await ref.read(irTransmitterProvider).send(signal);
      _lastNotifiedError = null;
    } on IrSendException catch (error) {
      if (mounted) {
        setState(() => _sendError = error.message);
        if (_lastNotifiedError != error.message) {
          _lastNotifiedError = error.message;
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Couldn’t send IR: ${error.message}')),
          );
        }
      }
    } on Object {
      if (mounted) {
        const message = 'The IR emitter could not send the signal.';
        setState(() => _sendError = message);
        if (_lastNotifiedError != message) {
          _lastNotifiedError = message;
          ScaffoldMessenger.of(context)
              .showSnackBar(const SnackBar(content: Text(message)));
        }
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

  Future<void> _openMoreSheet({
    required bool canSend,
    required List<String> sheetActions,
  }) async {
    await showGlassSheet<void>(
      context: context,
      builder: (_) => TvMoreSheet(
        codeSet: widget.codeSet,
        accent: widget.codeSet.category.accent,
        canSend: canSend,
        sheetActions: sheetActions,
        onSend: _sendAction,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(uiSettingsProvider);
    final shaderAsync = ref.watch(remoteBodyShaderProvider);
    ref.listen<UiSettings>(uiSettingsProvider, (previous, next) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          _tilt.setEnabled(next.motionEnabled);
        }
      });
    });

    final dark = Theme.of(context).brightness == Brightness.dark;
    final codeSet = widget.codeSet;
    final category = codeSet.category;
    final accent = category.accent;
    final currentSaved = _resolveSaved(watch: true);
    final displayName = currentSaved?.name ?? _defaultName;
    final canSend = ref.watch(irHasEmitterProvider);
    final showSetupStep = widget.offerSave && widget.savedRemote == null;
    final sheetActions = TvRemoteTemplate.sheetActionsFor(codeSet);
    final missing = TvRemoteTemplate.missingNotableActions(codeSet);
    final shader = settings.motionEnabled ? shaderAsync.value : null;
    final tilt = settings.motionEnabled ? _tilt : null;
    final bottomInset = MediaQuery.paddingOf(context).bottom;
    final topInset = MediaQuery.paddingOf(context).top + kToolbarHeight + 8;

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
                key: const Key('remote-ambient-backdrop'),
                painter: AmbientBackdropPainter(
                  accentColor: accent,
                  dark: dark,
                  flatMode: settings.flatMode,
                  tilt: tilt,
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
                      _StaggeredReveal(
                        animation: _entrance,
                        interval: const Interval(
                          0.0,
                          0.55,
                          curve: Curves.easeOutCubic,
                        ),
                        offsetY: 14,
                        child: RemoteDeviceHeader(
                          category: category,
                          displayName: displayName,
                          subtitle: '${codeSet.brand} · ${codeSet.model}',
                          meta: currentSaved != null
                              ? (currentSaved.room.isEmpty
                                    ? 'No room'
                                    : currentSaved.room)
                              : 'Tested code set · not saved yet',
                          accent: accent,
                          isSending: _isSending,
                          heroTag: widget.heroTag,
                          heroEnabled: settings.motionEnabled,
                        ),
                      ),
                      const SizedBox(height: 10),
                      const IrHardwareBanner(),
                      if (_sendError != null) ...[
                        const SizedBox(height: 10),
                        RemoteSendErrorCard(
                          key: const Key('remote-send-error'),
                          message: _sendError!,
                          showIcon: true,
                        ),
                      ],
                      const SizedBox(height: 12),
                      Center(
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 360),
                          child: _StaggeredReveal(
                            animation: _entrance,
                            interval: const Interval(
                              0.12,
                              0.88,
                              curve: Curves.easeOutCubic,
                            ),
                            offsetY: 28,
                            child: TvRemoteSlab(
                              brand: codeSet.brand,
                              accentColor: accent,
                              ledBlink: _led,
                              flatMode: settings.flatMode,
                              tilt: tilt,
                              shader: shader,
                              child: TvRemotePad(
                                codeSet: codeSet,
                                accentColor: accent,
                                canSend: canSend,
                                sendingActionId: _sendingActionId,
                                sheetActions: sheetActions,
                                onSend: _sendAction,
                                onMore: () => _openMoreSheet(
                                  canSend: canSend,
                                  sheetActions: sheetActions,
                                ),
                              ),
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
                  _StaggeredReveal(
                    animation: _entrance,
                    interval: const Interval(
                      0.28,
                      0.95,
                      curve: Curves.easeOutCubic,
                    ),
                    offsetY: 18,
                    child: Padding(
                      padding: EdgeInsets.fromLTRB(16, 4, 16, 10 + bottomInset),
                      child: GlassPanel(
                        padding: const EdgeInsets.all(7),
                        borderRadius: 26,
                        blur: 18,
                        shadows: true,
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
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _StaggeredReveal extends StatelessWidget {
  const _StaggeredReveal({
    required this.animation,
    required this.interval,
    required this.offsetY,
    required this.child,
  });

  final Animation<double> animation;
  final Interval interval;
  final double offsetY;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: animation,
      child: child,
      builder: (context, child) {
        final t = interval.transform(animation.value.clamp(0.0, 1.0));
        return Opacity(
          opacity: t.clamp(0.0, 1.0),
          child: Transform.translate(
            offset: Offset(0, (1 - t) * offsetY),
            child: child,
          ),
        );
      },
    );
  }
}
