import 'package:flutter/physics.dart';
import 'package:flutter/widgets.dart';

/// One spring-driven 0..1 press value shared by physical remote controls.
///
/// It drives repaintable [CustomPainter]s via [controller], so a press only
/// repaints the control and never rebuilds the whole remote.
class PressSpring {
  PressSpring(TickerProvider vsync)
    : controller = AnimationController.unbounded(vsync: vsync);

  final AnimationController controller;

  double get value => controller.value;

  void animateTo(double target, {required bool instant}) {
    if (instant) {
      controller.stop();
      controller.value = target;
      return;
    }
    controller.animateWith(
      SpringSimulation(
        const SpringDescription(mass: 1, stiffness: 560, damping: 30),
        controller.value,
        target,
        controller.velocity,
      ),
    );
  }

  void dispose() {
    controller.dispose();
  }
}
