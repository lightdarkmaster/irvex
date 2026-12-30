import 'dart:ui' as ui;

import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/settings/ui_settings.dart';

/// Glassmorphic panel: translucent fill, thin light border, soft shadow and a
/// clipped [BackdropFilter]. In flat low-power mode it becomes an opaque flat
/// surface with no blur or shadow.
class GlassPanel extends ConsumerWidget {
  const GlassPanel({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(14),
    this.borderRadius = 24,
    this.blur = 20,
    this.tint,
    this.borderColor,
    this.shadows = true,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final double borderRadius;
  final double blur;
  final Color? tint;
  final Color? borderColor;
  final bool shadows;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(uiSettingsProvider);
    final theme = Theme.of(context);
    final dark = theme.brightness == Brightness.dark;
    final radius = BorderRadius.circular(borderRadius);

    if (settings.flatMode) {
      return Container(
        padding: padding,
        decoration: BoxDecoration(
          color:
              tint ??
              (dark
                  ? const Color(0xFF151920)
                  : theme.colorScheme.surfaceContainerLow),
          borderRadius: radius,
          border: Border.all(
            color: theme.colorScheme.outlineVariant.withValues(alpha: 0.55),
          ),
        ),
        child: child,
      );
    }

    final base = tint ?? (dark ? const Color(0xFF10141C) : Colors.white);
    final fill = base.withValues(alpha: dark ? 0.58 : 0.62);
    final panel = Container(
      padding: padding,
      decoration: BoxDecoration(
        borderRadius: radius,
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color.alphaBlend(
              Colors.white.withValues(alpha: dark ? 0.07 : 0.22),
              fill,
            ),
            fill,
          ],
        ),
        border: Border.all(
          color:
              borderColor ?? Colors.white.withValues(alpha: dark ? 0.15 : 0.75),
          width: 0.9,
        ),
        boxShadow: shadows
            ? [
                BoxShadow(
                  color: Colors.black.withValues(alpha: dark ? 0.3 : 0.09),
                  blurRadius: 24,
                  offset: const Offset(0, 12),
                ),
              ]
            : null,
      ),
      child: child,
    );

    return ClipRRect(
      borderRadius: radius,
      child: BackdropFilter(
        filter: ui.ImageFilter.blur(sigmaX: blur, sigmaY: blur),
        child: panel,
      ),
    );
  }
}

/// Opens a glassmorphic bottom sheet. The sheet frame supplies the blur,
/// translucent fill, thin top/side border, rounded top corners and grabber.
Future<T?> showGlassSheet<T>({
  required BuildContext context,
  required WidgetBuilder builder,
}) {
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Colors.transparent,
    elevation: 0,
    showDragHandle: false,
    barrierColor: Colors.black.withValues(alpha: 0.48),
    builder: (sheetContext) =>
        GlassSheetFrame(child: Builder(builder: builder)),
  );
}

/// Glass container used by [showGlassSheet].
class GlassSheetFrame extends ConsumerWidget {
  const GlassSheetFrame({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(uiSettingsProvider);
    final theme = Theme.of(context);
    final dark = theme.brightness == Brightness.dark;
    final radius = BorderRadius.vertical(top: Radius.circular(30));
    final base = dark ? const Color(0xFF11151D) : Colors.white;

    final panel = Container(
      decoration: BoxDecoration(
        borderRadius: radius,
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color.alphaBlend(
              Colors.white.withValues(alpha: dark ? 0.09 : 0.24),
              base.withValues(alpha: dark ? 0.82 : 0.9),
            ),
            base.withValues(alpha: dark ? 0.78 : 0.86),
          ],
        ),
        border: Border.all(
          color: settings.flatMode
              ? theme.colorScheme.outlineVariant
              : Colors.white.withValues(alpha: dark ? 0.17 : 0.8),
          width: 0.9,
        ),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const SizedBox(height: 10),
          Container(
            width: 38,
            height: 4,
            decoration: BoxDecoration(
              color: dark
                  ? Colors.white.withValues(alpha: 0.28)
                  : Colors.black.withValues(alpha: 0.18),
              borderRadius: BorderRadius.circular(999),
            ),
          ),
          Flexible(child: child),
        ],
      ),
    );

    if (settings.flatMode) {
      return panel;
    }

    return ClipRRect(
      borderRadius: radius,
      child: BackdropFilter(
        filter: ui.ImageFilter.blur(sigmaX: 28, sigmaY: 28),
        child: panel,
      ),
    );
  }
}

/// Soft gradient backdrop used behind the redesigned remote screens.
class AmbientBackdropPainter extends CustomPainter {
  AmbientBackdropPainter({
    required this.accentColor,
    required this.dark,
    required this.flatMode,
    this.tilt,
  }) : super(repaint: flatMode ? null : tilt);

  final Color accentColor;
  final bool dark;
  final bool flatMode;
  final ValueListenable<Offset>? tilt;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final base = Paint()
      ..shader = ui.Gradient.linear(
        Offset.zero,
        Offset(size.width, size.height),
        dark
            ? const [Color(0xFF05070B), Color(0xFF0B0F16), Color(0xFF07090D)]
            : const [Color(0xFFF7F4EF), Color(0xFFECF0F5), Color(0xFFF5F1EB)],
        const [0.0, 0.52, 1.0],
      );
    canvas.drawRect(rect, base);
    if (flatMode) {
      return;
    }

    final t = tilt?.value ?? Offset.zero;
    final shortest = size.shortestSide;
    final accentCenter = Offset(
      size.width * (0.16 + t.dx * 0.05),
      size.height * (0.13 + t.dy * 0.03),
    );
    canvas.drawRect(
      rect,
      Paint()
        ..shader = ui.Gradient.radial(
          accentCenter,
          shortest * 0.95,
          [
            accentColor.withValues(alpha: dark ? 0.23 : 0.18),
            accentColor.withValues(alpha: dark ? 0.07 : 0.05),
            Colors.transparent,
          ],
          const [0.0, 0.45, 1.0],
        ),
    );
    canvas.drawRect(
      rect,
      Paint()
        ..shader = ui.Gradient.radial(
          Offset(
            size.width * (0.92 - t.dx * 0.04),
            size.height * (0.82 - t.dy * 0.03),
          ),
          shortest * 0.85,
          [
            const Color(0xFF4F8DFF).withValues(alpha: dark ? 0.15 : 0.12),
            Colors.transparent,
          ],
        ),
    );
    if (dark) {
      canvas.drawRect(
        rect,
        Paint()
          ..shader = ui.Gradient.radial(
            Offset(size.width * 0.5, size.height * 0.45),
            shortest * 1.15,
            const [Colors.transparent, Color(0x66000000)],
            const [0.55, 1.0],
          ),
      );
    }
  }

  @override
  bool shouldRepaint(covariant AmbientBackdropPainter oldDelegate) {
    return oldDelegate.accentColor != accentColor ||
        oldDelegate.dark != dark ||
        oldDelegate.flatMode != flatMode ||
        oldDelegate.tilt != tilt;
  }
}
