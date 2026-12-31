import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/ir/ac/ac_state.dart';
import '../../../../core/settings/ui_settings.dart';
import '../../application/ir_transmitter.dart';
import '../../application/saved_remotes_controller.dart';
import '../../domain/code_set.dart';
import '../../domain/room_presets.dart';
import '../../domain/saved_remote.dart';
import '../shared/glass.dart';
import '../shared/ir_hardware_banner.dart';
import '../shared/remote_button.dart';
import '../shared/remote_screen_chrome.dart';
import '../shared/remote_screen_support.dart';
import '../shared/setup_step_indicator.dart';
import 'ac_lcd_display.dart';
import 'ac_temperature_dial.dart';

/// Stateful air-conditioner remote with a glossy LCD, rotating temperature
/// dial and full-state commands for the selected brand profile.
class AcRemoteScreen extends ConsumerStatefulWidget {
  const AcRemoteScreen({
    super.key,
    required this.codeSet,
    this.savedRemote,
    this.offerSave = false,
    this.heroTag,
    this.initialAcState,
  });

  final CodeSet codeSet;
  final SavedRemote? savedRemote;
  final bool offerSave;
  final Object? heroTag;

  /// State already reached during setup testing (for example power on with
  /// temperature +1 after the confirmation test).
  final AcState? initialAcState;

  @override
  ConsumerState<AcRemoteScreen> createState() => _AcRemoteScreenState();
}

class _AcRemoteScreenState extends ConsumerState<AcRemoteScreen> {
  late AcState _state;
  late AcState _lastSentState;
  bool _isSending = false;
  String? _sendError;

  String get _defaultName => '${widget.codeSet.brand} AC';

  @override
  void initState() {
    super.initState();
    final initial = widget.initialAcState ?? const AcState.initial();
    _state = initial;
    _lastSentState = initial;
    if (widget.offerSave && widget.savedRemote == null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          _openSaveSheet();
        }
      });
    }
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

  Future<void> _applyState(AcState next) async {
    if (_isSending) {
      return;
    }
    final profile = widget.codeSet.acProfile;
    if (profile == null) {
      return;
    }
    final canSend = ref.read(irHasEmitterProvider);
    if (!canSend) {
      // Keep the on-screen state usable even without an emitter, but skip
      // encoding a frame that can never be sent.
      setState(() {
        _state = next;
        _sendError = 'No IR emitter is available, so the settings changed on screen only.';
      });
      return;
    }
    final previous = _lastSentState;
    final signal = profile.encodeState(next, previousState: previous);
    setState(() {
      _state = next;
      _sendError = null;
      _isSending = true;
    });
    try {
      await ref.read(irTransmitterProvider).send(signal);
      _lastSentState = next;
    } on IrSendException catch (error) {
      if (mounted) {
        setState(() => _sendError = error.message);
      }
    } on Object {
      if (mounted) {
        setState(() {
          _sendError = 'The IR emitter could not send the AC state.';
        });
      }
    } finally {
      if (mounted) {
        setState(() => _isSending = false);
      }
    }
  }

  void _previewTemperature(int temperatureC) {
    if (_state.temperatureC == temperatureC) {
      return;
    }
    setState(() {
      _state = _state.copyWith(temperatureC: temperatureC);
    });
  }

  void _commitTemperature() {
    final next = _state.copyWith(power: true);
    _applyState(next);
  }

  void _changeTemperature(int delta) {
    final next = _state.copyWith(
      power: true,
      temperatureC: _state.temperatureC + delta,
    );
    _applyState(next);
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
    final colors = theme.colorScheme;
    final dark = theme.brightness == Brightness.dark;
    final codeSet = widget.codeSet;
    final category = codeSet.category;
    final accent = category.accent;
    final currentSaved = _resolveSaved(watch: true);
    final displayName = currentSaved?.name ?? _defaultName;
    final canSend = ref.watch(irHasEmitterProvider);
    final showSetupStep = widget.offerSave && widget.savedRemote == null;
    final bottomInset = MediaQuery.paddingOf(context).bottom;
    final topInset = MediaQuery.paddingOf(context).top + kToolbarHeight + 8;
    final profile = codeSet.acProfile;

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
                  accentColor: accent,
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
                    padding: EdgeInsets.fromLTRB(16, topInset, 16, 24),
                    children: [
                      if (showSetupStep) ...[
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 6),
                          child: SetupStepIndicator(
                            currentStep: 3,
                            accentColor: accent,
                          ),
                        ),
                        const SizedBox(height: 10),
                      ],
                      RemoteDeviceHeader(
                        category: category,
                        displayName: displayName,
                        subtitle: '${codeSet.brand} · ${codeSet.model}',
                        meta: currentSaved != null
                            ? currentSaved.room
                            : 'Tested state · not saved yet',
                        accent: accent,
                        isSending: _isSending,
                        heroTag: widget.heroTag,
                        heroEnabled: settings.motionEnabled,
                      ),
                      const SizedBox(height: 12),
                      const IrHardwareBanner(),
                      if (_sendError != null) ...[
                        const SizedBox(height: 10),
                        RemoteSendErrorCard(
                          key: const Key('ac-send-error'),
                          message: _sendError!,
                        ),
                      ],
                      const SizedBox(height: 14),
                      GlassPanel(
                        padding: const EdgeInsets.all(14),
                        borderRadius: 28,
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.center,
                          children: [
                            Expanded(
                              child: AcLcdDisplay(
                                state: _state,
                                accentColor: accent,
                                flatMode: settings.flatMode,
                              ),
                            ),
                            const SizedBox(width: 12),
                            RemoteButton(
                              key: const Key('ac-power'),
                              label: 'Power',
                              semanticLabel: 'Power',
                              icon: Icons.power_settings_new_rounded,
                              accentColor: accent,
                              size: 76,
                              emphasized: _state.power,
                              isBusy: _isSending,
                              onPressed: canSend
                                  ? () => _applyState(
                                      _state.copyWith(power: !_state.power),
                                    )
                                  : null,
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 18),
                      Center(
                        child: TemperatureDial(
                          key: const Key('ac-temp-dial'),
                          temperatureC: _state.temperatureC,
                          accentColor: accent,
                          enabled: canSend,
                          flatMode: settings.flatMode,
                          onChanged: _previewTemperature,
                          onChangeEnd: _commitTemperature,
                          onStepDown: () => _changeTemperature(-1),
                          onStepUp: () => _changeTemperature(1),
                          stepDownKey: const Key('ac-temp-down'),
                          stepUpKey: const Key('ac-temp-up'),
                        ),
                      ),
                      const SizedBox(height: 18),
                      _ControlSection(
                        title: 'Mode',
                        child: Wrap(
                          alignment: WrapAlignment.center,
                          spacing: 10,
                          runSpacing: 10,
                          children: [
                            for (final mode in AcMode.values)
                              RemoteButton(
                                key: Key('ac-mode-${mode.name}'),
                                label: mode.label,
                                semanticLabel: '${mode.label} mode',
                                icon: switch (mode) {
                                  AcMode.cool => Icons.ac_unit_rounded,
                                  AcMode.dry => Icons.water_drop_rounded,
                                  AcMode.fan => Icons.air_rounded,
                                  AcMode.auto => Icons.autorenew_rounded,
                                },
                                accentColor: accent,
                                size: 64,
                                emphasized: _state.mode == mode,
                                onPressed: canSend
                                    ? () => _applyState(
                                        _state.copyWith(
                                          power: true,
                                          mode: mode,
                                        ),
                                      )
                                    : null,
                              ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 14),
                      _ControlSection(
                        title: 'Fan speed',
                        child: Wrap(
                          alignment: WrapAlignment.center,
                          spacing: 10,
                          runSpacing: 10,
                          children: [
                            for (final fan in AcFanSpeed.values)
                              RemoteButton(
                                key: Key('ac-fan-${fan.name}'),
                                label: fan.label,
                                semanticLabel: '${fan.label} fan speed',
                                accentColor: accent,
                                size: 60,
                                borderRadius: 18,
                                showLabel: true,
                                emphasized: _state.fan == fan,
                                onPressed: canSend
                                    ? () => _applyState(
                                        _state.copyWith(power: true, fan: fan),
                                      )
                                    : null,
                              ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 14),
                      _ControlSection(
                        title: 'Comfort',
                        child: Wrap(
                          alignment: WrapAlignment.center,
                          spacing: 10,
                          runSpacing: 10,
                          children: [
                            RemoteButton(
                              key: const Key('ac-swing'),
                              label: 'Swing',
                              semanticLabel: 'Vertical swing',
                              icon: Icons.swap_vert_rounded,
                              accentColor: accent,
                              size: 66,
                              emphasized: _state.swing,
                              onPressed:
                                  canSend && (profile?.supportsSwing ?? false)
                                  ? () => _applyState(
                                      _state.copyWith(
                                        power: true,
                                        swing: !_state.swing,
                                      ),
                                    )
                                  : null,
                            ),
                            RemoteButton(
                              key: const Key('ac-sleep'),
                              label: 'Sleep',
                              semanticLabel: 'Sleep',
                              icon: Icons.bedtime_rounded,
                              accentColor: accent,
                              size: 66,
                              emphasized: _state.sleep,
                              onPressed:
                                  canSend && (profile?.supportsSleep ?? false)
                                  ? () => _applyState(
                                      _state.copyWith(
                                        power: true,
                                        sleep: !_state.sleep,
                                      ),
                                    )
                                  : null,
                            ),
                            RemoteButton(
                              key: const Key('ac-turbo'),
                              label: 'Turbo',
                              semanticLabel: 'Turbo',
                              icon: Icons.bolt_rounded,
                              accentColor: accent,
                              size: 66,
                              emphasized: _state.turbo,
                              onPressed:
                                  canSend && (profile?.supportsTurbo ?? false)
                                  ? () => _applyState(
                                      _state.copyWith(
                                        power: true,
                                        turbo: !_state.turbo,
                                      ),
                                    )
                                  : null,
                            ),
                            RemoteButton(
                              key: const Key('ac-timer'),
                              label: _state.timerHours == 0
                                  ? 'Timer off'
                                  : 'Timer ${_state.timerHours}h',
                              semanticLabel:
                                  'Off timer ${_state.timerHours == 0 ? 'off' : '${_state.timerHours} hours'}',
                              icon: Icons.timer_outlined,
                              accentColor: accent,
                              size: 72,
                              emphasized: _state.timerHours != 0,
                              onPressed: canSend
                                  ? () => _applyState(
                                      _state.copyWith(
                                        power: true,
                                        timerHours: _state.nextTimerHours,
                                      ),
                                    )
                                  : null,
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 12),
                      Center(
                        child: Text(
                          'Every command sends the complete state (${profile?.label ?? 'AC profile'}).',
                          textAlign: TextAlign.center,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: colors.onSurfaceVariant,
                          ),
                        ),
                      ),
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

class _ControlSection extends StatelessWidget {
  const _ControlSection({required this.title, required this.child});

  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return GlassPanel(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 16),
      borderRadius: 24,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: theme.textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.w800,
              letterSpacing: -0.1,
            ),
          ),
          const SizedBox(height: 10),
          SizedBox(width: double.infinity, child: child),
        ],
      ),
    );
  }
}
