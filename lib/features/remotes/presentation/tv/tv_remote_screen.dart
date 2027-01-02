import 'dart:ui' as ui;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../app/theme/design_tokens.dart';
import '../../../../core/motion/tilt_motion.dart';
import '../../../../core/rendering/remote_shader_provider.dart';
import '../../../../core/settings/ui_settings.dart';
import '../../application/ir_transmitter.dart';
import '../../application/saved_remotes_controller.dart';
import '../../domain/code_set.dart';
import '../../domain/room_presets.dart';
import '../../domain/saved_remote.dart';
import '../../domain/tv_remote_template.dart';
import '../shared/category_visuals.dart';
import '../shared/glass.dart';
import '../shared/ir_hardware_banner.dart';
import '../shared/remote_button.dart';
import '../shared/remote_settings_sheet.dart';
import '../shared/save_remote_sheet.dart';
import '../shared/setup_step_indicator.dart';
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
    with TickerProviderStateMixin, WidgetsBindingObserver {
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
    WidgetsBinding.instance.addObserver(this);
    final settings = ref.read(uiSettingsProvider);
    _tilt = TiltMotion(enabled: settings.motionEnabled);
    _led = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 560),
    );
    _entrance = AnimationController(
      vsync: this,
      duration: AppMotion.entrance,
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
    WidgetsBinding.instance.removeObserver(this);
    _entrance.dispose();
    _led.dispose();
    _tilt.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (!mounted) {
      return;
    }
    final active = state == AppLifecycleState.resumed;
    _tilt.setEnabled(
      active && ref.read(uiSettingsProvider).motionEnabled,
    );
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

  void _blinkIrLed() {
    _led.stop();
    _led.forward(from: 0);
  }

  Future<void> _sendAction(String actionId) async {
    if (_isSending) {
      return;
    }
    final signal = widget.codeSet.signalFor(actionId);
    final canSend = ref.read(irCapabilitiesProvider).value?.hasEmitter ?? false;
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
    } catch (error) {
      if (mounted) {
        final message = 'The IR emitter could not send the signal: $error';
        setState(() => _sendError = message);
        if (_lastNotifiedError != message) {
          _lastNotifiedError = message;
          ScaffoldMessenger.of(context)
              .showSnackBar(SnackBar(content: Text(message)));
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

  Future<void> _toggleFavorite(SavedRemote remote) async {
    try {
      await ref.read(savedRemotesProvider.notifier).toggleFavorite(remote.id);
    } catch (error) {
      if (!mounted) {
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Couldn’t update favorites: $error')),
      );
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
      if (!mounted) {
        return;
      }
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Couldn’t save remote: $error')));
    }
  }

  Future<void> _openMoreSheet({
    required bool canSend,
    required List<String> sheetActions,
  }) async {
    await showGlassSheet<void>(
      context: context,
      builder: (_) => _TvMoreSheet(
        codeSet: widget.codeSet,
        accent: widget.codeSet.category.accent,
        canSend: canSend,
        sheetActions: sheetActions,
        onSend: _sendAction,
      ),
    );
  }

  Future<void> _openSettingsSheet() async {
    await showRemoteSettingsSheet(context);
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
    final sheetActions = TvRemoteTemplate.sheetActionsFor(codeSet);
    final missing = TvRemoteTemplate.missingNotableActions(codeSet);
    final shader = settings.motionEnabled ? shaderAsync.value : null;
    final tilt = settings.motionEnabled ? _tilt : null;
    final bottomInset = MediaQuery.paddingOf(context).bottom;
    final topInset = MediaQuery.paddingOf(context).top + kToolbarHeight + 8;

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
            onPressed: _openSettingsSheet,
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
                    padding: EdgeInsets.fromLTRB(AppSpacing.s16, topInset, AppSpacing.s16, AppSpacing.s24),
                    children: [
                      if (showSetupStep)
                        Padding(
                          padding: const EdgeInsets.all(AppSpacing.s8),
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
                        child: _DeviceHeader(
                          displayName: displayName,
                          codeSet: codeSet,
                          room: currentSaved?.room,
                          isSaved: currentSaved != null,
                          isSending: _isSending,
                          accent: accent,
                          heroTag: widget.heroTag,
                          heroEnabled:
                              !settings.reduceMotion && !settings.flatMode,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.s8),
                      const IrHardwareBanner(),
                      if (_sendError != null) ...[
                        const SizedBox(height: AppSpacing.s8),
                        _SendErrorCard(message: _sendError!),
                      ],
                      const SizedBox(height: AppSpacing.s16),
                      Center(
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 360),
                          child: _StaggeredReveal(
                            animation: _entrance,
                            interval: const Interval(
                              0.08,
                              0.82,
                              curve: Curves.easeOutCubic,
                            ),
                            offsetY: 22,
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
                        const SizedBox(height: AppSpacing.s16),
                        _LimitedCodeSetNote(missing: missing, accent: accent),
                      ],
                    ],
                  ),
                ),
                if (currentSaved == null)
                  _StaggeredReveal(
                    animation: _entrance,
                    interval: const Interval(
                      0.18,
                      0.9,
                      curve: Curves.easeOutCubic,
                    ),
                    offsetY: 14,
                    child: Padding(
                      padding: EdgeInsets.fromLTRB(AppSpacing.s16, AppSpacing.s8, AppSpacing.s16, AppSpacing.s8 + bottomInset),
                      child: GlassPanel(
                        padding: const EdgeInsets.all(AppSpacing.s8),
                        shadows: true,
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

class _DeviceHeader extends StatelessWidget {
  const _DeviceHeader({
    required this.displayName,
    required this.codeSet,
    required this.room,
    required this.isSaved,
    required this.isSending,
    required this.accent,
    required this.heroTag,
    required this.heroEnabled,
  });

  final String displayName;
  final CodeSet codeSet;
  final String? room;
  final bool isSaved;
  final bool isSending;
  final Color accent;
  final Object? heroTag;
  final bool heroEnabled;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final category = codeSet.category;
    final emblem = CategoryIconBubble(
      category: category,
      size: AppSizes.iconContainerMd,
      filled: true,
    );
    final headerEmblem = heroTag == null
        ? emblem
        : HeroMode(
            enabled: heroEnabled,
            child: Hero(
              tag: heroTag!,
              child: Material(type: MaterialType.transparency, child: emblem),
            ),
          );

    return GlassPanel(
      padding: const EdgeInsets.all(AppSpacing.s16),
      child: Row(
        children: [
          headerEmblem,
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
                    letterSpacing: -0.3,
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
                  isSaved
                      ? (room ?? 'No room')
                      : 'Tested code set · not saved yet',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: colors.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: AppSpacing.s8),
          AnimatedSwitcher(
            duration: AppMotion.fast,
            child: isSending
                ? Container(
                    key: const Key('remote-sending-indicator'),
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.s8,
                      vertical: AppSpacing.s8,
                    ),
                    decoration: BoxDecoration(
                      color: accent,
                      borderRadius: BorderRadius.circular(AppRadii.pill),
                      boxShadow: [
                        BoxShadow(
                          color: accent.withValues(alpha: 0.35),
                          blurRadius: 14,
                          offset: const Offset(0, 4),
                        ),
                      ],
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        SizedBox(
                          width: AppSizes.iconContainerSm * 0.32,
                          height: AppSizes.iconContainerSm * 0.32,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: category.onAccent,
                          ),
                        ),
                        const SizedBox(width: AppSpacing.s8),
                        Text(
                          'IR sending',
                          style: theme.textTheme.labelMedium?.copyWith(
                            color: category.onAccent,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ],
                    ),
                  )
                : const SizedBox.shrink(key: ValueKey('remote-sending-idle')),
          ),
        ],
      ),
    );
  }
}

class _SendErrorCard extends StatelessWidget {
  const _SendErrorCard({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Container(
      key: const Key('remote-send-error'),
      padding: const EdgeInsets.all(AppSpacing.s16),
      decoration: BoxDecoration(
        color: colors.errorContainer,
        borderRadius: BorderRadius.circular(AppRadii.md),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            Icons.error_outline_rounded,
            size: 20,
            color: colors.onErrorContainer,
          ),
          const SizedBox(width: AppSpacing.s8),
          Expanded(
            child: Text(
              message,
              style: theme.textTheme.bodySmall?.copyWith(
                color: colors.onErrorContainer,
                fontWeight: FontWeight.w600,
                height: 1.35,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _LimitedCodeSetNote extends StatelessWidget {
  const _LimitedCodeSetNote({required this.missing, required this.accent});

  final List<String> missing;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return GlassPanel(
      key: const Key('remote-limited-note'),
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.s16, vertical: AppSpacing.s8),
      borderRadius: 18,
      blur: 10,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            Icons.info_outline_rounded,
            size: 17,
            color: colors.onSurfaceVariant,
          ),
          const SizedBox(width: AppSpacing.s8),
          Expanded(
            child: Text(
              'Not in this code set: ${missing.join(', ')}. Those buttons are hidden.',
              style: theme.textTheme.bodySmall?.copyWith(
                color: colors.onSurfaceVariant,
                height: 1.35,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _TvMoreSheet extends StatefulWidget {
  const _TvMoreSheet({
    required this.codeSet,
    required this.accent,
    required this.canSend,
    required this.sheetActions,
    required this.onSend,
  });

  final CodeSet codeSet;
  final Color accent;
  final bool canSend;
  final List<String> sheetActions;
  final Future<void> Function(String actionId) onSend;

  @override
  State<_TvMoreSheet> createState() => _TvMoreSheetState();
}

class _TvMoreSheetState extends State<_TvMoreSheet> {
  String? _busyActionId;

  Future<void> _send(String actionId) async {
    if (_busyActionId != null || !widget.canSend) {
      return;
    }
    setState(() => _busyActionId = actionId);
    try {
      await widget.onSend(actionId);
    } finally {
      if (mounted) {
        setState(() => _busyActionId = null);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final codeSet = widget.codeSet;
    final hasMenu = codeSet.hasAction(TvActions.menu);
    final hasAnyDigit = TvRemoteTemplate.hasAny(codeSet, TvActions.digits);
    final bottomInset = MediaQuery.paddingOf(context).bottom;

    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(AppSpacing.s24, AppSpacing.s8, AppSpacing.s24, AppSpacing.s24 + bottomInset),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'More controls',
                  style: theme.textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.3,
                  ),
                ),
              ),
              Container(
                width: 8,
                height: 8,
                decoration: BoxDecoration(
                  color: widget.accent,
                  shape: BoxShape.circle,
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.s8),
          Text(
            'Less-used buttons for ${codeSet.brand} ${codeSet.model}.',
            style: theme.textTheme.bodySmall?.copyWith(
              color: colors.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: AppSpacing.s24),
          if (hasMenu) ...[
            Center(
              child: RemoteButton(
                key: const Key('sheet-action-menu'),
                label: 'Menu',
                semanticLabel: 'Menu',
                icon: Icons.menu_rounded,
                accentColor: widget.accent,
                size: 72,
                showLabel: true,
                finish: RemoteButtonFinish.glass,
                isBusy: _busyActionId == TvActions.menu,
                onPressed: widget.canSend ? () => _send(TvActions.menu) : null,
              ),
            ),
            if (hasAnyDigit) const SizedBox(height: AppSpacing.s24),
          ],
          if (hasAnyDigit)
            Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (final row in TvRemoteTemplate.numberPadRows) ...[
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        for (var index = 0; index < row.length; index++) ...[
                          _digitCell(row[index]),
                          if (index != row.length - 1)
                            const SizedBox(width: AppSpacing.s16),
                        ],
                      ],
                    ),
                    if (row != TvRemoteTemplate.numberPadRows.last)
                      const SizedBox(height: AppSpacing.s16),
                  ],
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _digitCell(String? actionId) {
    const size = 64.0;
    if (actionId == null || !widget.codeSet.hasAction(actionId)) {
      return const SizedBox(width: size, height: size);
    }
    final spec = TvRemoteTemplate.specFor(actionId);
    return RemoteButton(
      key: Key('sheet-action-$actionId'),
      label: spec.label,
      semanticLabel: spec.semanticLabel,
      accentColor: widget.accent,
      size: size,
      borderRadius: 20,
      finish: RemoteButtonFinish.glass,
      isBusy: _busyActionId == actionId,
      onPressed: widget.canSend ? () => _send(actionId) : null,
    );
  }
}
