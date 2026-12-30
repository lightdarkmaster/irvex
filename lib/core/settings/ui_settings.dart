import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// Accessibility and performance preferences for the redesigned remote UI.
@immutable
class UiSettings {
  const UiSettings({this.reduceMotion = false, this.flatMode = false});

  /// Disables spring animations, sensor tilt, staggered entrances and moving
  /// reflections. IR transmission and haptics keep working.
  final bool reduceMotion;

  /// Renders flat, low-power controls: no blur, shaders, glows, bevels or
  /// sensor-driven effects.
  final bool flatMode;

  bool get motionEnabled => !reduceMotion && !flatMode;

  UiSettings copyWith({bool? reduceMotion, bool? flatMode}) {
    return UiSettings(
      reduceMotion: reduceMotion ?? this.reduceMotion,
      flatMode: flatMode ?? this.flatMode,
    );
  }
}

class UiSettingsController extends Notifier<UiSettings> {
  @override
  UiSettings build() => const UiSettings();

  void setReduceMotion(bool value) {
    state = state.copyWith(reduceMotion: value);
  }

  void setFlatMode(bool value) {
    state = state.copyWith(flatMode: value);
  }
}

final uiSettingsProvider = NotifierProvider<UiSettingsController, UiSettings>(
  UiSettingsController.new,
);
