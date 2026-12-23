import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:wird/core/constants/app_constants.dart';
import 'package:wird/core/storage/preferences_repository.dart';
import 'package:wird/core/storage/user_preferences.dart';

void main() {
  group('SharedPreferencesRepository', () {
    test('loads confirmed Wird defaults when storage is empty', () async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final prefs = await SharedPreferences.getInstance();
      final repo = SharedPreferencesRepository(prefs);

      final loaded = repo.load();
      expect(loaded.calculationMethod, CalculationMethodId.algeria);
      expect(loaded.audioRiwayah, AudioRiwayahPreference.hafs);
      expect(loaded.themeMode, ThemeModePreference.system);
      expect(loaded.hijriOffsetDays, 0);
      expect(loaded.uiFontScale, AppConstants.defaultUiFontScale);
      expect(loaded.quranFontScale, AppConstants.defaultQuranFontScale);
      expect(loaded.useArabicDigits, isFalse);
    });

    test('saves, reloads, and resets user preferences accurately', () async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final prefs = await SharedPreferences.getInstance();
      final repo = SharedPreferencesRepository(prefs);

      const updated = UserPreferences(
        themeMode: ThemeModePreference.dark,
        uiFontScale: 1.2,
        quranFontScale: 1.5,
        calculationMethod: CalculationMethodId.ummAlQura,
        madhab: MadhabPreference.hanafi,
        audioRiwayah: AudioRiwayahPreference.warsh,
        hijriOffsetDays: -1,
        useArabicDigits: true,
        lastQuranPage: 255,
        lastQuranSurah: 13,
        lastQuranAyah: 28,
      );

      final saveResult = await repo.save(updated);
      expect(saveResult.isSuccess, isTrue);
      expect(repo.load(), updated);

      final resetResult = await repo.reset();
      expect(resetResult.isSuccess, isTrue);
      expect(repo.load(), const UserPreferences());
    });

    test('clamps out-of-range persisted values safely', () async {
      SharedPreferences.setMockInitialValues(<String, Object>{
        'pref_ui_font_scale': 5.0,
        'pref_quran_font_scale': 0.1,
        'pref_hijri_offset_days': 9,
        'pref_last_quran_page': 999,
        'pref_calculation_method': 'unknown_method',
      });
      final prefs = await SharedPreferences.getInstance();
      final repo = SharedPreferencesRepository(prefs);

      final loaded = repo.load();
      expect(loaded.uiFontScale, AppConstants.maxUiFontScale);
      expect(loaded.quranFontScale, AppConstants.minQuranFontScale);
      expect(loaded.hijriOffsetDays, AppConstants.maxHijriOffsetDays);
      expect(loaded.lastQuranPage, 604);
      expect(loaded.calculationMethod, CalculationMethodId.algeria);
    });
  });
}
