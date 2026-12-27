import 'package:material_ui/material_ui.dart';

/// Export frame geometry supported by Wird's Shareable Card Studio.
enum ShareCardAspect {
  square('مربع 1:1', 1.0),
  story('Story 9:16', 9.0 / 16.0);

  const ShareCardAspect(this.labelAr, this.aspectRatio);

  final String labelAr;
  final double aspectRatio;
}

/// Six calm Islamic visual palettes with subtle geometric overlays.
enum ShareCardTemplate {
  nightGradient(
    labelAr: 'تدرّج ليلي',
    gradientStart: Color(0xFF0E1B2B),
    gradientEnd: Color(0xFF1A3248),
    textColor: Color(0xFFF3F6FA),
    accentColor: Color(0xFFDCC078),
    mutedColor: Color(0xFFADC0D1),
    patternColor: Color(0xFFFFFFFF),
  ),
  warmPaper(
    labelAr: 'ورق دافئ',
    gradientStart: Color(0xFFF8F1E3),
    gradientEnd: Color(0xFFEDE0C8),
    textColor: Color(0xFF2B2114),
    accentColor: Color(0xFF9C7220),
    mutedColor: Color(0xFF6B583F),
    patternColor: Color(0xFF6B583F),
  ),
  emerald(
    labelAr: 'زمردي',
    gradientStart: Color(0xFF0C4D3E),
    gradientEnd: Color(0xFF073127),
    textColor: Color(0xFFFFFFFF),
    accentColor: Color(0xFFE6C873),
    mutedColor: Color(0xFFCDE5DC),
    patternColor: Color(0xFFFFFFFF),
  ),
  mutedGold(
    labelAr: 'ذهبي مطفأ',
    gradientStart: Color(0xFF423620),
    gradientEnd: Color(0xFF292114),
    textColor: Color(0xFFF8F0DD),
    accentColor: Color(0xFFDAB96D),
    mutedColor: Color(0xFFC7B899),
    patternColor: Color(0xFFE6C873),
  ),
  dawnBlue(
    labelAr: 'أزرق فجري',
    gradientStart: Color(0xFF1C3F5A),
    gradientEnd: Color(0xFF355C7D),
    textColor: Color(0xFFF7FAFC),
    accentColor: Color(0xFFF2CFA0),
    mutedColor: Color(0xFFD0DFE8),
    patternColor: Color(0xFFFFFFFF),
  ),
  minimalDark(
    labelAr: 'داكن بسيط',
    gradientStart: Color(0xFF141716),
    gradientEnd: Color(0xFF1F2422),
    textColor: Color(0xFFECEFE9),
    accentColor: Color(0xFF8FBFA9),
    mutedColor: Color(0xFF9EABA5),
    patternColor: Color(0xFFFFFFFF),
  );

  const ShareCardTemplate({
    required this.labelAr,
    required this.gradientStart,
    required this.gradientEnd,
    required this.textColor,
    required this.accentColor,
    required this.mutedColor,
    required this.patternColor,
  });

  final String labelAr;
  final Color gradientStart;
  final Color gradientEnd;
  final Color textColor;
  final Color accentColor;
  final Color mutedColor;
  final Color patternColor;
}
