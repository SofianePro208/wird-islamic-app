import 'package:shared_preferences/shared_preferences.dart';

import '../constants/app_constants.dart';
import '../errors/failures.dart';
import '../errors/result.dart';
import 'user_preferences.dart';

/// Contract for persisting and retrieving user preferences locally.
abstract interface class PreferencesRepository {
  UserPreferences load();
  Future<Result<UserPreferences>> save(UserPreferences preferences);
  Future<Result<UserPreferences>> reset();
}

/// [SharedPreferences]-backed implementation with defensive clamping and
/// explicit [StorageFailure] reporting.
final class SharedPreferencesRepository implements PreferencesRepository {
  const SharedPreferencesRepository(this._prefs);

  final SharedPreferences _prefs;

  static const _kThemeMode = 'pref_theme_mode';
  static const _kThemePalette = 'pref_theme_palette';
  static const _kUiFontScale = 'pref_ui_font_scale';
  static const _kQuranFontScale = 'pref_quran_font_scale';
  static const _kCalculationMethod = 'pref_calculation_method';
  static const _kMadhab = 'pref_madhab';
  static const _kAudioRiwayah = 'pref_audio_riwayah';
  static const _kHijriOffsetDays = 'pref_hijri_offset_days';
  static const _kUseArabicDigits = 'pref_use_arabic_digits';
  static const _kLastQuranPage = 'pref_last_quran_page';
  static const _kLastQuranSurah = 'pref_last_quran_surah';
  static const _kLastQuranAyah = 'pref_last_quran_ayah';
  static const _kUseDynamicColor = 'pref_use_dynamic_color';
  static const _kHapticsEnabled = 'pref_haptics_enabled';

  @override
  UserPreferences load() {
    final uiScale =
        _prefs.getDouble(_kUiFontScale) ?? AppConstants.defaultUiFontScale;
    final quranScale =
        _prefs.getDouble(_kQuranFontScale) ??
        AppConstants.defaultQuranFontScale;
    final hijriOffset =
        _prefs.getInt(_kHijriOffsetDays) ?? AppConstants.defaultHijriOffsetDays;

    return UserPreferences(
      themeMode: ThemeModePreference.fromKey(_prefs.getString(_kThemeMode)),
      themePalette: WirdThemePalette.fromKey(_prefs.getString(_kThemePalette)),
      uiFontScale: uiScale.clamp(
        AppConstants.minUiFontScale,
        AppConstants.maxUiFontScale,
      ),
      quranFontScale: quranScale.clamp(
        AppConstants.minQuranFontScale,
        AppConstants.maxQuranFontScale,
      ),
      calculationMethod: CalculationMethodId.fromKey(
        _prefs.getString(_kCalculationMethod),
      ),
      madhab: MadhabPreference.fromKey(_prefs.getString(_kMadhab)),
      audioRiwayah: AudioRiwayahPreference.fromKey(
        _prefs.getString(_kAudioRiwayah),
      ),
      hijriOffsetDays: hijriOffset.clamp(
        AppConstants.minHijriOffsetDays,
        AppConstants.maxHijriOffsetDays,
      ),
      useArabicDigits: _prefs.getBool(_kUseArabicDigits) ?? false,
      lastQuranPage: (_prefs.getInt(_kLastQuranPage) ?? 1).clamp(1, 604),
      lastQuranSurah: (_prefs.getInt(_kLastQuranSurah) ?? 1).clamp(1, 114),
      lastQuranAyah: (_prefs.getInt(_kLastQuranAyah) ?? 1).clamp(1, 286),
      useDynamicColor: _prefs.getBool(_kUseDynamicColor) ?? false,
      hapticsEnabled: _prefs.getBool(_kHapticsEnabled) ?? true,
    );
  }

  @override
  Future<Result<UserPreferences>> save(UserPreferences preferences) async {
    try {
      await _prefs.setString(_kThemeMode, preferences.themeMode.name);
      await _prefs.setString(_kThemePalette, preferences.themePalette.name);
      await _prefs.setDouble(_kUiFontScale, preferences.uiFontScale);
      await _prefs.setDouble(_kQuranFontScale, preferences.quranFontScale);
      await _prefs.setString(
        _kCalculationMethod,
        preferences.calculationMethod.name,
      );
      await _prefs.setString(_kMadhab, preferences.madhab.name);
      await _prefs.setString(_kAudioRiwayah, preferences.audioRiwayah.name);
      await _prefs.setInt(_kHijriOffsetDays, preferences.hijriOffsetDays);
      await _prefs.setBool(_kUseArabicDigits, preferences.useArabicDigits);
      await _prefs.setInt(_kLastQuranPage, preferences.lastQuranPage);
      await _prefs.setInt(_kLastQuranSurah, preferences.lastQuranSurah);
      await _prefs.setInt(_kLastQuranAyah, preferences.lastQuranAyah);
      await _prefs.setBool(_kUseDynamicColor, preferences.useDynamicColor);
      await _prefs.setBool(_kHapticsEnabled, preferences.hapticsEnabled);
      return Success<UserPreferences>(preferences);
    } on Object catch (error) {
      return Err<UserPreferences>(
        StorageFailure(
          message: 'تعذّر حفظ الإعدادات محلياً. يرجى المحاولة مرة أخرى.',
          cause: error,
        ),
      );
    }
  }

  @override
  Future<Result<UserPreferences>> reset() async {
    const defaults = UserPreferences();
    return save(defaults);
  }
}
