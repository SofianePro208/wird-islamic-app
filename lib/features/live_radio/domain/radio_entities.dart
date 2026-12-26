import 'package:flutter/foundation.dart';

import '../../../core/utils/arabic_normalizer.dart';

/// Category tag for Live Quran & Islamic Radio stations.
enum RadioCategory {
  all('الكل'),
  capitals('الإذاعات الرئيسية'),
  knowledge('التفسير والسيرة والرقية'),
  reciters('إذاعات القراء');

  const RadioCategory(this.labelAr);
  final String labelAr;
}

/// Verified live HTTPS MP3 radio stream entry (checked HTTP 200 `audio/mpeg`).
@immutable
final class QuranRadioStation {
  const QuranRadioStation({
    required this.id,
    required this.nameAr,
    required this.subtitleAr,
    required this.category,
    required this.streamUrl,
  });

  final String id;
  final String nameAr;
  final String subtitleAr;
  final RadioCategory category;
  final String streamUrl;

  /// 15 live HTTP-200 verified streams (MP3Quran.net v3, TDA Algeria, Radiojar Makkah/Cairo).
  static const List<QuranRadioStation> catalog = <QuranRadioStation>[
    QuranRadioStation(
      id: 'makkah_live',
      nameAr: 'إذاعة القرآن الكريم من مكة المكرمة',
      subtitleAr: 'البث المباشر — المملكة العربية السعودية',
      category: RadioCategory.capitals,
      streamUrl: 'https://stream.radiojar.com/0tpy1h0kxtzuv',
    ),
    QuranRadioStation(
      id: 'cairo_live',
      nameAr: 'إذاعة القرآن الكريم من القاهرة',
      subtitleAr: 'البث المباشر — جمهورية مصر العربية',
      category: RadioCategory.capitals,
      streamUrl: 'https://stream.radiojar.com/8s5u5tpdtwzuv',
    ),
    QuranRadioStation(
      id: 'algiers_live',
      nameAr: 'إذاعة القرآن الكريم من الجزائر',
      subtitleAr: 'البث المباشر — الإذاعة الجزائرية (TDA)',
      category: RadioCategory.capitals,
      streamUrl: 'https://webradio1.tda.dz:8001/Coran_64K.mp3',
    ),
    QuranRadioStation(
      id: 'tafsir_live',
      nameAr: 'إذاعة تفسير القرآن الكريم',
      subtitleAr: 'تفسير وتدبر آيات الذكر الحكيم على مدار الساعة',
      category: RadioCategory.knowledge,
      streamUrl: 'https://backup.qurango.net/radio/tafseer',
    ),
    QuranRadioStation(
      id: 'mukhtasar_tafsir_live',
      nameAr: 'إذاعة المختصر في التفسير',
      subtitleAr: 'تفسير ميسّر ومختصر للسور القرآنية',
      category: RadioCategory.knowledge,
      streamUrl: 'https://backup.qurango.net/radio/mukhtasartafsir',
    ),
    QuranRadioStation(
      id: 'ruqyah_live',
      nameAr: 'إذاعة الرقية الشرعية',
      subtitleAr: 'تلاوات وأدعية الرقية الشرعية على مدار الساعة',
      category: RadioCategory.knowledge,
      streamUrl: 'https://backup.qurango.net/radio/roqiah',
    ),
    QuranRadioStation(
      id: 'seerah_live',
      nameAr: 'في ظلال السيرة النبوية',
      subtitleAr: 'حلقات متواصلة عن سيرة النبي ﷺ',
      category: RadioCategory.knowledge,
      streamUrl: 'https://backup.qurango.net/radio/fi_zilal_alsiyra',
    ),
    QuranRadioStation(
      id: 'fatwa_live',
      nameAr: 'إذاعة الفتاوى العامة',
      subtitleAr: 'دروس وفتاوى فقهية ميسرة',
      category: RadioCategory.knowledge,
      streamUrl: 'https://backup.qurango.net/radio/fatwa',
    ),
    QuranRadioStation(
      id: 'athkar_sabah_live',
      nameAr: 'إذاعة أذكار الصباح',
      subtitleAr: 'أذكار الصباح بصوت هادئ وخاشع',
      category: RadioCategory.knowledge,
      streamUrl: 'https://backup.qurango.net/radio/athkar_sabah',
    ),
    QuranRadioStation(
      id: 'athkar_masa_live',
      nameAr: 'إذاعة أذكار المساء',
      subtitleAr: 'أذكار المساء بصوت هادئ وخاشع',
      category: RadioCategory.knowledge,
      streamUrl: 'https://backup.qurango.net/radio/athkar_masa',
    ),
    QuranRadioStation(
      id: 'yassen_warsh_live',
      nameAr: 'إذاعة ياسين الجزائري (ورش)',
      subtitleAr: 'ورش عن نافع — تلاوة متواصلة',
      category: RadioCategory.reciters,
      streamUrl: 'https://backup.qurango.net/radio/alqaria_yassen',
    ),
    QuranRadioStation(
      id: 'kazabri_warsh_live',
      nameAr: 'إذاعة عمر القزابري (ورش)',
      subtitleAr: 'ورش عن نافع — تلاوة متواصلة',
      category: RadioCategory.reciters,
      streamUrl: 'https://backup.qurango.net/radio/omar_alqazabri',
    ),
    QuranRadioStation(
      id: 'husary_warsh_live',
      nameAr: 'إذاعة الحصري (ورش)',
      subtitleAr: 'ورش عن نافع — تلاوة متواصلة',
      category: RadioCategory.reciters,
      streamUrl:
          'https://backup.qurango.net/radio/mahmoud_khalil_alhussary_warsh',
    ),
    QuranRadioStation(
      id: 'minshawi_live',
      nameAr: 'إذاعة محمد صديق المنشاوي',
      subtitleAr: 'حفص عن عاصم — تلاوة مرتلة متواصلة',
      category: RadioCategory.reciters,
      streamUrl: 'https://backup.qurango.net/radio/mohammed_siddiq_alminshawi',
    ),
    QuranRadioStation(
      id: 'alafasy_live',
      nameAr: 'إذاعة مشاري العفاسي',
      subtitleAr: 'حفص عن عاصم — تلاوة مرتلة متواصلة',
      category: RadioCategory.reciters,
      streamUrl: 'https://backup.qurango.net/radio/mishary_alafasi',
    ),
    QuranRadioStation(
      id: 'humble_live',
      nameAr: 'إذاعة تلاوات خاشعة',
      subtitleAr: 'مختارات قرآنية مؤثرة على مدار الساعة',
      category: RadioCategory.reciters,
      streamUrl: 'https://backup.qurango.net/radio/salma',
    ),
  ];

  static QuranRadioStation? byId(String id) {
    for (final s in catalog) {
      if (s.id == id) {
        return s;
      }
    }
    return null;
  }
}

List<QuranRadioStation> filterRadioStations({
  required List<QuranRadioStation> stations,
  RadioCategory category = RadioCategory.all,
  bool favoritesOnly = false,
  Set<String> favoriteIds = const <String>{},
  String query = '',
}) {
  final normalized = ArabicNormalizer.normalizeForSearch(query);
  return stations
      .where((s) {
        if (category != RadioCategory.all && s.category != category) {
          return false;
        }
        if (favoritesOnly && !favoriteIds.contains(s.id)) {
          return false;
        }
        if (normalized.isNotEmpty) {
          final haystack = ArabicNormalizer.normalizeForSearch(
            '${s.nameAr} ${s.subtitleAr}',
          );
          if (!haystack.contains(normalized)) {
            return false;
          }
        }
        return true;
      })
      .toList(growable: false);
}
