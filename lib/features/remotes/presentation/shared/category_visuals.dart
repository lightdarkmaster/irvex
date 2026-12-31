import 'package:material_ui/material_ui.dart';

import '../../../../app/theme/design_tokens.dart';
import '../../../../app/widgets/icon_container.dart';
import '../../domain/device_category.dart';

/// Category emblem backed by the bundled Fluent Emoji 3D artwork.
///
/// Kept as the shared emblem for remote headers and setup chrome so a Hero
/// from a Home card lands on the same icon style.
class CategoryIconBubble extends StatelessWidget {
  const CategoryIconBubble({
    super.key,
    required this.category,
    this.size = AppSizes.iconContainerMd,
    this.filled = false,
  });

  final DeviceCategory category;
  final double size;
  final bool filled;

  @override
  Widget build(BuildContext context) {
    return IconContainer.artwork(
      category: category,
      size: size,
      filled: filled,
      showGlow: filled,
    );
  }
}

/// Reusable rounded card surface used by the remaining setup/remote screens
/// while they are migrated to the new design tokens.
class SurfaceCard extends StatelessWidget {
  const SurfaceCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(AppSpacing.s16),
    this.borderRadius = AppRadii.lg,
    this.color,
    this.borderColor,
    this.onTap,
    this.semanticLabel,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final double borderRadius;
  final Color? color;
  final Color? borderColor;
  final VoidCallback? onTap;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final radius = BorderRadius.circular(borderRadius);
    final decoration = BoxDecoration(
      color: color ?? colors.surfaceContainerLow,
      borderRadius: radius,
      border: Border.all(
        color: borderColor ?? colors.outlineVariant.withValues(alpha: 0.6),
      ),
    );

    final content = Padding(padding: padding, child: child);
    if (onTap == null) {
      return DecoratedBox(decoration: decoration, child: content);
    }
    return Semantics(
      button: true,
      label: semanticLabel,
      child: Material(
        color: Colors.transparent,
        child: Ink(
          decoration: decoration,
          child: InkWell(borderRadius: radius, onTap: onTap, child: content),
        ),
      ),
    );
  }
}
