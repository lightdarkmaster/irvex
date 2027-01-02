import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../app/theme/design_tokens.dart';
import '../../../../core/settings/ui_settings.dart';
import 'hold_repeat.dart';
import 'press_spring.dart';

/// Surface finish for a convex [RemoteButton].
enum RemoteButtonFinish {
  /// Translucent glass-like convex key with a crisp specular highlight.
  glass,

  /// Soft-touch matte rubber key with a broader, dimmer highlight.
  rubber,

  /// Brushed metal (for example the centre of a D-pad).
  metal,
}

/// The shared physical remote button used across remote layouts.
///
/// Design notes:
///  - convex face painted with gradients, a bevel, rim light and a soft
///    top-left light source;
///  - one [PressSpring] drives the sink depth and repaints the painter without
///    rebuilding the surrounding screen;
///  - an immediate haptic tick on press, medium tick when hold-to-repeat starts;
///  - IR callbacks fire independently of the spring animation;
///  - reduced-motion and flat low-power modes come from [uiSettingsProvider];
///  - 48 dp minimum touch target and full screen-reader labels.
class RemoteButton extends ConsumerStatefulWidget {
  const RemoteButton({
    super.key,
    required this.label,
    required this.accentColor,
    this.icon,
    this.onPressed,
    this.semanticLabel,
    this.size = 64,
    this.showLabel = true,
    this.repeatable = false,
    this.emphasized = false,
    this.borderRadius,
    this.isBusy = false,
    this.finish = RemoteButtonFinish.glass,
  }) : assert(size >= 48, 'Remote controls must keep a 48 dp minimum target.');

  /// Visible label, also used for digit buttons.
  final String label;

  /// Full screen-reader label. Falls back to [label].
  final String? semanticLabel;

  /// Null for text-only buttons such as digits.
  final IconData? icon;

  /// Null disables the button. Returns a future that completes when the IR
  /// transmission finishes so hold-to-repeat can pace itself.
  final Future<void> Function()? onPressed;

  final Color accentColor;
  final double size;
  final bool showLabel;
  final bool repeatable;
  final bool emphasized;
  final double? borderRadius;
  final bool isBusy;
  final RemoteButtonFinish finish;

  @override
  ConsumerState<RemoteButton> createState() => _RemoteButtonState();
}

class _RemoteButtonState extends ConsumerState<RemoteButton>
    with SingleTickerProviderStateMixin {
  late final PressSpring _press;
  final HoldRepeat _hold = HoldRepeat();
  bool _pressed = false;
  bool _holding = false;
  bool _instant = false;
  bool _disposed = false;
  int _pointerCount = 0;

  bool get _enabled => widget.onPressed != null;

  @override
  void initState() {
    super.initState();
    _press = PressSpring(this);
  }

  @override
  void didUpdateWidget(covariant RemoteButton oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.onPressed == null) {
      _hold.stop();
      _holding = false;
      _pressed = false;
      _press.animateTo(0, instant: true);
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _hold.dispose();
    _press.dispose();
    super.dispose();
  }

  void _beginPress() {
    if (_disposed) {
      return;
    }
    HapticFeedback.lightImpact();
    _pressed = true;
    _press.animateTo(1, instant: _instant);
  }

  void _releasePress() {
    if (_disposed) {
      _pressed = false;
      return;
    }
    if (!_pressed && _press.value == 0) {
      return;
    }
    _pressed = false;
    _press.animateTo(0, instant: _instant);
  }

  void _onPointerDown(PointerDownEvent event) {
    if (!_enabled) {
      return;
    }
    // Start the physical sink and haptic tick immediately on touch-down,
    // instead of waiting for the tap recognizer's 100 ms press delay.
    if (_pointerCount == 0 && !_holding) {
      _beginPress();
    }
    _pointerCount++;
  }

  void _onPointerRelease(PointerEvent event) {
    if (_pointerCount > 0) {
      _pointerCount--;
    }
  }

  void _onTapUp(TapUpDetails details) {
    if (!_enabled) {
      return;
    }
    _holding = false;
    _releasePress();
    // IR sending starts here regardless of how long the spring takes to settle.
    _invokeOnce();
  }

  void _onTapCancel() {
    if (_holding) {
      return;
    }
    _releasePress();
  }

  void _invokeOnce() {
    final callback = widget.onPressed;
    if (callback != null) {
      unawaited(callback());
    }
  }

  void _onLongPressStart(LongPressStartDetails details) {
    if (!_enabled || !widget.repeatable) {
      return;
    }
    final callback = widget.onPressed;
    if (callback == null) {
      return;
    }
    if (_disposed) {
      return;
    }
    HapticFeedback.mediumImpact();
    _holding = true;
    _pressed = true;
    _press.animateTo(1, instant: _instant);
    _hold.start(callback);
  }

  void _onLongPressEnd() {
    if (_disposed) {
      return;
    }
    _holding = false;
    _hold.stop();
    _releasePress();
  }

  void _onSemanticTap() {
    if (!_enabled) {
      return;
    }
    HapticFeedback.lightImpact();
    _invokeOnce();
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
    final enabled = _enabled;
    final foreground = _foregroundColor(
      accent: widget.accentColor,
      emphasized: widget.emphasized,
      finish: widget.finish,
      enabled: enabled,
    );
    final semanticLabel = widget.semanticLabel ?? widget.label;
    final radius = widget.borderRadius ?? widget.size / 2;
    final sink = widget.size * 0.045;

    final Widget content;
    if (widget.isBusy) {
      content = SizedBox(
        width: AppSpacing.s24,
        height: AppSpacing.s24,
        child: CircularProgressIndicator(strokeWidth: 2.4, color: foreground),
      );
    } else if (widget.icon != null && widget.showLabel) {
      content = Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(widget.icon, size: AppSizes.iconContainerSm * AppSizes.iconGlyphRatio, color: foreground),
          const SizedBox(height: AppSpacing.s8),
          Text(
            widget.label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppTypography.label.copyWith(
              color: foreground,
              fontWeight: FontWeight.w700,
              height: 1.1,
            ),
          ),
        ],
      );
    } else if (widget.icon != null) {
      content = Icon(
        widget.icon,
        size: AppSizes.iconContainerSm * AppSizes.iconGlyphRatio,
        color: foreground,
      );
    } else {
      content = Text(
        widget.label,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: widget.showLabel
            ? AppTypography.title.copyWith(
                color: foreground,
                fontWeight: FontWeight.w800,
                height: 1.0,
              )
            : AppTypography.label.copyWith(
                color: foreground,
                fontWeight: FontWeight.w800,
                height: 1.0,
              ),
      );
    }

    final painter = _RemoteButtonPainter(
      accentColor: widget.accentColor,
      emphasized: widget.emphasized,
      finish: widget.finish,
      enabled: enabled,
      flatMode: settings.flatMode,
      reduceTransparency: settings.flatMode,
      borderRadius: radius,
      pressed: _press.controller,
      busy: widget.isBusy,
    );

    return Semantics(
      button: true,
      enabled: enabled,
      label: widget.isBusy ? 'Sending $semanticLabel' : semanticLabel,
      hint: widget.repeatable && enabled ? 'Press and hold to repeat' : null,
      onTap: enabled ? _onSemanticTap : null,
      child: ExcludeSemantics(
        child: Listener(
          behavior: HitTestBehavior.opaque,
          onPointerDown: _onPointerDown,
          onPointerUp: _onPointerRelease,
          onPointerCancel: _onPointerRelease,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTapUp: enabled ? _onTapUp : null,
            onTapCancel: enabled ? _onTapCancel : null,
            onLongPressStart: enabled && widget.repeatable
                ? _onLongPressStart
                : null,
            onLongPressEnd: enabled && widget.repeatable
                ? (_) => _onLongPressEnd()
                : null,
            onLongPressCancel: enabled && widget.repeatable
                ? _onLongPressEnd
                : null,
            child: RepaintBoundary(
              child: SizedBox(
                width: widget.size,
                height: widget.size,
                child: AnimatedBuilder(
                  animation: _press.controller,
                  // The painted face is static and raster-cached; the spring
                  // only updates a GPU transform per frame instead of
                  // repainting gradients, rims and blurs on every tick.
                  child: RepaintBoundary(
                    child: CustomPaint(
                      painter: painter,
                      child: Center(child: content),
                    ),
                  ),
                  builder: (context, child) {
                    final p = _press.value.clamp(0.0, 1.0);
                    return Transform.translate(
                      offset: Offset(0, sink * p),
                      child: Transform.scale(
                        scale: 1 - 0.04 * p,
                        child: child,
                      ),
                    );
                  },
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

Color _foregroundColor({
  required Color accent,
  required bool emphasized,
  required RemoteButtonFinish finish,
  required bool enabled,
}) {
  final Color base;
  if (emphasized) {
    base = ThemeData.estimateBrightnessForColor(accent) == Brightness.dark
        ? Colors.white
        : const Color(0xFF14171D);
  } else {
    base = const Color(0xFFF4F6FA);
  }
  return enabled ? base : base.withValues(alpha: 0.34);
}

/// Paints the convex physical key once per state change; the spring animation
/// is handled by the transform around the cached painter layer.
class _RemoteButtonPainter extends CustomPainter {
  _RemoteButtonPainter({
    required this.accentColor,
    required this.emphasized,
    required this.finish,
    required this.enabled,
    required this.flatMode,
    required this.reduceTransparency,
    required this.borderRadius,
    required this.pressed,
    required this.busy,
  }) : super(repaint: null);

  final Color accentColor;
  final bool emphasized;
  final RemoteButtonFinish finish;
  final bool enabled;
  final bool flatMode;
  final bool reduceTransparency;
  final double borderRadius;
  final Animation<double> pressed;
  final bool busy;

  @override
  void paint(Canvas canvas, Size size) {
    final p = pressed.value.clamp(0.0, 1.0);
    final inset = size.width * 0.055;
    final rect = Offset.zero & size;

    if (flatMode) {
      _paintFlat(canvas, size, rect, p);
      return;
    }

    final sink = size.height * 0.045 * p;
    final faceRect = rect.deflate(inset).translate(0, sink);
    final faceRadius = borderRadius - inset * 0.55;
    final face = RRect.fromRectAndRadius(
      faceRect,
      Radius.circular(faceRadius.clamp(6.0, size.width / 2)),
    );

    // Layered drop shadows, offset down/right from the top-left light.
    if (enabled) {
      final shadowOffset = (size.height * 0.075 - sink * 0.45).clamp(1.5, 9.0);
      final shadowPaint = Paint()
        ..color = (emphasized ? accentColor : Colors.black).withValues(
          alpha: (emphasized ? 0.34 : 0.5) - p * 0.14,
        )
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, size.width * 0.065);
      canvas.drawRRect(face.shift(Offset(0, shadowOffset)), shadowPaint);

      final contactPaint = Paint()
        ..color = Colors.black.withValues(alpha: 0.46 - p * 0.16)
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, size.width * 0.025);
      canvas.drawRRect(face.shift(Offset(0, 2.2 - p * 0.8)), contactPaint);
    }

    // Side wall (button thickness) beneath the convex cap.
    final wall = RRect.fromRectAndRadius(
      faceRect.shift(Offset(0, 3.0 - p * 1.8)),
      Radius.circular(faceRadius.clamp(6.0, size.width / 2)),
    );
    canvas.drawRRect(
      wall,
      Paint()
        ..color = (emphasized
            ? Color.lerp(accentColor, Colors.black, 0.62)!
            : const Color(0xFF07090C)),
    );

    // Face gradient, lit from the top-left and shaded bottom-right.
    final List<Color> faceColors;
    if (emphasized) {
      final light = Color.lerp(accentColor, Colors.white, 0.38)!;
      final dark = Color.lerp(accentColor, Colors.black, 0.48)!;
      faceColors = [
        Color.lerp(light, dark, p * 0.4)!,
        Color.lerp(accentColor, dark, 0.15 + p * 0.25)!,
        Color.lerp(dark, Colors.black, 0.12 + p * 0.2)!,
      ];
    } else if (finish == RemoteButtonFinish.metal) {
      faceColors = [
        Color.lerp(const Color(0xFFE8EDF4), const Color(0xFF8C96A5), p * 0.4)!,
        Color.lerp(const Color(0xFF98A2B0), const Color(0xFF5D6674), p * 0.4)!,
        Color.lerp(const Color(0xFF4B5360), const Color(0xFF2A2F38), p * 0.4)!,
      ];
    } else if (finish == RemoteButtonFinish.rubber) {
      faceColors = [
        Color.lerp(const Color(0xFF3C424E), const Color(0xFF282D36), p)!,
        Color.lerp(const Color(0xFF262B34), const Color(0xFF1A1E25), p)!,
        Color.lerp(const Color(0xFF12151A), const Color(0xFF0B0D11), p)!,
      ];
    } else {
      faceColors = [
        Color.lerp(const Color(0xFF454D5B), const Color(0xFF2F3641), p)!,
        Color.lerp(const Color(0xFF262C36), const Color(0xFF1C2129), p)!,
        Color.lerp(const Color(0xFF12161C), const Color(0xFF0C0F14), p)!,
      ];
    }

    final facePaint = Paint()
      ..shader = ui.Gradient.linear(
        faceRect.topLeft + Offset(faceRect.width * 0.12, 0),
        faceRect.bottomRight - Offset(faceRect.width * 0.1, 0),
        faceColors,
        const [0.0, 0.55, 1.0],
      );
    canvas.drawRRect(face, facePaint);

    // Convex top-left specular bloom.
    final highlightStrength = switch (finish) {
      RemoteButtonFinish.rubber => 0.2,
      RemoteButtonFinish.metal => 0.5,
      RemoteButtonFinish.glass => 0.36,
    };
    final bloomPaint = Paint()
      ..shader = ui.Gradient.radial(
        faceRect.topLeft + Offset(faceRect.width * 0.3, faceRect.height * 0.24),
        faceRect.width * 0.7,
        [
          Colors.white.withValues(
            alpha:
                (highlightStrength + (emphasized ? 0.12 : 0)) * (1 - p * 0.55),
          ),
          Colors.white.withValues(alpha: 0.04 * (1 - p)),
          Colors.transparent,
        ],
        const [0.0, 0.48, 1.0],
      );
    canvas.drawRRect(face, bloomPaint);

    // Lower inner shade for a rounded cap.
    final lowerShade = Paint()
      ..shader = ui.Gradient.radial(
        faceRect.bottomCenter - Offset(0, -faceRect.height * 0.12),
        faceRect.width * 0.72,
        [Colors.transparent, Colors.black.withValues(alpha: 0.26 + p * 0.16)],
        const [0.55, 1.0],
      );
    canvas.drawRRect(face, lowerShade);

    // Thin glass-like diagonal accent reflection (skipped for rubber).
    if (finish != RemoteButtonFinish.rubber) {
      canvas.save();
      canvas.clipRRect(face);
      final glossPaint = Paint()
        ..shader = ui.Gradient.linear(
          faceRect.topLeft,
          faceRect.bottomRight,
          [
            Colors.white.withValues(alpha: 0.11 * (1 - p * 0.6)),
            Colors.transparent,
            Colors.white.withValues(alpha: 0.035 * (1 - p * 0.6)),
          ],
          const [0.0, 0.42, 1.0],
        );
      final glossPath = Path()
        ..moveTo(faceRect.left, faceRect.top + faceRect.height * 0.16)
        ..lineTo(faceRect.left + faceRect.width * 0.58, faceRect.top)
        ..lineTo(faceRect.right, faceRect.top)
        ..lineTo(faceRect.right, faceRect.top + faceRect.height * 0.28)
        ..lineTo(faceRect.left + faceRect.width * 0.22, faceRect.bottom)
        ..lineTo(faceRect.left, faceRect.bottom)
        ..close();
      canvas.drawPath(glossPath, glossPaint);
      canvas.restore();
    }

    // Directional rim light: bright top-left, dark bottom-right.
    final rimPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.15
      ..shader = ui.Gradient.linear(
        faceRect.topLeft,
        faceRect.bottomRight,
        [
          Colors.white.withValues(alpha: 0.62 - p * 0.3),
          Colors.white.withValues(alpha: 0.08),
          Colors.black.withValues(alpha: 0.55),
        ],
        const [0.0, 0.5, 1.0],
      );
    canvas.drawRRect(face, rimPaint);

    if (emphasized && enabled) {
      // Soft accent glow around the primary button, kept tight for 60 fps.
      final glowPaint = Paint()
        ..color = accentColor.withValues(alpha: 0.22 - p * 0.08)
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, size.width * 0.11);
      canvas.drawRRect(face.inflate(1.5), glowPaint);
      canvas.drawRRect(face, facePaint);
    }
  }

  void _paintFlat(Canvas canvas, Size size, Rect rect, double p) {
    final rrect = RRect.fromRectAndRadius(
      rect.deflate(1.5),
      Radius.circular(borderRadius.clamp(6.0, size.width / 2)),
    );
    final Color fill;
    if (emphasized) {
      fill = Color.lerp(accentColor, Colors.black, enabled ? p * 0.18 : 0.55)!;
    } else {
      fill = Color.lerp(
        const Color(0xFF2B303A),
        const Color(0xFF1B1F26),
        p,
      )!.withValues(alpha: enabled ? 1 : 0.55);
    }
    canvas.drawRRect(rrect, Paint()..color = fill);
    canvas.drawRRect(
      rrect,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..color = Colors.white.withValues(alpha: emphasized ? 0.2 : 0.12),
    );
    if (busy) {
      canvas.drawRRect(
        rrect,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.4
          ..color = accentColor.withValues(alpha: 0.7),
      );
    }
  }

  @override
  bool shouldRepaint(covariant _RemoteButtonPainter oldDelegate) {
    return oldDelegate.accentColor != accentColor ||
        oldDelegate.emphasized != emphasized ||
        oldDelegate.finish != finish ||
        oldDelegate.enabled != enabled ||
        oldDelegate.flatMode != flatMode ||
        oldDelegate.reduceTransparency != reduceTransparency ||
        oldDelegate.borderRadius != borderRadius ||
        oldDelegate.pressed != pressed ||
        oldDelegate.busy != busy;
  }
}
