/// The app's single source of look: palette, type scale, spacing, radii and
/// icon sizes. Screens read these instead of writing their own literals.
///
/// Reading content (Arabic text, reading looks, surah openings, mushaf
/// artwork) keeps its own typography on purpose and is not themed here.
library;

import 'package:flutter/material.dart';

/// Spacing steps. Page gutters are [l]; space between cards is [m].
abstract final class Gap {
  static const double xs = 4, s = 8, m = 12, l = 16, xl = 24;
}

abstract final class Radii {
  /// Buttons, inputs, chips, small tiles.
  static const double control = 12;

  /// Every content card.
  static const double card = 16;

  /// The one featured (hero) card, sheets and dialogs.
  static const double hero = 20;
}

abstract final class IconSizes {
  /// Inline with body text or inside dense controls.
  static const double small = 18;

  /// Page-header and list icons.
  static const double medium = 22;

  /// Featured card icons.
  static const double large = 28;
}

/// Brand colors that [ColorScheme] has no slot for.
@immutable
class AppPalette extends ThemeExtension<AppPalette> {
  const AppPalette({
    required this.card,
    required this.cardBorder,
    required this.heroTop,
    required this.heroBottom,
    required this.onHero,
    required this.onHeroMuted,
    required this.accent,
  });

  /// Background and outline of every content card.
  final Color card, cardBorder;

  /// Featured card gradient (the prayer-times card): light in the light
  /// theme, dark in the dark theme.
  final Color heroTop, heroBottom;
  final Color onHero, onHeroMuted;

  /// Gold accent on the featured card (deep gold in light, warm in dark).
  final Color accent;

  static const light = AppPalette(
    card: Color(0xfffffdf7),
    cardBorder: Color(0xffe2ddd0),
    // Light featured card: soft mint, dark green text, deep gold accent.
    heroTop: Color(0xffeef6f1),
    heroBottom: Color(0xffdeece4),
    onHero: Color(0xff10392f),
    onHeroMuted: Color(0xff3f5c51),
    accent: Color(0xff8a5d0a),
  );

  static const dark = AppPalette(
    card: Color(0xff1b302b),
    cardBorder: Color(0xff2d4741),
    heroTop: Color(0xff1d5546),
    heroBottom: Color(0xff113a30),
    onHero: Color(0xffffffff),
    onHeroMuted: Color(0xffb6d0c5),
    accent: Color(0xffe3c27a),
  );

  @override
  AppPalette copyWith({
    Color? card,
    Color? cardBorder,
    Color? heroTop,
    Color? heroBottom,
    Color? onHero,
    Color? onHeroMuted,
    Color? accent,
  }) => AppPalette(
    card: card ?? this.card,
    cardBorder: cardBorder ?? this.cardBorder,
    heroTop: heroTop ?? this.heroTop,
    heroBottom: heroBottom ?? this.heroBottom,
    onHero: onHero ?? this.onHero,
    onHeroMuted: onHeroMuted ?? this.onHeroMuted,
    accent: accent ?? this.accent,
  );

  @override
  AppPalette lerp(AppPalette? other, double t) {
    if (other == null) return this;
    Color c(Color a, Color b) => Color.lerp(a, b, t)!;
    return AppPalette(
      card: c(card, other.card),
      cardBorder: c(cardBorder, other.cardBorder),
      heroTop: c(heroTop, other.heroTop),
      heroBottom: c(heroBottom, other.heroBottom),
      onHero: c(onHero, other.onHero),
      onHeroMuted: c(onHeroMuted, other.onHeroMuted),
      accent: c(accent, other.accent),
    );
  }
}

extension AppThemeContext on BuildContext {
  AppPalette get palette =>
      Theme.of(this).extension<AppPalette>() ?? AppPalette.light;
  TextTheme get text => Theme.of(this).textTheme;
  ColorScheme get colors => Theme.of(this).colorScheme;
}

/// Type scale (six sizes). Roles:
/// - titleLarge 22: page titles and the main book title
/// - titleMedium 18: section, sheet and dialog titles
/// - titleSmall 16: card and list-item titles
/// - bodyLarge 16 / bodyMedium 14: running text
/// - bodySmall 12: secondary lines (muted)
/// - labelLarge 14: buttons; labelMedium 12: dense labels;
///   labelSmall 11: overlines and tiny captions
TextTheme _textTheme(TextTheme base, ColorScheme colors) => base.copyWith(
  titleLarge: base.titleLarge?.copyWith(
    fontSize: 22,
    fontWeight: FontWeight.w700,
    letterSpacing: -.4,
    height: 1.2,
  ),
  titleMedium: base.titleMedium?.copyWith(
    fontSize: 18,
    fontWeight: FontWeight.w600,
    letterSpacing: 0,
    height: 1.25,
  ),
  titleSmall: base.titleSmall?.copyWith(
    fontSize: 16,
    fontWeight: FontWeight.w600,
    letterSpacing: 0,
    height: 1.3,
  ),
  bodyLarge: base.bodyLarge?.copyWith(fontSize: 16, height: 1.35),
  bodyMedium: base.bodyMedium?.copyWith(fontSize: 14, height: 1.4),
  bodySmall: base.bodySmall?.copyWith(
    fontSize: 12,
    height: 1.35,
    color: colors.onSurfaceVariant,
  ),
  labelLarge: base.labelLarge?.copyWith(
    fontSize: 14,
    fontWeight: FontWeight.w600,
  ),
  labelMedium: base.labelMedium?.copyWith(
    fontSize: 12,
    fontWeight: FontWeight.w600,
  ),
  labelSmall: base.labelSmall?.copyWith(
    fontSize: 11,
    fontWeight: FontWeight.w600,
    letterSpacing: .4,
  ),
);

ThemeData buildAppTheme({required bool dark}) => themeFromScheme(
  ColorScheme.fromSeed(
    seedColor: const Color(0xff18685f),
    brightness: dark ? Brightness.dark : Brightness.light,
    surface: dark ? const Color(0xff142320) : const Color(0xfffaf7ef),
  ),
  dark ? AppPalette.dark : AppPalette.light,
);

/// Builds the full app theme on [scheme]. Reading looks call this too, so
/// readers keep the same type scale, shapes and brand green.
ThemeData themeFromScheme(ColorScheme scheme, AppPalette palette) {
  final dark = scheme.brightness == Brightness.dark;
  final colors = scheme.copyWith(
    // The brand green of the covers, not the seed's teal.
    primary: dark ? const Color(0xffb7d7c8) : const Color(0xff174e40),
    onPrimary: dark ? const Color(0xff12382e) : const Color(0xfffff8e6),
    // Every low "container" surface is the one card color, so Material
    // defaults (sheets, menus, tonal fills) match the cards.
    surfaceContainerLowest: palette.card,
    surfaceContainerLow: palette.card,
    outlineVariant: palette.cardBorder,
  );
  final base = ThemeData(
    useMaterial3: true,
    colorScheme: colors,
    brightness: colors.brightness,
  );
  // Merged with the typography geometry so every style is complete
  // (inherit: false) like Flutter's localized defaults; component themes
  // can then animate to and from built-in styles.
  final text = _textTheme(
    Typography.material2021(platform: base.platform).englishLike
        .merge(base.textTheme),
    colors,
  );
  final controlShape = RoundedRectangleBorder(
    borderRadius: BorderRadius.circular(Radii.control),
  );
  const buttonSize = Size(0, 44);
  return base.copyWith(
    textTheme: text,
    scaffoldBackgroundColor: colors.surface,
    extensions: [palette],
    appBarTheme: AppBarTheme(
      backgroundColor: colors.surface,
      surfaceTintColor: Colors.transparent,
      titleTextStyle: text.titleMedium?.copyWith(color: colors.onSurface),
    ),
    iconTheme: IconThemeData(color: colors.onSurfaceVariant),
    dividerTheme: DividerThemeData(
      color: colors.outlineVariant,
      thickness: 1,
      space: 1,
    ),
    listTileTheme: ListTileThemeData(
      iconColor: colors.onSurfaceVariant,
      minLeadingWidth: 28,
      contentPadding: const EdgeInsets.symmetric(horizontal: Gap.l),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: buttonSize,
        shape: controlShape,
        textStyle: text.labelLarge,
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: buttonSize,
        shape: controlShape,
        textStyle: text.labelLarge,
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        shape: controlShape,
        textStyle: text.labelLarge,
      ),
    ),
    segmentedButtonTheme: SegmentedButtonThemeData(
      style: SegmentedButton.styleFrom(textStyle: text.labelLarge),
    ),
    inputDecorationTheme: InputDecorationTheme(
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(Radii.control),
      ),
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: palette.card,
      surfaceTintColor: Colors.transparent,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(Radii.hero)),
      ),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: palette.card,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(Radii.hero),
      ),
      titleTextStyle: text.titleMedium?.copyWith(color: colors.onSurface),
    ),
    popupMenuTheme: PopupMenuThemeData(
      surfaceTintColor: Colors.transparent,
      shape: controlShape,
      textStyle: text.bodyMedium?.copyWith(color: colors.onSurface),
    ),
    navigationBarTheme: NavigationBarThemeData(
      height: 64,
      backgroundColor: palette.card,
      surfaceTintColor: Colors.transparent,
      indicatorColor: colors.primaryContainer,
      iconTheme: WidgetStateProperty.resolveWith(
        (states) => IconThemeData(
          size: 24,
          color: states.contains(WidgetState.selected)
              ? colors.onPrimaryContainer
              : colors.onSurfaceVariant,
        ),
      ),
    ),
  );
}
