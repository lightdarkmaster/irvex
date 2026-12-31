import 'dart:io';
import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:irvex/app/theme/app_theme.dart';
import 'package:irvex/app/theme/design_tokens.dart';
import 'package:irvex/features/remotes/domain/device_category.dart';
import 'package:material_ui/material_ui.dart';

double _relativeLuminance(Color color) {
  double channel(double value) {
    return value <= 0.04045
        ? value / 12.92
        : math.pow((value + 0.055) / 1.055, 2.4).toDouble();
  }

  return 0.2126 * channel(color.r) +
      0.7152 * channel(color.g) +
      0.0722 * channel(color.b);
}

double _contrast(Color a, Color b) {
  final la = _relativeLuminance(a);
  final lb = _relativeLuminance(b);
  final lighter = math.max(la, lb);
  final darker = math.min(la, lb);
  return (lighter + 0.05) / (darker + 0.05);
}

void main() {
  test('spacing tokens sit on the 8 pt grid', () {
    const spacing = <double>[
      AppSpacing.s0,
      AppSpacing.s8,
      AppSpacing.s16,
      AppSpacing.s24,
      AppSpacing.s32,
      AppSpacing.s40,
      AppSpacing.s48,
      AppSpacing.s64,
    ];
    for (final value in spacing) {
      expect(value % 8, 0, reason: '$value must be a multiple of 8');
    }
    expect(
      const <double>[
        AppSizes.touchTarget,
        AppSizes.navToolbarHeight,
        AppSizes.navExpandedHeight,
        AppSizes.dockHeight,
        AppSizes.addTileHeight,
        AppSizes.favoriteCardHeight,
        AppSizes.compactRowHeight,
        AppSizes.compactTileHeight,
        AppSizes.listBottomInset,
      ].every((value) => value % 8 == 0),
      isTrue,
    );
  });

  test('type ramp is one family with four sizes', () {
    const styles = <TextStyle>[
      AppTypography.display,
      AppTypography.title,
      AppTypography.body,
      AppTypography.label,
    ];
    expect(styles.map((style) => style.fontSize).toSet(), <double>{
      32,
      20,
      14,
      12,
    });
    expect(
      styles.every((style) => style.fontFamily == AppTypography.family),
      isTrue,
    );

    for (final theme in <ThemeData>[AppTheme.dark, AppTheme.light]) {
      expect(theme.textTheme.bodyMedium?.fontFamily, 'PlusJakartaSans');
      final sizes = <double?>{
        theme.textTheme.displayLarge?.fontSize,
        theme.textTheme.displayMedium?.fontSize,
        theme.textTheme.displaySmall?.fontSize,
        theme.textTheme.headlineLarge?.fontSize,
        theme.textTheme.headlineMedium?.fontSize,
        theme.textTheme.headlineSmall?.fontSize,
        theme.textTheme.titleLarge?.fontSize,
        theme.textTheme.titleMedium?.fontSize,
        theme.textTheme.titleSmall?.fontSize,
        theme.textTheme.bodyLarge?.fontSize,
        theme.textTheme.bodyMedium?.fontSize,
        theme.textTheme.bodySmall?.fontSize,
        theme.textTheme.labelLarge?.fontSize,
        theme.textTheme.labelMedium?.fontSize,
        theme.textTheme.labelSmall?.fontSize,
      };
      expect(sizes, <double>{32, 20, 14, 12});
    }
  });

  test('themes use explicit charcoal/paper colours and one accent', () {
    final dark = AppTheme.dark;
    final light = AppTheme.light;
    expect(dark.brightness, Brightness.dark);
    expect(light.brightness, Brightness.light);
    expect(dark.scaffoldBackgroundColor, AppColors.charcoal);
    expect(light.scaffoldBackgroundColor, AppColors.lightBackground);
    expect(dark.colorScheme.primary, AppColors.accent);
    expect(light.colorScheme.primary, AppColors.accent);
    expect(dark.colorScheme.secondary, AppColors.accent);
    expect(light.colorScheme.secondary, AppColors.accent);
    expect(dark.appBarTheme.backgroundColor, Colors.transparent);
    expect(dark.textTheme.bodyMedium?.fontFamily, 'PlusJakartaSans');
  });

  test('text and accent colours meet WCAG AA contrast', () {
    expect(
      _contrast(AppColors.textPrimary, AppColors.charcoal),
      greaterThan(4.5),
    );
    expect(
      _contrast(AppColors.textSecondary, AppColors.charcoal),
      greaterThan(4.5),
    );
    expect(_contrast(AppColors.onAccent, AppColors.accent), greaterThan(4.5));
    expect(
      _contrast(AppColors.lightTextPrimary, AppColors.lightBackground),
      greaterThan(4.5),
    );
    expect(
      _contrast(AppColors.lightTextSecondary, AppColors.lightBackground),
      greaterThan(4.5),
    );
    // Category tints are decorative marks only; check they are distinct.
    final tints = DeviceCategory.values.map(AppColors.categoryTint).toSet();
    expect(tints, hasLength(DeviceCategory.values.length));

    // Readable text on the translucent glass fill composited over the canvas.
    final darkGlass = Color.alphaBlend(
      AppColors.glassFill(Brightness.dark),
      AppColors.charcoal,
    );
    expect(_contrast(AppColors.textPrimary, darkGlass), greaterThan(4.5));
    expect(_contrast(AppColors.textSecondary, darkGlass), greaterThan(4.5));
    final lightGlass = Color.alphaBlend(
      AppColors.glassFill(Brightness.light),
      AppColors.lightBackground,
    );
    expect(_contrast(AppColors.lightTextPrimary, lightGlass), greaterThan(4.5));
    expect(
      _contrast(AppColors.lightTextSecondary, lightGlass),
      greaterThan(4.5),
    );
  });

  test('icon container sizes are fixed tokens with a ~58% glyph ratio', () {
    expect(
      <double>[
        AppSizes.iconContainerSm,
        AppSizes.iconContainerMd,
        AppSizes.iconContainerLg,
      ],
      <double>[40, 56, 72],
    );
    expect(AppSizes.iconGlyphRatio, inInclusiveRange(0.55, 0.60));
  });

  test('all category and line icon assets are bundled locally', () {
    for (final category in DeviceCategory.values) {
      final asset = AppIcons3d.forCategory(category);
      expect(File(asset).existsSync(), isTrue, reason: asset);
      expect(File(asset).lengthSync(), greaterThan(1000), reason: asset);
    }
    expect(File(AppIcons3d.emptyRemote).existsSync(), isTrue);
    for (final icon in AppLucide.values) {
      expect(File(icon.asset).existsSync(), isTrue, reason: icon.asset);
    }
    for (final font in <String>[
      'Regular',
      'Medium',
      'SemiBold',
      'Bold',
      'ExtraBold',
    ]) {
      expect(
        File('assets/fonts/PlusJakartaSans-$font.ttf').existsSync(),
        isTrue,
      );
    }
    for (final license in <String>[
      'assets/fonts/OFL-PlusJakartaSans.txt',
      'assets/icons/3d/LICENSE-Fluent-Emoji.txt',
      'assets/icons/lucide/LICENSE-Lucide.txt',
    ]) {
      expect(File(license).existsSync(), isTrue, reason: license);
    }
  });
}
