/// Shared argument validation for protocol encoders.
abstract final class EncoderValidation {
  static const int maxRepeats = 100;

  /// Verifies that [value] fits in an unsigned [bits]-wide field.
  static void unsignedBits(int value, int bits, String name) {
    final max = (1 << bits) - 1;
    RangeError.checkValueInInterval(value, 0, max, name);
  }

  static void repeats(int repeats, {int min = 0}) {
    RangeError.checkValueInInterval(repeats, min, maxRepeats, 'repeats');
  }
}
