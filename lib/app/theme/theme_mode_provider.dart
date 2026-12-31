import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/settings/ui_settings_repository.dart';

/// App-wide theme mode. IRVEX launches dark-first; the Home app bar offers a
/// light/dark toggle whose preference is persisted between launches.
class ThemeModeController extends Notifier<ThemeMode> {
  @override
  ThemeMode build() => ref.watch(initialPreferencesProvider).themeMode;

  void toggle() {
    setMode(state == ThemeMode.dark ? ThemeMode.light : ThemeMode.dark);
  }

  void setMode(ThemeMode mode) {
    if (state == mode) {
      return;
    }
    state = mode;
    unawaited(
      ref
          .read(uiSettingsRepositoryProvider)
          .saveThemeMode(mode)
          .catchError((Object _) {}),
    );
  }
}

final themeModeProvider = NotifierProvider<ThemeModeController, ThemeMode>(
  ThemeModeController.new,
);
