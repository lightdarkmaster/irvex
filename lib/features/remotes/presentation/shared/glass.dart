import 'dart:ui' as ui;

import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../app/theme/design_tokens.dart';
import '../../../../core/settings/ui_settings.dart';

/// Glassmorphic panel: translucent fill, thin light border, soft shadow and a
/// clipped [BackdropFilter]. In flat low-power mode it becomes an opaque flat
/// surface with no blur or shadow.
class GlassPanel extends ConsumerWidget {
  const GlassPanel({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(AppSpacing.s16),
    this.borderRadius = AppRadii.lg,
    this.blur = AppEffects.glassBlur,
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
    final flatMode = ref.watch(
      uiSettingsProvider.select((settings) => settings.flatMode),
    );
    final theme = Theme.of(context);
    final dark = theme.brightness == Brightness.dark;
    final radius = BorderRadius.circular(borderRadius);

    if (flatMode) {
      return Container(
        padding: padding,
        decoration: BoxDecoration(
          color: tint ?? AppColors.flatGlassFill(theme.brightness),
          borderRadius: radius,
          border: Border.all(color: theme.colorScheme.outlineVariant),
        ),
        child: child,
      );
    }

    final base = tint ?? (dark ? AppColors.charcoalRaised : Colors.white);
    final fill = base.withValues(alpha: dark ? 0.64 : 0.72);
    final panel = Container(
      padding: padding,
      decoration: BoxDecoration(
        borderRadius: radius,
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color.alphaBlend(AppColors.glassHighlight(theme.brightness), fill),
            fill,
          ],
        ),
        border: Border.all(
          color: borderColor ?? AppColors.glassBorder(theme.brightness),
          width: 0.9,
        ),
        boxShadow: shadows
            ? [
                BoxShadow(
                  color: Colors.black.withValues(alpha: dark ? 0.34 : 0.08),
                  blurRadius: 16,
                  offset: const Offset(0, 8),
                ),
              ]
            : null,
      ),
      child: child,
    );

    return RepaintBoundary(
      child: ClipRRect(
        borderRadius: radius,
        child: BackdropFilter.grouped(
          filter: ui.ImageFilter.blur(
            sigmaX: blur,
            sigmaY: blur,
            tileMode: TileMode.mirror,
          ),
          child: panel,
        ),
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
    final flatMode = ref.watch(
      uiSettingsProvider.select((settings) => settings.flatMode),
    );
    final theme = Theme.of(context);
    final dark = theme.brightness == Brightness.dark;
    final radius = BorderRadius.vertical(
      top: Radius.circular(AppRadii.lg),
    );
    final base = dark ? AppColors.charcoalRaised : Colors.white;
    final fill = base.withValues(alpha: dark ? 0.86 : 0.9);
    final media = MediaQuery.of(context);
    final available =
        media.size.height -
        media.padding.top -
        media.viewInsets.bottom -
        AppSpacing.s16;
    final maxHeight = available < 0 ? 0.0 : available;

    final panel = Container(
      decoration: BoxDecoration(
        borderRadius: radius,
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color.alphaBlend(
              AppColors.glassHighlight(theme.brightness),
              fill,
            ),
            fill,
          ],
        ),
        border: Border.all(
          color: flatMode
              ? theme.colorScheme.outlineVariant
              : AppColors.glassBorder(theme.brightness),
          width: 0.9,
        ),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const SizedBox(height: AppSpacing.s8),
          Container(
            width: AppSpacing.s40,
            height: 4,
            decoration: BoxDecoration(
              color: dark
                  ? Colors.white.withValues(alpha: 0.28)
                  : Colors.black.withValues(alpha: 0.18),
              borderRadius: BorderRadius.circular(AppRadii.pill),
            ),
          ),
          Flexible(child: child),
        ],
      ),
    );

    final constrained = ConstrainedBox(
      constraints: BoxConstraints(maxHeight: maxHeight),
      child: panel,
    );
    if (flatMode) {
      return constrained;
    }

    return RepaintBoundary(
      child: ClipRRect(
        borderRadius: radius,
        child: BackdropFilter.grouped(
          filter: ui.ImageFilter.blur(
            sigmaX: AppEffects.sheetBlur,
            sigmaY: AppEffects.sheetBlur,
            tileMode: TileMode.mirror,
          ),
          child: constrained,
        ),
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
  }) : super(repaint: null);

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

    // Keep the full-screen backdrop static; tilt only animates the compact
    // remote slab, avoiding a full-screen repaint on every sensor sample.
    final t = Offset.zero;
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
        oldDelegate.flatMode != flatMode;
  }
}
