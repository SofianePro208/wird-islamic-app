import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/providers/core_providers.dart';
import '../../../core/utils/arabic_normalizer.dart';
import '../../../core/utils/wird_number_formatter.dart';
import '../../floating_adhkar/domain/floating_adhkar_entities.dart';
import '../../hijri_calendar/domain/hijri_calendar_service.dart';
import '../../prayer_times/presentation/prayer_providers.dart';
import '../../quran/domain/khatmah_entities.dart';
import '../../quran/domain/quran_entities.dart';
import '../../quran/presentation/khatmah_providers.dart';
import '../../quran/presentation/quran_providers.dart';
import '../data/calligraphic_widget_repository.dart';
import '../data/widget_studio_repository.dart';
import '../domain/calligraphic_widget_entities.dart';
import '../domain/widget_style_entities.dart';

/// Curated short inspiring verse references resolved directly from SQLite
/// (Tanzil Uthmani v1.1 / KFGQPC Warsh v10 — zero hardcoded Quranic text).
const List<({int surah, int ayah})> kDailyWidgetAyahRefs =
    <({int surah, int ayah})>[
      (surah: 94, ayah: 5),
      (surah: 94, ayah: 6),
      (surah: 2, ayah: 152),
      (surah: 13, ayah: 28),
      (surah: 39, ayah: 53),
      (surah: 65, ayah: 3),
      (surah: 3, ayah: 139),
      (surah: 2, ayah: 286),
      (surah: 14, ayah: 7),
      (surah: 29, ayah: 69),
      (surah: 16, ayah: 97),
      (surah: 9, ayah: 40),
      (surah: 20, ayah: 114),
      (surah: 40, ayah: 60),
      (surah: 3, ayah: 159),
      (surah: 2, ayah: 186),
      (surah: 55, ayah: 60),
      (surah: 67, ayah: 2),
      (surah: 17, ayah: 9),
      (surah: 25, ayah: 74),
      (surah: 59, ayah: 22),
      (surah: 112, ayah: 1),
      (surah: 1, ayah: 5),
      (surah: 24, ayah: 35),
      (surah: 31, ayah: 17),
      (surah: 49, ayah: 13),
      (surah: 50, ayah: 16),
      (surah: 93, ayah: 5),
      (surah: 93, ayah: 3),
      (surah: 103, ayah: 2),
    ];

final widgetStudioRepositoryProvider = Provider<WidgetStudioRepository>((ref) {
  return WidgetStudioRepository(ref.watch(sharedPreferencesProvider));
});

final class WidgetStyleNotifier extends Notifier<WidgetStyleConfig> {
  @override
  WidgetStyleConfig build() {
    return ref.watch(widgetStudioRepositoryProvider).load();
  }

  Future<bool> applyStyle(WidgetStyleConfig config) async {
    final normalized = config.presetId == 'auto'
        ? config.copyWith(useSystemDefault: true)
        : config.copyWith(useSystemDefault: false);
    final useArabicDigits = ref.read(userPreferencesProvider).useArabicDigits;
    await ref.read(widgetStudioRepositoryProvider).save(normalized);
    if (!ref.mounted) {
      return false;
    }
    state = normalized;
    return ref
        .read(wirdPlatformBridgeProvider)
        .applyWidgetStyle(normalized.toJson(useArabicDigits: useArabicDigits));
  }

  Future<bool> resetToSystemDefault() async {
    const defaults = WidgetStyleConfig();
    final useArabicDigits = ref.read(userPreferencesProvider).useArabicDigits;
    await ref.read(widgetStudioRepositoryProvider).save(defaults);
    if (!ref.mounted) {
      return false;
    }
    state = defaults;
    return ref
        .read(wirdPlatformBridgeProvider)
        .applyWidgetStyle(defaults.toJson(useArabicDigits: useArabicDigits));
  }
}

final widgetStyleProvider =
    NotifierProvider<WidgetStyleNotifier, WidgetStyleConfig>(
      WidgetStyleNotifier.new,
    );

final calligraphicWidgetRepositoryProvider =
    Provider<CalligraphicWidgetRepository>((ref) {
      return CalligraphicWidgetRepository(ref.watch(sharedPreferencesProvider));
    });

final calligraphicAyahPoolProvider =
    FutureProvider<List<CalligraphicAyahSample>>((ref) {
      return CalligraphicAyahPool.load();
    });

final class CalligraphicWidgetNotifier
    extends Notifier<CalligraphicWidgetConfig> {
  @override
  CalligraphicWidgetConfig build() {
    return ref.watch(calligraphicWidgetRepositoryProvider).load();
  }

  Future<bool> applyConfig(CalligraphicWidgetConfig config) async {
    final useArabicDigits = ref.read(userPreferencesProvider).useArabicDigits;
    await ref.read(calligraphicWidgetRepositoryProvider).save(config);
    if (!ref.mounted) {
      return false;
    }
    state = config;
    return ref
        .read(wirdPlatformBridgeProvider)
        .applyCalligraphicWidgetConfig(
          config.toJson(useArabicDigits: useArabicDigits),
        );
  }

  Future<bool> advanceAyahOnDevice() {
    return ref.read(wirdPlatformBridgeProvider).advanceCalligraphicAyah();
  }

  Future<bool> resetDefaults() async {
    const defaults = CalligraphicWidgetConfig();
    return applyConfig(defaults);
  }
}

final calligraphicWidgetProvider =
    NotifierProvider<CalligraphicWidgetNotifier, CalligraphicWidgetConfig>(
      CalligraphicWidgetNotifier.new,
    );

/// Builds the complete offline snapshot for the 4 Phase 12 widgets:
/// Daily Ayah (from SQLite), Adhkar pool, Hijri/occasion, and Khatmah progress.
Future<Map<String, Object?>> buildExtraWidgetsSnapshot(
  WidgetRef ref, {
  DateTime? now,
}) async {
  final referenceNow = now ?? DateTime.now();
  final prefs = ref.read(userPreferencesProvider);
  final riwayah = ref.read(quranRiwayahProvider);
  final quranRepo = ref.read(quranRepositoryProvider);
  final khatmah = ref.read(khatmahProvider);

  // 1) Daily Ayah entries resolved cleanly from the official local DB.
  final ayahEntries = <Map<String, Object>>[];
  final seedOk = riwayah == QuranRiwayah.warsh
      ? await quranRepo.ensureWarshSeeded()
      : await quranRepo.ensureSeeded();
  if (seedOk.isSuccess) {
    final surahsResult = await quranRepo.getSurahs(riwayah: riwayah);
    final surahNames = <int, String>{};
    surahsResult.when(
      success: (list) {
        for (final s in list) {
          surahNames[s.id] = s.nameAr;
        }
      },
      failure: (_) {},
    );
    for (final item in kDailyWidgetAyahRefs) {
      final ayahsResult = await quranRepo.getSurahAyahs(
        item.surah,
        riwayah: riwayah,
      );
      ayahsResult.when(
        success: (ayahs) {
          final match = ayahs.where((a) => a.ayahNumber == item.ayah).toList();
          if (match.isNotEmpty) {
            final a = match.first;
            final surahName = surahNames[a.surahId] ?? 'سورة ${a.surahId}';
            ayahEntries.add(<String, Object>{
              'text': a.textUthmani,
              'surahNameAr': surahName,
              'surahId': a.surahId,
              'ayahNumber': a.ayahNumber,
              'pageNumber': a.pageNumber,
            });
          }
        },
        failure: (_) {},
      );
    }
  }

  // 2) Adhkar rotation entries for instant refresh directly from the widget.
  final adhkarEntries = kDefaultFloatingDhikrPool
      .map((entry) => entry.toJson())
      .toList(growable: false);

  // 3) Hijri date + next Islamic occasion respecting user offset.
  final hijri = HijriCalendarService.toHijriWithOffset(
    referenceNow,
    offsetDays: prefs.hijriOffsetDays,
  );
  final hijriAr = HijriCalendarService.formatHijriDate(
    hijri,
    useArabicDigits: prefs.useArabicDigits,
  );
  final gregorianAr = WirdNumberFormatter.formatDate(
    referenceNow,
    'EEEE d MMMM yyyy',
    useArabicDigits: prefs.useArabicDigits,
  );
  final upcoming = HijriCalendarService.upcomingEvents(
    today: referenceNow,
    offsetDays: prefs.hijriOffsetDays,
  );
  final nextEvent = upcoming.isNotEmpty ? upcoming.first : null;
  final nextEventTitle =
      nextEvent?.definition.titleAr ?? 'لا توجد مناسبة قريبة';
  final nextEventDaysText = nextEvent == null
      ? ''
      : (nextEvent.daysRemaining == 0
            ? 'اليوم'
            : (nextEvent.daysRemaining == 1
                  ? 'غداً'
                  : 'بعد ${ArabicNormalizer.formatNumber(nextEvent.daysRemaining, useArabicDigits: prefs.useArabicDigits)} يوم'));

  // 4) Khatmah daily progress.
  final Map<String, Object> khatmahPayload;
  if (khatmah == null) {
    khatmahPayload = <String, Object>{
      'hasPlan': false,
      'percent': 0,
      'completedPages': 0,
      'totalPages': 604,
      'rangeLabel': 'لم تبدأ ختمة بعد',
      'startPage': prefs.lastQuranPage,
      'statusLabel': 'اضغط لبدء خطة ختمة ذكية',
    };
  } else {
    final eval = KhatmahCalculator.evaluate(khatmah, referenceNow);
    final percent = (eval.progressFraction * 100).round().clamp(0, 100);
    final range = eval.todayRange;
    final rangeLabel = range == null
        ? 'اكتملت الختمة بحمد الله'
        : 'ورد اليوم: ص ${ArabicNormalizer.formatNumber(range.startPage, useArabicDigits: prefs.useArabicDigits)} - ${ArabicNormalizer.formatNumber(range.endPage, useArabicDigits: prefs.useArabicDigits)}';
    khatmahPayload = <String, Object>{
      'hasPlan': true,
      'percent': percent,
      'completedPages': eval.completedPages,
      'totalPages': 604,
      'rangeLabel': rangeLabel,
      'startPage': range?.startPage ?? prefs.lastQuranPage,
      'statusLabel': range == null ? 'مبارك الختمة' : 'افتح ورد اليوم',
    };
  }

  return <String, Object?>{
    'useArabicDigits': prefs.useArabicDigits,
    'ayahs': ayahEntries,
    'adhkar': adhkarEntries,
    'hijri': <String, Object>{
      'hijriAr': hijriAr,
      'gregorianAr': gregorianAr,
      'nextEventTitle': nextEventTitle,
      'nextEventDays': nextEventDaysText,
    },
    'khatmah': khatmahPayload,
  };
}

/// Pushes fresh content for all 4 Phase 12 widgets to Android SharedPreferences.
Future<void> syncExtraWidgetsFromWidgetRef(WidgetRef ref) async {
  final bridge = ref.read(wirdPlatformBridgeProvider);
  final payload = await buildExtraWidgetsSnapshot(ref);
  await bridge.updateExtraWidgetsSnapshot(payload);
}
