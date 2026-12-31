import 'package:material_ui/material_ui.dart';

import 'design_tokens.dart';

/// Material 3 themes built only from [AppColors], [AppTypography] and the rest
/// of the design tokens. No seeded palette or stock component colours remain.
abstract final class AppTheme {
  /// Backwards-compatible alias for the single main accent.
  static const Color seedColor = AppColors.accent;

  static final ThemeData light = _build(_lightScheme, Brightness.light);

  static final ThemeData dark = _build(_darkScheme, Brightness.dark);

  static final ColorScheme _darkScheme =
      const ColorScheme.dark(
        primary: AppColors.accent,
        onPrimary: AppColors.onAccent,
        secondary: AppColors.accent,
        onSecondary: AppColors.onAccent,
        surface: AppColors.charcoal,
        onSurface: AppColors.textPrimary,
        error: AppColors.danger,
        onError: Color(0xFF2A0707),
      ).copyWith(
        surfaceContainerLowest: AppColors.charcoalDeep,
        surfaceContainerLow: AppColors.charcoalRaised,
        surfaceContainer: AppColors.charcoalSurface,
        surfaceContainerHigh: AppColors.charcoalSurfaceHigh,
        surfaceContainerHighest: const Color(0xFF242932),
        onSurfaceVariant: AppColors.textSecondary,
        outline: AppColors.charcoalOutlineStrong,
        outlineVariant: AppColors.charcoalOutline,
        tertiary: const Color(0xFF8FA3B5),
        onTertiary: const Color(0xFF0E1418),
        inverseSurface: const Color(0xFFECEAE4),
        onInverseSurface: const Color(0xFF14161B),
        inversePrimary: AppColors.accent,
        primaryContainer: const Color(0xFF3A2117),
        onPrimaryContainer: const Color(0xFFFFD9C7),
        secondaryContainer: const Color(0xFF232A33),
        onSecondaryContainer: AppColors.textPrimary,
        tertiaryContainer: const Color(0xFF20303A),
        onTertiaryContainer: const Color(0xFFD4E7F2),
        errorContainer: const Color(0xFF3B1717),
        onErrorContainer: const Color(0xFFFFD9D9),
        shadow: Colors.black,
        scrim: Colors.black,
      );

  static final ColorScheme _lightScheme =
      const ColorScheme.light(
        primary: AppColors.accent,
        onPrimary: AppColors.onAccent,
        secondary: AppColors.accent,
        onSecondary: AppColors.onAccent,
        surface: AppColors.lightBackground,
        onSurface: AppColors.lightTextPrimary,
        error: Color(0xFFB23A2B),
        onError: Colors.white,
      ).copyWith(
        surfaceContainerLowest: Colors.white,
        surfaceContainerLow: AppColors.lightSurface,
        surfaceContainer: const Color(0xFFF7F4EE),
        surfaceContainerHigh: AppColors.lightSurfaceHigh,
        surfaceContainerHighest: const Color(0xFFF0ECE4),
        onSurfaceVariant: AppColors.lightTextSecondary,
        outline: AppColors.lightOutlineStrong,
        outlineVariant: AppColors.lightOutline,
        tertiary: const Color(0xFF4E6474),
        onTertiary: Colors.white,
        inverseSurface: const Color(0xFF1A1C20),
        onInverseSurface: AppColors.textPrimary,
        inversePrimary: AppColors.accent,
        primaryContainer: const Color(0xFFFFE3D4),
        onPrimaryContainer: const Color(0xFF3A1808),
        secondaryContainer: const Color(0xFFEAE5DC),
        onSecondaryContainer: AppColors.lightTextPrimary,
        tertiaryContainer: const Color(0xFFDDE7EE),
        onTertiaryContainer: const Color(0xFF17242D),
        errorContainer: const Color(0xFFFFDAD4),
        onErrorContainer: const Color(0xFF3F0A04),
        shadow: Colors.black,
        scrim: Colors.black,
      );

  static ThemeData _build(ColorScheme scheme, Brightness brightness) {
    final dark = brightness == Brightness.dark;
    final textTheme = AppTypography.textTheme(
      scheme.onSurface,
      scheme.onSurfaceVariant,
    );
    final buttonTextStyle = AppTypography.bodyStrong;
    final buttonShape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(AppRadii.md),
    );
    final inputBorder = OutlineInputBorder(
      borderRadius: BorderRadius.circular(AppRadii.md),
      borderSide: BorderSide(color: scheme.outlineVariant),
    );

    final base = ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: scheme,
      fontFamily: AppTypography.family,
      scaffoldBackgroundColor: scheme.surface,
      canvasColor: scheme.surface,
      textTheme: textTheme,
      primaryTextTheme: AppTypography.textTheme(
        scheme.onPrimary,
        scheme.onPrimary.withValues(alpha: 0.78),
      ),
      splashColor: scheme.primary.withValues(alpha: 0.12),
      highlightColor: scheme.primary.withValues(alpha: 0.06),
      hoverColor: scheme.primary.withValues(alpha: 0.05),
      dividerColor: scheme.outlineVariant,
    );

    return base.copyWith(
      iconTheme: IconThemeData(color: scheme.onSurfaceVariant, size: 20),
      primaryIconTheme: IconThemeData(color: scheme.onPrimary, size: 20),
      appBarTheme: AppBarTheme(
        centerTitle: false,
        backgroundColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        iconTheme: IconThemeData(color: scheme.onSurface, size: 22),
        actionsIconTheme: IconThemeData(color: scheme.onSurface, size: 22),
        titleTextStyle: AppTypography.title.copyWith(color: scheme.onSurface),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size(48, 48),
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.s16,
            vertical: AppSpacing.s8,
          ),
          shape: buttonShape,
          textStyle: buttonTextStyle,
          backgroundColor: scheme.primary,
          foregroundColor: scheme.onPrimary,
          disabledBackgroundColor: scheme.surfaceContainerHighest,
          disabledForegroundColor: scheme.onSurfaceVariant,
          elevation: 0,
          surfaceTintColor: Colors.transparent,
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(48, 48),
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.s16,
            vertical: AppSpacing.s8,
          ),
          shape: buttonShape,
          textStyle: buttonTextStyle,
          foregroundColor: scheme.onSurface,
          side: BorderSide(color: scheme.outlineVariant),
          surfaceTintColor: Colors.transparent,
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          minimumSize: const Size(48, 48),
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.s16,
            vertical: AppSpacing.s8,
          ),
          shape: buttonShape,
          textStyle: buttonTextStyle,
          foregroundColor: scheme.primary,
        ),
      ),
      iconButtonTheme: IconButtonThemeData(
        style: ButtonStyle(
          minimumSize: const WidgetStatePropertyAll(Size.square(48)),
          padding: const WidgetStatePropertyAll(EdgeInsets.all(AppSpacing.s8)),
          iconSize: const WidgetStatePropertyAll(20),
          foregroundColor: WidgetStateProperty.resolveWith((states) {
            if (states.contains(WidgetState.disabled)) {
              return scheme.onSurfaceVariant.withValues(alpha: 0.4);
            }
            return scheme.onSurface;
          }),
          overlayColor: WidgetStatePropertyAll(
            scheme.primary.withValues(alpha: 0.10),
          ),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: scheme.surfaceContainer,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.s16,
          vertical: AppSpacing.s16,
        ),
        labelStyle: AppTypography.body.copyWith(color: scheme.onSurfaceVariant),
        floatingLabelStyle: AppTypography.body.copyWith(
          color: scheme.primary,
          fontWeight: FontWeight.w700,
        ),
        hintStyle: AppTypography.body.copyWith(color: scheme.onSurfaceVariant),
        helperStyle: AppTypography.label.copyWith(
          color: scheme.onSurfaceVariant,
        ),
        errorStyle: AppTypography.label.copyWith(color: scheme.error),
        prefixIconColor: scheme.onSurfaceVariant,
        suffixIconColor: scheme.onSurfaceVariant,
        border: inputBorder,
        enabledBorder: inputBorder,
        focusedBorder: inputBorder.copyWith(
          borderSide: BorderSide(color: scheme.primary, width: 1.5),
        ),
        errorBorder: inputBorder.copyWith(
          borderSide: BorderSide(color: scheme.error),
        ),
        focusedErrorBorder: inputBorder.copyWith(
          borderSide: BorderSide(color: scheme.error, width: 1.5),
        ),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: scheme.surfaceContainerLow,
        modalBackgroundColor: scheme.surfaceContainerLow,
        surfaceTintColor: Colors.transparent,
        showDragHandle: true,
        dragHandleColor: scheme.outline,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(
            top: Radius.circular(AppRadii.lg),
          ),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: scheme.surfaceContainerHigh,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadii.lg),
        ),
        titleTextStyle: AppTypography.title.copyWith(color: scheme.onSurface),
        contentTextStyle: AppTypography.body.copyWith(
          color: scheme.onSurfaceVariant,
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: scheme.inverseSurface,
        elevation: 0,
        insetPadding: const EdgeInsets.all(AppSpacing.s16),
        contentTextStyle: AppTypography.body.copyWith(
          color: scheme.onInverseSurface,
          fontWeight: FontWeight.w600,
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadii.md),
        ),
      ),
      cardTheme: CardThemeData(
        color: scheme.surfaceContainerLow,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadii.lg),
          side: BorderSide(color: scheme.outlineVariant),
        ),
      ),
      listTileTheme: ListTileThemeData(
        iconColor: scheme.onSurfaceVariant,
        textColor: scheme.onSurface,
        titleTextStyle: AppTypography.bodyStrong.copyWith(
          color: scheme.onSurface,
        ),
        subtitleTextStyle: AppTypography.label.copyWith(
          color: scheme.onSurfaceVariant,
        ),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.s16,
          vertical: AppSpacing.s8,
        ),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: scheme.surfaceContainerHigh,
        selectedColor: Color.alphaBlend(
          scheme.primary.withValues(alpha: 0.18),
          scheme.surfaceContainerHigh,
        ),
        side: BorderSide(color: scheme.outlineVariant),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadii.pill),
        ),
        labelStyle: AppTypography.label.copyWith(color: scheme.onSurface),
        secondaryLabelStyle: AppTypography.label.copyWith(
          color: scheme.onSurface,
        ),
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.s8),
      ),
      tooltipTheme: TooltipThemeData(
        decoration: BoxDecoration(
          color: scheme.surfaceContainerHighest,
          borderRadius: BorderRadius.circular(AppRadii.sm),
          border: Border.all(color: scheme.outlineVariant),
        ),
        textStyle: AppTypography.label.copyWith(color: scheme.onSurface),
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.s8,
          vertical: AppSpacing.s8,
        ),
        waitDuration: const Duration(milliseconds: 400),
      ),
      dividerTheme: DividerThemeData(
        color: scheme.outlineVariant.withValues(alpha: dark ? 0.7 : 1),
        thickness: 1,
        space: 1,
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(
        color: scheme.primary,
        linearTrackColor: scheme.outlineVariant,
        circularTrackColor: Colors.transparent,
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith((states) {
          return states.contains(WidgetState.selected)
              ? scheme.onPrimary
              : scheme.onSurfaceVariant;
        }),
        trackColor: WidgetStateProperty.resolveWith((states) {
          return states.contains(WidgetState.selected)
              ? scheme.primary
              : scheme.surfaceContainerHighest;
        }),
        trackOutlineColor: WidgetStatePropertyAll(scheme.outlineVariant),
      ),
      textSelectionTheme: TextSelectionThemeData(
        cursorColor: scheme.primary,
        selectionColor: scheme.primary.withValues(alpha: 0.28),
        selectionHandleColor: scheme.primary,
      ),
    );
  }
}
