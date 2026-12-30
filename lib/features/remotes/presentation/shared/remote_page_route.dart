import 'package:material_ui/material_ui.dart';

/// Smooth fade + slight rise transition used when opening the redesigned TV
/// remote. Reduced-motion users get an instant page change while keeping the
/// rest of the app's flows unchanged.
class RemotePageRoute<T> extends PageRouteBuilder<T> {
  RemotePageRoute({required WidgetBuilder builder, required bool reduceMotion})
    : super(
        transitionDuration: Duration(milliseconds: reduceMotion ? 1 : 420),
        reverseTransitionDuration: Duration(
          milliseconds: reduceMotion ? 1 : 320,
        ),
        pageBuilder: (context, animation, secondaryAnimation) =>
            builder(context),
        transitionsBuilder: (context, animation, secondaryAnimation, child) {
          if (reduceMotion) {
            return child;
          }
          final curved = CurvedAnimation(
            parent: animation,
            curve: Curves.easeOutCubic,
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
