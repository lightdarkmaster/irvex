import 'package:material_ui/material_ui.dart';

import '../../features/remotes/domain/device_category.dart';

/// IRVEX design tokens — single source of truth for the visual refresh.
///
/// Scope: deep charcoal canvas, one Ember accent, muted category tints, one
/// type family (Plus Jakarta Sans) on a four-step size ramp, an 8 pt spacing
/// grid, three core radii and a 200–350 ms motion range.
abstract final class AppColors {
  // One main accent across the whole app.
  static const Color accent = Color(0xFFFF7A45);
  static const Color accentPressed = Color(0xFFE96531);
  static const Color onAccent = Color(0xFF1A0D07);
  static const Color accentSoft = Color(0x24FF7A45);

  // Dark palette — the default, deep charcoal.
  static const Color charcoal = Color(0xFF0B0C0F);
  static const Color charcoalDeep = Color(0xFF08090B);
  static const Color charcoalRaised = Color(0xFF111318);
  static const Color charcoalSurface = Color(0xFF15181D);
  static const Color charcoalSurfaceHigh = Color(0xFF1C2027);
  static const Color charcoalOutline = Color(0xFF252A32);
  static const Color charcoalOutlineStrong = Color(0xFF343A44);
  static const Color textPrimary = Color(0xFFF4F1EA);
  static const Color textSecondary = Color(0xFFA2A7B1);
  static const Color textTertiary = Color(0xFF707680);
  static const Color success = Color(0xFF74D3A8);
  static const Color danger = Color(0xFFFF6B6B);

  // Light palette — warm paper, same accent.
  static const Color lightBackground = Color(0xFFF4F1EB);
  static const Color lightBackgroundDeep = Color(0xFFEDE8DF);
  static const Color lightSurface = Color(0xFFFBF9F5);
  static const Color lightSurfaceHigh = Color(0xFFFFFFFF);
  static const Color lightOutline = Color(0xFFE2DCD2);
  static const Color lightOutlineStrong = Color(0xFFCEC7BA);
  static const Color lightTextPrimary = Color(0xFF17191D);
  static const Color lightTextSecondary = Color(0xFF5F646D);
  static const Color lightTextTertiary = Color(0xFF8A8E96);

  // Muted category tints. Used only as small glows, dots and icon halos.
  static const Color tintTv = Color(0xFFD98A6B);
  static const Color tintAirConditioner = Color(0xFF7DAFC2);
  static const Color tintLight = Color(0xFFD6B45E);
  static const Color tintFan = Color(0xFF86B39B);
  static const Color tintSetTopBox = Color(0xFFA69BBF);
  static const Color tintProjector = Color(0xFF7F9FC4);
  static const Color tintSpeaker = Color(0xFFC991A6);
  static const Color tintDvd = Color(0xFFC98474);
  static const Color tintCustom = Color(0xFF9AA1AC);

  // Subtle blurred backdrop colours (never a purple-blue wash).
  static const Color backdropCool = Color(0xFF365A70);

  static Color categoryTint(DeviceCategory category) {
    return switch (category) {
      DeviceCategory.tv => tintTv,
      DeviceCategory.airConditioner => tintAirConditioner,
      DeviceCategory.light => tintLight,
      DeviceCategory.fan => tintFan,
      DeviceCategory.setTopBox => tintSetTopBox,
      DeviceCategory.projector => tintProjector,
      DeviceCategory.speaker => tintSpeaker,
      DeviceCategory.dvd => tintDvd,
      DeviceCategory.custom => tintCustom,
    };
  }

  static Color glassFill(Brightness brightness) {
    return brightness == Brightness.dark
        ? const Color(0xFF11141A).withValues(alpha: 0.64)
        : Colors.white.withValues(alpha: 0.72);
  }

  static Color glassBorder(Brightness brightness) {
    return brightness == Brightness.dark
        ? Colors.white.withValues(alpha: 0.10)
        : Colors.white.withValues(alpha: 0.86);
  }

  static Color glassHighlight(Brightness brightness) {
    return brightness == Brightness.dark
        ? Colors.white.withValues(alpha: 0.05)
        : Colors.white.withValues(alpha: 0.30);
  }

  static Color flatGlassFill(Brightness brightness) {
    return brightness == Brightness.dark ? charcoalSurface : lightSurfaceHigh;
  }
}

/// Strict 8 pt spacing grid. Every gap and padding uses one of these steps.
abstract final class AppSpacing {
  static const double s0 = 0;
  static const double s8 = 8;
  static const double s16 = 16;
  static const double s24 = 24;
  static const double s32 = 32;
  static const double s40 = 40;
  static const double s48 = 48;
  static const double s64 = 64;
}

/// Three core corner radii plus pill. Cards and sheets share [lg], buttons and
/// chips share [md], compact marks share [sm].
abstract final class AppRadii {
  static const double sm = 12;
  static const double md = 20;
  static const double lg = 28;
  static const double pill = 999;
}

/// Shared component sizes, all on the 8 pt grid.
abstract final class AppSizes {
  static const double touchTarget = 48;
  static const double navToolbarHeight = 56;
  static const double navExpandedHeight = 152;
  static const double dockHeight = 64;
  static const double addTileHeight = 88;
  static const double favoriteCardHeight = 168;
  static const double compactRowHeight = 80;
  static const double compactTileHeight = 128;
  static const double artworkHero = 72;
  static const double artworkCard = 48;
  static const double artworkSmall = 40;
  static const double artworkEmpty = 112;
  static const double listBottomInset = 128;
  static const double popularBrandCardWidth = 128;
  static const double blankGridPreviewHeight = 192;

  /// Fixed icon container sizes. Glyphs and 3D artwork sit at
  /// [iconGlyphRatio] of the container so every mark has the same optical
  /// weight regardless of where it appears.
  static const double iconContainerSm = 40;
  static const double iconContainerMd = 56;
  static const double iconContainerLg = 72;
  static const double iconGlyphRatio = 0.58;

  /// Largest delivered 3D icon bitmap edge in pixels (all bundled WebPs are
  /// at most this size). Smaller display sizes decode to `size * DPR` instead.
  static const int iconAssetMaxPx = 192;
}

/// One font family, four sizes. Weight and colour carry the remaining
/// hierarchy instead of extra sizes.
abstract final class AppTypography {
  static const String family = 'PlusJakartaSans';

  /// 32 / 36, extra bold — screen titles only.
  static const TextStyle display = TextStyle(
    fontFamily: family,
    fontSize: 32,
    height: 1.125,
    fontWeight: FontWeight.w800,
    letterSpacing: -0.8,
  );

  /// 20 / 26, bold — section titles and large card names.
  static const TextStyle title = TextStyle(
    fontFamily: family,
    fontSize: 20,
    height: 1.3,
    fontWeight: FontWeight.w700,
    letterSpacing: -0.3,
  );

  /// 14 / 20, medium/bold — card names, body copy, button labels.
  static const TextStyle body = TextStyle(
    fontFamily: family,
    fontSize: 14,
    height: 1.43,
    fontWeight: FontWeight.w500,
    letterSpacing: 0,
  );

  static const TextStyle bodyStrong = TextStyle(
    fontFamily: family,
    fontSize: 14,
    height: 1.43,
    fontWeight: FontWeight.w700,
    letterSpacing: 0,
  );

  /// 12 / 16, semibold/bold — metadata, chips, dock labels.
  static const TextStyle label = TextStyle(
    fontFamily: family,
    fontSize: 12,
    height: 1.33,
    fontWeight: FontWeight.w600,
    letterSpacing: 0.1,
  );

  static const TextStyle labelStrong = TextStyle(
    fontFamily: family,
    fontSize: 12,
    height: 1.33,
    fontWeight: FontWeight.w700,
    letterSpacing: 0.1,
  );

  static const TextStyle overline = TextStyle(
    fontFamily: family,
    fontSize: 12,
    height: 1.33,
    fontWeight: FontWeight.w700,
    letterSpacing: 1.2,
  );

  static TextTheme textTheme(Color primary, Color secondary) {
    return TextTheme(
      displayLarge: display.copyWith(color: primary),
      displayMedium: display.copyWith(color: primary),
      displaySmall: display.copyWith(color: primary),
      headlineLarge: title.copyWith(color: primary),
      headlineMedium: title.copyWith(color: primary),
      headlineSmall: title.copyWith(color: primary),
      titleLarge: title.copyWith(color: primary),
      titleMedium: bodyStrong.copyWith(color: primary),
      titleSmall: bodyStrong.copyWith(color: primary),
      bodyLarge: body.copyWith(color: primary),
      bodyMedium: body.copyWith(color: primary),
      bodySmall: body.copyWith(color: secondary),
      labelLarge: bodyStrong.copyWith(color: primary),
      labelMedium: label.copyWith(color: primary),
      labelSmall: label.copyWith(color: secondary),
    );
  }
}

/// Short, responsive motion used across the app. Every duration stays well
/// under the reduced-motion threshold; reduced-motion users get instant states.
abstract final class AppMotion {
  static const Duration fast = Duration(milliseconds: 140);
  static const Duration medium = Duration(milliseconds: 200);
  static const Duration page = Duration(milliseconds: 240);
  static const Duration pageReverse = Duration(milliseconds: 180);
  static const Duration entrance = Duration(milliseconds: 420);
  static const Curve emphasized = Curves.easeOutCubic;
}

/// Shared visual-effect budgets. Lower blur radii keep the glass look while
/// cutting per-frame GPU sampling work on low-end devices.
abstract final class AppEffects {
  static const double glassBlur = 10;
  static const double sheetBlur = 12;
}

/// Bundled 3D artwork from Microsoft Fluent Emoji 3D (MIT).
///
/// Exact Fluent emoji do not exist for air conditioner, electric fan, set-top
/// box or a handheld remote. Those slots use the closest same-set symbols
/// (snowflake, cyclone, satellite antenna, control knobs) rather than mixing
/// icon styles.
abstract final class AppIcons3d {
  static const String tv = 'assets/icons/3d/tv.webp';
  static const String airConditioner = 'assets/icons/3d/air_conditioner.webp';
  static const String light = 'assets/icons/3d/light.webp';
  static const String fan = 'assets/icons/3d/fan.webp';
  static const String setTopBox = 'assets/icons/3d/set_top_box.webp';
  static const String projector = 'assets/icons/3d/projector.webp';
  static const String speaker = 'assets/icons/3d/speaker.webp';
  static const String dvd = 'assets/icons/3d/dvd.webp';
  static const String custom = 'assets/icons/3d/custom.webp';
  static const String emptyRemote = 'assets/icons/3d/empty_remote.webp';

  static String forCategory(DeviceCategory category) {
    return switch (category) {
      DeviceCategory.tv => tv,
      DeviceCategory.airConditioner => airConditioner,
      DeviceCategory.light => light,
      DeviceCategory.fan => fan,
      DeviceCategory.setTopBox => setTopBox,
      DeviceCategory.projector => projector,
      DeviceCategory.speaker => speaker,
      DeviceCategory.dvd => dvd,
      DeviceCategory.custom => custom,
    };
  }
}

/// Lucide line icons (ISC) used for UI actions and, in later passes, remote
/// buttons. A fill variant of `star` marks an active favorite.
enum AppLucide {
  plus('plus'),
  arrowUpRight('arrow-up-right'),
  star('star'),
  starFilled('star-filled'),
  sun('sun'),
  moon('moon'),
  house('house'),
  workflow('workflow'),
  backup('database-backup'),
  radioTower('radio-tower');

  const AppLucide(this.name);

  final String name;

  String get asset => 'assets/icons/lucide/$name.svg';
}
