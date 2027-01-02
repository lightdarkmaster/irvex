import 'dart:ui' as ui;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../app/theme/design_tokens.dart';
import '../../../../core/settings/ui_settings.dart';
import '../../application/ir_transmitter.dart';
import '../../application/saved_remotes_controller.dart';
import '../../domain/code_set.dart';
import '../../domain/device_category.dart';
import '../../domain/remote_template.dart';
import '../../domain/room_presets.dart';
import '../../domain/saved_remote.dart';
import '../shared/category_visuals.dart';
import '../shared/glass.dart';
import '../shared/ir_hardware_banner.dart';
import '../shared/remote_button.dart';
import '../shared/remote_settings_sheet.dart';
import '../shared/save_remote_sheet.dart';
import '../shared/setup_step_indicator.dart';
import '../tv/tv_remote_slab.dart';

const Map<String, Color> _lightGlowColors = <String, Color>{
  'colorRed': Color(0xFFFF5A5F),
  'colorGreen': Color(0xFF32D583),
  'colorBlue': Color(0xFF4C8DFF),
  'colorWhite': Color(0xFFF5F7FB),
  'colorOrange': Color(0xFFFF9F43),
  'colorYellow': Color(0xFFFACC15),
  'colorCyan': Color(0xFF22D3EE),
  'colorPurple': Color(0xFFA78BFA),
  'colorPink': Color(0xFFF472B6),
};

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

  Future<void> _sendAction(String actionId) async {
    if (_isSending) {
      return;
    }
    final signal = widget.codeSet.signalFor(actionId);
    final canSend = ref.read(irCapabilitiesProvider).value?.hasEmitter ?? false;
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
    } catch (error) {
      if (mounted) {
        setState(() {
          _sendError = 'The IR emitter could not send the signal: $error';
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
    final template = widget.template;
    final category = codeSet.category;
    final accent = category.accent;
    final currentSaved = _resolveSaved(watch: true);
    final displayName = currentSaved?.name ?? _defaultName;
    final canSend =
        ref.watch(irCapabilitiesProvider).value?.hasEmitter ?? false;
    final showSetupStep = widget.offerSave && widget.savedRemote == null;
    final bottomInset = MediaQuery.paddingOf(context).bottom;
    final topInset = MediaQuery.paddingOf(context).top + kToolbarHeight + 8;
    final missing = <String>[
      for (final actionId in template.actions.keys)
        if (!template.isAvailable(codeSet, actionId))
          template.specFor(actionId).label,
    ];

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
                  accentColor: category == DeviceCategory.light
                      ? const Color(0xFFFACC15)
                      : accent,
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
                          padding: const EdgeInsets.fromLTRB(
                            AppSpacing.s8,
                            AppSpacing.s8,
                            AppSpacing.s8,
                            AppSpacing.s8,
                          ),
                          child: SetupStepIndicator(
                            currentStep: 3,
                            accentColor: accent,
                          ),
                        ),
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
                      const SizedBox(height: AppSpacing.s8),
                      const IrHardwareBanner(),
                      if (_sendError != null) ...[
                        const SizedBox(height: AppSpacing.s8),
                        Container(
                          key: const Key('device-send-error'),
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
                      Center(
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 360),
                          child: TvRemoteSlab(
                            brand: codeSet.brand,
                            accentColor: category == DeviceCategory.light
                                ? const Color(0xFFFACC15)
                                : accent,
                            ledBlink: _led,
                            flatMode: settings.flatMode,
                            child: _FixedRemotePad(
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
                        const SizedBox(height: AppSpacing.s16),
                        GlassPanel(
                          key: const Key('remote-limited-note'),
                          padding: const EdgeInsets.symmetric(
                            horizontal: AppSpacing.s16,
                            vertical: AppSpacing.s8,
                          ),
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
                        ),
                      ],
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

class _FixedRemotePad extends StatelessWidget {
  const _FixedRemotePad({
    required this.codeSet,
    required this.template,
    required this.accentColor,
    required this.canSend,
    required this.sendingActionId,
    required this.onSend,
  });

  final CodeSet codeSet;
  final RemoteTemplate template;
  final Color accentColor;
  final bool canSend;
  final String? sendingActionId;
  final Future<void> Function(String actionId) onSend;

  @override
  Widget build(BuildContext context) {
    final sections = template.sectionsFor(codeSet);
    return LayoutBuilder(
      builder: (context, constraints) {
        final veryCompact = constraints.maxWidth < 270;
        final isLight = template.category == DeviceCategory.light;

        Widget button(
          String actionId, {
          required double size,
          required bool showLabels,
          bool forceEmphasized = false,
          Color? colorOverride,
        }) {
          final spec = template.specFor(actionId);
          final emittingColor = _lightGlowColors[actionId];
          final buttonAccent = emittingColor ?? colorOverride ?? accentColor;
          return RemoteButton(
            key: Key('device-action-$actionId'),
            label: spec.label,
            semanticLabel: spec.semanticLabel,
            icon: spec.icon,
            accentColor: buttonAccent,
            size: size,
            showLabel: showLabels,
            repeatable: spec.repeatable,
            emphasized:
                forceEmphasized ||
                template.emphasizedActions.contains(actionId) ||
                (isLight && emittingColor != null),
            borderRadius: spec.icon == null ? 18 : null,
            finish: isLight && emittingColor != null
                ? RemoteButtonFinish.glass
                : RemoteButtonFinish.glass,
            isBusy: !spec.repeatable && sendingActionId == actionId,
            onPressed: canSend ? () => onSend(actionId) : null,
          );
        }

        final children = <Widget>[];
        for (final section in sections) {
          final rows = <Widget>[];
          for (final row in section.rows) {
            final available = row
                .whereType<String>()
                .where(codeSet.hasAction)
                .toList();
            if (available.isEmpty) {
              continue;
            }
            if (section.grid) {
              // Fit the widest grid row inside the slab, so wide layouts such
              // as the 44-key colour grid never overflow narrow phones.
              const spacing = AppSpacing.s8;
              final fit =
                  ((constraints.maxWidth - row.length * spacing) / row.length)
                      .clamp(AppSizes.touchTarget, section.buttonSize)
                      .toDouble();
              rows.add(
                Padding(
                  padding: const EdgeInsets.only(bottom: AppSpacing.s8),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      for (final actionId in row) ...[
                        if (actionId != null && codeSet.hasAction(actionId))
                          button(
                            actionId,
                            size: fit,
                            showLabels: section.showLabels,
                          )
                        else
                          SizedBox(width: fit, height: fit),
                        const SizedBox(width: spacing),
                      ],
                    ],
                  ),
                ),
              );
            } else {
              rows.add(
                Padding(
                  padding: const EdgeInsets.only(bottom: AppSpacing.s8),
                  child: Wrap(
                    alignment: WrapAlignment.center,
                    spacing: 10,
                    runSpacing: 10,
                    children: [
                      for (final actionId in available)
                        button(
                          actionId,
                          size: veryCompact ? 56 : section.buttonSize,
                          showLabels: section.showLabels,
                        ),
                    ],
                  ),
                ),
              );
            }
          }
          if (rows.isEmpty) {
            continue;
          }
          children.add(
            Column(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                if (section.title != null) ...[
                  Text(
                    section.title!.toUpperCase(),
                    style: AppTypography.overline.copyWith(
                      color: const Color(0x99FFFFFF),
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.s8),
                ],
                ...rows,
                const SizedBox(height: AppSpacing.s8),
              ],
            ),
          );
        }
        return Column(mainAxisSize: MainAxisSize.min, children: children);
      },
    );
  }
}
