/// A diagnostic carrier burst used only to verify that the IR emitter fires.
///
/// This is deliberately **not** a device command or an encoded protocol
/// frame. It alternates 1 ms on and 1 ms off for 20 cycles (40 ms total), which
/// is long enough to see through many phone cameras and on an IR-sensitive
/// camera.
abstract final class DiagnosticBurst {
  static const int pulseMicroseconds = 1000;
  static const int pulsePairs = 20;

  static final List<int> pattern = List<int>.unmodifiable(
    List<int>.generate(pulsePairs * 2, (_) => pulseMicroseconds),
  );

  static int get totalMilliseconds =>
      (pattern.length * pulseMicroseconds) ~/ 1000;
}
