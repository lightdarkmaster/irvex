import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/settings/ui_settings.dart';
import '../../domain/remote_action_spec.dart';
import '../../domain/tv_remote_template.dart';
import '../shared/hold_repeat.dart';
import '../shared/press_spring.dart';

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
    final settings = ref.watch(uiSettingsProvider);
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
