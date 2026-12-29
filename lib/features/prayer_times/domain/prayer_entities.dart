import 'package:flutter/foundation.dart';

import '../../../core/storage/user_preferences.dart';

/// Daily prayer slots displayed in schedules and monthly timetables.
enum PrayerType {
  fajr('الفجر', true),
  sunrise('الشروق', false),
  dhuhr('الظهر', true),
  asr('العصر', true),
  maghrib('المغرب', true),
  isha('العشاء', true);

  const PrayerType(this.labelAr, this.isObligatory);

  final String labelAr;
  final bool isObligatory;

  static PrayerType? fromName(String? name) {
    for (final value in PrayerType.values) {
      if (value.name == name) {
        return value;
      }
    }
    return null;
  }
}

/// Notification delivery behavior per prayer.
enum PrayerNotificationMode {
  adhan('أذان كامل'),
  shortTakbir('تكبير مختصر'),
  calmTone('نغمة هادئة'),
  silent('اهتزاز فقط'),
  off('إيقاف');

  const PrayerNotificationMode(this.labelAr);
  final String labelAr;

  static PrayerNotificationMode fromName(String? name) {
    if (name == 'fullAdhan') return PrayerNotificationMode.adhan;
    if (name == 'vibrateOnly') return PrayerNotificationMode.silent;
    return PrayerNotificationMode.values.firstWhere(
      (mode) => mode.name == name,
      orElse: () => PrayerNotificationMode.adhan,
    );
  }
}

/// Origin of the currently active coordinates for prayer calculation.
enum LocationSourceType {
  gps('GPS تلقائي'),
  manual('اختيار يدوي'),
  defaultFallback('مدينة افتراضية');

  const LocationSourceType(this.labelAr);
  final String labelAr;

  static LocationSourceType fromName(String? name) {
    return LocationSourceType.values.firstWhere(
      (type) => type.name == name,
      orElse: () => LocationSourceType.defaultFallback,
    );
  }
}

/// Offline curated city/state entry used by the global offline location picker.
@immutable
final class CityLocation {
  const CityLocation({
    required this.id,
    required this.code,
    required this.nameAr,
    required this.countryAr,
    required this.latitude,
    required this.longitude,
    required this.timezoneId,
    this.suggestedMethod,
  });

  factory CityLocation.fromJson(Map<String, dynamic> json) {
    return CityLocation(
      id: json['id'] as String,
      code: (json['code'] as String?) ?? '',
      nameAr: json['nameAr'] as String,
      countryAr: json['countryAr'] as String,
      latitude: (json['lat'] as num).toDouble(),
      longitude: (json['lng'] as num).toDouble(),
      timezoneId: json['tz'] as String,
      suggestedMethod: json['method'] is String
          ? CalculationMethodId.fromKey(json['method'] as String)
          : null,
    );
  }

  final String id;
  final String code;
  final String nameAr;
  final String countryAr;
  final double latitude;
  final double longitude;
  final String timezoneId;
  final CalculationMethodId? suggestedMethod;

  String get displayLabel =>
      code.isNotEmpty ? '$code - $nameAr' : '$nameAr، $countryAr';

  PrayerLocation toPrayerLocation({
    LocationSourceType source = LocationSourceType.manual,
  }) {
    return PrayerLocation(
      latitude: latitude,
      longitude: longitude,
      cityNameAr: nameAr,
      countryAr: countryAr,
      timezoneId: timezoneId,
      source: source,
    );
  }
}

/// Active coordinates and metadata used to compute prayer times and Qibla.
@immutable
final class PrayerLocation {
  const PrayerLocation({
    required this.latitude,
    required this.longitude,
    required this.cityNameAr,
    required this.countryAr,
    required this.timezoneId,
    required this.source,
  });

  /// Default Algerian capital coordinates used safely before GPS is granted.
  static const defaultAlgiers = PrayerLocation(
    latitude: 36.7538,
    longitude: 3.0588,
    cityNameAr: 'الجزائر العاصمة',
    countryAr: 'الجزائر',
    timezoneId: 'Africa/Algiers',
    source: LocationSourceType.defaultFallback,
  );

  final double latitude;
  final double longitude;
  final String cityNameAr;
  final String countryAr;
  final String timezoneId;
  final LocationSourceType source;

  Map<String, Object> toJson() => <String, Object>{
    'lat': latitude,
    'lng': longitude,
    'cityNameAr': cityNameAr,
    'countryAr': countryAr,
    'timezoneId': timezoneId,
    'source': source.name,
  };

  static PrayerLocation fromJson(Map<String, dynamic> json) {
    return PrayerLocation(
      latitude: (json['lat'] as num).toDouble().clamp(-90.0, 90.0),
      longitude: (json['lng'] as num).toDouble().clamp(-180.0, 180.0),
      cityNameAr: json['cityNameAr'] as String,
      countryAr: json['countryAr'] as String,
      timezoneId: json['timezoneId'] as String,
      source: LocationSourceType.fromName(json['source'] as String?),
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is PrayerLocation &&
          other.latitude == latitude &&
          other.longitude == longitude &&
          other.cityNameAr == cityNameAr &&
          other.countryAr == countryAr &&
          other.timezoneId == timezoneId &&
          other.source == source;

  @override
  int get hashCode => Object.hash(
    latitude,
    longitude,
    cityNameAr,
    countryAr,
    timezoneId,
    source,
  );
}

/// Per-prayer minute adjustments clamped safely to `-30..+30` minutes.
@immutable
final class PrayerManualOffsets {
  const PrayerManualOffsets({
    this.fajr = 0,
    this.sunrise = 0,
    this.dhuhr = 0,
    this.asr = 0,
    this.maghrib = 0,
    this.isha = 0,
  });

  static const int minOffsetMinutes = -30;
  static const int maxOffsetMinutes = 30;
  static const zero = PrayerManualOffsets();

  final int fajr;
  final int sunrise;
  final int dhuhr;
  final int asr;
  final int maghrib;
  final int isha;

  static int _clamp(int value) =>
      value.clamp(minOffsetMinutes, maxOffsetMinutes);

  int forPrayer(PrayerType type) => switch (type) {
    PrayerType.fajr => fajr,
    PrayerType.sunrise => sunrise,
    PrayerType.dhuhr => dhuhr,
    PrayerType.asr => asr,
    PrayerType.maghrib => maghrib,
    PrayerType.isha => isha,
  };

  bool get hasAnyOffset =>
      fajr != 0 ||
      sunrise != 0 ||
      dhuhr != 0 ||
      asr != 0 ||
      maghrib != 0 ||
      isha != 0;

  PrayerManualOffsets withPrayer(PrayerType type, int minutes) {
    final clamped = _clamp(minutes);
    return switch (type) {
      PrayerType.fajr => PrayerManualOffsets(
        fajr: clamped,
        sunrise: sunrise,
        dhuhr: dhuhr,
        asr: asr,
        maghrib: maghrib,
        isha: isha,
      ),
      PrayerType.sunrise => PrayerManualOffsets(
        fajr: fajr,
        sunrise: clamped,
        dhuhr: dhuhr,
        asr: asr,
        maghrib: maghrib,
        isha: isha,
      ),
      PrayerType.dhuhr => PrayerManualOffsets(
        fajr: fajr,
        sunrise: sunrise,
        dhuhr: clamped,
        asr: asr,
        maghrib: maghrib,
        isha: isha,
      ),
      PrayerType.asr => PrayerManualOffsets(
        fajr: fajr,
        sunrise: sunrise,
        dhuhr: dhuhr,
        asr: clamped,
        maghrib: maghrib,
        isha: isha,
      ),
      PrayerType.maghrib => PrayerManualOffsets(
        fajr: fajr,
        sunrise: sunrise,
        dhuhr: dhuhr,
        asr: asr,
        maghrib: clamped,
        isha: isha,
      ),
      PrayerType.isha => PrayerManualOffsets(
        fajr: fajr,
        sunrise: sunrise,
        dhuhr: dhuhr,
        asr: asr,
        maghrib: maghrib,
        isha: clamped,
      ),
    };
  }

  Map<String, int> toJson() => <String, int>{
    'fajr': fajr,
    'sunrise': sunrise,
    'dhuhr': dhuhr,
    'asr': asr,
    'maghrib': maghrib,
    'isha': isha,
  };

  static PrayerManualOffsets fromJson(Map<String, dynamic> json) {
    return PrayerManualOffsets(
      fajr: _clamp((json['fajr'] as num?)?.toInt() ?? 0),
      sunrise: _clamp((json['sunrise'] as num?)?.toInt() ?? 0),
      dhuhr: _clamp((json['dhuhr'] as num?)?.toInt() ?? 0),
      asr: _clamp((json['asr'] as num?)?.toInt() ?? 0),
      maghrib: _clamp((json['maghrib'] as num?)?.toInt() ?? 0),
      isha: _clamp((json['isha'] as num?)?.toInt() ?? 0),
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is PrayerManualOffsets &&
          other.fajr == fajr &&
          other.sunrise == sunrise &&
          other.dhuhr == dhuhr &&
          other.asr == asr &&
          other.maghrib == maghrib &&
          other.isha == isha;

  @override
  int get hashCode => Object.hash(fajr, sunrise, dhuhr, asr, maghrib, isha);
}

/// Bundled offline Adhan audio choices, each mapped to its own immutable
/// Android 8+ NotificationChannel ID so switching sounds takes effect reliably.
enum AdhanSoundOption {
  defaultAlert(
    labelAr: 'تنبيه وِرد الافتراضي',
    subtitleAr: 'صوت تنبيه خفيف مدمج (2 ثانية)',
    channelId: 'wird_adhan_ch_default_v2',
    channelNameAr: 'أذان الصلاة — تنبيه وِرد الافتراضي',
    rawResource: 'wird_adhan_alert',
  ),
  takbirShort(
    labelAr: 'تكبيرة وأذان مختصر',
    subtitleAr: 'مقطع أذان قصير مدمج (26 ثانية)',
    channelId: 'wird_adhan_ch_takbir_v2',
    channelNameAr: 'أذان الصلاة — تكبيرة مختصرة',
    rawResource: 'adhan_takbir_short',
  ),
  calmTone(
    labelAr: 'نغمة هادئة',
    subtitleAr: 'رنين هادئ لطيف مدمج (3 ثوانٍ)',
    channelId: 'wird_adhan_ch_calm_v2',
    channelNameAr: 'أذان الصلاة — نغمة هادئة',
    rawResource: 'adhan_calm_tone',
  ),
  makkah(
    labelAr: 'أذان الحرم المكي',
    subtitleAr: 'الشيخ علي أحمد ملا — مدمج دون إنترنت',
    channelId: 'wird_adhan_ch_makkah_v2',
    channelNameAr: 'أذان الصلاة — الحرم المكي',
    rawResource: 'adhan_makkah',
  ),
  madinah(
    labelAr: 'أذان المسجد النبوي',
    subtitleAr: 'الحرم المدني الشريف — مدمج دون إنترنت',
    channelId: 'wird_adhan_ch_madinah_v2',
    channelNameAr: 'أذان الصلاة — المسجد النبوي',
    rawResource: 'adhan_madinah',
  ),
  algeria(
    labelAr: 'الأذان الجزائري / المغاربي',
    subtitleAr: 'طابع مغاربي أصيل — مدمج دون إنترنت',
    channelId: 'wird_adhan_ch_algeria_v2',
    channelNameAr: 'أذان الصلاة — الأذان الجزائري',
    rawResource: 'adhan_algeria',
  ),
  silent(
    labelAr: 'صامت',
    subtitleAr: 'إشعار مرئي دون صوت',
    channelId: 'wird_adhan_ch_silent_v2',
    channelNameAr: 'تنبيهات الصلاة — صامت',
    rawResource: null,
  );

  const AdhanSoundOption({
    required this.labelAr,
    required this.subtitleAr,
    required this.channelId,
    required this.channelNameAr,
    required this.rawResource,
  });

  final String labelAr;
  final String subtitleAr;
  final String channelId;
  final String channelNameAr;
  final String? rawResource;

  bool get isSilent => rawResource == null;

  static AdhanSoundOption fromName(String? name) {
    return AdhanSoundOption.values.firstWhere(
      (option) => option.name == name,
      orElse: () => AdhanSoundOption.defaultAlert,
    );
  }
}

/// Independently toggleable smart Islamic reminders rescheduled automatically
/// on location changes, Hijri offset changes, and device reboot.
@immutable
final class SmartRemindersSettings {
  const SmartRemindersSettings({
    this.kahfFridayEnabled = true,
    this.kahfReminderHour = 9,
    this.kahfReminderMinute = 0,
    this.morningAdhkarEnabled = false,
    this.morningAdhkarDelayMinutes = 20,
    this.useFixedMorningTime = false,
    this.morningAdhkarHour = 6,
    this.morningAdhkarMinute = 30,
    this.eveningAdhkarEnabled = false,
    this.eveningAdhkarDelayMinutes = 20,
    this.useFixedEveningTime = false,
    this.eveningAdhkarHour = 17,
    this.eveningAdhkarMinute = 30,
    this.sleepAdhkarEnabled = false,
    this.sleepAdhkarHour = 22,
    this.sleepAdhkarMinute = 30,
    this.whiteDaysEnabled = false,
    this.mondayThursdayEnabled = false,
    this.annualSunnahFastingEnabled = false,
    this.fastingReminderHour = 20,
    this.fastingReminderMinute = 0,
    this.witrQiyamEnabled = false,
    this.witrQiyamMinutesBeforeFajr = 0,
  });

  static const List<int> supportedAdhkarDelays = [10, 15, 20, 30, 45, 60];

  /// `0` means trigger exactly at the beginning of the Last Third of the Night.
  static const List<int> supportedQiyamOffsets = [0, 30, 45, 60, 90];

  final bool kahfFridayEnabled;
  final int kahfReminderHour;
  final int kahfReminderMinute;
  final bool morningAdhkarEnabled;
  final int morningAdhkarDelayMinutes;
  final bool useFixedMorningTime;
  final int morningAdhkarHour;
  final int morningAdhkarMinute;
  final bool eveningAdhkarEnabled;
  final int eveningAdhkarDelayMinutes;
  final bool useFixedEveningTime;
  final int eveningAdhkarHour;
  final int eveningAdhkarMinute;
  final bool sleepAdhkarEnabled;
  final int sleepAdhkarHour;
  final int sleepAdhkarMinute;
  final bool whiteDaysEnabled;
  final bool mondayThursdayEnabled;
  final bool annualSunnahFastingEnabled;
  final int fastingReminderHour;
  final int fastingReminderMinute;
  final bool witrQiyamEnabled;
  final int witrQiyamMinutesBeforeFajr;

  static int _clampDelay(int value) =>
      supportedAdhkarDelays.contains(value) ? value : 20;

  static int _clampQiyamOffset(int value) =>
      supportedQiyamOffsets.contains(value) ? value : 0;

  bool get hasAnyEnabled =>
      kahfFridayEnabled ||
      morningAdhkarEnabled ||
      eveningAdhkarEnabled ||
      sleepAdhkarEnabled ||
      whiteDaysEnabled ||
      mondayThursdayEnabled ||
      annualSunnahFastingEnabled ||
      witrQiyamEnabled;

  SmartRemindersSettings copyWith({
    bool? kahfFridayEnabled,
    int? kahfReminderHour,
    int? kahfReminderMinute,
    bool? morningAdhkarEnabled,
    int? morningAdhkarDelayMinutes,
    bool? useFixedMorningTime,
    int? morningAdhkarHour,
    int? morningAdhkarMinute,
    bool? eveningAdhkarEnabled,
    int? eveningAdhkarDelayMinutes,
    bool? useFixedEveningTime,
    int? eveningAdhkarHour,
    int? eveningAdhkarMinute,
    bool? sleepAdhkarEnabled,
    int? sleepAdhkarHour,
    int? sleepAdhkarMinute,
    bool? whiteDaysEnabled,
    bool? mondayThursdayEnabled,
    bool? annualSunnahFastingEnabled,
    int? fastingReminderHour,
    int? fastingReminderMinute,
    bool? witrQiyamEnabled,
    int? witrQiyamMinutesBeforeFajr,
  }) {
    return SmartRemindersSettings(
      kahfFridayEnabled: kahfFridayEnabled ?? this.kahfFridayEnabled,
      kahfReminderHour: (kahfReminderHour ?? this.kahfReminderHour).clamp(
        0,
        23,
      ),
      kahfReminderMinute: (kahfReminderMinute ?? this.kahfReminderMinute).clamp(
        0,
        59,
      ),
      morningAdhkarEnabled: morningAdhkarEnabled ?? this.morningAdhkarEnabled,
      morningAdhkarDelayMinutes: _clampDelay(
        morningAdhkarDelayMinutes ?? this.morningAdhkarDelayMinutes,
      ),
      useFixedMorningTime: useFixedMorningTime ?? this.useFixedMorningTime,
      morningAdhkarHour: (morningAdhkarHour ?? this.morningAdhkarHour).clamp(
        0,
        23,
      ),
      morningAdhkarMinute: (morningAdhkarMinute ?? this.morningAdhkarMinute)
          .clamp(0, 59),
      eveningAdhkarEnabled: eveningAdhkarEnabled ?? this.eveningAdhkarEnabled,
      eveningAdhkarDelayMinutes: _clampDelay(
        eveningAdhkarDelayMinutes ?? this.eveningAdhkarDelayMinutes,
      ),
      useFixedEveningTime: useFixedEveningTime ?? this.useFixedEveningTime,
      eveningAdhkarHour: (eveningAdhkarHour ?? this.eveningAdhkarHour).clamp(
        0,
        23,
      ),
      eveningAdhkarMinute: (eveningAdhkarMinute ?? this.eveningAdhkarMinute)
          .clamp(0, 59),
      sleepAdhkarEnabled: sleepAdhkarEnabled ?? this.sleepAdhkarEnabled,
      sleepAdhkarHour: (sleepAdhkarHour ?? this.sleepAdhkarHour).clamp(0, 23),
      sleepAdhkarMinute: (sleepAdhkarMinute ?? this.sleepAdhkarMinute).clamp(
        0,
        59,
      ),
      whiteDaysEnabled: whiteDaysEnabled ?? this.whiteDaysEnabled,
      mondayThursdayEnabled:
          mondayThursdayEnabled ?? this.mondayThursdayEnabled,
      annualSunnahFastingEnabled:
          annualSunnahFastingEnabled ?? this.annualSunnahFastingEnabled,
      fastingReminderHour: (fastingReminderHour ?? this.fastingReminderHour)
          .clamp(0, 23),
      fastingReminderMinute:
          (fastingReminderMinute ?? this.fastingReminderMinute).clamp(0, 59),
      witrQiyamEnabled: witrQiyamEnabled ?? this.witrQiyamEnabled,
      witrQiyamMinutesBeforeFajr: _clampQiyamOffset(
        witrQiyamMinutesBeforeFajr ?? this.witrQiyamMinutesBeforeFajr,
      ),
    );
  }

  Map<String, Object> toJson() => <String, Object>{
    'kahfFridayEnabled': kahfFridayEnabled,
    'kahfReminderHour': kahfReminderHour,
    'kahfReminderMinute': kahfReminderMinute,
    'morningAdhkarEnabled': morningAdhkarEnabled,
    'morningAdhkarDelayMinutes': morningAdhkarDelayMinutes,
    'useFixedMorningTime': useFixedMorningTime,
    'morningAdhkarHour': morningAdhkarHour,
    'morningAdhkarMinute': morningAdhkarMinute,
    'eveningAdhkarEnabled': eveningAdhkarEnabled,
    'eveningAdhkarDelayMinutes': eveningAdhkarDelayMinutes,
    'useFixedEveningTime': useFixedEveningTime,
    'eveningAdhkarHour': eveningAdhkarHour,
    'eveningAdhkarMinute': eveningAdhkarMinute,
    'sleepAdhkarEnabled': sleepAdhkarEnabled,
    'sleepAdhkarHour': sleepAdhkarHour,
    'sleepAdhkarMinute': sleepAdhkarMinute,
    'whiteDaysEnabled': whiteDaysEnabled,
    'mondayThursdayEnabled': mondayThursdayEnabled,
    'annualSunnahFastingEnabled': annualSunnahFastingEnabled,
    'fastingReminderHour': fastingReminderHour,
    'fastingReminderMinute': fastingReminderMinute,
    'witrQiyamEnabled': witrQiyamEnabled,
    'witrQiyamMinutesBeforeFajr': witrQiyamMinutesBeforeFajr,
  };

  static SmartRemindersSettings fromJson(Map<String, dynamic> json) {
    return SmartRemindersSettings(
      kahfFridayEnabled: (json['kahfFridayEnabled'] as bool?) ?? true,
      kahfReminderHour: ((json['kahfReminderHour'] as num?)?.toInt() ?? 9)
          .clamp(0, 23),
      kahfReminderMinute: ((json['kahfReminderMinute'] as num?)?.toInt() ?? 0)
          .clamp(0, 59),
      morningAdhkarEnabled: (json['morningAdhkarEnabled'] as bool?) ?? false,
      morningAdhkarDelayMinutes: _clampDelay(
        (json['morningAdhkarDelayMinutes'] as num?)?.toInt() ?? 20,
      ),
      useFixedMorningTime: (json['useFixedMorningTime'] as bool?) ?? false,
      morningAdhkarHour: ((json['morningAdhkarHour'] as num?)?.toInt() ?? 6)
          .clamp(0, 23),
      morningAdhkarMinute:
          ((json['morningAdhkarMinute'] as num?)?.toInt() ?? 30).clamp(0, 59),
      eveningAdhkarEnabled: (json['eveningAdhkarEnabled'] as bool?) ?? false,
      eveningAdhkarDelayMinutes: _clampDelay(
        (json['eveningAdhkarDelayMinutes'] as num?)?.toInt() ?? 20,
      ),
      useFixedEveningTime: (json['useFixedEveningTime'] as bool?) ?? false,
      eveningAdhkarHour: ((json['eveningAdhkarHour'] as num?)?.toInt() ?? 17)
          .clamp(0, 23),
      eveningAdhkarMinute:
          ((json['eveningAdhkarMinute'] as num?)?.toInt() ?? 30).clamp(0, 59),
      sleepAdhkarEnabled: (json['sleepAdhkarEnabled'] as bool?) ?? false,
      sleepAdhkarHour: ((json['sleepAdhkarHour'] as num?)?.toInt() ?? 22).clamp(
        0,
        23,
      ),
      sleepAdhkarMinute: ((json['sleepAdhkarMinute'] as num?)?.toInt() ?? 30)
          .clamp(0, 59),
      whiteDaysEnabled: (json['whiteDaysEnabled'] as bool?) ?? false,
      mondayThursdayEnabled: (json['mondayThursdayEnabled'] as bool?) ?? false,
      annualSunnahFastingEnabled:
          (json['annualSunnahFastingEnabled'] as bool?) ?? false,
      fastingReminderHour:
          ((json['fastingReminderHour'] as num?)?.toInt() ?? 20).clamp(0, 23),
      fastingReminderMinute:
          ((json['fastingReminderMinute'] as num?)?.toInt() ?? 0).clamp(0, 59),
      witrQiyamEnabled: (json['witrQiyamEnabled'] as bool?) ?? false,
      witrQiyamMinutesBeforeFajr: _clampQiyamOffset(
        (json['witrQiyamMinutesBeforeFajr'] as num?)?.toInt() ?? 0,
      ),
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is SmartRemindersSettings &&
          other.kahfFridayEnabled == kahfFridayEnabled &&
          other.kahfReminderHour == kahfReminderHour &&
          other.kahfReminderMinute == kahfReminderMinute &&
          other.morningAdhkarEnabled == morningAdhkarEnabled &&
          other.morningAdhkarDelayMinutes == morningAdhkarDelayMinutes &&
          other.useFixedMorningTime == useFixedMorningTime &&
          other.morningAdhkarHour == morningAdhkarHour &&
          other.morningAdhkarMinute == morningAdhkarMinute &&
          other.eveningAdhkarEnabled == eveningAdhkarEnabled &&
          other.eveningAdhkarDelayMinutes == eveningAdhkarDelayMinutes &&
          other.useFixedEveningTime == useFixedEveningTime &&
          other.eveningAdhkarHour == eveningAdhkarHour &&
          other.eveningAdhkarMinute == eveningAdhkarMinute &&
          other.sleepAdhkarEnabled == sleepAdhkarEnabled &&
          other.sleepAdhkarHour == sleepAdhkarHour &&
          other.sleepAdhkarMinute == sleepAdhkarMinute &&
          other.whiteDaysEnabled == whiteDaysEnabled &&
          other.mondayThursdayEnabled == mondayThursdayEnabled &&
          other.annualSunnahFastingEnabled == annualSunnahFastingEnabled &&
          other.fastingReminderHour == fastingReminderHour &&
          other.fastingReminderMinute == fastingReminderMinute &&
          other.witrQiyamEnabled == witrQiyamEnabled &&
          other.witrQiyamMinutesBeforeFajr == witrQiyamMinutesBeforeFajr;

  @override
  int get hashCode => Object.hashAll([
    kahfFridayEnabled,
    kahfReminderHour,
    kahfReminderMinute,
    morningAdhkarEnabled,
    morningAdhkarDelayMinutes,
    useFixedMorningTime,
    morningAdhkarHour,
    morningAdhkarMinute,
    eveningAdhkarEnabled,
    eveningAdhkarDelayMinutes,
    useFixedEveningTime,
    eveningAdhkarHour,
    eveningAdhkarMinute,
    sleepAdhkarEnabled,
    sleepAdhkarHour,
    sleepAdhkarMinute,
    whiteDaysEnabled,
    mondayThursdayEnabled,
    annualSunnahFastingEnabled,
    fastingReminderHour,
    fastingReminderMinute,
    witrQiyamEnabled,
    witrQiyamMinutesBeforeFajr,
  ]);
}

/// Persisted prayer-specific configuration (location, offsets, notifications,
/// Adhan sound, independent Fajr sound, ongoing countdown, Iqamah alert, and
/// smart Islamic reminders).
@immutable
final class PrayerSettings {
  const PrayerSettings({
    this.location = PrayerLocation.defaultAlgiers,
    this.offsets = PrayerManualOffsets.zero,
    this.notificationsEnabled = true,
    this.prayerModes = defaultPrayerModes,
    this.preAdhanReminderMinutes = 0,
    this.adhanSound = AdhanSoundOption.defaultAlert,
    this.fajrAdhanSound,
    this.ongoingCountdownEnabled = false,
    this.ongoingCountdownShowHijri = true,
    this.iqamahEnabled = false,
    this.iqamahDelayMinutes = 10,
    this.smartReminders = const SmartRemindersSettings(),
    this.ramadanUmmAlQuraPlus30 = false,
  });

  static const Map<PrayerType, PrayerNotificationMode> defaultPrayerModes = {
    PrayerType.fajr: PrayerNotificationMode.adhan,
    PrayerType.sunrise: PrayerNotificationMode.off,
    PrayerType.dhuhr: PrayerNotificationMode.adhan,
    PrayerType.asr: PrayerNotificationMode.adhan,
    PrayerType.maghrib: PrayerNotificationMode.adhan,
    PrayerType.isha: PrayerNotificationMode.adhan,
  };

  static const List<int> supportedReminderMinutes = [0, 5, 10, 15, 20, 30];
  static const List<int> supportedIqamahMinutes = [5, 10, 15, 20, 25, 30];

  final PrayerLocation location;
  final PrayerManualOffsets offsets;
  final bool notificationsEnabled;
  final Map<PrayerType, PrayerNotificationMode> prayerModes;
  final int preAdhanReminderMinutes;
  final AdhanSoundOption adhanSound;
  final AdhanSoundOption? fajrAdhanSound;
  final bool ongoingCountdownEnabled;
  final bool ongoingCountdownShowHijri;
  final bool iqamahEnabled;
  final int iqamahDelayMinutes;
  final SmartRemindersSettings smartReminders;
  final bool ramadanUmmAlQuraPlus30;

  PrayerNotificationMode modeFor(PrayerType prayer) =>
      prayerModes[prayer] ?? PrayerNotificationMode.off;

  /// Resolves the effective offline sound resource for [prayer] given its
  /// configured [mode], honoring the independent Fajr Adhan choice when set.
  AdhanSoundOption soundFor(PrayerType prayer, PrayerNotificationMode mode) {
    return switch (mode) {
      PrayerNotificationMode.off ||
      PrayerNotificationMode.silent => AdhanSoundOption.silent,
      PrayerNotificationMode.shortTakbir => AdhanSoundOption.takbirShort,
      PrayerNotificationMode.calmTone => AdhanSoundOption.calmTone,
      PrayerNotificationMode.adhan =>
        (prayer == PrayerType.fajr && fajrAdhanSound != null)
            ? fajrAdhanSound!
            : adhanSound,
    };
  }

  PrayerSettings copyWith({
    PrayerLocation? location,
    PrayerManualOffsets? offsets,
    bool? notificationsEnabled,
    Map<PrayerType, PrayerNotificationMode>? prayerModes,
    int? preAdhanReminderMinutes,
    AdhanSoundOption? adhanSound,
    AdhanSoundOption? fajrAdhanSound,
    bool clearFajrAdhanSound = false,
    bool? ongoingCountdownEnabled,
    bool? ongoingCountdownShowHijri,
    bool? iqamahEnabled,
    int? iqamahDelayMinutes,
    SmartRemindersSettings? smartReminders,
    bool? ramadanUmmAlQuraPlus30,
  }) {
    final nextIqamah = iqamahDelayMinutes ?? this.iqamahDelayMinutes;
    return PrayerSettings(
      location: location ?? this.location,
      offsets: offsets ?? this.offsets,
      notificationsEnabled: notificationsEnabled ?? this.notificationsEnabled,
      prayerModes: prayerModes ?? this.prayerModes,
      preAdhanReminderMinutes:
          supportedReminderMinutes.contains(
            preAdhanReminderMinutes ?? this.preAdhanReminderMinutes,
          )
          ? (preAdhanReminderMinutes ?? this.preAdhanReminderMinutes)
          : 0,
      adhanSound: adhanSound ?? this.adhanSound,
      fajrAdhanSound: clearFajrAdhanSound
          ? null
          : (fajrAdhanSound ?? this.fajrAdhanSound),
      ongoingCountdownEnabled:
          ongoingCountdownEnabled ?? this.ongoingCountdownEnabled,
      ongoingCountdownShowHijri:
          ongoingCountdownShowHijri ?? this.ongoingCountdownShowHijri,
      iqamahEnabled: iqamahEnabled ?? this.iqamahEnabled,
      iqamahDelayMinutes: supportedIqamahMinutes.contains(nextIqamah)
          ? nextIqamah
          : 10,
      smartReminders: smartReminders ?? this.smartReminders,
      ramadanUmmAlQuraPlus30:
          ramadanUmmAlQuraPlus30 ?? this.ramadanUmmAlQuraPlus30,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is PrayerSettings &&
          other.location == location &&
          other.offsets == offsets &&
          other.notificationsEnabled == notificationsEnabled &&
          mapEquals(other.prayerModes, prayerModes) &&
          other.preAdhanReminderMinutes == preAdhanReminderMinutes &&
          other.adhanSound == adhanSound &&
          other.fajrAdhanSound == fajrAdhanSound &&
          other.ongoingCountdownEnabled == ongoingCountdownEnabled &&
          other.ongoingCountdownShowHijri == ongoingCountdownShowHijri &&
          other.iqamahEnabled == iqamahEnabled &&
          other.iqamahDelayMinutes == iqamahDelayMinutes &&
          other.smartReminders == smartReminders &&
          other.ramadanUmmAlQuraPlus30 == ramadanUmmAlQuraPlus30;

  @override
  int get hashCode => Object.hash(
    location,
    offsets,
    notificationsEnabled,
    Object.hashAll(
      PrayerType.values.map(
        (p) => prayerModes[p] ?? PrayerNotificationMode.off,
      ),
    ),
    preAdhanReminderMinutes,
    adhanSound,
    fajrAdhanSound,
    ongoingCountdownEnabled,
    ongoingCountdownShowHijri,
    iqamahEnabled,
    iqamahDelayMinutes,
    smartReminders,
    ramadanUmmAlQuraPlus30,
  );
}

/// Additional devotional Islamic times derived offline from a daily schedule.
@immutable
final class DailyExtraTimes {
  const DailyExtraTimes({
    required this.duhaStart,
    required this.duhaEnd,
    required this.islamicMidnight,
    required this.lastThirdOfNight,
    required this.nightDuration,
  });

  final DateTime duhaStart;
  final DateTime duhaEnd;
  final DateTime islamicMidnight;
  final DateTime lastThirdOfNight;
  final Duration nightDuration;
}

/// Information about the upcoming prayer relative to a reference instant.
@immutable
final class NextPrayerInfo {
  const NextPrayerInfo({
    required this.type,
    required this.time,
    required this.remaining,
    required this.isTomorrow,
  });

  final PrayerType type;
  final DateTime time;
  final Duration remaining;
  final bool isTomorrow;
}

/// Computed prayer timetable for a single calendar date in the target timezone.
@immutable
final class DailyPrayerSchedule {
  const DailyPrayerSchedule({
    required this.date,
    required this.location,
    required this.times,
    required this.tomorrowFajr,
  });

  final DateTime date;
  final PrayerLocation location;
  final Map<PrayerType, DateTime> times;
  final DateTime tomorrowFajr;

  DateTime timeOf(PrayerType type) => times[type]!;

  /// Resolves the next prayer (or tomorrow's Fajr after Isha) against [now].
  NextPrayerInfo nextPrayer(DateTime now) {
    final nowUtc = now.toUtc();
    for (final prayer in PrayerType.values) {
      final candidate = times[prayer]!;
      if (candidate.toUtc().isAfter(nowUtc)) {
        return NextPrayerInfo(
          type: prayer,
          time: candidate,
          remaining: candidate.toUtc().difference(nowUtc),
          isTomorrow: false,
        );
      }
    }
    final remaining = tomorrowFajr.toUtc().difference(nowUtc);
    return NextPrayerInfo(
      type: PrayerType.fajr,
      time: tomorrowFajr,
      remaining: remaining.isNegative ? Duration.zero : remaining,
      isTomorrow: true,
    );
  }

  /// Returns `true` if [prayer]'s scheduled instant has already passed.
  bool hasPassed(PrayerType prayer, DateTime now) {
    return !times[prayer]!.toUtc().isAfter(now.toUtc());
  }
}

/// Current Android/iOS notification and exact-alarm capability snapshot.
@immutable
final class NotificationPermissionStatus {
  const NotificationPermissionStatus({
    required this.notificationsGranted,
    required this.exactAlarmsGranted,
  });

  final bool notificationsGranted;
  final bool exactAlarmsGranted;

  bool get fullyReady => notificationsGranted && exactAlarmsGranted;
}
