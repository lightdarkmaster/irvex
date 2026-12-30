import 'package:material_ui/material_ui.dart';

/// Material 3 themes for IRVEX. The app launches in dark mode.
abstract final class AppTheme {
  static const Color seedColor = Color(0xFFFF7A45);
  static const Color _darkBackground = Color(0xFF0D0F14);

  static ThemeData get light => _build(Brightness.light);

  static ThemeData get dark => _build(Brightness.dark);

  static ThemeData _build(Brightness brightness) {
    final scheme = ColorScheme.fromSeed(
      seedColor: seedColor,
      brightness: brightness,
    );
    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: scheme,
      scaffoldBackgroundColor: brightness == Brightness.dark
          ? _darkBackground
          : null,
      appBarTheme: const AppBarTheme(
        centerTitle: false,
        backgroundColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
      ),
    );
  }
}
