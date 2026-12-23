import 'package:adhan_dart/adhan_dart.dart' as adhan;
import 'package:timezone/timezone.dart' as tz;

import '../../../core/storage/user_preferences.dart';
import '../../../core/utils/arabic_normalizer.dart';
import 'prayer_entities.dart';

/// Pure offline astronomical prayer calculation engine powered by `adhan_dart`.
///
/// Always outputs timezone-aware [tz.TZDateTime] instants matching the target
/// city's IANA timezone so times stay exact even when viewing distant cities.
final class PrayerCalculator {
  const PrayerCalculator();

  /// Maps Wird's [CalculationMethodId] to `adhan_dart` parameters, defaulting
  /// to Algerian Ministry of Religious Affairs (`Fajr 18°`, `Isha 17°`).
  adhan.CalculationParameters buildParameters({
    required CalculationMethodId method,
    required MadhabPreference madhab,
    required PrayerManualOffsets offsets,
    bool ramadanUmmAlQuraPlus30 = false,
  }) {
    final params = switch (method) {
      CalculationMethodId.algeria =>
        adhan.CalculationMethodParameters.algerian(),
      CalculationMethodId.ummAlQura =>
        adhan.CalculationMethodParameters.ummAlQura(),
      CalculationMethodId.muslimWorldLeague =>
        adhan.CalculationMethodParameters.muslimWorldLeague(),
      CalculationMethodId.egyptian =>
        adhan.CalculationMethodParameters.egyptian(),
      CalculationMethodId.karachi =>
        adhan.CalculationMethodParameters.karachi(),
      CalculationMethodId.northAmerica =>
        adhan.CalculationMethodParameters.northAmerica(),
      CalculationMethodId.tunisia =>
        adhan.CalculationMethodParameters.tunisia(),
      CalculationMethodId.morocco =>
        adhan.CalculationMethodParameters.morocco(),
      CalculationMethodId.dubai => adhan.CalculationMethodParameters.dubai(),
      CalculationMethodId.qatar => adhan.CalculationMethodParameters.qatar(),
      CalculationMethodId.kuwait => adhan.CalculationMethodParameters.kuwait(),
      CalculationMethodId.turkey => adhan.CalculationMethodParameters.turkiye(),
    };

    params.madhab = switch (madhab) {
      MadhabPreference.shafi => adhan.Madhab.shafi,
      MadhabPreference.hanafi => adhan.Madhab.hanafi,
    };

    params.highLatitudeRule = adhan.HighLatitudeRule.middleOfTheNight;
    params.polarCircleResolution = adhan.PolarCircleResolution.aqrabBalad;

    if (method == CalculationMethodId.ummAlQura && ramadanUmmAlQuraPlus30) {
      params.ishaInterval = 120;
    }

    params.adjustments = <adhan.Prayer, int>{
      adhan.Prayer.fajr: offsets.fajr,
      adhan.Prayer.sunrise: offsets.sunrise,
      adhan.Prayer.dhuhr: offsets.dhuhr,
      adhan.Prayer.asr: offsets.asr,
      adhan.Prayer.maghrib: offsets.maghrib,
      adhan.Prayer.isha: offsets.isha,
    };

    return params;
  }

  /// Resolves an IANA timezone safely, falling back to UTC if unknown.
  tz.Location resolveLocation(String timezoneId) {
    try {
      return tz.getLocation(timezoneId);
    } on tz.LocationNotFoundException {
      return tz.UTC;
    }
  }

  /// Computes prayer times for the calendar date of [date] in [location]'s timezone.
  DailyPrayerSchedule calculateDay({
    required DateTime date,
    required PrayerLocation location,
    required CalculationMethodId method,
    required MadhabPreference madhab,
    PrayerManualOffsets offsets = PrayerManualOffsets.zero,
    bool ramadanUmmAlQuraPlus30 = false,
  }) {
    final tzLocation = resolveLocation(location.timezoneId);
    final localDate = DateTime(date.year, date.month, date.day);
    final coordinates = adhan.Coordinates(
      location.latitude,
      location.longitude,
    );
    final params = buildParameters(
      method: method,
      madhab: madhab,
      offsets: offsets,
      ramadanUmmAlQuraPlus30: ramadanUmmAlQuraPlus30,
    );

    final computed = adhan.PrayerTimes(
      date: tz.TZDateTime(
        tzLocation,
        localDate.year,
        localDate.month,
        localDate.day,
      ),
      coordinates: coordinates,
      calculationParameters: params,
    );

    tz.TZDateTime toTz(DateTime instant) =>
        tz.TZDateTime.from(instant.toUtc(), tzLocation);

    final times = <PrayerType, DateTime>{
      PrayerType.fajr: toTz(computed.fajr),
      PrayerType.sunrise: toTz(computed.sunrise),
      PrayerType.dhuhr: toTz(computed.dhuhr),
      PrayerType.asr: toTz(computed.asr),
      PrayerType.maghrib: toTz(computed.maghrib),
      PrayerType.isha: toTz(computed.isha),
    };

    return DailyPrayerSchedule(
      date: localDate,
      location: location,
      times: times,
      tomorrowFajr: toTz(computed.fajrAfter),
    );
  }

  /// Computes a full Gregorian monthly timetable (useful for Imsakiya/month view).
  List<DailyPrayerSchedule> calculateMonth({
    required int year,
    required int month,
    required PrayerLocation location,
    required CalculationMethodId method,
    required MadhabPreference madhab,
    PrayerManualOffsets offsets = PrayerManualOffsets.zero,
    bool ramadanUmmAlQuraPlus30 = false,
  }) {
    final daysInMonth = DateTime(year, month + 1, 0).day;
    return List<DailyPrayerSchedule>.generate(daysInMonth, (index) {
      return calculateDay(
        date: DateTime(year, month, index + 1),
        location: location,
        method: method,
        madhab: madhab,
        offsets: offsets,
        ramadanUmmAlQuraPlus30: ramadanUmmAlQuraPlus30,
      );
    });
  }

  /// Computes [days] consecutive schedules starting from [startDate].
  List<DailyPrayerSchedule> calculateRollingDays({
    required DateTime startDate,
    required int days,
    required PrayerLocation location,
    required CalculationMethodId method,
    required MadhabPreference madhab,
    PrayerManualOffsets offsets = PrayerManualOffsets.zero,
    bool ramadanUmmAlQuraPlus30 = false,
  }) {
    return List<DailyPrayerSchedule>.generate(days, (index) {
      return calculateDay(
        date: DateTime(startDate.year, startDate.month, startDate.day + index),
        location: location,
        method: method,
        madhab: madhab,
        offsets: offsets,
        ramadanUmmAlQuraPlus30: ramadanUmmAlQuraPlus30,
      );
    });
  }

  /// Computes additional devotional times (`Duha`, `Islamic Midnight`, and
  /// `Last Third of Night`) in [schedule.location]'s timezone accurately across
  /// midnight and DST boundaries.
  DailyExtraTimes calculateExtraTimes(DailyPrayerSchedule schedule) {
    final tzLocation = resolveLocation(schedule.location.timezoneId);
    tz.TZDateTime toTz(DateTime instant) =>
        tz.TZDateTime.from(instant.toUtc(), tzLocation);

    final sunriseUtc = schedule.timeOf(PrayerType.sunrise).toUtc();
    final dhuhrUtc = schedule.timeOf(PrayerType.dhuhr).toUtc();
    final maghribUtc = schedule.timeOf(PrayerType.maghrib).toUtc();
    var nextFajrUtc = schedule.tomorrowFajr.toUtc();
    if (!nextFajrUtc.isAfter(maghribUtc)) {
      nextFajrUtc = nextFajrUtc.add(const Duration(days: 1));
    }

    final duhaStartUtc = sunriseUtc.add(const Duration(minutes: 15));
    final rawDuhaEndUtc = dhuhrUtc.subtract(const Duration(minutes: 10));
    final duhaEndUtc = rawDuhaEndUtc.isAfter(duhaStartUtc)
        ? rawDuhaEndUtc
        : duhaStartUtc;

    final nightDuration = nextFajrUtc.difference(maghribUtc);
    final nightMs = nightDuration.inMilliseconds;
    final midnightUtc = maghribUtc.add(Duration(milliseconds: nightMs ~/ 2));
    final lastThirdUtc = maghribUtc.add(
      Duration(milliseconds: (nightMs * 2) ~/ 3),
    );

    return DailyExtraTimes(
      duhaStart: toTz(duhaStartUtc),
      duhaEnd: toTz(duhaEndUtc),
      islamicMidnight: toTz(midnightUtc),
      lastThirdOfNight: toTz(lastThirdUtc),
      nightDuration: nightDuration,
    );
  }

  /// Formats a [Duration] into zero-padded `HH:MM:SS` countdown text.
  static String formatCountdown(
    Duration duration, {
    bool useArabicDigits = false,
  }) {
    final safe = duration.isNegative ? Duration.zero : duration;
    final hours = safe.inHours.toString().padLeft(2, '0');
    final minutes = (safe.inMinutes % 60).toString().padLeft(2, '0');
    final seconds = (safe.inSeconds % 60).toString().padLeft(2, '0');
    final raw = '$hours:$minutes:$seconds';
    return useArabicDigits ? ArabicNormalizer.toArabicDigits(raw) : raw;
  }

  /// Formats a clock time in 24-hour `HH:MM` format respecting digit preference.
  static String formatTime24(DateTime time, {bool useArabicDigits = false}) {
    final hh = time.hour.toString().padLeft(2, '0');
    final mm = time.minute.toString().padLeft(2, '0');
    final raw = '$hh:$mm';
    return useArabicDigits ? ArabicNormalizer.toArabicDigits(raw) : raw;
  }
}
