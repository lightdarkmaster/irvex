import 'package:material_ui/material_ui.dart';

import '../../../../app/theme/design_tokens.dart';

/// Smooth fade + slight rise transition used when opening a remote. Reduced
/// motion users get an instant page change while keeping the rest of the flow.
class RemotePageRoute<T> extends PageRouteBuilder<T> {
  RemotePageRoute({required WidgetBuilder builder, required bool reduceMotion})
    : super(
        transitionDuration: reduceMotion ? Duration.zero : AppMotion.page,
        reverseTransitionDuration: reduceMotion
            ? Duration.zero
            : AppMotion.pageReverse,
        pageBuilder: (context, animation, secondaryAnimation) =>
            builder(context),
        transitionsBuilder: (context, animation, secondaryAnimation, child) {
          if (reduceMotion) {
            return child;
          }
          final curved = CurvedAnimation(
            parent: animation,
            curve: AppMotion.emphasized,
            reverseCurve: Curves.easeInCubic,
          );
          return FadeTransition(
            opacity: curved,
            child: SlideTransition(
              position: Tween<Offset>(
                begin: const Offset(0, 0.035),
                end: Offset.zero,
              ).animate(curved),
              child: child,
            ),
          );
        },
      );
}
