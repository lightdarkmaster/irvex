/// Formats a carrier frequency in hertz for display, for example `38000` as
/// `38 kHz` and `37900` as `37.9 kHz`.
String formatFrequency(int frequencyHz) {
  if (frequencyHz % 1000 == 0) {
    return '${frequencyHz ~/ 1000} kHz';
  }
  final khz = frequencyHz / 1000;
  final digits = khz == khz.roundToDouble() ? 0 : 1;
  return '${khz.toStringAsFixed(digits)} kHz';
}

/// Formats a carrier range as `30 kHz – 40 kHz`.
String formatFrequencyRange(int minHz, int maxHz) =>
    '${formatFrequency(minHz)} – ${formatFrequency(maxHz)}';
