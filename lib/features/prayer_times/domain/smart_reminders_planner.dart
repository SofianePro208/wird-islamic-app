import 'package:flutter/foundation.dart';
import 'package:timezone/timezone.dart' as tz;

import '../../../core/utils/arabic_normalizer.dart';
import '../../hijri_calendar/domain/hijri_calendar_service.dart';
import 'prayer_entities.dart';

/// Category tag for planned smart Islamic reminders.
enum SmartReminderKind {
  fridayKahf,
  morningAdhkar,
  eveningAdhkar,
  whiteDays,
  mondayThursday,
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
  static const String hijriCalendarRoutePayload = 'route:/hijri-calendar';

  static const int _kahfBaseId = 3000;
  static const int _morningAdhkarBaseId = 3100;
  static const int _eveningAdhkarBaseId = 3200;
  static const int _monThuBaseId = 3300;
  static const int _whiteDaysBaseId = 3400;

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

    for (var dayIndex = 0; dayIndex < rollingSchedules.length; dayIndex++) {
      final schedule = rollingSchedules[dayIndex];
      final date = schedule.date;

      // 1. Friday Surah Al-Kahf reminder at 09:00 local location time.
      if (reminders.kahfFridayEnabled && date.weekday == DateTime.friday) {
        final at = tz.TZDateTime(
          tzLocation,
          date.year,
          date.month,
          date.day,
          9,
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

      // 2. Morning Adhkar after Fajr by configured delay.
      if (reminders.morningAdhkarEnabled) {
        final fajrTz = tz.TZDateTime.from(
          schedule.timeOf(PrayerType.fajr).toUtc(),
          tzLocation,
        );
        final at = fajrTz.add(
          Duration(minutes: reminders.morningAdhkarDelayMinutes),
        );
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

      // 3. Evening Adhkar after Asr by configured delay.
      if (reminders.eveningAdhkarEnabled) {
        final asrTz = tz.TZDateTime.from(
          schedule.timeOf(PrayerType.asr).toUtc(),
          tzLocation,
        );
        final at = asrTz.add(
          Duration(minutes: reminders.eveningAdhkarDelayMinutes),
        );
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

      // 4. Monday & Thursday fasting reminders (Sunday & Wednesday at 20:00).
      if (reminders.mondayThursdayEnabled &&
          (date.weekday == DateTime.sunday ||
              date.weekday == DateTime.wednesday)) {
        final isSunday = date.weekday == DateTime.sunday;
        final at = tz.TZDateTime(
          tzLocation,
          date.year,
          date.month,
          date.day,
          20,
        );
        if (at.toUtc().isAfter(nowUtc)) {
          planned.add(
            PlannedSmartReminder(
              id: _monThuBaseId + dayIndex,
              kind: SmartReminderKind.mondayThursday,
              title: isSunday ? 'تذكير صيام الإثنين' : 'تذكير صيام الخميس',
              body: isSunday
                  ? 'غداً الإثنين — يُستحب صيامه اقتداءً بسنة النبي ﷺ.'
                  : 'غداً الخميس — يُستحب صيامه وتُرفع فيه الأعمال.',
              scheduledAt: at,
              routePayload: hijriCalendarRoutePayload,
            ),
          );
        }
      }
    }

    // 5. White Days (الأيام البيض): evenings of Hijri 12, 13, 14 (for 13, 14, 15).
    if (reminders.whiteDaysEnabled && rollingSchedules.isNotEmpty) {
      final start = rollingSchedules.first.date;
      var whiteCount = 0;
      for (var offset = 0; offset < 35 && whiteCount < 3; offset++) {
        final candidate = DateTime(start.year, start.month, start.day + offset);
        final hijri = HijriCalendarService.toHijriWithOffset(
          candidate,
          offsetDays: hijriOffsetDays,
        );
        if (hijri.day != 12 && hijri.day != 13 && hijri.day != 14) {
          continue;
        }
        final at = tz.TZDateTime(
          tzLocation,
          candidate.year,
          candidate.month,
          candidate.day,
          20,
        );
        if (!at.toUtc().isAfter(nowUtc)) {
          continue;
        }
        final tomorrowHijriDay = ArabicNormalizer.formatNumber(
          hijri.day + 1,
          useArabicDigits: useArabicDigits,
        );
        planned.add(
          PlannedSmartReminder(
            id: _whiteDaysBaseId + whiteCount,
            kind: SmartReminderKind.whiteDays,
            title: 'تذكير صيام الأيام البيض',
            body:
                'غداً $tomorrowHijriDay ${hijri.monthNameAr} — أحد الأيام البيض المستحب صيامها.',
            scheduledAt: at,
            routePayload: hijriCalendarRoutePayload,
          ),
        );
        whiteCount++;
      }
    }

    return planned;
  }
}
