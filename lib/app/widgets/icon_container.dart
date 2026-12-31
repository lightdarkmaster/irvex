import 'package:material_ui/material_ui.dart';

import '../../features/remotes/domain/device_category.dart';
import '../theme/design_tokens.dart';
import 'device_artwork.dart';

/// One reusable container for every icon circle / tile in the app.
///
/// Containers only use the fixed size tokens [AppSizes.iconContainerSm] (40),
/// [AppSizes.iconContainerMd] (56) and [AppSizes.iconContainerLg] (72). Glyphs
/// and 3D artwork are centred at [AppSizes.iconGlyphRatio] (~58%) of the
/// container, and 3D artwork always uses [BoxFit.contain].
class IconContainer extends StatelessWidget {
  const IconContainer({
    super.key,
    required this.size,
    required this.child,
    this.backgroundColor,
    this.borderColor,
    this.borderRadius,
    this.circular = false,
    this.semanticLabel,
    this.semanticButton = false,
  }) : assert(
         size == AppSizes.iconContainerSm ||
             size == AppSizes.iconContainerMd ||
             size == AppSizes.iconContainerLg,
         'IconContainer must use a fixed size token (40, 56 or 72).',
       );

  /// Square container size, one of the [AppSizes] icon container tokens.
  final double size;
  final Widget child;
  final Color? backgroundColor;
  final Color? borderColor;
  final double? borderRadius;
  final bool circular;
  final String? semanticLabel;
  final bool semanticButton;

  /// Circular/rounded glyph icon container. The icon is drawn at ~58% of the
  /// container size and optically centred.
  factory IconContainer.glyph({
    Key? key,
    required IconData icon,
    double size = AppSizes.iconContainerSm,
    Color? iconColor,
    Color? backgroundColor,
    Color? borderColor,
    bool circular = false,
    double? borderRadius,
    String? semanticLabel,
    bool semanticButton = false,
  }) {
    final glyphSize = size * AppSizes.iconGlyphRatio;
    return IconContainer(
      key: key,
      size: size,
      backgroundColor: backgroundColor,
      borderColor: borderColor,
      borderRadius: borderRadius,
      circular: circular,
      semanticLabel: semanticLabel,
      semanticButton: semanticButton,
      child: Icon(icon, size: glyphSize, color: iconColor),
    );
  }

  /// Muted category-tint container with the bundled 3D category artwork.
  factory IconContainer.artwork({
    Key? key,
    required DeviceCategory category,
    double size = AppSizes.iconContainerMd,
    bool filled = false,
    bool showGlow = false,
    Color? backgroundColor,
    Color? borderColor,
    double? borderRadius,
    String? semanticLabel,
  }) {
    final tint = AppColors.categoryTint(category);
    final artworkSize = size * AppSizes.iconGlyphRatio;
    return IconContainer(
      key: key,
      size: size,
      backgroundColor:
          backgroundColor ?? (filled ? tint.withValues(alpha: 0.12) : null),
      borderColor:
          borderColor ?? (filled ? tint.withValues(alpha: 0.18) : null),
      borderRadius:
          borderRadius ?? (size >= AppSizes.iconContainerMd ? AppRadii.md : AppRadii.sm),
      semanticLabel: semanticLabel,
      child: DeviceArtwork(
        category: category,
        size: artworkSize,
        showGlow: showGlow,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final radius = circular
        ? BorderRadius.circular(AppRadii.pill)
        : BorderRadius.circular(
            borderRadius ??
                (size >= AppSizes.iconContainerMd ? AppRadii.md : AppRadii.sm),
          );
    final container = Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: backgroundColor,
        shape: circular ? BoxShape.circle : BoxShape.rectangle,
        borderRadius: circular ? null : radius,
        border: borderColor == null
            ? null
            : Border.all(color: borderColor!, width: 0.9),
      ),
      child: Center(child: child),
    );
    if (semanticLabel == null) {
      return container;
    }
    return Semantics(
      label: semanticLabel,
      button: semanticButton,
      child: ExcludeSemantics(child: container),
    );
  }
}
