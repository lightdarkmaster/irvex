import 'package:flutter_svg/flutter_svg.dart';
import 'package:material_ui/material_ui.dart';

import '../theme/design_tokens.dart';

/// Clean Lucide line icon tinted with the current design token colour.
class LucideIcon extends StatelessWidget {
  const LucideIcon(this.icon, {super.key, this.size = 20, this.color});

  final AppLucide icon;
  final double size;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final resolved = color ?? Theme.of(context).colorScheme.onSurface;
    return SvgPicture.asset(
      icon.asset,
      width: size,
      height: size,
      colorFilter: ColorFilter.mode(resolved, BlendMode.srcIn),
      excludeFromSemantics: true,
    );
  }
}
