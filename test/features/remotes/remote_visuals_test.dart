import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:irvex/core/motion/tilt_motion.dart';
import 'package:irvex/features/remotes/presentation/tv/tv_remote_slab.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sensors_plus/sensors_plus.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('TiltMotion', () {
    test('smooths accelerometer samples into a subtle -1..1 tilt', () async {
      final controller = StreamController<AccelerometerEvent>.broadcast();
      addTearDown(controller.close);
      final tilt = TiltMotion(stream: controller.stream);
      addTearDown(tilt.dispose);

      expect(tilt.value, Offset.zero);
      controller.add(AccelerometerEvent(2.25, 9.8, 3.0, DateTime(2026)));
      await Future<void>.delayed(Duration.zero);

      expect(tilt.value.dx, closeTo(0.5 * 0.2, 0.001));
      expect(tilt.value.dy, closeTo(0.5 * 0.2, 0.001));

      for (var i = 0; i < 40; i++) {
        controller.add(AccelerometerEvent(2.25, 9.8, 3.0, DateTime(2026)));
      }
      await Future<void>.delayed(Duration.zero);
      expect(tilt.value.dx, closeTo(0.5, 0.02));
      expect(tilt.value.dy, closeTo(0.5, 0.02));
    });

    test('clamps extreme values and resets to level when disabled', () async {
      final controller = StreamController<AccelerometerEvent>.broadcast();
      addTearDown(controller.close);
      final tilt = TiltMotion(stream: controller.stream);
      addTearDown(tilt.dispose);

      for (var i = 0; i < 40; i++) {
        controller.add(AccelerometerEvent(40, 0, -60, DateTime(2026)));
      }
      await Future<void>.delayed(Duration.zero);
      expect(tilt.value.dx, closeTo(1.0, 0.02));
      expect(tilt.value.dy, closeTo(-1.0, 0.02));

      tilt.setEnabled(false);
      expect(tilt.enabled, isFalse);
      expect(tilt.value, Offset.zero);

      controller.add(AccelerometerEvent(3, 0, 3, DateTime(2026)));
      await Future<void>.delayed(Duration.zero);
      expect(tilt.value, Offset.zero);
    });

    test('stays level when the sensor stream errors', () async {
      final controller = StreamController<AccelerometerEvent>.broadcast();
      addTearDown(controller.close);
      final tilt = TiltMotion(stream: controller.stream);
      addTearDown(tilt.dispose);

      controller.addError(StateError('no accelerometer'));
      await Future<void>.delayed(Duration.zero);
      expect(tilt.value, Offset.zero);
    });
  });

  group('remote body style', () {
    test('maps brands to brushed aluminum or matte black finishes', () {
      expect(
        RemoteBodyFinish.forBrand('Samsung'),
        RemoteBodyFinish.brushedAluminum,
      );
      expect(
        RemoteBodyFinish.forBrand('Philips'),
        RemoteBodyFinish.brushedAluminum,
      );
      expect(RemoteBodyFinish.forBrand('Sony'), RemoteBodyFinish.matteBlack);
      expect(RemoteBodyFinish.forBrand('LG'), RemoteBodyFinish.matteBlack);
    });

    test('LED intensity pulses from the blink animation and rests at zero', () {
      final tilt = ValueNotifier<Offset>(Offset.zero);
      addTearDown(tilt.dispose);

      TvRemoteBodyPainter painterFor(double progress) {
        return TvRemoteBodyPainter(
          brand: 'Samsung',
          accentColor: const Color(0xFFFF7A45),
          finish: RemoteBodyFinish.brushedAluminum,
          ledBlink: AlwaysStoppedAnimation<double>(progress),
          tilt: tilt,
          shader: null,
          flatMode: false,
        );
      }

      expect(painterFor(0).ledIntensity, 0);
      expect(painterFor(1).ledIntensity, 0);
      // sin(pi * 1/6 * 3)^2 = sin(pi/2)^2 = 1
      expect(painterFor(1 / 6).ledIntensity, closeTo(1.0, 0.001));
    });

    test('the bundled fragment shader compiles for the runtime', () async {
      final program = await ui.FragmentProgram.fromAsset(
        'shaders/remote_body.frag',
      );
      expect(program.fragmentShader(), isNotNull);
    });
  });
}
