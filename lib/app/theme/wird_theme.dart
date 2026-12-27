import 'package:material_ui/material_ui.dart';

import '../../core/constants/app_constants.dart';
import '../../core/storage/user_preferences.dart';
import 'wird_design_tokens.dart';

/// Semantic brand color extension tailored for Wird's serene Islamic palette.
@immutable
final class WirdThemeColors extends ThemeExtension<WirdThemeColors> {
  const WirdThemeColors({
    required this.goldAccent,
    required this.goldContainer,
    required this.cardBorder,
    required this.heroGradientStart,
    required this.heroGradientEnd,
    required this.mushafSurface,
    required this.mushafText,
    required this.subtleBadgeSurface,
  });

  final Color goldAccent;
  final Color goldContainer;
  final Color cardBorder;
  final Color heroGradientStart;
  final Color heroGradientEnd;
  final Color mushafSurface;
  final Color mushafText;
  final Color subtleBadgeSurface;

  static const light = WirdThemeColors(
    goldAccent: Color(0xFFB88F42),
    goldContainer: Color(0xFFF6EFE0),
    cardBorder: Color(0xFFE6DFD2),
    heroGradientStart: Color(0xFF0B4A3E),
    heroGradientEnd: Color(0xFF156E5C),
    mushafSurface: Color(0xFFFFFCF6),
    mushafText: Color(0xFF1A2220),
    subtleBadgeSurface: Color(0xFFE7F2EF),
  );

  static const dark = WirdThemeColors(
    goldAccent: Color(0xFFD9B873),
    goldContainer: Color(0xFF2B2418),
    cardBorder: Color(0xFF223632),
    heroGradientStart: Color(0xFF0E3E35),
    heroGradientEnd: Color(0xFF175548),
    mushafSurface: Color(0xFF162321),
    mushafText: Color(0xFFF1EDE4),
    subtleBadgeSurface: Color(0xFF1D3530),
  );

  @override
  WirdThemeColors copyWith({
    Color? goldAccent,
    Color? goldContainer,
    Color? cardBorder,
    Color? heroGradientStart,
    Color? heroGradientEnd,
    Color? mushafSurface,
    Color? mushafText,
    Color? subtleBadgeSurface,
  }) {
    return WirdThemeColors(
      goldAccent: goldAccent ?? this.goldAccent,
      goldContainer: goldContainer ?? this.goldContainer,
      cardBorder: cardBorder ?? this.cardBorder,
      heroGradientStart: heroGradientStart ?? this.heroGradientStart,
      heroGradientEnd: heroGradientEnd ?? this.heroGradientEnd,
      mushafSurface: mushafSurface ?? this.mushafSurface,
      mushafText: mushafText ?? this.mushafText,
      subtleBadgeSurface: subtleBadgeSurface ?? this.subtleBadgeSurface,
    );
  }

  @override
  WirdThemeColors lerp(ThemeExtension<WirdThemeColors>? other, double t) {
    if (other is! WirdThemeColors) {
      return this;
    }
    return WirdThemeColors(
      goldAccent: Color.lerp(goldAccent, other.goldAccent, t)!,
      goldContainer: Color.lerp(goldContainer, other.goldContainer, t)!,
      cardBorder: Color.lerp(cardBorder, other.cardBorder, t)!,
      heroGradientStart: Color.lerp(
        heroGradientStart,
        other.heroGradientStart,
        t,
      )!,
      heroGradientEnd: Color.lerp(heroGradientEnd, other.heroGradientEnd, t)!,
      mushafSurface: Color.lerp(mushafSurface, other.mushafSurface, t)!,
      mushafText: Color.lerp(mushafText, other.mushafText, t)!,
      subtleBadgeSurface: Color.lerp(
        subtleBadgeSurface,
        other.subtleBadgeSurface,
        t,
      )!,
    );
  }
}

extension WirdThemeContextX on BuildContext {
  WirdThemeColors get wirdColors =>
      Theme.of(this).extension<WirdThemeColors>() ?? WirdThemeColors.light;
}

/// Centralized Light and Dark [ThemeData] builder for Wird (وِرد).
abstract final class WirdTheme {
  static ThemeMode toFlutterThemeMode(ThemeModePreference pref) =>
      switch (pref) {
        ThemeModePreference.system => ThemeMode.system,
        ThemeModePreference.light => ThemeMode.light,
        ThemeModePreference.dark => ThemeMode.dark,
      };

  static ThemeData light([
    WirdThemePalette palette = WirdThemePalette.emerald,
    Color? dynamicSeedColor,
  ]) {
    if (dynamicSeedColor != null) {
      final scheme = ColorScheme.fromSeed(seedColor: dynamicSeedColor);
      final ext = WirdThemeColors.light.copyWith(
        heroGradientStart: scheme.primary,
        heroGradientEnd: scheme.tertiary,
        subtleBadgeSurface: scheme.primaryContainer.withValues(alpha: 0.65),
        cardBorder: scheme.outlineVariant.withValues(alpha: 0.55),
      );
      return _buildTheme(scheme, ext);
    }
    final pair = _palettePair(palette, Brightness.light);
    return _buildTheme(pair.scheme, pair.ext);
  }

  static ThemeData dark([
    WirdThemePalette palette = WirdThemePalette.emerald,
    Color? dynamicSeedColor,
  ]) {
    if (dynamicSeedColor != null) {
      final scheme = ColorScheme.fromSeed(
        seedColor: dynamicSeedColor,
        brightness: Brightness.dark,
      );
      final ext = WirdThemeColors.dark.copyWith(
        heroGradientStart: scheme.primaryContainer,
        heroGradientEnd: scheme.secondaryContainer,
        subtleBadgeSurface: scheme.surfaceContainerHigh,
        cardBorder: scheme.outlineVariant.withValues(alpha: 0.45),
      );
      return _buildTheme(scheme, ext);
    }
    final pair = _palettePair(palette, Brightness.dark);
    return _buildTheme(pair.scheme, pair.ext);
  }

  /// Returns preview swatch colors for Settings without building a full ThemeData.
  static ({
    Color primary,
    Color accent,
    Color surface,
    Color card,
    Color onSurface,
  })
  previewColors(WirdThemePalette palette, Brightness brightness) {
    final pair = _palettePair(palette, brightness);
    return (
      primary: pair.scheme.primary,
      accent: pair.ext.goldAccent,
      surface: pair.scheme.surface,
      card: brightness == Brightness.light
          ? pair.scheme.surfaceContainerLowest
          : pair.scheme.surfaceContainerLow,
      onSurface: pair.scheme.onSurface,
    );
  }

  /// Computes WCAG 2.1 contrast ratio (`1.0..21.0`) between [a] and [b].
  static double contrastRatio(Color a, Color b) {
    final l1 = a.computeLuminance();
    final l2 = b.computeLuminance();
    final lighter = l1 > l2 ? l1 : l2;
    final darker = l1 > l2 ? l2 : l1;
    return (lighter + 0.05) / (darker + 0.05);
  }

  static ({ColorScheme scheme, WirdThemeColors ext}) _palettePair(
    WirdThemePalette palette,
    Brightness brightness,
  ) {
    if (brightness == Brightness.light) {
      return switch (palette) {
        WirdThemePalette.emerald => (
          scheme: const ColorScheme(
            brightness: Brightness.light,
            primary: Color(0xFF0F5C4D),
            onPrimary: Color(0xFFFFFFFF),
            primaryContainer: Color(0xFFD6EDE7),
            onPrimaryContainer: Color(0xFF07332A),
            secondary: Color(0xFFB88F42),
            onSecondary: Color(0xFFFFFFFF),
            secondaryContainer: Color(0xFFF6EFE0),
            onSecondaryContainer: Color(0xFF473510),
            tertiary: Color(0xFF2B6B73),
            onTertiary: Color(0xFFFFFFFF),
            error: Color(0xFFB3261E),
            onError: Color(0xFFFFFFFF),
            surface: Color(0xFFFAF7F2),
            onSurface: Color(0xFF172220),
            onSurfaceVariant: Color(0xFF52635F),
            surfaceContainerLowest: Color(0xFFFFFFFF),
            surfaceContainerLow: Color(0xFFF4EFE7),
            surfaceContainer: Color(0xFFEDE7DC),
            surfaceContainerHigh: Color(0xFFE6DFD2),
            outline: Color(0xFF8B9995),
            outlineVariant: Color(0xFFE6DFD2),
          ),
          ext: WirdThemeColors.light,
        ),
        WirdThemePalette.kaabaGoldAmoled => (
          scheme: const ColorScheme(
            brightness: Brightness.light,
            primary: Color(0xFF6B4F12),
            onPrimary: Color(0xFFFFFFFF),
            primaryContainer: Color(0xFFF5EBCD),
            onPrimaryContainer: Color(0xFF2F2103),
            secondary: Color(0xFF25241F),
            onSecondary: Color(0xFFFFFFFF),
            secondaryContainer: Color(0xFFEBE7DC),
            onSecondaryContainer: Color(0xFF1C1A15),
            tertiary: Color(0xFF8A671D),
            onTertiary: Color(0xFFFFFFFF),
            error: Color(0xFFB3261E),
            onError: Color(0xFFFFFFFF),
            surface: Color(0xFFFAF8F2),
            onSurface: Color(0xFF171612),
            onSurfaceVariant: Color(0xFF595345),
            surfaceContainerLowest: Color(0xFFFFFFFF),
            surfaceContainerLow: Color(0xFFF4F0E6),
            surfaceContainer: Color(0xFFECE6D8),
            surfaceContainerHigh: Color(0xFFE4DDCB),
            outline: Color(0xFF948C79),
            outlineVariant: Color(0xFFE2DAC7),
          ),
          ext: const WirdThemeColors(
            goldAccent: Color(0xFF9A711D),
            goldContainer: Color(0xFFF5EBD0),
            cardBorder: Color(0xFFE2DAC7),
            heroGradientStart: Color(0xFF161512),
            heroGradientEnd: Color(0xFF3E3117),
            mushafSurface: Color(0xFFFFFCF5),
            mushafText: Color(0xFF1A1710),
            subtleBadgeSurface: Color(0xFFF1E8D0),
          ),
        ),
        WirdThemePalette.andalusianBlue => (
          scheme: const ColorScheme(
            brightness: Brightness.light,
            primary: Color(0xFF144E78),
            onPrimary: Color(0xFFFFFFFF),
            primaryContainer: Color(0xFFD6E8F6),
            onPrimaryContainer: Color(0xFF072840),
            secondary: Color(0xFFB88A3B),
            onSecondary: Color(0xFFFFFFFF),
            secondaryContainer: Color(0xFFF6ECD9),
            onSecondaryContainer: Color(0xFF45310C),
            tertiary: Color(0xFF1F6E7A),
            onTertiary: Color(0xFFFFFFFF),
            error: Color(0xFFB3261E),
            onError: Color(0xFFFFFFFF),
            surface: Color(0xFFF5F8FB),
            onSurface: Color(0xFF13202B),
            onSurfaceVariant: Color(0xFF485E70),
            surfaceContainerLowest: Color(0xFFFFFFFF),
            surfaceContainerLow: Color(0xFFEDF2F7),
            surfaceContainer: Color(0xFFE4ECF4),
            surfaceContainerHigh: Color(0xFFDCE5EE),
            outline: Color(0xFF8196A8),
            outlineVariant: Color(0xFFD8E2EC),
          ),
          ext: const WirdThemeColors(
            goldAccent: Color(0xFFB88A3B),
            goldContainer: Color(0xFFF6ECD9),
            cardBorder: Color(0xFFD8E2EC),
            heroGradientStart: Color(0xFF0D3654),
            heroGradientEnd: Color(0xFF1B6496),
            mushafSurface: Color(0xFFFCFDFE),
            mushafText: Color(0xFF14212C),
            subtleBadgeSurface: Color(0xFFE2EEF7),
          ),
        ),
        WirdThemePalette.warmIvory => (
          scheme: const ColorScheme(
            brightness: Brightness.light,
            primary: Color(0xFF6E4B2B),
            onPrimary: Color(0xFFFFFFFF),
            primaryContainer: Color(0xFFEFE1D0),
            onPrimaryContainer: Color(0xFF35210F),
            secondary: Color(0xFFA67834),
            onSecondary: Color(0xFFFFFFFF),
            secondaryContainer: Color(0xFFF4E8D2),
            onSecondaryContainer: Color(0xFF3E2B0E),
            tertiary: Color(0xFF566B54),
            onTertiary: Color(0xFFFFFFFF),
            error: Color(0xFFA52920),
            onError: Color(0xFFFFFFFF),
            surface: Color(0xFFF6EFE2),
            onSurface: Color(0xFF2C2217),
            onSurfaceVariant: Color(0xFF635241),
            surfaceContainerLowest: Color(0xFFFFFBF3),
            surfaceContainerLow: Color(0xFFF2E8D8),
            surfaceContainer: Color(0xFFEAE0CE),
            surfaceContainerHigh: Color(0xFFE2D6C2),
            outline: Color(0xFF9C8B76),
            outlineVariant: Color(0xFFDFD2BE),
          ),
          ext: const WirdThemeColors(
            goldAccent: Color(0xFFA67834),
            goldContainer: Color(0xFFF2E4CA),
            cardBorder: Color(0xFFDFD2BE),
            heroGradientStart: Color(0xFF4F341D),
            heroGradientEnd: Color(0xFF7D5631),
            mushafSurface: Color(0xFFFBF4E6),
            mushafText: Color(0xFF2E2318),
            subtleBadgeSurface: Color(0xFFEEE2CE),
          ),
        ),
        WirdThemePalette.calmOlive => (
          scheme: const ColorScheme(
            brightness: Brightness.light,
            primary: Color(0xFF465D35),
            onPrimary: Color(0xFFFFFFFF),
            primaryContainer: Color(0xFFDDE8D3),
            onPrimaryContainer: Color(0xFF1F2D15),
            secondary: Color(0xFFA9873E),
            onSecondary: Color(0xFFFFFFFF),
            secondaryContainer: Color(0xFFF4ECDA),
            onSecondaryContainer: Color(0xFF3E2F10),
            tertiary: Color(0xFF3F6A5F),
            onTertiary: Color(0xFFFFFFFF),
            error: Color(0xFFB3261E),
            onError: Color(0xFFFFFFFF),
            surface: Color(0xFFF7F8F2),
            onSurface: Color(0xFF1D2418),
            onSurfaceVariant: Color(0xFF515E49),
            surfaceContainerLowest: Color(0xFFFFFFFF),
            surfaceContainerLow: Color(0xFFF0F2E9),
            surfaceContainer: Color(0xFFE8ECE0),
            surfaceContainerHigh: Color(0xFFE0E5D6),
            outline: Color(0xFF88967E),
            outlineVariant: Color(0xFFDEE3D4),
          ),
          ext: const WirdThemeColors(
            goldAccent: Color(0xFFA9873E),
            goldContainer: Color(0xFFF4ECDA),
            cardBorder: Color(0xFFDEE3D4),
            heroGradientStart: Color(0xFF2E3F22),
            heroGradientEnd: Color(0xFF53703D),
            mushafSurface: Color(0xFFFCFCF6),
            mushafText: Color(0xFF1E2619),
            subtleBadgeSurface: Color(0xFFE5EDE0),
          ),
        ),
        WirdThemePalette.burgundy => (
          scheme: const ColorScheme(
            brightness: Brightness.light,
            primary: Color(0xFF7A2438),
            onPrimary: Color(0xFFFFFFFF),
            primaryContainer: Color(0xFFF5DADF),
            onPrimaryContainer: Color(0xFF3E0A17),
            secondary: Color(0xFFB4893D),
            onSecondary: Color(0xFFFFFFFF),
            secondaryContainer: Color(0xFFF6ECDA),
            onSecondaryContainer: Color(0xFF42300E),
            tertiary: Color(0xFF5E4566),
            onTertiary: Color(0xFFFFFFFF),
            error: Color(0xFFBA1A1A),
            onError: Color(0xFFFFFFFF),
            surface: Color(0xFFFAF5F6),
            onSurface: Color(0xFF26171B),
            onSurfaceVariant: Color(0xFF664D53),
            surfaceContainerLowest: Color(0xFFFFFFFF),
            surfaceContainerLow: Color(0xFFF4ECEE),
            surfaceContainer: Color(0xFFECE2E5),
            surfaceContainerHigh: Color(0xFFE4D8DC),
            outline: Color(0xFF9A8087),
            outlineVariant: Color(0xFFE4D8DC),
          ),
          ext: const WirdThemeColors(
            goldAccent: Color(0xFFB4893D),
            goldContainer: Color(0xFFF6ECDA),
            cardBorder: Color(0xFFE4D8DC),
            heroGradientStart: Color(0xFF521524),
            heroGradientEnd: Color(0xFF8C2D44),
            mushafSurface: Color(0xFFFFFBF9),
            mushafText: Color(0xFF27181C),
            subtleBadgeSurface: Color(0xFFF3E2E6),
          ),
        ),
        WirdThemePalette.royalNight => (
          scheme: const ColorScheme(
            brightness: Brightness.light,
            primary: Color(0xFF2C3B7E),
            onPrimary: Color(0xFFFFFFFF),
            primaryContainer: Color(0xFFDEE3F9),
            onPrimaryContainer: Color(0xFF0F1A4B),
            secondary: Color(0xFFB38D44),
            onSecondary: Color(0xFFFFFFFF),
            secondaryContainer: Color(0xFFF5ECDA),
            onSecondaryContainer: Color(0xFF423210),
            tertiary: Color(0xFF4B4982),
            onTertiary: Color(0xFFFFFFFF),
            error: Color(0xFFB3261E),
            onError: Color(0xFFFFFFFF),
            surface: Color(0xFFF5F6FB),
            onSurface: Color(0xFF171B2E),
            onSurfaceVariant: Color(0xFF4D5578),
            surfaceContainerLowest: Color(0xFFFFFFFF),
            surfaceContainerLow: Color(0xFFEDEFF7),
            surfaceContainer: Color(0xFFE4E7F2),
            surfaceContainerHigh: Color(0xFFDCE0EC),
            outline: Color(0xFF828AA8),
            outlineVariant: Color(0xFFD9DEEC),
          ),
          ext: const WirdThemeColors(
            goldAccent: Color(0xFFB38D44),
            goldContainer: Color(0xFFF5ECDA),
            cardBorder: Color(0xFFD9DEEC),
            heroGradientStart: Color(0xFF1B2452),
            heroGradientEnd: Color(0xFF364899),
            mushafSurface: Color(0xFFFCFCFF),
            mushafText: Color(0xFF181D31),
            subtleBadgeSurface: Color(0xFFE4E8F8),
          ),
        ),
        WirdThemePalette.calmDawn => (
          scheme: const ColorScheme(
            brightness: Brightness.light,
            primary: Color(0xFF524973),
            onPrimary: Color(0xFFFFFFFF),
            primaryContainer: Color(0xFFE6E1F5),
            onPrimaryContainer: Color(0xFF231D38),
            secondary: Color(0xFFB57C47),
            onSecondary: Color(0xFFFFFFFF),
            secondaryContainer: Color(0xFFF8ECE1),
            onSecondaryContainer: Color(0xFF462A0F),
            tertiary: Color(0xFF6B536D),
            onTertiary: Color(0xFFFFFFFF),
            error: Color(0xFFB3261E),
            onError: Color(0xFFFFFFFF),
            surface: Color(0xFFF8F6FA),
            onSurface: Color(0xFF211E2B),
            onSurfaceVariant: Color(0xFF5A546E),
            surfaceContainerLowest: Color(0xFFFFFFFF),
            surfaceContainerLow: Color(0xFFF1EEF6),
            surfaceContainer: Color(0xFFE9E4F0),
            surfaceContainerHigh: Color(0xFFE0DBE8),
            outline: Color(0xFF8E88A1),
            outlineVariant: Color(0xFFDFDAE8),
          ),
          ext: const WirdThemeColors(
            goldAccent: Color(0xFFB57C47),
            goldContainer: Color(0xFFF8ECE1),
            cardBorder: Color(0xFFDFDAE8),
            heroGradientStart: Color(0xFF373052),
            heroGradientEnd: Color(0xFF68598A),
            mushafSurface: Color(0xFFFDFBFF),
            mushafText: Color(0xFF221E2D),
            subtleBadgeSurface: Color(0xFFECE7F4),
          ),
        ),
      };
    }

    return switch (palette) {
      WirdThemePalette.emerald => (
        scheme: const ColorScheme(
          brightness: Brightness.dark,
          primary: Color(0xFF5CC1A8),
          onPrimary: Color(0xFF062922),
          primaryContainer: Color(0xFF14473D),
          onPrimaryContainer: Color(0xFFC8EFE5),
          secondary: Color(0xFFD9B873),
          onSecondary: Color(0xFF2B2007),
          secondaryContainer: Color(0xFF332917),
          onSecondaryContainer: Color(0xFFF4E1B8),
          tertiary: Color(0xFF70BAC2),
          onTertiary: Color(0xFF072B30),
          error: Color(0xFFF2B8B5),
          onError: Color(0xFF601410),
          surface: Color(0xFF0D1514),
          onSurface: Color(0xFFEDF3F1),
          onSurfaceVariant: Color(0xFFA3B7B2),
          surfaceContainerLowest: Color(0xFF09100F),
          surfaceContainerLow: Color(0xFF14211F),
          surfaceContainer: Color(0xFF192926),
          surfaceContainerHigh: Color(0xFF20332F),
          outline: Color(0xFF536964),
          outlineVariant: Color(0xFF223632),
        ),
        ext: WirdThemeColors.dark,
      ),
      WirdThemePalette.kaabaGoldAmoled => (
        scheme: const ColorScheme(
          brightness: Brightness.dark,
          primary: Color(0xFFE3BE62),
          onPrimary: Color(0xFF1A1300),
          primaryContainer: Color(0xFF2F240A),
          onPrimaryContainer: Color(0xFFF6E3AD),
          secondary: Color(0xFFD0A948),
          onSecondary: Color(0xFF1B1402),
          secondaryContainer: Color(0xFF211C10),
          onSecondaryContainer: Color(0xFFF2DFAC),
          tertiary: Color(0xFFC7B284),
          onTertiary: Color(0xFF1E190F),
          error: Color(0xFFF2B8B5),
          onError: Color(0xFF601410),
          surface: Color(0xFF000000),
          onSurface: Color(0xFFF4EFE2),
          onSurfaceVariant: Color(0xFFC2B79B),
          surfaceContainerLowest: Color(0xFF000000),
          surfaceContainerLow: Color(0xFF0B0B0B),
          surfaceContainer: Color(0xFF141414),
          surfaceContainerHigh: Color(0xFF1D1D1D),
          outline: Color(0xFF594E35),
          outlineVariant: Color(0xFF2A2418),
        ),
        ext: const WirdThemeColors(
          goldAccent: Color(0xFFE3BE62),
          goldContainer: Color(0xFF241D0E),
          cardBorder: Color(0xFF2A2418),
          heroGradientStart: Color(0xFF050505),
          heroGradientEnd: Color(0xFF241B07),
          mushafSurface: Color(0xFF000000),
          mushafText: Color(0xFFF5EEDB),
          subtleBadgeSurface: Color(0xFF1E190D),
        ),
      ),
      WirdThemePalette.andalusianBlue => (
        scheme: const ColorScheme(
          brightness: Brightness.dark,
          primary: Color(0xFF7BC0F0),
          onPrimary: Color(0xFF06243B),
          primaryContainer: Color(0xFF123B5B),
          onPrimaryContainer: Color(0xFFD1E9FA),
          secondary: Color(0xFFDFB86E),
          onSecondary: Color(0xFF2D1F05),
          secondaryContainer: Color(0xFF312816),
          onSecondaryContainer: Color(0xFFF6E3BE),
          tertiary: Color(0xFF6CC9D4),
          onTertiary: Color(0xFF062A2E),
          error: Color(0xFFF2B8B5),
          onError: Color(0xFF601410),
          surface: Color(0xFF0B131B),
          onSurface: Color(0xFFEBF3F9),
          onSurfaceVariant: Color(0xFF9FB6C9),
          surfaceContainerLowest: Color(0xFF080E14),
          surfaceContainerLow: Color(0xFF111D29),
          surfaceContainer: Color(0xFF172636),
          surfaceContainerHigh: Color(0xFF1E3145),
          outline: Color(0xFF4F667A),
          outlineVariant: Color(0xFF203244),
        ),
        ext: const WirdThemeColors(
          goldAccent: Color(0xFFDFB86E),
          goldContainer: Color(0xFF2A2315),
          cardBorder: Color(0xFF203244),
          heroGradientStart: Color(0xFF0B2A42),
          heroGradientEnd: Color(0xFF164A70),
          mushafSurface: Color(0xFF111C27),
          mushafText: Color(0xFFEDF3F8),
          subtleBadgeSurface: Color(0xFF162C40),
        ),
      ),
      WirdThemePalette.warmIvory => (
        scheme: const ColorScheme(
          brightness: Brightness.dark,
          primary: Color(0xFFDFB889),
          onPrimary: Color(0xFF2D1B09),
          primaryContainer: Color(0xFF46321F),
          onPrimaryContainer: Color(0xFFF5E3CC),
          secondary: Color(0xFFD8B06A),
          onSecondary: Color(0xFF2B1D05),
          secondaryContainer: Color(0xFF332817),
          onSecondaryContainer: Color(0xFFF2DEC0),
          tertiary: Color(0xFFA0BD9B),
          onTertiary: Color(0xFF182A16),
          error: Color(0xFFF2B8B5),
          onError: Color(0xFF601410),
          surface: Color(0xFF181410),
          onSurface: Color(0xFFF2EAE0),
          onSurfaceVariant: Color(0xFFB8AA98),
          surfaceContainerLowest: Color(0xFF120E0B),
          surfaceContainerLow: Color(0xFF211B16),
          surfaceContainer: Color(0xFF2A221C),
          surfaceContainerHigh: Color(0xFF342A23),
          outline: Color(0xFF6E6153),
          outlineVariant: Color(0xFF362C24),
        ),
        ext: const WirdThemeColors(
          goldAccent: Color(0xFFD8B06A),
          goldContainer: Color(0xFF2F2516),
          cardBorder: Color(0xFF362C24),
          heroGradientStart: Color(0xFF362414),
          heroGradientEnd: Color(0xFF593D23),
          mushafSurface: Color(0xFF211B15),
          mushafText: Color(0xFFF3EADF),
          subtleBadgeSurface: Color(0xFF2E241C),
        ),
      ),
      WirdThemePalette.calmOlive => (
        scheme: const ColorScheme(
          brightness: Brightness.dark,
          primary: Color(0xFFA7C989),
          onPrimary: Color(0xFF1A2B0E),
          primaryContainer: Color(0xFF304322),
          onPrimaryContainer: Color(0xFFE0F0D2),
          secondary: Color(0xFFD7B76E),
          onSecondary: Color(0xFF2C2006),
          secondaryContainer: Color(0xFF302815),
          onSecondaryContainer: Color(0xFFF2E1BA),
          tertiary: Color(0xFF88C4B4),
          onTertiary: Color(0xFF0E2C24),
          error: Color(0xFFF2B8B5),
          onError: Color(0xFF601410),
          surface: Color(0xFF11160E),
          onSurface: Color(0xFFEEF3EA),
          onSurfaceVariant: Color(0xFFA7B89C),
          surfaceContainerLowest: Color(0xFF0C100A),
          surfaceContainerLow: Color(0xFF182014),
          surfaceContainer: Color(0xFF202A1B),
          surfaceContainerHigh: Color(0xFF283422),
          outline: Color(0xFF596950),
          outlineVariant: Color(0xFF2A3623),
        ),
        ext: const WirdThemeColors(
          goldAccent: Color(0xFFD7B76E),
          goldContainer: Color(0xFF2A2415),
          cardBorder: Color(0xFF2A3623),
          heroGradientStart: Color(0xFF223018),
          heroGradientEnd: Color(0xFF3B522A),
          mushafSurface: Color(0xFF171F13),
          mushafText: Color(0xFFEFF4EA),
          subtleBadgeSurface: Color(0xFF232F1D),
        ),
      ),
      WirdThemePalette.burgundy => (
        scheme: const ColorScheme(
          brightness: Brightness.dark,
          primary: Color(0xFFEBA0B0),
          onPrimary: Color(0xFF3E0816),
          primaryContainer: Color(0xFF591B2A),
          onPrimaryContainer: Color(0xFFFBDCE3),
          secondary: Color(0xFFDFB86E),
          onSecondary: Color(0xFF2E2005),
          secondaryContainer: Color(0xFF332815),
          onSecondaryContainer: Color(0xFFF5E3BE),
          tertiary: Color(0xFFCBB0D6),
          onTertiary: Color(0xFF2E1A36),
          error: Color(0xFFF2B8B5),
          onError: Color(0xFF601410),
          surface: Color(0xFF170E11),
          onSurface: Color(0xFFF6ECEE),
          onSurfaceVariant: Color(0xFFC4A5AC),
          surfaceContainerLowest: Color(0xFF110A0C),
          surfaceContainerLow: Color(0xFF221519),
          surfaceContainer: Color(0xFF2B1A20),
          surfaceContainerHigh: Color(0xFF362128),
          outline: Color(0xFF70535A),
          outlineVariant: Color(0xFF3A2229),
        ),
        ext: const WirdThemeColors(
          goldAccent: Color(0xFFDFB86E),
          goldContainer: Color(0xFF2E2314),
          cardBorder: Color(0xFF3A2229),
          heroGradientStart: Color(0xFF3B0E1A),
          heroGradientEnd: Color(0xFF631E30),
          mushafSurface: Color(0xFF211418),
          mushafText: Color(0xFFF7EDEF),
          subtleBadgeSurface: Color(0xFF311B22),
        ),
      ),
      WirdThemePalette.royalNight => (
        scheme: const ColorScheme(
          brightness: Brightness.dark,
          primary: Color(0xFFA6B7FC),
          onPrimary: Color(0xFF0F1A4D),
          primaryContainer: Color(0xFF23316B),
          onPrimaryContainer: Color(0xFFE0E6FD),
          secondary: Color(0xFFDFBC72),
          onSecondary: Color(0xFF2E2105),
          secondaryContainer: Color(0xFF302916),
          onSecondaryContainer: Color(0xFFF6E4BE),
          tertiary: Color(0xFFBDB6F0),
          onTertiary: Color(0xFF201A4A),
          error: Color(0xFFF2B8B5),
          onError: Color(0xFF601410),
          surface: Color(0xFF0C1020),
          onSurface: Color(0xFFECEFFB),
          onSurfaceVariant: Color(0xFFA2ABC9),
          surfaceContainerLowest: Color(0xFF080B16),
          surfaceContainerLow: Color(0xFF131930),
          surfaceContainer: Color(0xFF1A2240),
          surfaceContainerHigh: Color(0xFF222C50),
          outline: Color(0xFF535D82),
          outlineVariant: Color(0xFF232D52),
        ),
        ext: const WirdThemeColors(
          goldAccent: Color(0xFFDFBC72),
          goldContainer: Color(0xFF2A2416),
          cardBorder: Color(0xFF232D52),
          heroGradientStart: Color(0xFF141B40),
          heroGradientEnd: Color(0xFF283775),
          mushafSurface: Color(0xFF131930),
          mushafText: Color(0xFFEEF1FC),
          subtleBadgeSurface: Color(0xFF1B2447),
        ),
      ),
      WirdThemePalette.calmDawn => (
        scheme: const ColorScheme(
          brightness: Brightness.dark,
          primary: Color(0xFFC4B9EE),
          onPrimary: Color(0xFF241D40),
          primaryContainer: Color(0xFF3D355B),
          onPrimaryContainer: Color(0xFFECE7FC),
          secondary: Color(0xFFE0AD79),
          onSecondary: Color(0xFF361F09),
          secondaryContainer: Color(0xFF362718),
          onSecondaryContainer: Color(0xFFF8DFC5),
          tertiary: Color(0xFFD5B6D9),
          onTertiary: Color(0xFF321E36),
          error: Color(0xFFF2B8B5),
          onError: Color(0xFF601410),
          surface: Color(0xFF13101B),
          onSurface: Color(0xFFF1EEF8),
          onSurfaceVariant: Color(0xFFB1A9C7),
          surfaceContainerLowest: Color(0xFF0E0B14),
          surfaceContainerLow: Color(0xFF1C1726),
          surfaceContainer: Color(0xFF251F33),
          surfaceContainerHigh: Color(0xFF2E273F),
          outline: Color(0xFF61597A),
          outlineVariant: Color(0xFF2F2840),
        ),
        ext: const WirdThemeColors(
          goldAccent: Color(0xFFE0AD79),
          goldContainer: Color(0xFF2E2216),
          cardBorder: Color(0xFF2F2840),
          heroGradientStart: Color(0xFF29223E),
          heroGradientEnd: Color(0xFF4B3D6B),
          mushafSurface: Color(0xFF1B1726),
          mushafText: Color(0xFFF2EFF9),
          subtleBadgeSurface: Color(0xFF262036),
        ),
      ),
    };
  }

  static ThemeData _buildTheme(ColorScheme scheme, WirdThemeColors ext) {
    final textTheme = _buildTextTheme(scheme);
    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      fontFamily: AppConstants.uiFontFamily,
      scaffoldBackgroundColor: scheme.surface,
      textTheme: textTheme,
      extensions: <ThemeExtension<dynamic>>[ext],
      appBarTheme: AppBarTheme(
        backgroundColor: scheme.surface,
        foregroundColor: scheme.onSurface,
        elevation: 0,
        scrolledUnderElevation: 0.5,
        centerTitle: false,
        titleTextStyle: textTheme.titleLarge?.copyWith(
          color: scheme.onSurface,
          fontWeight: FontWeight.w700,
        ),
      ),
      cardTheme: CardThemeData(
        color: scheme.brightness == Brightness.light
            ? scheme.surfaceContainerLowest
            : scheme.surfaceContainerLow,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(WirdDesignTokens.cardRadius),
          side: BorderSide(color: ext.cardBorder.withValues(alpha: 0.65)),
        ),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: scheme.brightness == Brightness.light
            ? scheme.surfaceContainerLowest
            : scheme.surfaceContainerLow,
        surfaceTintColor: Colors.transparent,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(
            top: Radius.circular(WirdDesignTokens.sheetRadius),
          ),
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: scheme.brightness == Brightness.light
            ? scheme.surfaceContainerLowest
            : scheme.surfaceContainerLow,
        indicatorColor: scheme.primaryContainer,
        elevation: 0,
        height: WirdDesignTokens.navBarHeight,
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          final isSelected = states.contains(WidgetState.selected);
          return textTheme.labelSmall!.copyWith(
            color: isSelected ? scheme.primary : scheme.onSurfaceVariant,
            fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
          );
        }),
        iconTheme: WidgetStateProperty.resolveWith((states) {
          final isSelected = states.contains(WidgetState.selected);
          return IconThemeData(
            color: isSelected ? scheme.primary : scheme.onSurfaceVariant,
            size: 22,
          );
        }),
      ),
      dividerTheme: DividerThemeData(
        color: ext.cardBorder.withValues(alpha: 0.55),
        thickness: 0.8,
        space: 1,
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
      sliderTheme: SliderThemeData(
        activeTrackColor: scheme.primary,
        thumbColor: scheme.primary,
        inactiveTrackColor: ext.cardBorder,
        overlayColor: scheme.primary.withValues(alpha: 0.14),
      ),
    );
  }

  static TextTheme _buildTextTheme(ColorScheme scheme) {
    final base = TextStyle(
      fontFamily: AppConstants.uiFontFamily,
      color: scheme.onSurface,
      height: 1.48,
    );
    return TextTheme(
      displaySmall: base.copyWith(fontSize: 30, fontWeight: FontWeight.w700),
      headlineMedium: base.copyWith(fontSize: 24, fontWeight: FontWeight.w700),
      headlineSmall: base.copyWith(fontSize: 20, fontWeight: FontWeight.w700),
      titleLarge: base.copyWith(fontSize: 18, fontWeight: FontWeight.w700),
      titleMedium: base.copyWith(fontSize: 16, fontWeight: FontWeight.w600),
      titleSmall: base.copyWith(fontSize: 14, fontWeight: FontWeight.w600),
      bodyLarge: base.copyWith(fontSize: 15.5, fontWeight: FontWeight.w400),
      bodyMedium: base.copyWith(
        fontSize: 14,
        fontWeight: FontWeight.w400,
        color: scheme.onSurfaceVariant,
      ),
      bodySmall: base.copyWith(
        fontSize: 12.5,
        fontWeight: FontWeight.w400,
        color: scheme.onSurfaceVariant,
      ),
      labelLarge: base.copyWith(fontSize: 14, fontWeight: FontWeight.w600),
      labelMedium: base.copyWith(fontSize: 12, fontWeight: FontWeight.w500),
      labelSmall: base.copyWith(fontSize: 11, fontWeight: FontWeight.w500),
    );
  }
}
