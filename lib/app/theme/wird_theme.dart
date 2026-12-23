import 'package:material_ui/material_ui.dart';

import '../../core/constants/app_constants.dart';
import '../../core/storage/user_preferences.dart';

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

  static ThemeData light() {
    const scheme = ColorScheme(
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
    );
    return _buildTheme(scheme, WirdThemeColors.light);
  }

  static ThemeData dark() {
    const scheme = ColorScheme(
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
    );
    return _buildTheme(scheme, WirdThemeColors.dark);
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
          borderRadius: BorderRadius.circular(18),
          side: BorderSide(color: ext.cardBorder),
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: scheme.brightness == Brightness.light
            ? scheme.surfaceContainerLowest
            : scheme.surfaceContainerLow,
        indicatorColor: scheme.primaryContainer,
        elevation: 0,
        height: 70,
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          final isSelected = states.contains(WidgetState.selected);
          return textTheme.labelMedium!.copyWith(
            color: isSelected ? scheme.primary : scheme.onSurfaceVariant,
            fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
          );
        }),
        iconTheme: WidgetStateProperty.resolveWith((states) {
          final isSelected = states.contains(WidgetState.selected);
          return IconThemeData(
            color: isSelected ? scheme.primary : scheme.onSurfaceVariant,
            size: 24,
          );
        }),
      ),
      dividerTheme: DividerThemeData(
        color: ext.cardBorder,
        thickness: 1,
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
