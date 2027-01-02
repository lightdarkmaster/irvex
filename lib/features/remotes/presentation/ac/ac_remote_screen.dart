import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../app/theme/design_tokens.dart';
import '../../../../core/ir/ac/ac_state.dart';
import '../../../../core/settings/ui_settings.dart';
import '../../application/ir_transmitter.dart';
import '../../application/saved_remotes_controller.dart';
import '../../domain/code_set.dart';
import '../../domain/room_presets.dart';
import '../../domain/saved_remote.dart';
import '../shared/category_visuals.dart';
import '../shared/glass.dart';
import '../shared/ir_hardware_banner.dart';
import '../shared/remote_button.dart';
import '../shared/remote_settings_sheet.dart';
import '../shared/save_remote_sheet.dart';
import '../shared/setup_step_indicator.dart';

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

  Future<void> _applyState(AcState next) async {
    if (_isSending) {
      return;
    }
    final profile = widget.codeSet.acProfile;
    if (profile == null) {
      return;
    }
    final previous = _lastSentState;
    final signal = profile.encodeState(next, previousState: previous);
    final canSend = ref.read(irCapabilitiesProvider).value?.hasEmitter ?? false;
    setState(() {
      _state = next;
      _sendError = null;
      if (canSend) {
        _isSending = true;
      } else {
        _sendError = 'No IR emitter is available, so the settings changed on screen only.';
      }
    });
    if (!canSend) {
      return;
    }
    try {
      await ref.read(irTransmitterProvider).send(signal);
      _lastSentState = next;
    } on IrSendException catch (error) {
      if (mounted) {
        setState(() => _sendError = error.message);
      }
    } catch (error) {
      if (mounted) {
        setState(() {
          _sendError = 'The IR emitter could not send the AC state: $error';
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

  Future<void> _toggleFavorite(SavedRemote remote) async {
    try {
      await ref.read(savedRemotesProvider.notifier).toggleFavorite(remote.id);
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
        initialName: existing?.name ?? _defaultName,
        initialRoom: existing?.room ?? roomPresets.first,
        initialFavorite: existing?.isFavorite ?? false,
        accentColor: widget.codeSet.category.accent,
        brand: widget.codeSet.brand,
        model: widget.codeSet.model,
        isEditing: existing != null,
      ),
    );
    if (result == null || !mounted) {
      return;
    }
    final remote = SavedRemote(
      id: existing?.id ?? 'remote-${DateTime.now().microsecondsSinceEpoch}',
      name: result.name,
      category: widget.codeSet.category,
      brand: widget.codeSet.brand,
      model: widget.codeSet.model,
      codeSetId: widget.codeSet.id,
      room: result.room,
      isFavorite: result.isFavorite,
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
    final settings = ref.watch(
      uiSettingsProvider.select(
        (settings) => (
          flatMode: settings.flatMode,
          motionEnabled: settings.motionEnabled,
        ),
      ),
    );
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final dark = theme.brightness == Brightness.dark;
    final codeSet = widget.codeSet;
    final category = codeSet.category;
    final accent = category.accent;
    final currentSaved = _resolveSaved(watch: true);
    final displayName = currentSaved?.name ?? _defaultName;
    final canSend =
        ref.watch(irCapabilitiesProvider).value?.hasEmitter ?? false;
    final showSetupStep = widget.offerSave && widget.savedRemote == null;
    final bottomInset = MediaQuery.paddingOf(context).bottom;
    final topInset = MediaQuery.paddingOf(context).top + kToolbarHeight + 8;
    final profile = codeSet.acProfile;

    final glassFill = settings.flatMode
        ? AppColors.flatGlassFill(theme.brightness)
        : AppColors.glassFill(theme.brightness);
    final appBarFill = Container(
      decoration: BoxDecoration(
        color: glassFill,
        border: Border(
          bottom: BorderSide(
            color: settings.flatMode
                ? colors.outlineVariant
                : AppColors.glassBorder(theme.brightness),
            width: 0.7,
          ),
        ),
      ),
    );

    final emblem = CategoryIconBubble(
      category: category,
      size: AppSizes.iconContainerMd,
      filled: true,
    );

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
            letterSpacing: -0.3,
            color: colors.onSurface,
          ),
        ),
        flexibleSpace: ClipRect(
          child: settings.flatMode
              ? appBarFill
              : BackdropFilter.grouped(
                  filter: ui.ImageFilter.blur(
                    sigmaX: AppEffects.glassBlur,
                    sigmaY: AppEffects.glassBlur,
                    tileMode: TileMode.mirror,
                  ),
                  child: appBarFill,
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
                    padding: EdgeInsets.fromLTRB(AppSpacing.s16, topInset, AppSpacing.s16, AppSpacing.s24),
                    children: [
                      if (showSetupStep) ...[
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.s8),
                          child: SetupStepIndicator(
                            currentStep: 3,
                            accentColor: accent,
                          ),
                        ),
                        const SizedBox(height: AppSpacing.s8),
                      ],
                      GlassPanel(
                        padding: const EdgeInsets.all(AppSpacing.s16),
                        child: Row(
                          children: [
                            if (widget.heroTag != null)
                              HeroMode(
                                enabled: settings.motionEnabled,
                                child: Hero(
                                  tag: widget.heroTag!,
                                  child: Material(
                                    type: MaterialType.transparency,
                                    child: emblem,
                                  ),
                                ),
                              )
                            else
                              emblem,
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
                                    '${codeSet.brand} · ${codeSet.model}',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: theme.textTheme.bodySmall?.copyWith(
                                      color: colors.onSurfaceVariant,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  const SizedBox(height: AppSpacing.s8),
                                  Text(
                                    currentSaved != null
                                        ? currentSaved.room
                                        : 'Tested state · not saved yet',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: theme.textTheme.labelSmall?.copyWith(
                                      color: colors.onSurfaceVariant,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            AnimatedSwitcher(
                              duration: AppMotion.fast,
                              child: _isSending
                                  ? Container(
                                      key: const Key(
                                        'remote-sending-indicator',
                                      ),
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
                                            width:
                                                AppSizes.iconContainerSm * 0.32,
                                            height:
                                                AppSizes.iconContainerSm * 0.32,
                                            child: CircularProgressIndicator(
                                              strokeWidth: 2,
                                              color: category.onAccent,
                                            ),
                                          ),
                                          const SizedBox(width: AppSpacing.s8),
                                          Text(
                                            'IR sending',
                                            style: theme.textTheme.labelMedium
                                                ?.copyWith(
                                                  color: category.onAccent,
                                                  fontWeight: FontWeight.w800,
                                                ),
                                          ),
                                        ],
                                      ),
                                    )
                                  : const SizedBox.shrink(),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: AppSpacing.s16),
                      const IrHardwareBanner(),
                      if (_sendError != null) ...[
                        const SizedBox(height: AppSpacing.s8),
                        Container(
                          key: const Key('ac-send-error'),
                          padding: const EdgeInsets.all(AppSpacing.s16),
                          decoration: BoxDecoration(
                            color: colors.errorContainer,
                            borderRadius: BorderRadius.circular(AppRadii.md),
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
                      GlassPanel(
                        padding: const EdgeInsets.all(AppSpacing.s16),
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
                            const SizedBox(width: AppSpacing.s16),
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
                      const SizedBox(height: AppSpacing.s16),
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
                      const SizedBox(height: AppSpacing.s16),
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
                      const SizedBox(height: AppSpacing.s16),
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
                      const SizedBox(height: AppSpacing.s16),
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
                      const SizedBox(height: AppSpacing.s16),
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
                            foregroundColor: category.onAccent,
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

class _ControlSection extends StatelessWidget {
  const _ControlSection({required this.title, required this.child});

  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return GlassPanel(
      padding: const EdgeInsets.all(AppSpacing.s16),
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
          const SizedBox(height: AppSpacing.s8),
          SizedBox(width: double.infinity, child: child),
        ],
      ),
    );
  }
}

/// Glossy LCD-style display of the complete AC state.
class AcLcdDisplay extends StatelessWidget {
  const AcLcdDisplay({
    super.key,
    required this.state,
    required this.accentColor,
    required this.flatMode,
  });

  final AcState state;
  final Color accentColor;
  final bool flatMode;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final display = Container(
      key: const Key('ac-lcd'),
      foregroundDecoration: BoxDecoration(
        borderRadius: BorderRadius.circular(AppRadii.md),
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.18),
          width: 0.9,
        ),
      ),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(AppRadii.md),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: flatMode
              ? const [Color(0xFF0B1A20), Color(0xFF0B1A20)]
              : const [Color(0xFF12303A), Color(0xFF0A1B22), Color(0xFF061116)],
        ),
        boxShadow: flatMode
            ? null
            : const [
                BoxShadow(
                  color: Color(0x66000000),
                  blurRadius: 18,
                  offset: Offset(0, 8),
                ),
              ],
      ),
      clipBehavior: Clip.antiAlias,
      child: CustomPaint(
        painter: flatMode ? null : _LcdGlossPainter(accentColor: accentColor),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(AppSpacing.s16, AppSpacing.s16, AppSpacing.s16, AppSpacing.s16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.s8,
                      vertical: AppSpacing.s8,
                    ),
                    decoration: BoxDecoration(
                      color: state.power
                          ? accentColor.withValues(alpha: 0.24)
                          : Colors.white.withValues(alpha: 0.08),
                      borderRadius: BorderRadius.circular(AppRadii.pill),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 6,
                          height: 6,
                          decoration: BoxDecoration(
                            color: state.power
                                ? const Color(0xFF7CFFCB)
                                : Colors.white.withValues(alpha: 0.35),
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: AppSpacing.s8),
                        Text(
                          state.power ? 'ON' : 'OFF',
                          style: AppTypography.label.copyWith(
                            color: Colors.white,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 1.2,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: AppSpacing.s8),
                  Expanded(
                    child: Text(
                      state.mode.label.toUpperCase(),
                      textAlign: TextAlign.end,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.label.copyWith(
                        color: Colors.white.withValues(alpha: 0.82),
                        fontWeight: FontWeight.w800,
                        letterSpacing: 1.4,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.s8),
              Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Flexible(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(
                        '${state.temperatureC}°',
                        key: const Key('ac-lcd-temperature'),
                        style: theme.textTheme.displayMedium?.copyWith(
                          color: const Color(0xFFE9FBFF),
                          fontWeight: FontWeight.w800,
                          letterSpacing: -2,
                          height: 0.95,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.s8),
                  Padding(
                    padding: const EdgeInsets.only(bottom: AppSpacing.s8),
                    child: Text(
                      state.fan.label,
                      style: AppTypography.label.copyWith(
                        color: accentColor,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.s8),
              Wrap(
                spacing: 6,
                runSpacing: 5,
                children: [
                  _LcdTag(
                    label: 'Swing',
                    active: state.swing,
                    accentColor: accentColor,
                  ),
                  _LcdTag(
                    label: state.timerHours == 0
                        ? 'Timer off'
                        : 'Timer ${state.timerHours}h',
                    active: state.timerHours > 0,
                    accentColor: accentColor,
                  ),
                  _LcdTag(
                    label: 'Sleep',
                    active: state.sleep,
                    accentColor: accentColor,
                  ),
                  _LcdTag(
                    label: 'Turbo',
                    active: state.turbo,
                    accentColor: accentColor,
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
    return display;
  }
}

class _LcdTag extends StatelessWidget {
  const _LcdTag({
    required this.label,
    required this.active,
    required this.accentColor,
  });

  final String label;
  final bool active;
  final Color accentColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.s8,
        vertical: AppSpacing.s8,
      ),
      decoration: BoxDecoration(
        color: active
            ? accentColor.withValues(alpha: 0.26)
            : Colors.white.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(AppRadii.sm),
        border: Border.all(
          color: active
              ? accentColor.withValues(alpha: 0.55)
              : Colors.white.withValues(alpha: 0.09),
          width: 0.7,
        ),
      ),
      child: Text(
        label,
        style: AppTypography.label.copyWith(
          color: Colors.white.withValues(alpha: active ? 0.96 : 0.46),
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

class _LcdGlossPainter extends CustomPainter {
  _LcdGlossPainter({required this.accentColor});

  final Color accentColor;

  @override
  void paint(Canvas canvas, Size size) {
    // Glossy curved reflection, lit from the top-left.
    final gloss = Path()
      ..moveTo(0, 0)
      ..lineTo(size.width * 0.72, 0)
      ..quadraticBezierTo(
        size.width * 0.46,
        size.height * 0.62,
        0,
        size.height * 0.82,
      )
      ..close();
    canvas.drawPath(
      gloss,
      Paint()
        ..shader = ui.Gradient.linear(
          Offset.zero,
          Offset(size.width * 0.7, size.height * 0.8),
          [
            Colors.white.withValues(alpha: 0.16),
            Colors.white.withValues(alpha: 0.015),
          ],
        ),
    );
    // Subtle accent glow from the lower-right edge.
    canvas.drawCircle(
      Offset(size.width * 0.92, size.height * 0.95),
      size.shortestSide * 0.55,
      Paint()
        ..shader = ui.Gradient.radial(
          Offset(size.width * 0.92, size.height * 0.95),
          size.shortestSide * 0.55,
          [accentColor.withValues(alpha: 0.18), Colors.transparent],
        ),
    );
    // Faint scanline highlight across the top edge.
    canvas.drawLine(
      Offset(10, 1.4),
      Offset(size.width - 10, 1.4),
      Paint()
        ..strokeWidth = 1.2
        ..color = Colors.white.withValues(alpha: 0.24),
    );
  }

  @override
  bool shouldRepaint(covariant _LcdGlossPainter oldDelegate) =>
      oldDelegate.accentColor != accentColor;
}

/// Rotating temperature dial with discrete +/- buttons for accessibility.
class TemperatureDial extends StatefulWidget {
  const TemperatureDial({
    super.key,
    required this.temperatureC,
    required this.accentColor,
    required this.enabled,
    required this.flatMode,
    required this.onChanged,
    required this.onChangeEnd,
    required this.onStepDown,
    required this.onStepUp,
    this.stepDownKey,
    this.stepUpKey,
  });

  final int temperatureC;
  final Color accentColor;
  final bool enabled;
  final bool flatMode;
  final ValueChanged<int> onChanged;
  final VoidCallback onChangeEnd;
  final VoidCallback onStepDown;
  final VoidCallback onStepUp;
  final Key? stepDownKey;
  final Key? stepUpKey;

  static const double size = 176;
  static const double startAngle = -225 * math.pi / 180; // -225°
  static const double sweepAngle = 270 * math.pi / 180; // 270°

  @override
  State<TemperatureDial> createState() => _TemperatureDialState();
}

class _TemperatureDialState extends State<TemperatureDial> {
  bool _dragging = false;

  int _temperatureFor(Offset local) {
    final center = const Offset(
      TemperatureDial.size / 2,
      TemperatureDial.size / 2,
    );
    final vector = local - center;
    var angle = math.atan2(vector.dy, vector.dx);
    var delta = (angle - TemperatureDial.startAngle) % (2 * math.pi);
    double t;
    if (delta <= TemperatureDial.sweepAngle) {
      t = delta / TemperatureDial.sweepAngle;
    } else {
      // In the open gap at the bottom: snap to the nearest end.
      final toEnd = delta - TemperatureDial.sweepAngle;
      final toStart = 2 * math.pi - delta;
      t = toEnd < toStart ? 1.0 : 0.0;
    }
    t = t.clamp(0.0, 1.0);
    return (AcState.minTemperatureC +
            (t * (AcState.maxTemperatureC - AcState.minTemperatureC)).round())
        .clamp(AcState.minTemperatureC, AcState.maxTemperatureC);
  }

  void _updateFromLocal(Offset local) {
    if (!widget.enabled) {
      return;
    }
    final temperature = _temperatureFor(local);
    if (temperature != widget.temperatureC) {
      HapticFeedback.selectionClick();
      widget.onChanged(temperature);
    }
  }

  void _endDrag() {
    if (_dragging) {
      _dragging = false;
      if (widget.enabled) {
        widget.onChangeEnd();
      }
    }
  }

  void _stepBy(int delta) {
    if (!widget.enabled) {
      return;
    }
    final next = (widget.temperatureC + delta).clamp(
      AcState.minTemperatureC,
      AcState.maxTemperatureC,
    );
    if (next == widget.temperatureC) {
      return;
    }
    widget.onChanged(next);
    // The parent commits after the previewed value has been laid out.
    WidgetsBinding.instance.addPostFrameCallback((_) => widget.onChangeEnd());
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Semantics(
      slider: true,
      enabled: widget.enabled,
      label: 'Temperature',
      value: '${widget.temperatureC} degrees Celsius',
      increasedValue:
          '${(widget.temperatureC + 1).clamp(AcState.minTemperatureC, AcState.maxTemperatureC)} degrees Celsius',
      decreasedValue:
          '${(widget.temperatureC - 1).clamp(AcState.minTemperatureC, AcState.maxTemperatureC)} degrees Celsius',
      onIncrease: widget.enabled ? () => _stepBy(1) : null,
      onDecrease: widget.enabled ? () => _stepBy(-1) : null,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              RemoteButton(
                key: widget.stepDownKey,
                label: 'Temp −',
                semanticLabel: 'Decrease temperature',
                icon: Icons.remove_rounded,
                accentColor: widget.accentColor,
                size: 48,
                showLabel: false,
                onPressed: widget.enabled
                    ? () async {
                        _stepBy(-1);
                      }
                    : null,
              ),
              const SizedBox(width: AppSpacing.s8),
              GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTapDown: (details) {
                  _dragging = true;
                  _updateFromLocal(details.localPosition);
                },
                onTapUp: (_) => _endDrag(),
                onTapCancel: _endDrag,
                onPanStart: (details) {
                  _dragging = true;
                  _updateFromLocal(details.localPosition);
                },
                onPanUpdate: (details) =>
                    _updateFromLocal(details.localPosition),
                onPanEnd: (_) => _endDrag(),
                onPanCancel: _endDrag,
                child: RepaintBoundary(
                  child: SizedBox(
                    width: TemperatureDial.size,
                    height: TemperatureDial.size,
                    child: CustomPaint(
                      painter: _TemperatureDialPainter(
                        temperatureC: widget.temperatureC,
                        accentColor: widget.accentColor,
                        flatMode: widget.flatMode,
                        enabled: widget.enabled,
                      ),
                      child: Center(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              '${widget.temperatureC}°',
                              style: theme.textTheme.displaySmall?.copyWith(
                                color: Colors.white,
                                fontWeight: FontWeight.w800,
                                letterSpacing: -1.5,
                              ),
                            ),
                            const SizedBox(height: AppSpacing.s0),
                            Text(
                              'TARGET',
                              style: AppTypography.label.copyWith(
                                color: Colors.white.withValues(alpha: 0.52),
                                fontWeight: FontWeight.w800,
                                letterSpacing: 1.8,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: AppSpacing.s8),
              RemoteButton(
                key: widget.stepUpKey,
                label: 'Temp +',
                semanticLabel: 'Increase temperature',
                icon: Icons.add_rounded,
                accentColor: widget.accentColor,
                size: 48,
                showLabel: false,
                onPressed: widget.enabled
                    ? () async {
                        _stepBy(1);
                      }
                    : null,
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.s0),
          Text(
            'Drag around the dial',
            style: theme.textTheme.labelSmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: AppSpacing.s0),
          ExcludeSemantics(
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 6,
                  height: 6,
                  decoration: BoxDecoration(
                    color: widget.accentColor,
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: AppSpacing.s8),
                Text(
                  '17–30 °C',
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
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

class _TemperatureDialPainter extends CustomPainter {
  _TemperatureDialPainter({
    required this.temperatureC,
    required this.accentColor,
    required this.flatMode,
    required this.enabled,
  });

  final int temperatureC;
  final Color accentColor;
  final bool flatMode;
  final bool enabled;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.width / 2 - 6;
    final rect = Rect.fromCircle(center: center, radius: radius);

    if (!flatMode) {
      canvas.drawCircle(
        center + const Offset(0, 10),
        radius,
        Paint()
          ..color = Colors.black.withValues(alpha: 0.55)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 12),
      );
      canvas.drawCircle(
        center + const Offset(0, 4),
        radius,
        Paint()
          ..color = Colors.black.withValues(alpha: 0.45)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3),
      );
    }

    // Physical dial body.
    final bodyPaint = Paint()
      ..shader = flatMode
          ? null
          : ui.Gradient.linear(
              rect.topLeft,
              rect.bottomRight,
              const [Color(0xFF3C4451), Color(0xFF1A1F27), Color(0xFF0A0D12)],
              const [0.0, 0.55, 1.0],
            )
      ..color = flatMode ? const Color(0xFF171C23) : const Color(0xFF11151B);
    canvas.drawCircle(center, radius, bodyPaint);

    // Inner glass face.
    final faceRadius = radius - 22;
    canvas.drawCircle(
      center,
      faceRadius,
      Paint()
        ..shader = flatMode
            ? null
            : ui.Gradient.radial(
                center - Offset(faceRadius * 0.35, faceRadius * 0.4),
                faceRadius * 1.3,
                const [Color(0xFF1D3040), Color(0xFF0B1722), Color(0xFF050B11)],
                const [0.0, 0.58, 1.0],
              )
        ..color = flatMode ? const Color(0xFF0D131A) : const Color(0xFF0B1722),
    );
    if (!flatMode) {
      canvas.drawCircle(
        center,
        faceRadius,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.2
          ..color = Colors.white.withValues(alpha: 0.1),
      );
    }

    // Tick marks around the 270° sweep.
    final selectedT =
        ((temperatureC - AcState.minTemperatureC) /
                (AcState.maxTemperatureC - AcState.minTemperatureC))
            .clamp(0.0, 1.0);
    final selectedAngle =
        TemperatureDial.startAngle + selectedT * TemperatureDial.sweepAngle;
    for (var i = 0; i <= 13; i++) {
      final t = i / 13;
      final angle = TemperatureDial.startAngle + t * TemperatureDial.sweepAngle;
      final outer =
          center + Offset(math.cos(angle), math.sin(angle)) * (radius - 7);
      final inner =
          center +
          Offset(math.cos(angle), math.sin(angle)) *
              (radius - (i.isEven ? 17 : 13));
      final isSelected = (t - selectedT).abs() < 0.02;
      canvas.drawLine(
        inner,
        outer,
        Paint()
          ..strokeCap = StrokeCap.round
          ..strokeWidth = isSelected ? 3.2 : 1.6
          ..color = isSelected
              ? accentColor
              : Colors.white.withValues(alpha: enabled ? 0.36 : 0.2),
      );
    }

    // Accent progress arc, drawn with a gradient from cool to warm accent.
    final arcPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 4.2
      ..shader = ui.Gradient.sweep(
        center,
        [
          accentColor.withValues(alpha: 0.25),
          accentColor,
          const Color(0xFFFFB36B),
        ],
        const [0.0, 0.55, 0.8],
        TileMode.clamp,
        TemperatureDial.startAngle,
        TemperatureDial.startAngle + TemperatureDial.sweepAngle,
      );
    // Canvas arc angles are measured clockwise from 3 o'clock, matching atan2.
    canvas.drawArc(
      rect,
      TemperatureDial.startAngle,
      selectedT * TemperatureDial.sweepAngle,
      false,
      arcPaint,
    );

    // Knob at the selected temperature.
    final knobCenter =
        center +
        Offset(math.cos(selectedAngle), math.sin(selectedAngle)) *
            (radius - 22);
    if (!flatMode) {
      canvas.drawCircle(
        knobCenter + const Offset(0, 3),
        13,
        Paint()
          ..color = Colors.black.withValues(alpha: 0.5)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3),
      );
    }
    canvas.drawCircle(
      knobCenter,
      12,
      Paint()
        ..shader = flatMode
            ? null
            : ui.Gradient.radial(
                knobCenter - const Offset(3, 4),
                18,
                [
                  Colors.white,
                  Color.lerp(accentColor, Colors.white, 0.35)!,
                  accentColor,
                ],
                const [0.0, 0.45, 1.0],
              )
        ..color = flatMode ? accentColor : accentColor,
    );
    canvas.drawCircle(
      knobCenter,
      12,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..color = Colors.white.withValues(alpha: 0.55),
    );
    canvas.drawCircle(
      knobCenter,
      3.2,
      Paint()..color = Colors.white.withValues(alpha: 0.7),
    );

    if (!flatMode) {
      // Top-left rim highlight.
      canvas.drawArc(
        rect,
        math.pi * 0.82,
        math.pi * 0.52,
        false,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeCap = StrokeCap.round
          ..strokeWidth = 1.5
          ..color = Colors.white.withValues(alpha: 0.32),
      );
    }
  }

  @override
  bool shouldRepaint(covariant _TemperatureDialPainter oldDelegate) {
    return oldDelegate.temperatureC != temperatureC ||
        oldDelegate.accentColor != accentColor ||
        oldDelegate.flatMode != flatMode ||
        oldDelegate.enabled != enabled;
  }
}
