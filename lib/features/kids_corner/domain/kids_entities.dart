import 'dart:convert';

import 'package:flutter/foundation.dart';

import '../../../core/storage/user_preferences.dart';
import '../../quran/domain/audio_entities.dart';

/// Verified metadata for a Juz Amma surah (78..114) matching `quran_seed.json`.
@immutable
final class JuzAmmaSurahMeta {
  const JuzAmmaSurahMeta({
    required this.id,
    required this.nameAr,
    required this.ayahCount,
    required this.startPage,
  });

  final int id;
  final String nameAr;
  final int ayahCount;
  final int startPage;

  /// Exact 37 surahs of Juz Amma extracted verbatim from Tanzil v1.1 seed data.
  static const List<JuzAmmaSurahMeta> all = <JuzAmmaSurahMeta>[
    JuzAmmaSurahMeta(id: 78, nameAr: 'النبإ', ayahCount: 40, startPage: 582),
    JuzAmmaSurahMeta(id: 79, nameAr: 'النازعات', ayahCount: 46, startPage: 583),
    JuzAmmaSurahMeta(id: 80, nameAr: 'عبس', ayahCount: 42, startPage: 585),
    JuzAmmaSurahMeta(id: 81, nameAr: 'التكوير', ayahCount: 29, startPage: 586),
    JuzAmmaSurahMeta(id: 82, nameAr: 'الإنفطار', ayahCount: 19, startPage: 587),
    JuzAmmaSurahMeta(id: 83, nameAr: 'المطففين', ayahCount: 36, startPage: 587),
    JuzAmmaSurahMeta(id: 84, nameAr: 'الإنشقاق', ayahCount: 25, startPage: 589),
    JuzAmmaSurahMeta(id: 85, nameAr: 'البروج', ayahCount: 22, startPage: 590),
    JuzAmmaSurahMeta(id: 86, nameAr: 'الطارق', ayahCount: 17, startPage: 591),
    JuzAmmaSurahMeta(id: 87, nameAr: 'الأعلى', ayahCount: 19, startPage: 591),
    JuzAmmaSurahMeta(id: 88, nameAr: 'الغاشية', ayahCount: 26, startPage: 592),
    JuzAmmaSurahMeta(id: 89, nameAr: 'الفجر', ayahCount: 30, startPage: 593),
    JuzAmmaSurahMeta(id: 90, nameAr: 'البلد', ayahCount: 20, startPage: 594),
    JuzAmmaSurahMeta(id: 91, nameAr: 'الشمس', ayahCount: 15, startPage: 595),
    JuzAmmaSurahMeta(id: 92, nameAr: 'الليل', ayahCount: 21, startPage: 595),
    JuzAmmaSurahMeta(id: 93, nameAr: 'الضحى', ayahCount: 11, startPage: 596),
    JuzAmmaSurahMeta(id: 94, nameAr: 'الشرح', ayahCount: 8, startPage: 596),
    JuzAmmaSurahMeta(id: 95, nameAr: 'التين', ayahCount: 8, startPage: 597),
    JuzAmmaSurahMeta(id: 96, nameAr: 'العلق', ayahCount: 19, startPage: 597),
    JuzAmmaSurahMeta(id: 97, nameAr: 'القدر', ayahCount: 5, startPage: 598),
    JuzAmmaSurahMeta(id: 98, nameAr: 'البينة', ayahCount: 8, startPage: 598),
    JuzAmmaSurahMeta(id: 99, nameAr: 'الزلزلة', ayahCount: 8, startPage: 599),
    JuzAmmaSurahMeta(
      id: 100,
      nameAr: 'العاديات',
      ayahCount: 11,
      startPage: 599,
    ),
    JuzAmmaSurahMeta(id: 101, nameAr: 'القارعة', ayahCount: 11, startPage: 600),
    JuzAmmaSurahMeta(id: 102, nameAr: 'التكاثر', ayahCount: 8, startPage: 600),
    JuzAmmaSurahMeta(id: 103, nameAr: 'العصر', ayahCount: 3, startPage: 601),
    JuzAmmaSurahMeta(id: 104, nameAr: 'الهمزة', ayahCount: 9, startPage: 601),
    JuzAmmaSurahMeta(id: 105, nameAr: 'الفيل', ayahCount: 5, startPage: 601),
    JuzAmmaSurahMeta(id: 106, nameAr: 'قريش', ayahCount: 4, startPage: 602),
    JuzAmmaSurahMeta(id: 107, nameAr: 'الماعون', ayahCount: 7, startPage: 602),
    JuzAmmaSurahMeta(id: 108, nameAr: 'الكوثر', ayahCount: 3, startPage: 602),
    JuzAmmaSurahMeta(id: 109, nameAr: 'الكافرون', ayahCount: 6, startPage: 603),
    JuzAmmaSurahMeta(id: 110, nameAr: 'النصر', ayahCount: 3, startPage: 603),
    JuzAmmaSurahMeta(id: 111, nameAr: 'المسد', ayahCount: 5, startPage: 603),
    JuzAmmaSurahMeta(id: 112, nameAr: 'الإخلاص', ayahCount: 4, startPage: 604),
    JuzAmmaSurahMeta(id: 113, nameAr: 'الفلق', ayahCount: 5, startPage: 604),
    JuzAmmaSurahMeta(id: 114, nameAr: 'الناس', ayahCount: 6, startPage: 604),
  ];
}

/// Verified HTTP-200 MP3Quran Mu'allim (teacher + child repeat) editions kept
/// separate from [QuranReciter.catalog] so the 34-reciter library count stays exact.
abstract final class KidsMuallimCatalog {
  static const List<QuranReciter> reciters = <QuranReciter>[
    QuranReciter(
      id: 'minshawi_muallim',
      nameAr: 'المنشاوي (المعلّم)',
      riwayah: AudioRiwayahPreference.hafs,
      styleAr: 'حفص عن عاصم • المصحف المعلّم للأطفال',
      countryAr: 'مصر',
      surahServerBaseUrl:
          'https://cdn.mp3quran.net/audio/muhammad-minshawi/r3/',
      portraitUrl: 'https://upload.wikimedia.org/wikipedia/commons/thumb/e/ee/Elminshwey.jpg/330px-Elminshwey.jpg',
    ),
    QuranReciter(
      id: 'husary_muallim',
      nameAr: 'الحصري (المعلّم)',
      riwayah: AudioRiwayahPreference.hafs,
      styleAr: 'حفص عن عاصم • المصحف المعلّم بالتلقين',
      countryAr: 'مصر',
      surahServerBaseUrl: 'https://cdn.mp3quran.net/audio/mahmoud-husary/r6/',
      portraitUrl:
          'https://upload.wikimedia.org/wikipedia/commons/7/70/Hussary.jpg',
    ),
    QuranReciter(
      id: 'ayman_suwaid_muallim',
      nameAr: 'أيمن سويد (المعلّم)',
      riwayah: AudioRiwayahPreference.hafs,
      styleAr: 'حفص عن عاصم • المصحف المعلّم',
      countryAr: 'سوريا',
      surahServerBaseUrl:
          'https://cdn.mp3quran.net/audio/ayman-rushdi-swaid/r1/',
    ),
  ];

  static QuranReciter byId(String id) {
    for (final reciter in reciters) {
      if (reciter.id == id) {
        return reciter;
      }
    }
    return reciters.first;
  }
}

/// Simplified authentic daily dhikr card for Muslim children.
@immutable
final class KidDhikr {
  const KidDhikr({
    required this.id,
    required this.titleAr,
    required this.textAr,
    required this.explanationAr,
    required this.referenceAr,
    this.targetCount = 1,
  });

  final String id;
  final String titleAr;
  final String textAr;
  final String explanationAr;
  final String referenceAr;
  final int targetCount;

  static const List<KidDhikr> all = <KidDhikr>[
    KidDhikr(
      id: 'sleep',
      titleAr: 'دعاء قبل النوم',
      textAr: 'بِاسْمِكَ اللَّهُمَّ أَمُوتُ وَأَحْيَا',
      explanationAr: 'نقوله عند النوم لنتوكل على الله ونطلب حفظه طوال الليل.',
      referenceAr: 'حصن المسلم — البخاري',
    ),
    KidDhikr(
      id: 'wakeup',
      titleAr: 'دعاء الاستيقاظ',
      textAr: 'الْحَمْدُ لِلَّهِ الَّذِي أَحْيَانَا بَعْدَ مَا أَمَاتَنَا وَإِلَيْهِ النُّشُورُ',
      explanationAr: 'نشكر الله في الصباح لأنّه حفظنا وأيقظنا بخير وعافية.',
      referenceAr: 'حصن المسلم — البخاري',
    ),
    KidDhikr(
      id: 'before_eat',
      titleAr: 'قبل الأكل والشرب',
      textAr: 'بِسْمِ اللَّهِ',
      explanationAr: 'نبدأ طعامنا بذكر اسم الله ليبارك الله لنا فيه.',
      referenceAr: 'رواه البخاري ومسلم',
    ),
    KidDhikr(
      id: 'after_eat',
      titleAr: 'بعد الأكل والشرب',
      textAr: 'الْحَمْدُ لِلَّهِ الَّذِي أَطْعَمَنِي هَذَا وَرَزَقَنِيهِ مِنْ غَيْرِ حَوْلٍ مِنِّي وَلَا قُوَّةٍ',
      explanationAr: 'نشكر الله الكريم على نعمة الطعام والشراب بعد الفراغ منه.',
      referenceAr: 'رواه أبو داود والترمذي',
    ),
    KidDhikr(
      id: 'enter_home',
      titleAr: 'عند دخول المنزل',
      textAr: 'بِسْمِ اللَّهِ وَلَجْنَا، وَبِسْمِ اللَّهِ خَرَجْنَا، وَعَلَى رَبِّنَا تَوَكَّلْنَا',
      explanationAr: 'ندخل بيتنا بذكر الله ثم نُلقي السلام على أهلنا بابتسامة.',
      referenceAr: 'حصن المسلم — أبو داود',
    ),
    KidDhikr(
      id: 'leave_home',
      titleAr: 'عند الخروج من المنزل',
      textAr: 'بِسْمِ اللَّهِ، تَوَكَّلْتُ عَلَى اللَّهِ، وَلَا حَوْلَ وَلَا قُوَّةَ إِلَّا بِاللَّهِ',
      explanationAr: 'يحفظنا الله ويرعانا في طريقنا إلى المدرسة أو اللعب.',
      referenceAr: 'حصن المسلم — أبو داود والترمذي',
    ),
    KidDhikr(
      id: 'riding',
      titleAr: 'دعاء ركوب السيارة أو الحافلة',
      textAr: 'سُبْحَانَ الَّذِي سَخَّرَ لَنَا هَذَا وَمَا كُنَّا لَهُ مُقْرِنِينَ وَإِنَّا إِلَى رَبِّنَا لَمُنقَلِبُونَ',
      explanationAr: 'نشكر الله الذي يسّر لنا وسائل التنقّل ونسأله السلامة.',
      referenceAr: 'حصن المسلم — سورة الزخرف',
    ),
    KidDhikr(
      id: 'enter_mosque',
      titleAr: 'عند دخول المسجد',
      textAr: 'اللَّهُمَّ افْتَحْ لِي أَبْوَابَ رَحْمَتِكَ',
      explanationAr: 'ندخل المسجد برجلنا اليمنى وهدوء وأدب سائلين رحمة الله.',
      referenceAr: 'حصن المسلم — مسلم',
    ),
    KidDhikr(
      id: 'leave_mosque',
      titleAr: 'عند الخروج من المسجد',
      textAr: 'اللَّهُمَّ إِنِّي أَسْأَلُكَ مِنْ فَضْلِكَ',
      explanationAr: 'نخرج برجلنا اليسرى ونطلب من الله الخير والبركة.',
      referenceAr: 'حصن المسلم — مسلم',
    ),
    KidDhikr(
      id: 'tasbih_short',
      titleAr: 'تسبيح سهل ومحبوب',
      textAr: 'سُبْحَانَ اللَّهِ وَبِحَمْدِهِ، سُبْحَانَ اللَّهِ الْعَظِيمِ',
      explanationAr:
          'كلمتان خفيفتان على اللسان، ثقيلتان في الميزان، حبيبتان إلى الرحمن.',
      referenceAr: 'رواه البخاري ومسلم',
      targetCount: 3,
    ),
  ];
}

/// Encouragement badge unlocked automatically as the child earns progress.
@immutable
final class KidsBadge {
  const KidsBadge({
    required this.id,
    required this.titleAr,
    required this.subtitleAr,
  });

  final String id;
  final String titleAr;
  final String subtitleAr;

  static const List<KidsBadge> catalog = <KidsBadge>[
    KidsBadge(
      id: 'first_star',
      titleAr: 'النجمة الأولى',
      subtitleAr: 'بدأت رحلة الحفظ والذكر',
    ),
    KidsBadge(
      id: 'dhikr_friend',
      titleAr: 'صديق الأذكار',
      subtitleAr: 'أتممت 5 أذكار يومية',
    ),
    KidsBadge(
      id: 'young_reciter',
      titleAr: 'قارئ متميز',
      subtitleAr: 'أتممت 3 سور من جزء عمّ',
    ),
    KidsBadge(
      id: 'juz_amma_hero',
      titleAr: 'بطل جزء عمّ',
      subtitleAr: 'أتممت 10 سور من جزء عمّ',
    ),
    KidsBadge(
      id: 'juz_amma_crown',
      titleAr: 'تاج جزء عمّ',
      subtitleAr: 'أتممت جميع سور جزء عمّ الـ 37',
    ),
  ];
}

/// Locally persisted progress model for Muslim Child Corner.
@immutable
final class KidsProgress {
  const KidsProgress({
    this.completedSurahIds = const <int>{},
    this.completedDhikrIds = const <String>{},
    this.dhikrTapCounts = const <String, int>{},
  });

  static const int starsPerSurah = 10;
  static const int starsPerDhikr = 2;

  final Set<int> completedSurahIds;
  final Set<String> completedDhikrIds;
  final Map<String, int> dhikrTapCounts;

  int get totalStars =>
      completedSurahIds.length * starsPerSurah +
      completedDhikrIds.length * starsPerDhikr;

  int get completedSurahCount => completedSurahIds.length;

  double get juzAmmaRatio =>
      (completedSurahIds.length / JuzAmmaSurahMeta.all.length).clamp(0.0, 1.0);

  List<KidsBadge> get unlockedBadges {
    final unlocked = <KidsBadge>[];
    if (totalStars > 0) {
      unlocked.add(KidsBadge.catalog[0]);
    }
    if (completedDhikrIds.length >= 5) {
      unlocked.add(KidsBadge.catalog[1]);
    }
    if (completedSurahIds.length >= 3) {
      unlocked.add(KidsBadge.catalog[2]);
    }
    if (completedSurahIds.length >= 10) {
      unlocked.add(KidsBadge.catalog[3]);
    }
    if (completedSurahIds.length >= JuzAmmaSurahMeta.all.length) {
      unlocked.add(KidsBadge.catalog[4]);
    }
    return unlocked;
  }

  KidsProgress copyWith({
    Set<int>? completedSurahIds,
    Set<String>? completedDhikrIds,
    Map<String, int>? dhikrTapCounts,
  }) {
    return KidsProgress(
      completedSurahIds: completedSurahIds ?? this.completedSurahIds,
      completedDhikrIds: completedDhikrIds ?? this.completedDhikrIds,
      dhikrTapCounts: dhikrTapCounts ?? this.dhikrTapCounts,
    );
  }

  Map<String, Object> toJson() => <String, Object>{
    'completedSurahIds': (completedSurahIds.toList()..sort()),
    'completedDhikrIds': (completedDhikrIds.toList()..sort()),
    'dhikrTapCounts': dhikrTapCounts,
  };

  String toJsonString() => jsonEncode(toJson());

  static KidsProgress fromJsonString(String? raw) {
    if (raw == null || raw.trim().isEmpty) {
      return const KidsProgress();
    }
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map<String, dynamic>) {
        return const KidsProgress();
      }
      final surahs = <int>{};
      final rawSurahs = decoded['completedSurahIds'];
      if (rawSurahs is List) {
        for (final item in rawSurahs) {
          final id = (item as num?)?.toInt();
          if (id != null && id >= 78 && id <= 114) {
            surahs.add(id);
          }
        }
      }
      final dhikrs = <String>{};
      final rawDhikrs = decoded['completedDhikrIds'];
      if (rawDhikrs is List) {
        for (final item in rawDhikrs) {
          if (item is String && item.trim().isNotEmpty) {
            dhikrs.add(item);
          }
        }
      }
      final counts = <String, int>{};
      final rawCounts = decoded['dhikrTapCounts'];
      if (rawCounts is Map) {
        rawCounts.forEach((key, value) {
          if (key is String && value is num && value > 0) {
            counts[key] = value.toInt();
          }
        });
      }
      return KidsProgress(
        completedSurahIds: Set<int>.unmodifiable(surahs),
        completedDhikrIds: Set<String>.unmodifiable(dhikrs),
        dhikrTapCounts: Map<String, int>.unmodifiable(counts),
      );
    } on Object {
      return const KidsProgress();
    }
  }
}
