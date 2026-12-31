import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'ui_settings_repository.dart';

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

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is UiSettings &&
          other.reduceMotion == reduceMotion &&
          other.flatMode == flatMode;

  @override
  int get hashCode => Object.hash(reduceMotion, flatMode);
}

class UiSettingsController extends Notifier<UiSettings> {
  @override
  UiSettings build() => ref.watch(initialPreferencesProvider).uiSettings;

  void setReduceMotion(bool value) {
    if (state.reduceMotion == value) {
      return;
    }
    state = state.copyWith(reduceMotion: value);
    _persist(state);
  }

  void setFlatMode(bool value) {
    if (state.flatMode == value) {
      return;
    }
    state = state.copyWith(flatMode: value);
    _persist(state);
  }

  void _persist(UiSettings settings) {
    unawaited(
      ref
          .read(uiSettingsRepositoryProvider)
          .saveUiSettings(settings)
          // A failed preference write must never interrupt remote control;
          // the in-memory value remains active for this session.
          .catchError((Object _) {}),
    );
  }
}

final uiSettingsProvider = NotifierProvider<UiSettingsController, UiSettings>(
  UiSettingsController.new,
);
