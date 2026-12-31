import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../app/theme/design_tokens.dart';
import '../../../../core/settings/ui_settings.dart';
import '../../domain/code_set.dart';
import '../../domain/remote_action_spec.dart';
import '../../domain/tv_remote_template.dart';
import '../shared/hold_repeat.dart';
import '../shared/press_spring.dart';
import '../shared/remote_button.dart';

/// Data-driven TV control pad for the redesigned physical remote.
///
/// Top utility buttons, metal D-pad, volume/channel rockers and bottom
/// navigation are all built from [TvRemoteTemplate] plus the selected
/// [CodeSet]. Missing actions are omitted or disabled.
class TvRemotePad extends StatelessWidget {
  const TvRemotePad({
    super.key,
    required this.codeSet,
    required this.accentColor,
    required this.canSend,
    required this.sendingActionId,
    required this.sheetActions,
    required this.onSend,
    required this.onMore,
  });

  final CodeSet codeSet;
  final Color accentColor;
  final bool canSend;
  final String? sendingActionId;
  final List<String> sheetActions;
  final Future<void> Function(String actionId) onSend;
  final Future<void> Function() onMore;

  @override
  Widget build(BuildContext context) {
    final topActions = <String>[
      for (final id in TvRemoteTemplate.topRow)
        if (codeSet.hasAction(id)) id,
    ];
    final navActions = <String>[
      for (final id in TvRemoteTemplate.navRow)
        if (codeSet.hasAction(id)) id,
    ];
    final hasDpad = TvRemoteTemplate.hasDpad(codeSet);
    final hasVolume = TvRemoteTemplate.hasVolume(codeSet);
    final hasChannel = TvRemoteTemplate.hasChannel(codeSet);

    return LayoutBuilder(
      builder: (context, constraints) {
        // The slab is capped at 360 dp and has 14 dp inner padding, so the
        // inner width is at most 332 dp. Two compact sizes keep the D-pad
        // cluster and every target >= 48 dp inside 320 dp phones.
        final veryCompact = constraints.maxWidth < 285;
        final topSize = veryCompact ? 64.0 : 72.0;
        final navSize = veryCompact ? 56.0 : 64.0;
        final sideWidth = veryCompact ? 48.0 : 54.0;
        final rockerHeight = veryCompact ? 108.0 : 126.0;
        final dpadSize = veryCompact ? 156.0 : 174.0;
        final rowGap = veryCompact ? 10.0 : 14.0;
        const columnGap = AppSpacing.s8;

        Widget rockerFor({
          required String title,
          required String upAction,
          required String downAction,
        }) {
          return Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              SizedBox(
                width: sideWidth,
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    title,
                    maxLines: 1,
                    style: AppTypography.overline.copyWith(
                      color: const Color(0x99FFFFFF),
                      fontWeight: FontWeight.w800,
                      height: 1,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.s8),
              RockerSwitch(
                width: sideWidth,
                height: rockerHeight,
                accentColor: accentColor,
                canSend: canSend,
                upActionId: upAction,
                downActionId: downAction,
                onUp: codeSet.hasAction(upAction)
                    ? () => onSend(upAction)
                    : null,
                onDown: codeSet.hasAction(downAction)
                    ? () => onSend(downAction)
                    : null,
              ),
            ],
          );
        }

        return Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (topActions.isNotEmpty)
              Wrap(
                alignment: WrapAlignment.center,
                spacing: rowGap,
                runSpacing: 10,
                children: [
                  for (final actionId in topActions)
                    _topOrNavButton(
                      actionId,
                      size: topSize,
                      emphasized: actionId == TvActions.power,
                      finish: actionId == TvActions.power
                          ? RemoteButtonFinish.glass
                          : RemoteButtonFinish.glass,
                    ),
                ],
              ),
            if (topActions.isNotEmpty) const SizedBox(height: AppSpacing.s16),
            if (hasDpad)
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  if (hasVolume) ...[
                    rockerFor(
                      title: 'VOL',
                      upAction: TvActions.volumeUp,
                      downAction: TvActions.volumeDown,
                    ),
                    const SizedBox(width: columnGap),
                  ],
                  MetallicDpad(
                    size: dpadSize,
                    accentColor: accentColor,
                    canSend: canSend,
                    onUp: codeSet.hasAction(TvActions.dpadUp)
                        ? () => onSend(TvActions.dpadUp)
                        : null,
                    onDown: codeSet.hasAction(TvActions.dpadDown)
                        ? () => onSend(TvActions.dpadDown)
                        : null,
                    onLeft: codeSet.hasAction(TvActions.dpadLeft)
                        ? () => onSend(TvActions.dpadLeft)
                        : null,
                    onRight: codeSet.hasAction(TvActions.dpadRight)
                        ? () => onSend(TvActions.dpadRight)
                        : null,
                    onOk: codeSet.hasAction(TvActions.ok)
                        ? () => onSend(TvActions.ok)
                        : null,
                  ),
                  if (hasChannel) ...[
                    const SizedBox(width: columnGap),
                    rockerFor(
                      title: 'CH',
                      upAction: TvActions.channelUp,
                      downAction: TvActions.channelDown,
                    ),
                  ],
                ],
              )
            else if (hasVolume || hasChannel)
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  if (hasVolume)
                    rockerFor(
                      title: 'VOL',
                      upAction: TvActions.volumeUp,
                      downAction: TvActions.volumeDown,
                    ),
                  if (hasVolume && hasChannel) const SizedBox(width: AppSpacing.s40),
                  if (hasChannel)
                    rockerFor(
                      title: 'CH',
                      upAction: TvActions.channelUp,
                      downAction: TvActions.channelDown,
                    ),
                ],
              ),
            if (navActions.isNotEmpty || sheetActions.isNotEmpty) ...[
              const SizedBox(height: AppSpacing.s16),
              Wrap(
                alignment: WrapAlignment.center,
                spacing: rowGap,
                runSpacing: 10,
                children: [
                  for (final actionId in navActions)
                    _topOrNavButton(
                      actionId,
                      size: navSize,
                      emphasized: false,
                      finish: RemoteButtonFinish.rubber,
                    ),
                  if (sheetActions.isNotEmpty)
                    RemoteButton(
                      key: const Key('tv-more-button'),
                      label: 'More',
                      semanticLabel: 'More controls',
                      icon: Icons.more_horiz_rounded,
                      accentColor: accentColor,
                      size: navSize,
                      showLabel: true,
                      finish: RemoteButtonFinish.glass,
                      onPressed: onMore,
                    ),
                ],
              ),
            ],
          ],
        );
      },
    );
  }

  Widget _topOrNavButton(
    String actionId, {
    required double size,
    required bool emphasized,
    required RemoteButtonFinish finish,
  }) {
    final spec = TvRemoteTemplate.specFor(actionId);
    final isSending = sendingActionId == actionId;
    return RemoteButton(
      key: Key('tv-action-$actionId'),
      label: spec.label,
      semanticLabel: spec.semanticLabel,
      icon: spec.icon,
      accentColor: accentColor,
      size: size,
      showLabel: true,
      repeatable: spec.repeatable,
      emphasized: emphasized,
      finish: finish,
      borderRadius: spec.icon == null ? 20 : null,
      isBusy: !spec.repeatable && isSending,
      onPressed: canSend ? () => onSend(actionId) : null,
    );
  }
}

/// Convex metallic circular D-pad with four pressable wedges and an OK centre.
class MetallicDpad extends ConsumerStatefulWidget {
  const MetallicDpad({
    super.key,
    required this.size,
    required this.accentColor,
    required this.canSend,
    this.onUp,
    this.onDown,
    this.onLeft,
    this.onRight,
    this.onOk,
  });

  final double size;
  final Color accentColor;
  final bool canSend;
  final Future<void> Function()? onUp;
  final Future<void> Function()? onDown;
  final Future<void> Function()? onLeft;
  final Future<void> Function()? onRight;
  final Future<void> Function()? onOk;

  @override
  ConsumerState<MetallicDpad> createState() => _MetallicDpadState();
}

enum _DpadZone { up, down, left, right, ok }

class _MetallicDpadState extends ConsumerState<MetallicDpad>
    with TickerProviderStateMixin {
  late final Map<_DpadZone, PressSpring> _springs = {
    for (final zone in _DpadZone.values) zone: PressSpring(this),
  };
  final HoldRepeat _hold = HoldRepeat();
  _DpadZone? _pointerZone;
  _DpadZone? _holdZone;
  bool _instant = false;
  bool _disposed = false;

  @override
  void dispose() {
    _disposed = true;
    _hold.dispose();
    for (final spring in _springs.values) {
      spring.dispose();
    }
    super.dispose();
  }

  Future<void> Function()? _callbackFor(_DpadZone zone) {
    return switch (zone) {
      _DpadZone.up => widget.onUp,
      _DpadZone.down => widget.onDown,
      _DpadZone.left => widget.onLeft,
      _DpadZone.right => widget.onRight,
      _DpadZone.ok => widget.onOk,
    };
  }

  bool _isActive(_DpadZone zone) =>
      widget.canSend && _callbackFor(zone) != null;

  _DpadZone? _zoneAt(Offset local) {
    final size = widget.size;
    final center = Offset(size / 2, size / 2);
    final vector = local - center;
    final distance = vector.distance;
    final outer = size / 2 - 2;
    final okRadius = size * 0.25;
    if (distance > outer) {
      return null;
    }
    if (distance <= okRadius) {
      return _DpadZone.ok;
    }
    if (distance < okRadius + 3) {
      return null;
    }
    final angle = math.atan2(vector.dy, vector.dx);
    const candidates = <(_DpadZone, double)>[
      (_DpadZone.up, -math.pi / 2),
      (_DpadZone.right, 0),
      (_DpadZone.down, math.pi / 2),
      (_DpadZone.left, math.pi),
    ];
    var best = _DpadZone.up;
    var bestScore = -2.0;
    for (final (zone, direction) in candidates) {
      final score = math.cos(angle - direction);
      if (score > bestScore) {
        bestScore = score;
        best = zone;
      }
    }
    return best;
  }

  void _pressZone(_DpadZone zone) {
    if (_disposed) {
      return;
    }
    _springs[zone]!.animateTo(1, instant: _instant);
  }

  void _releaseZone(_DpadZone zone) {
    if (_disposed) {
      return;
    }
    _springs[zone]!.animateTo(0, instant: _instant);
  }

  void _onPointerDown(PointerDownEvent event) {
    final zone = _zoneAt(event.localPosition);
    if (zone == null || !_isActive(zone)) {
      return;
    }
    HapticFeedback.lightImpact();
    _pointerZone = zone;
    _pressZone(zone);
  }

  void _onTapUp(TapUpDetails details) {
    final zone = _pointerZone;
    _pointerZone = null;
    if (zone == null) {
      return;
    }
    _releaseZone(zone);
    final callback = _callbackFor(zone);
    if (widget.canSend && callback != null) {
      unawaited(callback());
    }
  }

  void _onTapCancel() {
    if (_holdZone != null) {
      return;
    }
    final zone = _pointerZone;
    _pointerZone = null;
    if (zone != null) {
      _releaseZone(zone);
    }
  }

  void _onLongPressStart(LongPressStartDetails details) {
    final zone = _zoneAt(details.localPosition);
    if (zone == null || zone == _DpadZone.ok || !_isActive(zone)) {
      return;
    }
    final callback = _callbackFor(zone);
    if (callback == null || _disposed) {
      return;
    }
    HapticFeedback.mediumImpact();
    _pointerZone = null;
    _holdZone = zone;
    _pressZone(zone);
    _hold.start(callback);
  }

  void _endHold() {
    if (_disposed) {
      return;
    }
    _hold.stop();
    final zone = _holdZone;
    _holdZone = null;
    if (zone != null) {
      _releaseZone(zone);
    }
  }

  void _semanticTap(_DpadZone zone) {
    final callback = _callbackFor(zone);
    if (!_isActive(zone) || callback == null) {
      return;
    }
    HapticFeedback.lightImpact();
    unawaited(callback());
  }

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(
      uiSettingsProvider.select(
        (settings) => (
          reduceMotion: settings.reduceMotion,
          flatMode: settings.flatMode,
        ),
      ),
    );
    _instant = settings.reduceMotion || settings.flatMode;
    final size = widget.size;
    final center = size / 2;
    final arrowRadius = size * 0.34;
    const arrowBox = 48.0;
    const okBox = 56.0;

    final painter = _MetallicDpadPainter(
      accentColor: widget.accentColor,
      canSend: widget.canSend,
      flatMode: settings.flatMode,
      press: <_DpadZone, Animation<double>>{
        for (final entry in _springs.entries) entry.key: entry.value.controller,
      },
      available: <_DpadZone, bool>{
        for (final zone in _DpadZone.values) zone: _callbackFor(zone) != null,
      },
    );

    Widget zoneSemantics(
      _DpadZone zone, {
      required String label,
      required bool repeatable,
    }) {
      final available = _callbackFor(zone) != null;
      if (!available) {
        return const SizedBox.shrink();
      }
      final enabled = _isActive(zone);
      return Listener(
        key: Key('tv-action-${_actionIdFor(zone)}'),
        behavior: HitTestBehavior.opaque,
        child: Semantics(
          button: true,
          enabled: enabled,
          label: label,
          hint: repeatable && enabled ? 'Press and hold to repeat' : null,
          onTap: enabled ? () => _semanticTap(zone) : null,
          child: const SizedBox.expand(),
        ),
      );
    }

    return Listener(
      behavior: HitTestBehavior.opaque,
      onPointerDown: _onPointerDown,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapUp: _onTapUp,
        onTapCancel: _onTapCancel,
        onLongPressStart: _onLongPressStart,
        onLongPressEnd: (_) => _endHold(),
        onLongPressCancel: _endHold,
        child: RepaintBoundary(
          child: SizedBox(
            width: size,
            height: size,
            child: CustomPaint(
              painter: painter,
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  Positioned(
                    left: center - arrowBox / 2,
                    top: center - arrowRadius - arrowBox / 2,
                    width: arrowBox,
                    height: arrowBox,
                    child: zoneSemantics(
                      _DpadZone.up,
                      label: 'Navigate up',
                      repeatable: true,
                    ),
                  ),
                  Positioned(
                    left: center - arrowBox / 2,
                    top: center + arrowRadius - arrowBox / 2,
                    width: arrowBox,
                    height: arrowBox,
                    child: zoneSemantics(
                      _DpadZone.down,
                      label: 'Navigate down',
                      repeatable: true,
                    ),
                  ),
                  Positioned(
                    left: center - arrowRadius - arrowBox / 2,
                    top: center - arrowBox / 2,
                    width: arrowBox,
                    height: arrowBox,
                    child: zoneSemantics(
                      _DpadZone.left,
                      label: 'Navigate left',
                      repeatable: true,
                    ),
                  ),
                  Positioned(
                    left: center + arrowRadius - arrowBox / 2,
                    top: center - arrowBox / 2,
                    width: arrowBox,
                    height: arrowBox,
                    child: zoneSemantics(
                      _DpadZone.right,
                      label: 'Navigate right',
                      repeatable: true,
                    ),
                  ),
                  Positioned(
                    left: center - okBox / 2,
                    top: center - okBox / 2,
                    width: okBox,
                    height: okBox,
                    child: zoneSemantics(
                      _DpadZone.ok,
                      label: 'OK',
                      repeatable: false,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  String _actionIdFor(_DpadZone zone) {
    return switch (zone) {
      _DpadZone.up => TvActions.dpadUp,
      _DpadZone.down => TvActions.dpadDown,
      _DpadZone.left => TvActions.dpadLeft,
      _DpadZone.right => TvActions.dpadRight,
      _DpadZone.ok => TvActions.ok,
    };
  }
}

class _MetallicDpadPainter extends CustomPainter {
  _MetallicDpadPainter({
    required this.accentColor,
    required this.canSend,
    required this.flatMode,
    required this.press,
    required this.available,
  }) : super(
         repaint: Listenable.merge(
           press.values.map<Listenable?>((animation) => animation).toList(),
         ),
       );

  final Color accentColor;
  final bool canSend;
  final bool flatMode;
  final Map<_DpadZone, Animation<double>> press;
  final Map<_DpadZone, bool> available;

  double _p(_DpadZone zone) => press[zone]!.value.clamp(0.0, 1.0);

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final center = Offset(w / 2, w / 2);
    final outer = w / 2 - 3;
    final okRadius = w * 0.25;

    if (flatMode) {
      _paintFlat(canvas, center, outer, okRadius, w);
      return;
    }

    // Drop shadows below the circular plate.
    canvas.drawCircle(
      center + const Offset(0, 8),
      outer,
      Paint()
        ..color = Colors.black.withValues(alpha: 0.58)
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, 15),
    );
    canvas.drawCircle(
      center + const Offset(0, 3),
      outer,
      Paint()
        ..color = Colors.black.withValues(alpha: 0.5)
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, 4),
    );

    // Plate thickness and brushed metal face, lit from the top-left.
    canvas.drawCircle(
      center + const Offset(0, 3.4),
      outer,
      Paint()..color = const Color(0xFF090B0E),
    );
    final plateRect = Rect.fromCircle(center: center, radius: outer);
    canvas.drawCircle(
      center,
      outer,
      Paint()
        ..shader = ui.Gradient.linear(
          plateRect.topLeft + Offset(w * 0.1, 0),
          plateRect.bottomRight - Offset(w * 0.1, 0),
          const [
            Color(0xFFADB7C6),
            Color(0xFF6A7484),
            Color(0xFF3C434F),
            Color(0xFF1C2028),
          ],
          const [0.0, 0.3, 0.68, 1.0],
        ),
    );

    canvas.save();
    canvas.clipPath(Path()..addOval(plateRect));
    // Broad top-left convex bloom.
    canvas.drawCircle(
      center,
      outer,
      Paint()
        ..shader = ui.Gradient.radial(
          center - Offset(w * 0.2, w * 0.22),
          w * 0.62,
          [
            Colors.white.withValues(alpha: 0.34),
            Colors.white.withValues(alpha: 0.05),
            Colors.transparent,
          ],
          const [0.0, 0.45, 1.0],
        ),
    );
    // Subtle concentric machined rings.
    for (var i = 0; i < 5; i++) {
      final radius = outer - 6 - i * 6.2;
      if (radius > okRadius + 4) {
        canvas.drawCircle(
          center,
          radius,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 0.8
            ..color = Colors.white.withValues(alpha: i.isEven ? 0.07 : 0.035),
        );
      }
    }
    // Diagonal grooves separate the four directional wedges.
    for (final angle in const [
      -math.pi / 4,
      math.pi / 4,
      3 * math.pi / 4,
      -3 * math.pi / 4,
    ]) {
      final direction = Offset(math.cos(angle), math.sin(angle));
      final p1 = center + direction * (okRadius + 3);
      final p2 = center + direction * (outer - 1);
      canvas.drawLine(
        p1,
        p2,
        Paint()
          ..strokeWidth = 1.8
          ..color = Colors.black.withValues(alpha: 0.55),
      );
      canvas.drawLine(
        p1 + const Offset(0.8, 1.0),
        p2 + const Offset(0.8, 1.0),
        Paint()
          ..strokeWidth = 0.8
          ..color = Colors.white.withValues(alpha: 0.14),
      );
    }
    // Pressed wedge shading.
    for (final zone in const [
      _DpadZone.up,
      _DpadZone.right,
      _DpadZone.down,
      _DpadZone.left,
    ]) {
      final p = _p(zone);
      if (p <= 0.01) {
        continue;
      }
      final angle = _angleFor(zone);
      final wedge = Path()
        ..moveTo(center.dx, center.dy)
        ..arcTo(plateRect, angle - math.pi / 4, math.pi / 2, false)
        ..close();
      canvas.drawPath(
        wedge,
        Paint()..color = Colors.black.withValues(alpha: 0.25 * p),
      );
      canvas.drawPath(
        wedge,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.2
          ..color = accentColor.withValues(alpha: 0.32 * p),
      );
    }
    canvas.restore();

    // Outer bevel rim.
    canvas.drawCircle(
      center,
      outer,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.4
        ..shader = ui.Gradient.linear(
          plateRect.topLeft,
          plateRect.bottomRight,
          [
            Colors.white.withValues(alpha: 0.72),
            Colors.white.withValues(alpha: 0.08),
            Colors.black.withValues(alpha: 0.7),
          ],
          const [0.0, 0.48, 1.0],
        ),
    );
    canvas.drawCircle(
      center,
      outer - 2.2,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.8
        ..color = Colors.black.withValues(alpha: 0.35),
    );

    // Arrows, sunk slightly and tinted with the category accent while pressed.
    for (final zone in const [
      _DpadZone.up,
      _DpadZone.right,
      _DpadZone.down,
      _DpadZone.left,
    ]) {
      if (!available[zone]!) {
        continue;
      }
      final p = _p(zone);
      final enabled = canSend;
      final angle = _angleFor(zone) + math.pi / 2;
      final anchor = center + _directionFor(zone) * (w * 0.345);
      canvas.save();
      canvas.translate(anchor.dx, anchor.dy);
      canvas.rotate(angle);
      canvas.scale(1 - p * 0.08);
      final arrow = Path()
        ..moveTo(0, -7.2)
        ..lineTo(6.4, 1.2)
        ..lineTo(2.8, 1.2)
        ..lineTo(2.8, 6.4)
        ..lineTo(-2.8, 6.4)
        ..lineTo(-2.8, 1.2)
        ..lineTo(-6.4, 1.2)
        ..close();
      canvas.drawPath(
        arrow.shift(const Offset(0.7, 1.4)),
        Paint()..color = Colors.black.withValues(alpha: enabled ? 0.45 : 0.2),
      );
      final arrowColor = !enabled
          ? Colors.white.withValues(alpha: 0.3)
          : Color.lerp(const Color(0xFFF4F7FB), accentColor, p * 0.72)!;
      canvas.drawPath(arrow, Paint()..color = arrowColor);
      canvas.restore();
    }

    // Convex centre OK key.
    final okPressed = _p(_DpadZone.ok);
    final okCenter = center + Offset(0, okPressed * 1.8);
    if (available[_DpadZone.ok]!) {
      canvas.drawCircle(
        center + const Offset(0, 3.2),
        okRadius - 1.5,
        Paint()
          ..color = Colors.black.withValues(alpha: 0.55)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4),
      );
      canvas.drawCircle(
        okCenter,
        okRadius - 1.5,
        Paint()
          ..shader = ui.Gradient.linear(
            okCenter - Offset(okRadius * 0.7, okRadius * 0.8),
            okCenter + Offset(okRadius * 0.7, okRadius * 0.8),
            [
              Color.lerp(
                const Color(0xFF4B5360),
                const Color(0xFF232831),
                okPressed,
              )!,
              Color.lerp(
                const Color(0xFF1B1F27),
                const Color(0xFF0D1015),
                okPressed,
              )!,
            ],
          ),
      );
      canvas.drawCircle(
        okCenter - Offset(okRadius * 0.22, okRadius * 0.3),
        okRadius * 0.62,
        Paint()
          ..shader = ui.Gradient.radial(Offset.zero, okRadius * 0.62, [
            Colors.white.withValues(alpha: 0.2 * (1 - okPressed * 0.5)),
            Colors.transparent,
          ]),
      );
      canvas.drawCircle(
        okCenter,
        okRadius - 1.5,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.1
          ..shader = ui.Gradient.linear(
            okCenter - Offset(okRadius, okRadius),
            okCenter + Offset(okRadius, okRadius),
            [
              Colors.white.withValues(alpha: 0.5),
              Colors.white.withValues(alpha: 0.05),
              Colors.black.withValues(alpha: 0.55),
            ],
            const [0.0, 0.48, 1.0],
          ),
      );
      final label = TextPainter(
        text: TextSpan(
          text: 'OK',
          style: TextStyle(
            color: canSend ? const Color(0xFFF4F6FA) : const Color(0x55F4F6FA),
            fontSize: w * 0.082,
            fontWeight: FontWeight.w800,
            letterSpacing: 0.4,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      label.paint(canvas, okCenter - Offset(label.width / 2, label.height / 2));
    }
  }

  void _paintFlat(
    Canvas canvas,
    Offset center,
    double outer,
    double okRadius,
    double w,
  ) {
    canvas.drawCircle(center, outer, Paint()..color = const Color(0xFF1B1F26));
    canvas.drawCircle(
      center,
      outer,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..color = Colors.white.withValues(alpha: 0.14),
    );
    for (final angle in const [
      -math.pi / 4,
      math.pi / 4,
      3 * math.pi / 4,
      -3 * math.pi / 4,
    ]) {
      final direction = Offset(math.cos(angle), math.sin(angle));
      canvas.drawLine(
        center + direction * (okRadius + 2),
        center + direction * (outer - 1),
        Paint()
          ..strokeWidth = 1
          ..color = Colors.white.withValues(alpha: 0.1),
      );
    }
    for (final zone in const [
      _DpadZone.up,
      _DpadZone.right,
      _DpadZone.down,
      _DpadZone.left,
    ]) {
      if (!available[zone]!) {
        continue;
      }
      final p = _p(zone);
      final anchor = center + _directionFor(zone) * (w * 0.345);
      canvas.save();
      canvas.translate(anchor.dx, anchor.dy);
      canvas.rotate(_angleFor(zone) + math.pi / 2);
      final arrow = Path()
        ..moveTo(0, -6.8)
        ..lineTo(5.8, 1.0)
        ..lineTo(2.4, 1.0)
        ..lineTo(2.4, 5.8)
        ..lineTo(-2.4, 5.8)
        ..lineTo(-2.4, 1.0)
        ..lineTo(-5.8, 1.0)
        ..close();
      canvas.drawPath(
        arrow,
        Paint()
          ..color = canSend
              ? Color.lerp(const Color(0xFFE6EBF2), accentColor, p * 0.8)!
              : Colors.white.withValues(alpha: 0.28),
      );
      canvas.restore();
    }
    if (available[_DpadZone.ok]!) {
      canvas.drawCircle(
        center,
        okRadius - 1.5,
        Paint()
          ..color = Color.lerp(
            const Color(0xFF2A2F39),
            const Color(0xFF161A21),
            _p(_DpadZone.ok),
          )!,
      );
      final label = TextPainter(
        text: TextSpan(
          text: 'OK',
          style: TextStyle(
            color: canSend ? const Color(0xFFF4F6FA) : const Color(0x55F4F6FA),
            fontSize: w * 0.082,
            fontWeight: FontWeight.w800,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      label.paint(canvas, center - Offset(label.width / 2, label.height / 2));
    }
  }

  double _angleFor(_DpadZone zone) {
    return switch (zone) {
      _DpadZone.up => -math.pi / 2,
      _DpadZone.down => math.pi / 2,
      _DpadZone.left => math.pi,
      _DpadZone.right => 0,
      _DpadZone.ok => 0,
    };
  }

  Offset _directionFor(_DpadZone zone) {
    final angle = _angleFor(zone);
    return Offset(math.cos(angle), math.sin(angle));
  }

  @override
  bool shouldRepaint(covariant _MetallicDpadPainter oldDelegate) {
    return oldDelegate.accentColor != accentColor ||
        oldDelegate.canSend != canSend ||
        oldDelegate.flatMode != flatMode ||
        oldDelegate.press != press ||
        oldDelegate.available != available;
  }
}

/// Vertical convex rocker switch used for volume and channel. The top and
/// bottom halves are independent press zones with hold-to-repeat.
class RockerSwitch extends ConsumerStatefulWidget {
  const RockerSwitch({
    super.key,
    required this.width,
    required this.height,
    required this.accentColor,
    required this.canSend,
    required this.upActionId,
    required this.downActionId,
    this.onUp,
    this.onDown,
  });

  final double width;
  final double height;
  final Color accentColor;
  final bool canSend;
  final String upActionId;
  final String downActionId;
  final Future<void> Function()? onUp;
  final Future<void> Function()? onDown;

  @override
  ConsumerState<RockerSwitch> createState() => _RockerSwitchState();
}

class _RockerSwitchState extends ConsumerState<RockerSwitch>
    with TickerProviderStateMixin {
  late final PressSpring _top = PressSpring(this);
  late final PressSpring _bottom = PressSpring(this);
  final HoldRepeat _hold = HoldRepeat();
  int? _pointerSide;
  int? _holdSide;
  bool _instant = false;
  bool _disposed = false;

  @override
  void dispose() {
    _disposed = true;
    _hold.dispose();
    _top.dispose();
    _bottom.dispose();
    super.dispose();
  }

  PressSpring _springFor(int side) => side == 0 ? _top : _bottom;

  Future<void> Function()? _callbackFor(int side) =>
      side == 0 ? widget.onUp : widget.onDown;

  String _actionIdFor(int side) =>
      side == 0 ? widget.upActionId : widget.downActionId;

  bool _active(int side) => widget.canSend && _callbackFor(side) != null;

  int _sideAt(Offset local) => local.dy < widget.height / 2 ? 0 : 1;

  void _press(int side) {
    if (_disposed) {
      return;
    }
    _springFor(side).animateTo(1, instant: _instant);
  }

  void _release(int side) {
    if (_disposed) {
      return;
    }
    _springFor(side).animateTo(0, instant: _instant);
  }

  void _onPointerDown(PointerDownEvent event) {
    final side = _sideAt(event.localPosition);
    if (!_active(side)) {
      return;
    }
    HapticFeedback.lightImpact();
    _pointerSide = side;
    _press(side);
  }

  void _onTapUp(TapUpDetails details) {
    final side = _pointerSide;
    _pointerSide = null;
    if (side == null) {
      return;
    }
    _release(side);
    final callback = _callbackFor(side);
    if (widget.canSend && callback != null) {
      unawaited(callback());
    }
  }

  void _onTapCancel() {
    if (_holdSide != null) {
      return;
    }
    final side = _pointerSide;
    _pointerSide = null;
    if (side != null) {
      _release(side);
    }
  }

  void _onLongPressStart(LongPressStartDetails details) {
    final side = _sideAt(details.localPosition);
    if (!_active(side)) {
      return;
    }
    final callback = _callbackFor(side);
    if (callback == null || _disposed) {
      return;
    }
    HapticFeedback.mediumImpact();
    _pointerSide = null;
    _holdSide = side;
    _press(side);
    _hold.start(callback);
  }

  void _endHold() {
    if (_disposed) {
      return;
    }
    _hold.stop();
    final side = _holdSide;
    _holdSide = null;
    if (side != null) {
      _release(side);
    }
  }

  void _semanticTap(int side) {
    final callback = _callbackFor(side);
    if (!_active(side) || callback == null) {
      return;
    }
    HapticFeedback.lightImpact();
    unawaited(callback());
  }

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(
      uiSettingsProvider.select(
        (settings) => (
          reduceMotion: settings.reduceMotion,
          flatMode: settings.flatMode,
        ),
      ),
    );
    _instant = settings.reduceMotion || settings.flatMode;
    final upSpec = TvRemoteTemplate.specFor(widget.upActionId);
    final downSpec = TvRemoteTemplate.specFor(widget.downActionId);

    final painter = _RockerPainter(
      accentColor: widget.accentColor,
      canSend: widget.canSend,
      flatMode: settings.flatMode,
      topPress: _top.controller,
      bottomPress: _bottom.controller,
      upAvailable: widget.onUp != null,
      downAvailable: widget.onDown != null,
    );

    Widget overlay(int side, RemoteActionSpec spec) {
      if (_callbackFor(side) == null) {
        return const SizedBox.shrink();
      }
      final enabled = _active(side);
      return Listener(
        key: Key('tv-action-${_actionIdFor(side)}'),
        behavior: HitTestBehavior.opaque,
        child: Semantics(
          button: true,
          enabled: enabled,
          label: spec.semanticLabel,
          hint: enabled ? 'Press and hold to repeat' : null,
          onTap: enabled ? () => _semanticTap(side) : null,
          child: const SizedBox.expand(),
        ),
      );
    }

    return Listener(
      behavior: HitTestBehavior.opaque,
      onPointerDown: _onPointerDown,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapUp: _onTapUp,
        onTapCancel: _onTapCancel,
        onLongPressStart: _onLongPressStart,
        onLongPressEnd: (_) => _endHold(),
        onLongPressCancel: _endHold,
        child: RepaintBoundary(
          child: SizedBox(
            width: widget.width,
            height: widget.height,
            child: CustomPaint(
              painter: painter,
              child: Stack(
                children: [
                  Positioned(
                    left: 0,
                    top: 0,
                    width: widget.width,
                    height: widget.height / 2,
                    child: overlay(0, upSpec),
                  ),
                  Positioned(
                    left: 0,
                    top: widget.height / 2,
                    width: widget.width,
                    height: widget.height / 2,
                    child: overlay(1, downSpec),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _RockerPainter extends CustomPainter {
  _RockerPainter({
    required this.accentColor,
    required this.canSend,
    required this.flatMode,
    required this.topPress,
    required this.bottomPress,
    required this.upAvailable,
    required this.downAvailable,
  }) : super(repaint: Listenable.merge(<Listenable>[topPress, bottomPress]));

  final Color accentColor;
  final bool canSend;
  final bool flatMode;
  final Animation<double> topPress;
  final Animation<double> bottomPress;
  final bool upAvailable;
  final bool downAvailable;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final rect = Offset.zero & size;
    final radius = w / 2;
    final topP = topPress.value.clamp(0.0, 1.0);
    final bottomP = bottomPress.value.clamp(0.0, 1.0);
    final capsule = RRect.fromRectAndRadius(
      rect.deflate(2.5),
      Radius.circular(radius),
    );

    if (flatMode) {
      _paintFlat(canvas, size, capsule, topP, bottomP);
      return;
    }

    // Layered shadows below the capsule.
    canvas.drawRRect(
      capsule.shift(const Offset(0, 8)),
      Paint()
        ..color = Colors.black.withValues(alpha: 0.55)
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, 11),
    );
    canvas.drawRRect(
      capsule.shift(const Offset(0, 3)),
      Paint()
        ..color = Colors.black.withValues(alpha: 0.48)
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, 3),
    );

    // Side wall (thickness).
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        rect.deflate(2.5).shift(const Offset(0, 3.4)),
        Radius.circular(radius),
      ),
      Paint()..color = const Color(0xFF080A0D),
    );

    // Convex graphite/brushed face.
    final faceRect = rect.deflate(2.5);
    canvas.drawRRect(
      capsule,
      Paint()
        ..shader = ui.Gradient.linear(
          faceRect.topLeft + Offset(w * 0.2, 0),
          faceRect.bottomRight - Offset(w * 0.2, 0),
          const [
            Color(0xFF8B95A5),
            Color(0xFF545D6B),
            Color(0xFF2E343E),
            Color(0xFF171B21),
          ],
          const [0.0, 0.3, 0.68, 1.0],
        ),
    );

    canvas.save();
    canvas.clipRRect(capsule);

    // Top-left convex bloom on each half.
    for (final entry in <(int, double)>[(0, topP), (1, bottomP)]) {
      final side = entry.$1;
      final p = entry.$2;
      final half = side == 0
          ? Rect.fromLTWH(faceRect.left, faceRect.top, w, h / 2)
          : Rect.fromLTWH(faceRect.left, faceRect.top + h / 2, w, h / 2);
      canvas.drawRect(
        half,
        Paint()
          ..shader = ui.Gradient.linear(
            half.topLeft + Offset(w * 0.25, 4),
            half.bottomRight,
            [
              Colors.white.withValues(alpha: 0.26 * (1 - p * 0.62)),
              Colors.white.withValues(alpha: 0.02),
              Colors.black.withValues(alpha: 0.2 + p * 0.18),
            ],
            const [0.0, 0.5, 1.0],
          ),
      );
      if (p > 0.01) {
        canvas.drawRect(
          half,
          Paint()..color = Colors.black.withValues(alpha: 0.2 * p),
        );
      }
    }

    // Centre divider groove: dark recessed line with a light lip.
    final midY = h / 2;
    canvas.drawLine(
      Offset(faceRect.left + 1, midY),
      Offset(faceRect.right - 1, midY),
      Paint()
        ..strokeWidth = 2.2
        ..color = Colors.black.withValues(alpha: 0.62),
    );
    canvas.drawLine(
      Offset(faceRect.left + 2, midY + 1.3),
      Offset(faceRect.right - 2, midY + 1.3),
      Paint()
        ..strokeWidth = 0.8
        ..color = Colors.white.withValues(alpha: 0.16),
    );
    canvas.restore();

    // Outer bevel / rim.
    canvas.drawRRect(
      capsule,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.25
        ..shader = ui.Gradient.linear(
          faceRect.topLeft,
          faceRect.bottomRight,
          [
            Colors.white.withValues(alpha: 0.65),
            Colors.white.withValues(alpha: 0.08),
            Colors.black.withValues(alpha: 0.7),
          ],
          const [0.0, 0.48, 1.0],
        ),
    );

    _paintArrow(
      canvas,
      Offset(w / 2, h * 0.25 + topP * 1.6),
      pointingUp: true,
      pressed: topP,
      available: upAvailable,
    );
    _paintArrow(
      canvas,
      Offset(w / 2, h * 0.75 - bottomP * 1.6),
      pointingUp: false,
      pressed: bottomP,
      available: downAvailable,
    );
  }

  void _paintArrow(
    Canvas canvas,
    Offset center, {
    required bool pointingUp,
    required double pressed,
    required bool available,
  }) {
    if (!available) {
      return;
    }
    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.rotate(pointingUp ? 0 : math.pi);
    canvas.scale(1 - pressed * 0.08);
    final arrow = Path()
      ..moveTo(0, -6.6)
      ..lineTo(6.0, 1.2)
      ..lineTo(2.6, 1.2)
      ..lineTo(2.6, 6.0)
      ..lineTo(-2.6, 6.0)
      ..lineTo(-2.6, 1.2)
      ..lineTo(-6.0, 1.2)
      ..close();
    canvas.drawPath(
      arrow.shift(const Offset(0.7, 1.4)),
      Paint()..color = Colors.black.withValues(alpha: canSend ? 0.45 : 0.2),
    );
    final color = !canSend
        ? Colors.white.withValues(alpha: 0.3)
        : Color.lerp(const Color(0xFFF4F7FB), accentColor, pressed * 0.72)!;
    canvas.drawPath(arrow, Paint()..color = color);
    canvas.restore();
  }

  void _paintFlat(
    Canvas canvas,
    Size size,
    RRect capsule,
    double topP,
    double bottomP,
  ) {
    final w = size.width;
    final h = size.height;
    canvas.drawRRect(capsule, Paint()..color = const Color(0xFF1B1F26));
    canvas.save();
    canvas.clipRRect(capsule);
    if (topP > 0.01) {
      canvas.drawRect(
        Rect.fromLTWH(0, 0, w, h / 2),
        Paint()..color = Colors.black.withValues(alpha: 0.28 * topP),
      );
    }
    if (bottomP > 0.01) {
      canvas.drawRect(
        Rect.fromLTWH(0, h / 2, w, h / 2),
        Paint()..color = Colors.black.withValues(alpha: 0.28 * bottomP),
      );
    }
    canvas.restore();
    canvas.drawLine(
      Offset(3, h / 2),
      Offset(w - 3, h / 2),
      Paint()
        ..strokeWidth = 1
        ..color = Colors.white.withValues(alpha: 0.16),
    );
    canvas.drawRRect(
      capsule,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..color = Colors.white.withValues(alpha: 0.14),
    );
    _paintArrow(
      canvas,
      Offset(w / 2, h * 0.25),
      pointingUp: true,
      pressed: topP,
      available: upAvailable,
    );
    _paintArrow(
      canvas,
      Offset(w / 2, h * 0.75),
      pointingUp: false,
      pressed: bottomP,
      available: downAvailable,
    );
  }

  @override
  bool shouldRepaint(covariant _RockerPainter oldDelegate) {
    return oldDelegate.accentColor != accentColor ||
        oldDelegate.canSend != canSend ||
        oldDelegate.flatMode != flatMode ||
        oldDelegate.topPress != topPress ||
        oldDelegate.bottomPress != bottomPress ||
        oldDelegate.upAvailable != upAvailable ||
        oldDelegate.downAvailable != downAvailable;
  }
}
