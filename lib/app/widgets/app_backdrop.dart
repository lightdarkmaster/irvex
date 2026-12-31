import 'dart:ui' as ui;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/settings/ui_settings.dart';
import '../theme/design_tokens.dart';

/// Subtle charcoal backdrop with two soft colour blooms behind the glass
/// navigation bar, device cards and dock. Flat low-power mode paints the solid
/// canvas only.
class AppBackdrop extends ConsumerWidget {
  const AppBackdrop({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final flatMode = ref.watch(
      uiSettingsProvider.select((settings) => settings.flatMode),
    );
    final brightness = Theme.of(context).brightness;
    return RepaintBoundary(
      child: CustomPaint(
        painter: _AppBackdropPainter(
          brightness: brightness,
          flatMode: flatMode,
        ),
        child: const SizedBox.expand(),
      ),
    );
  }
}

class _AppBackdropPainter extends CustomPainter {
  const _AppBackdropPainter({required this.brightness, required this.flatMode});

  final Brightness brightness;
  final bool flatMode;

  @override
  void paint(Canvas canvas, Size size) {
    final dark = brightness == Brightness.dark;
    final rect = Offset.zero & size;
    final baseColors = dark
        ? const [Color(0xFF08090B), AppColors.charcoal, Color(0xFF0E1115)]
        : const [
            Color(0xFFEDE8DF),
            AppColors.lightBackground,
            Color(0xFFF1ECE4),
          ];
    canvas.drawRect(
      rect,
      Paint()
        ..shader = ui.Gradient.linear(
          Offset.zero,
          Offset(size.width, size.height),
          baseColors,
          const [0.0, 0.52, 1.0],
        ),
    );
    if (flatMode) {
      return;
    }

    // Ember bloom behind the top-right glass navigation bar.
    final emberCenter = Offset(size.width * 0.96, size.height * 0.04);
    final emberRadius = size.longestSide * 0.62;
    canvas.drawRect(
      rect,
      Paint()
        ..shader = ui.Gradient.radial(
          emberCenter,
          emberRadius,
          [
            AppColors.accent.withValues(alpha: dark ? 0.17 : 0.11),
            AppColors.accent.withValues(alpha: dark ? 0.05 : 0.04),
            Colors.transparent,
          ],
          const [0.0, 0.44, 1.0],
        ),
    );

    // Muted cool bloom low on the left, visible through the floating dock.
    final coolCenter = Offset(size.width * 0.04, size.height * 0.74);
    final coolRadius = size.longestSide * 0.72;
    canvas.drawRect(
      rect,
      Paint()
        ..shader = ui.Gradient.radial(
          coolCenter,
          coolRadius,
          [
            AppColors.backdropCool.withValues(alpha: dark ? 0.18 : 0.12),
            AppColors.backdropCool.withValues(alpha: dark ? 0.04 : 0.03),
            Colors.transparent,
          ],
          const [0.0, 0.5, 1.0],
        ),
    );

    if (dark) {
      canvas.drawRect(
        rect,
        Paint()
          ..shader = ui.Gradient.linear(
            Offset(0, size.height * 0.68),
            Offset(0, size.height),
            const [Colors.transparent, Color(0x66000000)],
          ),
      );
    }
  }

  @override
  bool shouldRepaint(covariant _AppBackdropPainter oldDelegate) {
    return oldDelegate.brightness != brightness ||
        oldDelegate.flatMode != flatMode;
  }
}
