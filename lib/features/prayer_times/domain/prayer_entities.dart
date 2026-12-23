import 'package:flutter/foundation.dart';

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
  off('مكتوم'),
  silent('تنبيه صامت'),
  adhan('صوت التنبيه/الأذان');

  const PrayerNotificationMode(this.labelAr);
  final String labelAr;

  static PrayerNotificationMode fromName(String? name) {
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

/// Offline curated city entry bundled in `assets/data/cities.json`.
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
    );
  }

  final String id;
  final String code;
  final String nameAr;
  final String countryAr;
  final double latitude;
  final double longitude;
  final String timezoneId;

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

/// Persisted prayer-specific configuration (location, offsets, notifications).
@immutable
final class PrayerSettings {
  const PrayerSettings({
    this.location = PrayerLocation.defaultAlgiers,
    this.offsets = PrayerManualOffsets.zero,
    this.notificationsEnabled = true,
    this.prayerModes = defaultPrayerModes,
    this.preAdhanReminderMinutes = 0,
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

  final PrayerLocation location;
  final PrayerManualOffsets offsets;
  final bool notificationsEnabled;
  final Map<PrayerType, PrayerNotificationMode> prayerModes;
  final int preAdhanReminderMinutes;
  final bool ramadanUmmAlQuraPlus30;

  PrayerNotificationMode modeFor(PrayerType prayer) =>
      prayerModes[prayer] ?? PrayerNotificationMode.off;

  PrayerSettings copyWith({
    PrayerLocation? location,
    PrayerManualOffsets? offsets,
    bool? notificationsEnabled,
    Map<PrayerType, PrayerNotificationMode>? prayerModes,
    int? preAdhanReminderMinutes,
    bool? ramadanUmmAlQuraPlus30,
  }) {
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
    ramadanUmmAlQuraPlus30,
  );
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
