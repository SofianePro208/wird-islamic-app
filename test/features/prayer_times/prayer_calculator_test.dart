import 'package:flutter_test/flutter_test.dart';
import 'package:timezone/data/latest_all.dart' as tz_data;
import 'package:wird/core/storage/user_preferences.dart';
import 'package:wird/features/prayer_times/domain/prayer_calculator.dart';
import 'package:wird/features/prayer_times/domain/prayer_entities.dart';

void main() {
  setUpAll(tz_data.initializeTimeZones);

  const calculator = PrayerCalculator();

  test('computes ordered daily prayers for Algiers using Algerian method', () {
    final schedule = calculator.calculateDay(
      date: DateTime(2026, 12, 23),
      location: PrayerLocation.defaultAlgiers,
      method: CalculationMethodId.algeria,
      madhab: MadhabPreference.shafi,
    );

    final fajr = schedule.timeOf(PrayerType.fajr);
    final sunrise = schedule.timeOf(PrayerType.sunrise);
    final dhuhr = schedule.timeOf(PrayerType.dhuhr);
    final asr = schedule.timeOf(PrayerType.asr);
    final maghrib = schedule.timeOf(PrayerType.maghrib);
    final isha = schedule.timeOf(PrayerType.isha);

    expect(fajr.isBefore(sunrise), isTrue);
    expect(sunrise.isBefore(dhuhr), isTrue);
    expect(dhuhr.isBefore(asr), isTrue);
    expect(asr.isBefore(maghrib), isTrue);
    expect(maghrib.isBefore(isha), isTrue);
    expect(isha.isBefore(schedule.tomorrowFajr), isTrue);

    // Sanity bounds for winter Algiers (UTC+1).
    expect(fajr.hour, inInclusiveRange(5, 7));
    expect(maghrib.hour, inInclusiveRange(17, 18));
  });

  test('Umm al-Qura Ramadan +30 adds 30 minutes to Isha interval', () {
    const makkah = PrayerLocation(
      latitude: 21.4225,
      longitude: 39.8262,
      cityNameAr: 'مكة المكرمة',
      countryAr: 'السعودية',
      timezoneId: 'Asia/Riyadh',
      source: LocationSourceType.manual,
    );

    final regular = calculator.calculateDay(
      date: DateTime(2026, 3, 10),
      location: makkah,
      method: CalculationMethodId.ummAlQura,
      madhab: MadhabPreference.shafi,
    );
    final ramadan = calculator.calculateDay(
      date: DateTime(2026, 3, 10),
      location: makkah,
      method: CalculationMethodId.ummAlQura,
      madhab: MadhabPreference.shafi,
      ramadanUmmAlQuraPlus30: true,
    );

    expect(
      regular
          .timeOf(PrayerType.isha)
          .difference(regular.timeOf(PrayerType.maghrib))
          .inMinutes,
      90,
    );
    expect(
      ramadan
          .timeOf(PrayerType.isha)
          .difference(ramadan.timeOf(PrayerType.maghrib))
          .inMinutes,
      120,
    );
  });

  test('Hanafi Asr is later than Shafi Asr', () {
    const cairo = PrayerLocation(
      latitude: 30.0444,
      longitude: 31.2357,
      cityNameAr: 'القاهرة',
      countryAr: 'مصر',
      timezoneId: 'Africa/Cairo',
      source: LocationSourceType.manual,
    );

    final shafi = calculator.calculateDay(
      date: DateTime(2026, 6, 15),
      location: cairo,
      method: CalculationMethodId.egyptian,
      madhab: MadhabPreference.shafi,
    );
    final hanafi = calculator.calculateDay(
      date: DateTime(2026, 6, 15),
      location: cairo,
      method: CalculationMethodId.egyptian,
      madhab: MadhabPreference.hanafi,
    );

    expect(
      hanafi.timeOf(PrayerType.asr).isAfter(shafi.timeOf(PrayerType.asr)),
      isTrue,
    );
  });

  test('applies manual minute offsets accurately per prayer', () {
    final base = calculator.calculateDay(
      date: DateTime(2026, 12, 23),
      location: PrayerLocation.defaultAlgiers,
      method: CalculationMethodId.algeria,
      madhab: MadhabPreference.shafi,
    );
    const offsets = PrayerManualOffsets(fajr: -5, maghrib: 3, isha: 10);
    final adjusted = calculator.calculateDay(
      date: DateTime(2026, 12, 23),
      location: PrayerLocation.defaultAlgiers,
      method: CalculationMethodId.algeria,
      madhab: MadhabPreference.shafi,
      offsets: offsets,
    );

    expect(
      adjusted
          .timeOf(PrayerType.fajr)
          .difference(base.timeOf(PrayerType.fajr))
          .inMinutes,
      -5,
    );
    expect(
      adjusted
          .timeOf(PrayerType.maghrib)
          .difference(base.timeOf(PrayerType.maghrib))
          .inMinutes,
      3,
    );
    expect(
      adjusted
          .timeOf(PrayerType.isha)
          .difference(base.timeOf(PrayerType.isha))
          .inMinutes,
      10,
    );
  });

  test('resolves high-latitude polar summer without crashing', () {
    const tromso = PrayerLocation(
      latitude: 69.6492,
      longitude: 18.9553,
      cityNameAr: 'ترومسو',
      countryAr: 'النرويج',
      timezoneId: 'Europe/Oslo',
      source: LocationSourceType.manual,
    );

    final schedule = calculator.calculateDay(
      date: DateTime(2026, 6, 21),
      location: tromso,
      method: CalculationMethodId.muslimWorldLeague,
      madhab: MadhabPreference.shafi,
    );

    for (final prayer in PrayerType.values) {
      expect(schedule.timeOf(prayer).millisecondsSinceEpoch, isPositive);
    }
  });

  test(
    'nextPrayer rolls over to tomorrow Fajr after Isha and formats countdown',
    () {
      final schedule = calculator.calculateDay(
        date: DateTime(2026, 12, 23),
        location: PrayerLocation.defaultAlgiers,
        method: CalculationMethodId.algeria,
        madhab: MadhabPreference.shafi,
      );

      final afterIsha = schedule
          .timeOf(PrayerType.isha)
          .add(const Duration(minutes: 10));
      final next = schedule.nextPrayer(afterIsha);

      expect(next.type, PrayerType.fajr);
      expect(next.isTomorrow, isTrue);
      expect(next.time, schedule.tomorrowFajr);
      expect(next.remaining.inHours, greaterThanOrEqualTo(8));

      expect(
        PrayerCalculator.formatCountdown(
          const Duration(hours: 2, minutes: 5, seconds: 9),
        ),
        '02:05:09',
      );
      expect(
        PrayerCalculator.formatCountdown(
          const Duration(hours: 2, minutes: 5, seconds: 9),
          useArabicDigits: true,
        ),
        '٠٢:٠٥:٠٩',
      );
    },
  );

  test('calculateMonth returns exact number of days for December 2026', () {
    final month = calculator.calculateMonth(
      year: 2026,
      month: 12,
      location: PrayerLocation.defaultAlgiers,
      method: CalculationMethodId.algeria,
      madhab: MadhabPreference.shafi,
    );
    expect(month, hasLength(31));
  });
}
