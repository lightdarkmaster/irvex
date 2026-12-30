import '../ac/ac_state.dart';
import '../ir_protocol.dart';
import '../ir_signal.dart';
import 'waveform_builder.dart';

/// Pure-Dart Midea 48-bit air-conditioner encoder.
///
/// Every transmission carries the complete power, mode, temperature, fan,
/// sleep and off-timer state in one 48-bit frame. Swing and turbo are toggle
/// functions in the Midea protocol: when either changes from [previousState],
/// the matching special 48-bit frame is appended after the full-state frame.
///
/// Wire layout (MSB-first per byte, high byte first):
///   B5: Type/Header (0xA1 for a command frame)
///   B4: Power | Sleep | unknown | Fan(2) | Mode(3)
///   B3: temperature offset (Celsius: temp - 17) with fixed bit 6 set
///   B2: off-timer half-hours (bits 1..6), bit 0 fixed 1; 0x7F = no timer
///   B1: sensor/on-timer field; 0xFF = not used
///   B0: checksum
///
/// Checksum: reverse each of B1..B5, sum them, take two's complement, then
/// reverse the bits again.
///
/// Carrier 38 kHz. Each logical message is sent as the payload frame followed
/// by a completely inverted copy, matching the documented Midea framing.
///
/// Protocol fields and constants are implemented from the publicly documented
/// Midea protocol (IRremoteESP8266 `ir_Midea.h` / issue #1342 captures). No
/// GPL source code was copied.
abstract final class MideaAcEncoder {
  static const int defaultCarrierFrequencyHz = 38000;
  static const int headerMarkUs = 4480; // 56 ticks × 80 us
  static const int headerSpaceUs = 4480;
  static const int bitMarkUs = 560; // 7 ticks
  static const int oneSpaceUs = 1680; // 21 ticks
  static const int zeroSpaceUs = 560; // 7 ticks
  static const int interFrameGapUs = 5600; // (56 + 7 + 7) ticks
  static const int messageGapUs = 40000;

  static const List<int> swingToggleBytes = <int>[
    0xA2,
    0x01,
    0xFF,
    0xFF,
    0xFF,
    0x7C,
  ];
  static const List<int> turboToggleBytes = <int>[
    0xA2,
    0x09,
    0xFF,
    0xFF,
    0xFF,
    0x74,
  ];

  /// Encodes [state] into a complete frame, optionally appending the swing
  /// and/or turbo toggle frames when they differ from [previousState].
  ///
  /// When [previousState] is null, [AcState.initial] is used as the baseline,
  /// so a state with swing or turbo enabled sends its toggle frame once.
  static IrSignal encode(
    AcState state, {
    AcState? previousState,
    int carrierFrequencyHz = defaultCarrierFrequencyHz,
  }) {
    final previous = previousState ?? const AcState.initial();
    final builder = IrWaveformBuilder();
    _appendMessage(builder, stateBytes(state));
    if (state.swing != previous.swing) {
      _appendMessage(builder, swingToggleBytes);
    }
    if (state.turbo != previous.turbo) {
      _appendMessage(builder, turboToggleBytes);
    }
    return builder.build(
      carrierFrequencyHz: carrierFrequencyHz,
      protocol: IrProtocol.mideaAc,
    );
  }

  /// Builds the six wire-order bytes for [state], including the checksum.
  static List<int> stateBytes(AcState state) {
    if (state.temperatureC < AcState.minTemperatureC ||
        state.temperatureC > AcState.maxTemperatureC) {
      throw RangeError.range(
        state.temperatureC,
        AcState.minTemperatureC,
        AcState.maxTemperatureC,
        'temperatureC',
      );
    }
    if (!acTimerOptionsHours.contains(state.timerHours)) {
      throw ArgumentError.value(
        state.timerHours,
        'timerHours',
        'Midea timer must be one of $acTimerOptionsHours',
      );
    }

    final b5 = 0xA1; // Header 0b10100 << 3 | Type Command 0b001.
    final b4 =
        _modeCode(state.mode) |
        (_fanCode(state.fan) << 3) |
        (state.sleep ? 0x40 : 0) |
        (state.power ? 0x80 : 0);
    // Celsius offset with the fixed bit 6 set; bit 5 (Fahrenheit) stays 0.
    final b3 = ((state.temperatureC - AcState.minTemperatureC) & 0x1F) | 0x40;
    final b2 = state.timerHours == 0
        ? 0x7F // 1 | (0b111111 << 1): no off timer
        : 1 | (((state.timerHours * 2) & 0x3F) << 1);
    const b1 = 0xFF; // Sensor temperature / on timer unused.
    final bytes = <int>[b5, b4, b3, b2, b1];
    final checksum = checksumForBytes(bytes);
    return <int>[b5, b4, b3, b2, b1, checksum];
  }

  /// Computes the Midea checksum for wire bytes `[B5, B4, B3, B2, B1]`.
  static int checksumForBytes(List<int> highToLowBytes) {
    if (highToLowBytes.length != 5) {
      throw ArgumentError.value(
        highToLowBytes,
        'highToLowBytes',
        'Expected B5..B1 (five bytes).',
      );
    }
    var sum = 0;
    for (final byte in highToLowBytes) {
      sum += _reverseBits8(byte & 0xFF);
    }
    final negated = (256 - (sum & 0xFF)) & 0xFF;
    return _reverseBits8(negated);
  }

  static int _modeCode(AcMode mode) {
    return switch (mode) {
      AcMode.cool => 0, // 0b000
      AcMode.dry => 1, // 0b001
      AcMode.auto => 2, // 0b010
      AcMode.fan => 4, // 0b100
    };
  }

  static int _fanCode(AcFanSpeed fan) {
    return switch (fan) {
      AcFanSpeed.auto => 0,
      AcFanSpeed.low => 1,
      AcFanSpeed.medium => 2,
      AcFanSpeed.high => 3,
    };
  }

  static int _reverseBits8(int value) {
    var v = value & 0xFF;
    var result = 0;
    for (var i = 0; i < 8; i++) {
      result = (result << 1) | (v & 1);
      v >>= 1;
    }
    return result;
  }

  static void _appendMessage(IrWaveformBuilder builder, List<int> bytes) {
    for (var pass = 0; pass < 2; pass++) {
      builder.addMark(headerMarkUs);
      builder.addSpace(headerSpaceUs);
      for (final original in bytes) {
        final byte = pass == 0 ? original : original ^ 0xFF;
        for (var bit = 7; bit >= 0; bit--) {
          builder.addMark(bitMarkUs);
          builder.addSpace(((byte >> bit) & 1) == 1 ? oneSpaceUs : zeroSpaceUs);
        }
      }
      builder.addMark(bitMarkUs);
      builder.addSpace(pass == 0 ? interFrameGapUs : messageGapUs);
    }
  }
}
