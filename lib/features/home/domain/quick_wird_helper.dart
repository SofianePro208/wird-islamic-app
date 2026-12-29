import 'package:flutter/foundation.dart';

import '../../../core/utils/wird_number_formatter.dart';

/// Quick Wird shortcut entry on the Home dashboard.
@immutable
final class QuickWirdItem {
  const QuickWirdItem({
    required this.id,
    required this.titleAr,
    required this.subtitleAr,
    required this.route,
    required this.isHighlighted,
    this.highlightBadgeAr,
  });

  final String id;
  final String titleAr;
  final String subtitleAr;
  final String route;
  final bool isHighlighted;
  final String? highlightBadgeAr;
}

/// Pure helper determining the Quick Wird strip items and highlighting
/// Surah Al-Kahf on Fridays and Surah Al-Mulk during the evening/night.
abstract final class QuickWirdHelper {
  static bool isFriday(DateTime now) => now.weekday == DateTime.friday;

  static bool isEvening(DateTime now) => now.hour >= 18 || now.hour < 4;

  static List<QuickWirdItem> itemsFor(
    DateTime now, {
    bool useArabicDigits = false,
  }) {
    final friday = isFriday(now);
    final evening = isEvening(now);
    String fmt(String s) => WirdNumberFormatter.normalizeDigits(
      s,
      useArabicDigits: useArabicDigits,
    );

    return <QuickWirdItem>[
      QuickWirdItem(
        id: 'ayat_kursi',
        titleAr: 'آية الكرسي',
        subtitleAr: fmt('البقرة • 255'),
        route: '/quran/read?page=42&surah=2&ayah=255',
        isHighlighted: false,
      ),
      QuickWirdItem(
        id: 'surah_mulk',
        titleAr: 'سورة الملك',
        subtitleAr: fmt('تبارك • ص 562'),
        route: '/quran/read?page=562&surah=67&ayah=1',
        isHighlighted: evening,
        highlightBadgeAr: evening ? 'ورد المساء' : null,
      ),
      QuickWirdItem(
        id: 'surah_kahf',
        titleAr: 'سورة الكهف',
        subtitleAr: fmt('سورة 18 • ص 293'),
        route: '/quran/read?page=293&surah=18&ayah=1',
        isHighlighted: friday,
        highlightBadgeAr: friday ? 'سنّة الجمعة' : null,
      ),
    ];
  }
}
