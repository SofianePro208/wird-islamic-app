import 'package:material_ui/material_ui.dart';

import '../../../app/router/app_router.dart';
import '../../prayer_times/domain/prayer_entities.dart';
import '../../prayer_times/domain/smart_reminders_planner.dart';

/// Contextual recommendation resolved deterministically from current time & day.
@immutable
final class TimeAwareSmartCardData {
  const TimeAwareSmartCardData({
    required this.tagAr,
    required this.titleAr,
    required this.subtitleAr,
    required this.actionLabelAr,
    required this.route,
    required this.icon,
    this.isTabRoute = false,
    this.fastingBadgeAr,
  });

  final String tagAr;
  final String titleAr;
  final String subtitleAr;
  final String actionLabelAr;
  final String route;
  final IconData icon;
  final bool isTabRoute;
  final String? fastingBadgeAr;
}

/// Resolves the Time-Aware Smart Card for the Modular Home Dashboard:
/// - Friday until Maghrib: Surah Al-Kahf & Salawat
/// - After Fajr until Dhuhr (incl. Duha): Morning Adhkar
/// - After Asr until Maghrib: Evening Adhkar
/// - After Isha & overnight: Surah Al-Mulk & Sleep Adhkar
/// - Midday fallback (Dhuhr to Asr): Daily Quran Khatmah Wird
abstract final class TimeAwareSmartCard {
  static TimeAwareSmartCardData resolve({
    required DailyPrayerSchedule schedule,
    required DateTime now,
    int hijriOffsetDays = 0,
    bool useArabicDigits = false,
  }) {
    final fajr = schedule.timeOf(PrayerType.fajr);
    final dhuhr = schedule.timeOf(PrayerType.dhuhr);
    final asr = schedule.timeOf(PrayerType.asr);
    final maghrib = schedule.timeOf(PrayerType.maghrib);
    final isha = schedule.timeOf(PrayerType.isha);
    final fastingBadge = SmartRemindersPlanner.voluntaryFastingLabelForDate(
      now,
      hijriOffsetDays: hijriOffsetDays,
      useArabicDigits: useArabicDigits,
    );

    // Friday until Maghrib takes top contextual priority.
    if (now.weekday == DateTime.friday && now.isBefore(maghrib)) {
      return TimeAwareSmartCardData(
        tagAr: 'سُنّة الجمعة',
        titleAr: 'سورة الكهف والصلاة على النبي ﷺ',
        subtitleAr: 'اغتنم نور الجمعة بقراءة سورة الكهف والإكثار من الصلاة والسلام على النبي ﷺ.',
        actionLabelAr: 'قراءة الكهف',
        route: '${AppRoutes.quranRead}?surah=18&ayah=1',
        icon: Icons.auto_awesome_rounded,
        fastingBadgeAr: fastingBadge,
      );
    }

    // After Isha or overnight (before Fajr).
    if (!now.isBefore(isha) || now.isBefore(fajr)) {
      return TimeAwareSmartCardData(
        tagAr: 'ورد الليل',
        titleAr: 'سورة الملك وأذكار النوم',
        subtitleAr: 'اختم يومك بسورة الملك المنجية وأذكار النوم لسكينة القلب وحفظ الله.',
        actionLabelAr: 'قراءة الملك',
        route: '${AppRoutes.quranRead}?surah=67&ayah=1',
        icon: Icons.nights_stay_rounded,
        fastingBadgeAr: fastingBadge,
      );
    }

    // After Asr until Maghrib.
    if (!now.isBefore(asr) && now.isBefore(maghrib)) {
      return TimeAwareSmartCardData(
        tagAr: 'حصن المساء',
        titleAr: 'أذكار المساء',
        subtitleAr:
            'حان وقت أذكار المساء قبل الغروب لتحفظ نفسك وتختم نهارك بذكر الله.',
        actionLabelAr: 'فتح الأذكار',
        route: '/adhkar/category/2?title=%D8%A3%D8%B0%D9%83%D8%A7%D8%B1%20%D8%A7%D9%84%D9%85%D8%B3%D8%A7%D8%A1',
        icon: Icons.wb_twilight_rounded,
        fastingBadgeAr: fastingBadge,
      );
    }

    // After Fajr until Dhuhr (covers Morning Adhkar & Duha window).
    if (!now.isBefore(fajr) && now.isBefore(dhuhr)) {
      return TimeAwareSmartCardData(
        tagAr: 'بداية مباركة',
        titleAr: 'أذكار الصباح وصلاة الضحى',
        subtitleAr: 'ابدأ يومك بأذكار الصباح ولا تنسَ ركعتي الضحى بعد الشروق ببركة واطمئنان.',
        actionLabelAr: 'أذكار الصباح',
        route: '/adhkar/category/1?title=%D8%A3%D8%B0%D9%83%D8%A7%D8%B1%20%D8%A7%D9%84%D8%B5%D8%A8%D8%A7%D8%AD',
        icon: Icons.wb_sunny_rounded,
        fastingBadgeAr: fastingBadge,
      );
    }

    // Midday (Dhuhr to Asr).
    return TimeAwareSmartCardData(
      tagAr: 'ورد اليوم',
      titleAr: 'تابع وردك من القرآن الكريم',
      subtitleAr:
          'خصص دقائق مباركة الآن لإتمام ورد الختمة ومراجعة حفظك اليومي.',
      actionLabelAr: 'فتح الختمة',
      route: AppRoutes.quranKhatmah,
      icon: Icons.menu_book_rounded,
      fastingBadgeAr: fastingBadge,
    );
  }
}
