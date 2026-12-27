import '../constants/app_constants.dart';

/// Supported app theme modes.
enum ThemeModePreference {
  system('تلقائي (حسب النظام)'),
  light('الوضع النهاري'),
  dark('الوضع الليلي');

  const ThemeModePreference(this.labelAr);
  final String labelAr;

  static ThemeModePreference fromKey(String? key) {
    return ThemeModePreference.values.firstWhere(
      (mode) => mode.name == key,
      orElse: () => ThemeModePreference.system,
    );
  }
}

/// Supported offline prayer calculation authorities.
///
/// Defaults to the Algerian Ministry of Religious Affairs and Wakfs
/// as explicitly confirmed for Wird.
enum CalculationMethodId {
  algeria('وزارة الشؤون الدينية والأوقاف الجزائرية', 18.0, 17.0),
  ummAlQura('جامعة أم القرى (مكة المكرمة)', 18.5, 0.0),
  muslimWorldLeague('رابطة العالم الإسلامي', 18.0, 17.0),
  egyptian('الهيئة المصرية العامة للمساحة', 19.5, 17.5),
  karachi('جامعة العلوم الإسلامية (كراتشي)', 18.0, 18.0),
  northAmerica('الجمعية الإسلامية لأمريكا الشمالية (ISNA)', 15.0, 15.0),
  tunisia('وزارة الشؤون الدينية التونسية', 18.0, 18.0),
  morocco('وزارة الأوقاف والشؤون الإسلامية المغربية', 19.0, 17.0),
  dubai('دائرة الشؤون الإسلامية بدبي', 18.2, 18.2),
  qatar('قطر', 18.0, 0.0),
  kuwait('الكويت', 18.0, 17.5),
  turkey('رئاسة الشؤون الدينية التركية', 18.0, 17.0);

  const CalculationMethodId(this.labelAr, this.fajrAngle, this.ishaAngle);

  final String labelAr;
  final double fajrAngle;
  final double ishaAngle;

  static CalculationMethodId fromKey(String? key) {
    return CalculationMethodId.values.firstWhere(
      (method) => method.name == key,
      orElse: () => CalculationMethodId.algeria,
    );
  }
}

/// Juristic school used to determine Asr prayer shadow length.
enum MadhabPreference {
  shafi('الشافعي / المالكي / الحنبلي'),
  hanafi('الحنفي');

  const MadhabPreference(this.labelAr);
  final String labelAr;

  static MadhabPreference fromKey(String? key) {
    return MadhabPreference.values.firstWhere(
      (madhab) => madhab.name == key,
      orElse: () => MadhabPreference.shafi,
    );
  }
}

/// Quran recitation riwayah preference for audio reciters.
enum AudioRiwayahPreference {
  hafs('حفص عن عاصم'),
  warsh('ورش عن نافع');

  const AudioRiwayahPreference(this.labelAr);
  final String labelAr;

  static AudioRiwayahPreference fromKey(String? key) {
    return AudioRiwayahPreference.values.firstWhere(
      (riwayah) => riwayah.name == key,
      orElse: () => AudioRiwayahPreference.hafs,
    );
  }
}

/// Supported 8-theme visual palettes with harmonized Light & Dark variants.
enum WirdThemePalette {
  emerald('الزمردي الكلاسيكي', 'هادئ ومتوازن (الافتراضي)', false),
  kaabaGoldAmoled(
    'الأسود الذهبي',
    'وحي الكعبة • AMOLED حقيقي موفّر للطاقة',
    true,
  ),
  andalusianBlue(
    'الأزرق الأندلسي',
    'مستلهم من الزخارف المغاربية والأندلسية',
    false,
  ),
  warmIvory('العاجي الدافئ', 'مظهر ورقي هادئ ومريح للعين', false),
  calmOlive('الزيتوني الهادئ', 'أخضر زيتوني وقور بروح طبيعية', false),
  burgundy('العقيقي', 'برغندي إسلامي راقٍ مع لمسة ذهبية', false),
  royalNight('الليل الملكي', 'أزرق نيلي عميق بروح السكينة', false),
  calmDawn('الفجر الهادئ', 'درجات السحر والغسق الرقيقة', false);

  const WirdThemePalette(this.labelAr, this.subtitleAr, this.isAmoled);

  final String labelAr;
  final String subtitleAr;
  final bool isAmoled;

  static WirdThemePalette fromKey(String? key) {
    return WirdThemePalette.values.firstWhere(
      (palette) => palette.name == key,
      orElse: () => WirdThemePalette.emerald,
    );
  }
}

/// Immutable snapshot of all locally persisted user preferences.
final class UserPreferences {
  const UserPreferences({
    this.themeMode = ThemeModePreference.system,
    this.themePalette = WirdThemePalette.emerald,
    this.uiFontScale = AppConstants.defaultUiFontScale,
    this.quranFontScale = AppConstants.defaultQuranFontScale,
    this.calculationMethod = CalculationMethodId.algeria,
    this.madhab = MadhabPreference.shafi,
    this.audioRiwayah = AudioRiwayahPreference.hafs,
    this.hijriOffsetDays = AppConstants.defaultHijriOffsetDays,
    this.useArabicDigits = false,
    this.lastQuranPage = 1,
    this.lastQuranSurah = 1,
    this.lastQuranAyah = 1,
    this.useDynamicColor = false,
    this.hapticsEnabled = true,
  });

  final ThemeModePreference themeMode;
  final WirdThemePalette themePalette;
  final double uiFontScale;
  final double quranFontScale;
  final CalculationMethodId calculationMethod;
  final MadhabPreference madhab;
  final AudioRiwayahPreference audioRiwayah;
  final int hijriOffsetDays;
  final bool useArabicDigits;
  final int lastQuranPage;
  final int lastQuranSurah;
  final int lastQuranAyah;
  final bool useDynamicColor;
  final bool hapticsEnabled;

  UserPreferences copyWith({
    ThemeModePreference? themeMode,
    WirdThemePalette? themePalette,
    double? uiFontScale,
    double? quranFontScale,
    CalculationMethodId? calculationMethod,
    MadhabPreference? madhab,
    AudioRiwayahPreference? audioRiwayah,
    int? hijriOffsetDays,
    bool? useArabicDigits,
    int? lastQuranPage,
    int? lastQuranSurah,
    int? lastQuranAyah,
    bool? useDynamicColor,
    bool? hapticsEnabled,
  }) {
    return UserPreferences(
      themeMode: themeMode ?? this.themeMode,
      themePalette: themePalette ?? this.themePalette,
      uiFontScale: (uiFontScale ?? this.uiFontScale).clamp(
        AppConstants.minUiFontScale,
        AppConstants.maxUiFontScale,
      ),
      quranFontScale: (quranFontScale ?? this.quranFontScale).clamp(
        AppConstants.minQuranFontScale,
        AppConstants.maxQuranFontScale,
      ),
      calculationMethod: calculationMethod ?? this.calculationMethod,
      madhab: madhab ?? this.madhab,
      audioRiwayah: audioRiwayah ?? this.audioRiwayah,
      hijriOffsetDays: (hijriOffsetDays ?? this.hijriOffsetDays).clamp(
        AppConstants.minHijriOffsetDays,
        AppConstants.maxHijriOffsetDays,
      ),
      useArabicDigits: useArabicDigits ?? this.useArabicDigits,
      lastQuranPage: (lastQuranPage ?? this.lastQuranPage).clamp(1, 604),
      lastQuranSurah: (lastQuranSurah ?? this.lastQuranSurah).clamp(1, 114),
      lastQuranAyah: (lastQuranAyah ?? this.lastQuranAyah).clamp(1, 286),
      useDynamicColor: useDynamicColor ?? this.useDynamicColor,
      hapticsEnabled: hapticsEnabled ?? this.hapticsEnabled,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is UserPreferences &&
          other.themeMode == themeMode &&
          other.themePalette == themePalette &&
          other.uiFontScale == uiFontScale &&
          other.quranFontScale == quranFontScale &&
          other.calculationMethod == calculationMethod &&
          other.madhab == madhab &&
          other.audioRiwayah == audioRiwayah &&
          other.hijriOffsetDays == hijriOffsetDays &&
          other.useArabicDigits == useArabicDigits &&
          other.lastQuranPage == lastQuranPage &&
          other.lastQuranSurah == lastQuranSurah &&
          other.lastQuranAyah == lastQuranAyah &&
          other.useDynamicColor == useDynamicColor &&
          other.hapticsEnabled == hapticsEnabled;

  @override
  int get hashCode => Object.hash(
    themeMode,
    themePalette,
    uiFontScale,
    quranFontScale,
    calculationMethod,
    madhab,
    audioRiwayah,
    hijriOffsetDays,
    useArabicDigits,
    lastQuranPage,
    lastQuranSurah,
    lastQuranAyah,
    useDynamicColor,
    hapticsEnabled,
  );
}
