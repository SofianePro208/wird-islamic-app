import 'package:hijri_core/hijri_core.dart';

import '../../../core/utils/arabic_normalizer.dart';
import 'hijri_entities.dart';

/// Pure offline Hijri/Gregorian conversion and Islamic events calculator using
/// `hijri_core` (Umm al-Qura engine) plus explicit local crescent-sighting
/// offset (`-2..+2` days).
abstract final class HijriCalendarService {
  static const List<String> monthNamesAr = [
    'محرم',
    'صفر',
    'ربيع الأول',
    'ربيع الآخر',
    'جمادى الأولى',
    'جمادى الآخرة',
    'رجب',
    'شعبان',
    'رمضان',
    'شوال',
    'ذو القعدة',
    'ذو الحجة',
  ];

  /// Full weekday labels starting Saturday (common across Algeria & Arab world).
  static const List<String> weekdayLabelsAr = [
    'السبت',
    'الأحد',
    'الاثنين',
    'الثلاثاء',
    'الأربعاء',
    'الخميس',
    'الجمعة',
  ];

  static const List<IslamicEventDefinition> events = [
    IslamicEventDefinition(
      key: 'hijri_new_year',
      titleAr: 'رأس السنة الهجرية',
      subtitleAr: '1 محرم — بداية العام الهجري الجديد',
      month: 1,
      day: 1,
    ),
    IslamicEventDefinition(
      key: 'ashura',
      titleAr: 'يوم عاشوراء',
      subtitleAr: '10 محرم — يُستحب صيامه مع يوم قبله',
      month: 1,
      day: 10,
    ),
    IslamicEventDefinition(
      key: 'mawlid',
      titleAr: 'المولد النبوي الشريف',
      subtitleAr: '12 ربيع الأول — ذكرى مولد النبي ﷺ',
      month: 3,
      day: 12,
    ),
    IslamicEventDefinition(
      key: 'ramadan_start',
      titleAr: 'بداية شهر رمضان المبارك',
      subtitleAr: '1 رمضان — يثبت برؤية الهلال المحلية',
      month: 9,
      day: 1,
    ),
    IslamicEventDefinition(
      key: 'laylat_al_qadr',
      titleAr: 'ليلة القدر (تُتحرّى)',
      subtitleAr: 'ليلة 27 رمضان — تُتحرّى في الوتر من العشر الأواخر',
      month: 9,
      day: 27,
    ),
    IslamicEventDefinition(
      key: 'eid_al_fitr',
      titleAr: 'عيد الفطر المبارك',
      subtitleAr: '1 شوال — يثبت برؤية الهلال المحلية',
      month: 10,
      day: 1,
    ),
    IslamicEventDefinition(
      key: 'dhul_hijjah_start',
      titleAr: 'أوائل عشر ذي الحجة',
      subtitleAr: '1 ذو الحجة — أفضل أيام الدنيا للعمل الصالح',
      month: 12,
      day: 1,
    ),
    IslamicEventDefinition(
      key: 'arafah',
      titleAr: 'يوم عرفة',
      subtitleAr: '9 ذو الحجة — صيامه يكفّر سنتين لغير الحاج',
      month: 12,
      day: 9,
    ),
    IslamicEventDefinition(
      key: 'eid_al_adha',
      titleAr: 'عيد الأضحى المبارك',
      subtitleAr: '10 ذو الحجة — أعظم أيام السنة عند الله',
      month: 12,
      day: 10,
    ),
  ];

  static String monthName(int month) {
    final idx = (month - 1).clamp(0, 11);
    return monthNamesAr[idx];
  }

  /// Normalizes any local/UTC [DateTime] to UTC midnight calendar day.
  static DateTime _utcDay(DateTime date) =>
      DateTime.utc(date.year, date.month, date.day);

  /// Converts a Gregorian date to Hijri after applying [offsetDays] (`-2..+2`).
  ///
  /// Positive offset means local sighting is ahead (e.g. `+1` displays tomorrow's
  /// tabular Hijri date today).
  static HijriDateInfo toHijriWithOffset(
    DateTime gregorian, {
    int offsetDays = 0,
  }) {
    final safeOffset = offsetDays.clamp(-2, 2);
    final baseUtc = _utcDay(gregorian);
    final shifted = baseUtc.add(Duration(days: safeOffset));
    final hijri = toHijri(shifted);
    if (hijri == null) {
      throw RangeError(
        'Gregorian date $gregorian is outside supported Hijri range',
      );
    }
    return HijriDateInfo(
      year: hijri.hy,
      month: hijri.hm,
      day: hijri.hd,
      monthNameAr: monthName(hijri.hm),
      gregorianDate: baseUtc,
      offsetDays: safeOffset,
    );
  }

  /// Inverse of [toHijriWithOffset]: returns the local Gregorian UTC-midnight
  /// date on which the given Hijri `(year, month, day)` falls with [offsetDays].
  static DateTime? toGregorianWithOffset({
    required int year,
    required int month,
    required int day,
    int offsetDays = 0,
  }) {
    final safeOffset = offsetDays.clamp(-2, 2);
    final raw = toGregorian(year, month, day);
    if (raw == null) {
      return null;
    }
    return _utcDay(raw).subtract(Duration(days: safeOffset));
  }

  static String formatHijriDate(
    HijriDateInfo info, {
    bool useArabicDigits = false,
  }) {
    final d = ArabicNormalizer.formatNumber(
      info.day,
      useArabicDigits: useArabicDigits,
    );
    final y = ArabicNormalizer.formatNumber(
      info.year,
      useArabicDigits: useArabicDigits,
    );
    return '$d ${info.monthNameAr} $y هـ';
  }

  /// Builds an interactive month grid with leading Saturday-aligned blanks.
  static HijriMonthGrid buildMonthGrid({
    required int year,
    required int month,
    required int offsetDays,
    required DateTime today,
  }) {
    final daysInMonth = daysInHijriMonth(year, month);
    final todayUtc = _utcDay(today);
    final cells = <HijriMonthCell>[];

    for (var day = 1; day <= daysInMonth; day++) {
      final greg = toGregorianWithOffset(
        year: year,
        month: month,
        day: day,
        offsetDays: offsetDays,
      )!;
      IslamicEventDefinition? matchingEvent;
      for (final ev in events) {
        if (ev.month == month && ev.day == day) {
          matchingEvent = ev;
          break;
        }
      }
      cells.add(
        HijriMonthCell(
          hijriDay: day,
          hijriMonth: month,
          hijriYear: year,
          gregorianDate: greg,
          isToday: greg == todayUtc,
          event: matchingEvent,
        ),
      );
    }

    // Map Dart weekday (Mon=1..Sat=6, Sun=7) to Saturday=0..Friday=6.
    final firstWeekday = cells.first.gregorianDate.weekday;
    final leadingEmptySlots = (firstWeekday + 1) % 7;

    return HijriMonthGrid(
      year: year,
      month: month,
      monthNameAr: monthName(month),
      daysInMonth: daysInMonth,
      leadingEmptySlots: leadingEmptySlots,
      cells: cells,
    );
  }

  /// Computes upcoming Islamic occasions sorted by exact [daysRemaining]
  /// after applying the user's [offsetDays] (`-2..+2`).
  static List<UpcomingIslamicEvent> upcomingEvents({
    required DateTime today,
    int offsetDays = 0,
  }) {
    final todayUtc = _utcDay(today);
    final todayHijri = toHijriWithOffset(todayUtc, offsetDays: offsetDays);
    final resolved = <UpcomingIslamicEvent>[];

    for (final ev in events) {
      var targetYear = todayHijri.year;
      var greg = toGregorianWithOffset(
        year: targetYear,
        month: ev.month,
        day: ev.day,
        offsetDays: offsetDays,
      );
      if (greg == null || greg.isBefore(todayUtc)) {
        targetYear++;
        greg = toGregorianWithOffset(
          year: targetYear,
          month: ev.month,
          day: ev.day,
          offsetDays: offsetDays,
        );
      }
      if (greg == null) {
        continue;
      }
      resolved.add(
        UpcomingIslamicEvent(
          definition: ev,
          hijriYear: targetYear,
          gregorianDate: greg,
          daysRemaining: greg.difference(todayUtc).inDays,
        ),
      );
    }

    resolved.sort((a, b) => a.daysRemaining.compareTo(b.daysRemaining));
    return resolved;
  }

  /// Adds [deltaMonths] to a `(year, month)` Hijri pair safely.
  static ({int year, int month}) shiftMonth(int year, int month, int delta) {
    final total = (year * 12 + (month - 1)) + delta;
    return (year: total ~/ 12, month: (total % 12) + 1);
  }
}
