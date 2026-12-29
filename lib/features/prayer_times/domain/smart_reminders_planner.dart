import 'package:flutter/foundation.dart';
import 'package:timezone/timezone.dart' as tz;

import '../../../core/utils/arabic_normalizer.dart';
import '../../hijri_calendar/domain/hijri_calendar_service.dart';
import 'prayer_calculator.dart';
import 'prayer_entities.dart';

/// Category tag for planned smart Islamic reminders.
enum SmartReminderKind {
  fridayKahf,
  morningAdhkar,
  eveningAdhkar,
  sleepAdhkar,
  whiteDays,
  mondayThursday,
  annualFasting,
  witrQiyam,
}

/// Pure, platform-agnostic representation of a single scheduled reminder.
@immutable
final class PlannedSmartReminder {
  const PlannedSmartReminder({
    required this.id,
    required this.kind,
    required this.title,
    required this.body,
    required this.scheduledAt,
    required this.routePayload,
  });

  final int id;
  final SmartReminderKind kind;
  final String title;
  final String body;
  final tz.TZDateTime scheduledAt;
  final String routePayload;
}

/// Computes all upcoming smart Islamic reminders offline, strictly honoring
/// target city timezone and local Hijri crescent-sighting offset (`-2..+2`).
abstract final class SmartRemindersPlanner {
  static const String kahfRoutePayload =
      'route:/quran/read?page=293&surah=18&ayah=1';
  static const String morningAdhkarRoutePayload =
      'route:/adhkar/category/1?title=%D8%A3%D8%B0%D9%83%D8%A7%D8%B1%20%D8%A7%D9%84%D8%B5%D8%A8%D8%A7%D8%AD';
  static const String eveningAdhkarRoutePayload =
      'route:/adhkar/category/2?title=%D8%A3%D8%B0%D9%83%D8%A7%D8%B1%20%D8%A7%D9%84%D9%85%D8%B3%D8%A7%D8%A1';
  static const String sleepAdhkarRoutePayload =
      'route:/adhkar/category/4?title=%D8%A3%D8%B0%D9%83%D8%A7%D8%B1%20%D8%A7%D9%84%D9%86%D9%88%D9%85';
  static const String hijriCalendarRoutePayload = 'route:/hijri-calendar';
  static const String prayerTimesRoutePayload = 'route:/prayer-times';

  static const int _kahfBaseId = 3000;
  static const int _morningAdhkarBaseId = 3100;
  static const int _eveningAdhkarBaseId = 3200;
  static const int _sleepAdhkarBaseId = 3250;
  static const int _monThuBaseId = 3300;
  static const int _whiteDaysBaseId = 3400;
  static const int _annualFastingBaseId = 3440;
  static const int _witrQiyamBaseId = 3480;

  /// Returns a concise Arabic Sunnah fasting badge if [date] falls on a
  /// recommended voluntary fasting day (honoring [hijriOffsetDays]), or `null`
  /// on ordinary days, Ramadan, Eid days, or Days of Tashreeq.
  static String? voluntaryFastingLabelForDate(
    DateTime date, {
    int hijriOffsetDays = 0,
    bool useArabicDigits = false,
  }) {
    final hijri = HijriCalendarService.toHijriWithOffset(
      date,
      offsetDays: hijriOffsetDays,
    );
    // Ramadan is obligatory fasting; Eid al-Fitr (1 Shawwal), Eid al-Adha
    // (10 Dhu al-Hijjah), and Tashreeq (11-13 Dhu al-Hijjah) are prohibited.
    if (hijri.month == 9) return null;
    if (hijri.month == 10 && hijri.day == 1) return null;
    if (hijri.month == 12 && hijri.day >= 10 && hijri.day <= 13) return null;

    if (hijri.month == 12 && hijri.day == 9) {
      return 'سُنّة: صيام يوم عرفة';
    }
    if (hijri.month == 1 && hijri.day == 10) {
      return 'سُنّة: صيام عاشوراء';
    }
    if (hijri.month == 1 && hijri.day == 9) {
      return 'سُنّة: صيام تاسوعاء';
    }
    if (hijri.month == 10 && hijri.day >= 2 && hijri.day <= 7) {
      return 'سُنّة: ست من شوال';
    }
    if (hijri.day == 13 || hijri.day == 14 || hijri.day == 15) {
      final d = ArabicNormalizer.formatNumber(
        hijri.day,
        useArabicDigits: useArabicDigits,
      );
      return 'سُنّة: الأيام البيض ($d)';
    }
    if (date.weekday == DateTime.monday) {
      return 'سُنّة: صيام الإثنين';
    }
    if (date.weekday == DateTime.thursday) {
      return 'سُنّة: صيام الخميس';
    }
    return null;
  }

  /// Annual season label when tomorrow [tomorrowHijri] is Tasu'a, Ashura,
  /// Arafah, or one of the Six Days of Shawwal.
  static String? annualFastingTitleForHijriDay(
    int month,
    int day, {
    bool useArabicDigits = false,
  }) {
    String fmt(int n) =>
        ArabicNormalizer.formatNumber(n, useArabicDigits: useArabicDigits);
    if (month == 1 && day == 9) return 'تذكير صيام تاسوعاء (${fmt(9)} محرم)';
    if (month == 1 && day == 10) return 'تذكير صيام عاشوراء (${fmt(10)} محرم)';
    if (month == 12 && day == 9) {
      return 'تذكير صيام يوم عرفة (${fmt(9)} ذو الحجة)';
    }
    if (month == 10 && day >= 2 && day <= 7) {
      return 'تذكير صيام ست من شوال';
    }
    return null;
  }

  static List<PlannedSmartReminder> plan({
    required List<DailyPrayerSchedule> rollingSchedules,
    required SmartRemindersSettings reminders,
    required DateTime now,
    required tz.Location tzLocation,
    int hijriOffsetDays = 0,
    bool useArabicDigits = false,
  }) {
    final planned = <PlannedSmartReminder>[];
    final nowUtc = now.toUtc();
    const calc = PrayerCalculator();

    for (var dayIndex = 0; dayIndex < rollingSchedules.length; dayIndex++) {
      final schedule = rollingSchedules[dayIndex];
      final date = schedule.date;

      // 1. Friday Surah Al-Kahf reminder at configured local time.
      if (reminders.kahfFridayEnabled && date.weekday == DateTime.friday) {
        final at = tz.TZDateTime(
          tzLocation,
          date.year,
          date.month,
          date.day,
          reminders.kahfReminderHour,
          reminders.kahfReminderMinute,
        );
        if (at.toUtc().isAfter(nowUtc)) {
          planned.add(
            PlannedSmartReminder(
              id: _kahfBaseId + dayIndex,
              kind: SmartReminderKind.fridayKahf,
              title: 'نور الجمعة — سورة الكهف',
              body: 'لا تنسَ قراءة سورة الكهف اليوم والإكثار من الصلاة على النبي ﷺ.',
              scheduledAt: at,
              routePayload: kahfRoutePayload,
            ),
          );
        }
      }

      // 2. Morning Adhkar (fixed time or after Fajr by configured delay).
      if (reminders.morningAdhkarEnabled) {
        final tz.TZDateTime at;
        if (reminders.useFixedMorningTime) {
          at = tz.TZDateTime(
            tzLocation,
            date.year,
            date.month,
            date.day,
            reminders.morningAdhkarHour,
            reminders.morningAdhkarMinute,
          );
        } else {
          final fajrTz = tz.TZDateTime.from(
            schedule.timeOf(PrayerType.fajr).toUtc(),
            tzLocation,
          );
          at = fajrTz.add(
            Duration(minutes: reminders.morningAdhkarDelayMinutes),
          );
        }
        if (at.toUtc().isAfter(nowUtc)) {
          planned.add(
            PlannedSmartReminder(
              id: _morningAdhkarBaseId + dayIndex,
              kind: SmartReminderKind.morningAdhkar,
              title: 'أذكار الصباح',
              body: 'حان وقت ورد أذكار الصباح. افتح الأذكار مباشرة.',
              scheduledAt: at,
              routePayload: morningAdhkarRoutePayload,
            ),
          );
        }
      }

      // 3. Evening Adhkar (fixed time or after Asr by configured delay).
      if (reminders.eveningAdhkarEnabled) {
        final tz.TZDateTime at;
        if (reminders.useFixedEveningTime) {
          at = tz.TZDateTime(
            tzLocation,
            date.year,
            date.month,
            date.day,
            reminders.eveningAdhkarHour,
            reminders.eveningAdhkarMinute,
          );
        } else {
          final asrTz = tz.TZDateTime.from(
            schedule.timeOf(PrayerType.asr).toUtc(),
            tzLocation,
          );
          at = asrTz.add(
            Duration(minutes: reminders.eveningAdhkarDelayMinutes),
          );
        }
        if (at.toUtc().isAfter(nowUtc)) {
          planned.add(
            PlannedSmartReminder(
              id: _eveningAdhkarBaseId + dayIndex,
              kind: SmartReminderKind.eveningAdhkar,
              title: 'أذكار المساء',
              body: 'حان وقت ورد أذكار المساء. حفظك الله بحفظه.',
              scheduledAt: at,
              routePayload: eveningAdhkarRoutePayload,
            ),
          );
        }
      }

      // 3b. Sleep Adhkar daily reminder at configured local time.
      if (reminders.sleepAdhkarEnabled) {
        final at = tz.TZDateTime(
          tzLocation,
          date.year,
          date.month,
          date.day,
          reminders.sleepAdhkarHour,
          reminders.sleepAdhkarMinute,
        );
        if (at.toUtc().isAfter(nowUtc)) {
          planned.add(
            PlannedSmartReminder(
              id: _sleepAdhkarBaseId + dayIndex,
              kind: SmartReminderKind.sleepAdhkar,
              title: 'أذكار النوم وسورة الملك',
              body: 'اختم يومك بأذكار النوم وقراءة سورة الملك.',
              scheduledAt: at,
              routePayload: sleepAdhkarRoutePayload,
            ),
          );
        }
      }

      // 4. Monday & Thursday fasting reminders (Sunday & Wednesday evening).
      if (reminders.mondayThursdayEnabled &&
          (date.weekday == DateTime.sunday ||
              date.weekday == DateTime.wednesday)) {
        final tomorrow = DateTime(date.year, date.month, date.day + 1);
        final tomorrowHijri = HijriCalendarService.toHijriWithOffset(
          tomorrow,
          offsetDays: hijriOffsetDays,
        );
        final prohibited =
            tomorrowHijri.month == 9 ||
            (tomorrowHijri.month == 10 && tomorrowHijri.day == 1) ||
            (tomorrowHijri.month == 12 &&
                tomorrowHijri.day >= 10 &&
                tomorrowHijri.day <= 13);
        if (!prohibited) {
          final isSunday = date.weekday == DateTime.sunday;
          final at = tz.TZDateTime(
            tzLocation,
            date.year,
            date.month,
            date.day,
            reminders.fastingReminderHour,
            reminders.fastingReminderMinute,
          );
          if (at.toUtc().isAfter(nowUtc)) {
            planned.add(
              PlannedSmartReminder(
                id: _monThuBaseId + dayIndex,
                kind: SmartReminderKind.mondayThursday,
                title: isSunday ? 'تذكير صيام الإثنين' : 'تذكير صيام الخميس',
                body: isSunday
                    ? 'غداً الإثنين — يُستحب صيامه وتبييت النية الليلة.'
                    : 'غداً الخميس — يُستحب صيامه وتُرفع فيه الأعمال.',
                scheduledAt: at,
                routePayload: hijriCalendarRoutePayload,
              ),
            );
          }
        }
      }

      // 5. Gentle Witr / Qiyam reminder (at Last Third of Night or N min before Fajr).
      if (reminders.witrQiyamEnabled) {
        final extra = calc.calculateExtraTimes(schedule);
        final targetInstant = reminders.witrQiyamMinutesBeforeFajr == 0
            ? extra.lastThirdOfNight.toUtc()
            : schedule.tomorrowFajr.toUtc().subtract(
                Duration(minutes: reminders.witrQiyamMinutesBeforeFajr),
              );
        final at = tz.TZDateTime.from(targetInstant, tzLocation);
        if (at.toUtc().isAfter(nowUtc)) {
          planned.add(
            PlannedSmartReminder(
              id: _witrQiyamBaseId + dayIndex,
              kind: SmartReminderKind.witrQiyam,
              title: 'وقت القيام والوتر',
              body: reminders.witrQiyamMinutesBeforeFajr == 0
                  ? 'دخل ثلث الليل الأخير — وقت مبارك للقيام والوتر والدعاء.'
                  : 'تبقّى ${ArabicNormalizer.formatNumber(reminders.witrQiyamMinutesBeforeFajr, useArabicDigits: useArabicDigits)} دقيقة على الفجر — اغتنم ركعات الوتر.',
              scheduledAt: at,
              routePayload: prayerTimesRoutePayload,
            ),
          );
        }
      }
    }

    // 6. White Days (الأيام البيض): evenings of Hijri 12, 13, 14 (for 13, 14, 15).
    if (reminders.whiteDaysEnabled && rollingSchedules.isNotEmpty) {
      final start = rollingSchedules.first.date;
      var whiteCount = 0;
      for (var offset = 0; offset < 35 && whiteCount < 3; offset++) {
        final candidate = DateTime(start.year, start.month, start.day + offset);
        final tomorrow = DateTime(
          candidate.year,
          candidate.month,
          candidate.day + 1,
        );
        final tomorrowHijri = HijriCalendarService.toHijriWithOffset(
          tomorrow,
          offsetDays: hijriOffsetDays,
        );
        if (tomorrowHijri.month == 9 ||
            (tomorrowHijri.month == 12 && tomorrowHijri.day == 13)) {
          continue;
        }
        if (tomorrowHijri.day != 13 &&
            tomorrowHijri.day != 14 &&
            tomorrowHijri.day != 15) {
          continue;
        }
        final at = tz.TZDateTime(
          tzLocation,
          candidate.year,
          candidate.month,
          candidate.day,
          reminders.fastingReminderHour,
          reminders.fastingReminderMinute,
        );
        if (!at.toUtc().isAfter(nowUtc)) {
          continue;
        }
        final tomorrowHijriDay = ArabicNormalizer.formatNumber(
          tomorrowHijri.day,
          useArabicDigits: useArabicDigits,
        );
        planned.add(
          PlannedSmartReminder(
            id: _whiteDaysBaseId + whiteCount,
            kind: SmartReminderKind.whiteDays,
            title: 'تذكير صيام الأيام البيض',
            body:
                'غداً $tomorrowHijriDay ${tomorrowHijri.monthNameAr} — أحد الأيام البيض المستحب صيامها.',
            scheduledAt: at,
            routePayload: hijriCalendarRoutePayload,
          ),
        );
        whiteCount++;
      }
    }

    // 7. Annual Sunnah fasting seasons: Tasu'a/Ashura, Arafah, Six of Shawwal.
    if (reminders.annualSunnahFastingEnabled && rollingSchedules.isNotEmpty) {
      final start = rollingSchedules.first.date;
      var annualCount = 0;
      for (var offset = 0; offset < 60 && annualCount < 6; offset++) {
        final candidate = DateTime(start.year, start.month, start.day + offset);
        final tomorrow = DateTime(
          candidate.year,
          candidate.month,
          candidate.day + 1,
        );
        final tomorrowHijri = HijriCalendarService.toHijriWithOffset(
          tomorrow,
          offsetDays: hijriOffsetDays,
        );
        final title = annualFastingTitleForHijriDay(
          tomorrowHijri.month,
          tomorrowHijri.day,
          useArabicDigits: useArabicDigits,
        );
        if (title == null) {
          continue;
        }
        final at = tz.TZDateTime(
          tzLocation,
          candidate.year,
          candidate.month,
          candidate.day,
          reminders.fastingReminderHour,
          reminders.fastingReminderMinute,
        );
        if (!at.toUtc().isAfter(nowUtc)) {
          continue;
        }
        planned.add(
          PlannedSmartReminder(
            id: _annualFastingBaseId + annualCount,
            kind: SmartReminderKind.annualFasting,
            title: title,
            body: 'غداً يوم مبارك يُستحب صيامه — بيّت النية الليلة.',
            scheduledAt: at,
            routePayload: hijriCalendarRoutePayload,
          ),
        );
        annualCount++;
      }
    }

    return planned;
  }
}
