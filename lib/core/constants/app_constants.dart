/// Central compile-time constants for the Wird (وِرد) application.
abstract final class AppConstants {
  static const String appName = 'وِرد';
  static const String appTagline = 'رفيقك اليومي للقرآن والذكر والصلاة';
  static const String appVersion = '3.6.0';
  static const String databaseName = 'wird_app.sqlite';

  static const String uiFontFamily = 'IBMPlexSansArabic';
  static const String quranFontFamily = 'AmiriQuran';
  static const String warshFontFamily = 'KFGQPCWarsh';

  static const double minUiFontScale = 0.85;
  static const double maxUiFontScale = 1.35;
  static const double defaultUiFontScale = 1.0;

  static const double minQuranFontScale = 0.85;
  static const double maxQuranFontScale = 1.8;
  static const double defaultQuranFontScale = 1.15;

  static const int minHijriOffsetDays = -2;
  static const int maxHijriOffsetDays = 2;
  static const int defaultHijriOffsetDays = 0;

  static const Duration networkConnectTimeout = Duration(seconds: 12);
  static const Duration networkReceiveTimeout = Duration(seconds: 20);
  static const int maxGetRetries = 2;

  // Attribution & external API references (used from Phase 4 & Credits screen).
  static const String tanzilUrl = 'https://tanzil.net';
  static const String mp3QuranApiBaseUrl = 'https://api.mp3quran.net/v4/';
  static const String everyAyahBaseUrl = 'https://everyayah.com';
  static const String tafsirCdnBaseUrl =
      'https://cdn.jsdelivr.net/gh/spa5k/tafsir_api@v1.2.3/tafsir/';
  static const String tafsirApiFallbackUrl = 'https://api.quran-tafseer.com/';
}
