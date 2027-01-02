import 'package:material_ui/material_ui.dart';

import '../../features/remotes/domain/device_category.dart';
import '../theme/design_tokens.dart';

/// Bundled 3D artwork from Microsoft Fluent Emoji 3D for a device category,
/// sitting on a small muted category-tint bloom. The same widget is used in
/// empty states and remote headers so the 3D style stays consistent.
class DeviceArtwork extends StatelessWidget {
  const DeviceArtwork({
    super.key,
    required this.category,
    this.size = AppSizes.artworkCard,
    this.showGlow = true,
  });

  final DeviceCategory category;
  final double size;
  final bool showGlow;

  @override
  Widget build(BuildContext context) {
    final tint = AppColors.categoryTint(category);
    final glowSize = size * 1.35;
    final targetPx = (size * MediaQuery.devicePixelRatioOf(context)).round();
    final cacheWidth = targetPx < AppSizes.iconAssetMaxPx ? targetPx : null;
    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        alignment: Alignment.center,
        clipBehavior: Clip.none,
        children: [
          if (showGlow)
            Container(
              width: glowSize,
              height: glowSize,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  colors: [
                    tint.withValues(alpha: 0.22),
                    tint.withValues(alpha: 0.06),
                    Colors.transparent,
                  ],
                  stops: const [0.0, 0.55, 1.0],
                ),
              ),
            ),
          Image.asset(
            AppIcons3d.forCategory(category),
            width: size,
            height: size,
            cacheWidth: cacheWidth,
            fit: BoxFit.contain,
            filterQuality: FilterQuality.medium,
            gaplessPlayback: true,
            excludeFromSemantics: true,
            errorBuilder: (_, _, _) => const SizedBox.shrink(),
          ),
        ],
      ),
    );
  }
}

/// Bundled 3D artwork for the empty Home state. Exact handheld-remote artwork
/// is not part of Fluent Emoji 3D; the same-set control-knobs render is used
/// and flagged in the icon audit rather than mixing another icon style.
class EmptyRemoteArtwork extends StatelessWidget {
  const EmptyRemoteArtwork({super.key, this.size = AppSizes.artworkEmpty});

  final double size;

  @override
  Widget build(BuildContext context) {
    final glow = size * 1.5;
    final targetPx = (size * MediaQuery.devicePixelRatioOf(context)).round();
    final cacheWidth = targetPx < AppSizes.iconAssetMaxPx ? targetPx : null;
    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        alignment: Alignment.center,
        clipBehavior: Clip.none,
        children: [
          Container(
            width: glow,
            height: glow,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: RadialGradient(
                colors: [
                  AppColors.accent.withValues(alpha: 0.18),
                  AppColors.accent.withValues(alpha: 0.04),
                  Colors.transparent,
                ],
                stops: const [0.0, 0.55, 1.0],
              ),
            ),
          ),
          Image.asset(
            AppIcons3d.emptyRemote,
            width: size,
            height: size,
            cacheWidth: cacheWidth,
            fit: BoxFit.contain,
            filterQuality: FilterQuality.medium,
            gaplessPlayback: true,
            excludeFromSemantics: true,
            errorBuilder: (_, _, _) => const SizedBox.shrink(),
          ),
        ],
      ),
    );
  }
}
