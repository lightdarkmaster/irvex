import 'package:material_ui/material_ui.dart';

import '../../domain/device_category.dart';

/// Accent-tinted rounded icon container for a category.
class CategoryIconBubble extends StatelessWidget {
  const CategoryIconBubble({
    super.key,
    required this.category,
    this.size = 48,
    this.iconSize,
    this.filled = false,
  });

  final DeviceCategory category;
  final double size;
  final double? iconSize;
  final bool filled;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: filled
            ? category.accent
            : Color.alphaBlend(
                category.accent.withValues(alpha: 0.18),
                colors.surfaceContainerHigh,
              ),
        borderRadius: BorderRadius.circular(size * 0.3),
      ),
      child: Icon(
        category.icon,
        size: iconSize ?? size * 0.5,
        color: filled ? category.onAccent : category.accent,
      ),
    );
  }
}

/// Reusable rounded card surface used by the smart-home UI.
class SurfaceCard extends StatelessWidget {
  const SurfaceCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.borderRadius = 22,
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
        color: borderColor ?? colors.outlineVariant.withValues(alpha: 0.35),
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
