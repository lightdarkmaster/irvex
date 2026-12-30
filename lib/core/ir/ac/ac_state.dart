import 'package:flutter/foundation.dart';

/// Operating modes exposed by the air-conditioner screens.
enum AcMode {
  cool('Cool'),
  dry('Dry'),
  fan('Fan'),
  auto('Auto');

  const AcMode(this.label);
  final String label;
}

/// Fan speeds exposed by the air-conditioner screens.
enum AcFanSpeed {
  auto('Auto'),
  low('Low'),
  medium('Medium'),
  high('High');

  const AcFanSpeed(this.label);
  final String label;
}

/// Allowed off-timer durations in hours. Zero means no timer.
const List<int> acTimerOptionsHours = <int>[0, 1, 2, 4, 8];

/// The complete user-facing state of an air conditioner.
///
/// Every command on the AC screen encodes this entire state where the brand
/// protocol requires it, rather than sending independent increment buttons.
@immutable
class AcState {
  const AcState({
    required this.power,
    required this.mode,
    required this.temperatureC,
    required this.fan,
    required this.swing,
    required this.timerHours,
    required this.sleep,
    required this.turbo,
  });

  const AcState.initial()
    : power = false,
      mode = AcMode.cool,
      temperatureC = 24,
      fan = AcFanSpeed.auto,
      swing = false,
      timerHours = 0,
      sleep = false,
      turbo = false;

  static const int minTemperatureC = 17;
  static const int maxTemperatureC = 30;

  final bool power;
  final AcMode mode;
  final int temperatureC;
  final AcFanSpeed fan;
  final bool swing;
  final int timerHours;
  final bool sleep;
  final bool turbo;

  AcState copyWith({
    bool? power,
    AcMode? mode,
    int? temperatureC,
    AcFanSpeed? fan,
    bool? swing,
    int? timerHours,
    bool? sleep,
    bool? turbo,
  }) {
    return AcState(
      power: power ?? this.power,
      mode: mode ?? this.mode,
      temperatureC: (temperatureC ?? this.temperatureC).clamp(
        minTemperatureC,
        maxTemperatureC,
      ),
      fan: fan ?? this.fan,
      swing: swing ?? this.swing,
      timerHours: timerHours ?? this.timerHours,
      sleep: sleep ?? this.sleep,
      turbo: turbo ?? this.turbo,
    );
  }

  /// Next value in the off-timer cycle (Off → 1h → 2h → 4h → 8h → Off).
  int get nextTimerHours {
    final index = acTimerOptionsHours.indexOf(timerHours);
    if (index < 0 || index == acTimerOptionsHours.length - 1) {
      return acTimerOptionsHours.first;
    }
    return acTimerOptionsHours[index + 1];
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        other is AcState &&
            other.power == power &&
            other.mode == mode &&
            other.temperatureC == temperatureC &&
            other.fan == fan &&
            other.swing == swing &&
            other.timerHours == timerHours &&
            other.sleep == sleep &&
            other.turbo == turbo;
  }

  @override
  int get hashCode => Object.hash(
    power,
    mode,
    temperatureC,
    fan,
    swing,
    timerHours,
    sleep,
    turbo,
  );

  @override
  String toString() =>
      'AcState(power: $power, mode: ${mode.label}, temp: $temperatureC°C, '
      'fan: ${fan.label}, swing: $swing, timer: ${timerHours}h, '
      'sleep: $sleep, turbo: $turbo)';
}
