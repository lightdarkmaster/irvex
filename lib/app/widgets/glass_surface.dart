import 'dart:ui' as ui;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/settings/ui_settings.dart';
import '../theme/design_tokens.dart';

/// Frosted glass surface reserved for navigation bars, bottom sheets and
/// device cards. One clipped backdrop blur, translucent charcoal fill, a hairline
/// light border and a soft shadow. Flat mode swaps to an opaque surface.
class GlassSurface extends ConsumerWidget {
  const GlassSurface({
    super.key,
    required this.child,
    this.padding = EdgeInsets.zero,
    this.radius = AppRadii.lg,
    this.blur = AppEffects.glassBlur,
    this.tint,
    this.showBorder = true,
    this.showShadow = true,
    this.borderRadius,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final double radius;
  final double blur;
  final Color? tint;
  final bool showBorder;
  final bool showShadow;
  final BorderRadius? borderRadius;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final flatMode = ref.watch(
      uiSettingsProvider.select((settings) => settings.flatMode),
    );
    final theme = Theme.of(context);
    final brightness = theme.brightness;
    final dark = brightness == Brightness.dark;
    final radiusValue = borderRadius ?? BorderRadius.circular(radius);

    if (flatMode) {
      final flatColor = tint == null
          ? AppColors.flatGlassFill(brightness)
          : Color.alphaBlend(
              tint!.withValues(alpha: dark ? 0.10 : 0.08),
              AppColors.flatGlassFill(brightness),
            );
      return Container(
        padding: padding,
        decoration: BoxDecoration(
          color: flatColor,
          borderRadius: radiusValue,
          border: showBorder
              ? Border.all(color: theme.colorScheme.outlineVariant)
              : null,
        ),
        child: child,
      );
    }

    final base = tint ?? (dark ? AppColors.charcoalRaised : Colors.white);
    final fill = base.withValues(alpha: dark ? 0.62 : 0.72);
    final panel = Container(
      padding: padding,
      decoration: BoxDecoration(
        borderRadius: radiusValue,
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color.alphaBlend(AppColors.glassHighlight(brightness), fill),
            fill,
          ],
        ),
        border: showBorder
            ? Border.all(color: AppColors.glassBorder(brightness), width: 0.9)
            : null,
        boxShadow: showShadow
            ? [
                BoxShadow(
                  color: Colors.black.withValues(alpha: dark ? 0.34 : 0.08),
                  blurRadius: 16,
                  offset: const Offset(0, 8),
                ),
                if (dark)
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.18),
                    blurRadius: 2,
                    offset: const Offset(0, 1),
                  ),
              ]
            : null,
      ),
      child: child,
    );

    return RepaintBoundary(
      child: ClipRRect(
        borderRadius: radiusValue,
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

/// Edge-to-edge glass fill for the collapsing navigation bar. It only clips
/// and blurs behind the bar itself so scrolling content passes underneath.
class GlassBarFill extends ConsumerWidget {
  const GlassBarFill({
    super.key,
    required this.child,
    this.blur = AppEffects.glassBlur,
  });

  final Widget child;
  final double blur;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final flatMode = ref.watch(
      uiSettingsProvider.select((settings) => settings.flatMode),
    );
    final theme = Theme.of(context);
    final brightness = theme.brightness;

    if (flatMode) {
      return DecoratedBox(
        decoration: BoxDecoration(
          color: AppColors.flatGlassFill(brightness),
          border: Border(
            bottom: BorderSide(color: theme.colorScheme.outlineVariant),
          ),
        ),
        child: child,
      );
    }

    final fill = AppColors.glassFill(brightness);
    final panel = DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Color.alphaBlend(AppColors.glassHighlight(brightness), fill),
            fill,
          ],
        ),
        border: Border(
          bottom: BorderSide(
            color: AppColors.glassBorder(brightness),
            width: 0.9,
          ),
        ),
      ),
      child: child,
    );

    return RepaintBoundary(
      child: ClipRect(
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
