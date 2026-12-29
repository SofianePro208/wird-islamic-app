import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mocktail/mocktail.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/data/latest_all.dart' as tz_data;
import 'package:wird/app/app.dart';
import 'package:wird/core/constants/app_constants.dart';
import 'package:wird/core/database/app_database.dart' hide AdhkarCategory;
import 'package:wird/core/errors/failures.dart';
import 'package:wird/core/errors/result.dart';
import 'package:wird/core/providers/core_providers.dart';
import 'package:wird/features/adhkar/domain/adhkar_entities.dart';
import 'package:wird/features/adhkar/presentation/adhkar_providers.dart';
import 'package:wird/features/prayer_times/data/world_locations_repository.dart';
import 'package:wird/features/prayer_times/domain/prayer_entities.dart';
import 'package:wird/features/prayer_times/domain/prayer_repositories.dart';
import 'package:wird/features/prayer_times/domain/world_location_entities.dart';
import 'package:wird/features/prayer_times/presentation/prayer_providers.dart';
import 'package:wird/features/quran/data/quran_audio_handler.dart';
import 'package:wird/features/quran/domain/audio_entities.dart';
import 'package:wird/features/quran/domain/quran_entities.dart';
import 'package:wird/features/quran/domain/quran_repository.dart';
import 'package:wird/features/quran/domain/tafsir_entities.dart';
import 'package:wird/features/quran/presentation/quran_providers.dart';
import 'package:wird/features/quran/presentation/tafsir_audio_providers.dart';
import 'package:wird/features/tasbih/domain/tasbih_entities.dart';
import 'package:wird/features/tasbih/presentation/tasbih_providers.dart';

class _MockQuranAudioHandler extends Mock implements QuranAudioHandler {}

final List<WorldCountryEntry> _testWorldCountries =
    WorldLocationsRepository.parseCompactJson(
      File(WorldLocationsRepository.assetPath).readAsStringSync(),
    );

class _FakeNotificationService implements AdhanNotificationService {
  @override
  Future<void> cancelAll() async {}

  @override
  Future<NotificationPermissionStatus> getPermissionStatus() async {
    return const NotificationPermissionStatus(
      notificationsGranted: true,
      exactAlarmsGranted: true,
    );
  }

  @override
  Future<void> initialize() async {}

  @override
  Future<Result<NotificationPermissionStatus>> requestPermissions() async {
    return const Success<NotificationPermissionStatus>(
      NotificationPermissionStatus(
        notificationsGranted: true,
        exactAlarmsGranted: true,
      ),
    );
  }

  @override
  Future<Result<int>> scheduleRollingPrayers({
    required List<DailyPrayerSchedule> schedules,
    required PrayerSettings settings,
    required DateTime now,
    bool useArabicDigits = false,
    int hijriOffsetDays = 0,
  }) async {
    return const Success<int>(35);
  }

  @override
  Future<Result<void>> sendTestNotification({AdhanSoundOption? sound}) async =>
      const Success<void>(null);

  @override
  Future<void> syncKhatmahReminder({
    required bool enabled,
    required int hour,
    required int minute,
    required DateTime now,
  }) async {}

  @override
  Future<void> syncMemorizationReminder({
    required bool enabled,
    required int hour,
    required int minute,
    required DateTime now,
  }) async {}

  @override
  Future<void> syncQadaReminder({
    required bool enabled,
    required int hour,
    required int minute,
    required DateTime now,
  }) async {}

  @override
  Future<void> syncOngoingCountdownNotification({
    required DailyPrayerSchedule schedule,
    required PrayerSettings settings,
    required DateTime now,
    required int hijriOffsetDays,
    required bool useArabicDigits,
  }) async {}

  @override
  void setNotificationTapHandler(void Function(String route) onRoute) {}

  @override
  Future<String?> takeLaunchRoute() async => null;
}

class _DeniedLocationRepository implements LocationRepository {
  @override
  Future<Result<PrayerLocation>> getCurrentLocation() async {
    return const Err<PrayerLocation>(LocationFailure.permissionDenied());
  }

  @override
  Future<bool> openAppSettings() async => true;

  @override
  Future<bool> openLocationSettings() async => true;
}

/// Fast deterministic repository stub used strictly inside UI widget tests to
/// verify navigation, Basmalah rendering rules, and narrow high-scale layout.
class _FakeQuranRepository implements QuranRepository {
  static const _fatiha = SurahInfo(
    id: 1,
    nameAr: 'الفاتحة',
    nameTranslit: 'Al-Faatiha',
    revelationType: 'meccan',
    ayahCount: 7,
    startPage: 1,
  );
  static const _tawbah = SurahInfo(
    id: 9,
    nameAr: 'التوبة',
    nameTranslit: 'At-Tawba',
    revelationType: 'medinan',
    ayahCount: 129,
    startPage: 187,
  );

  @override
  Future<Result<void>> ensureSeeded() async => const Success<void>(null);

  @override
  Future<Result<void>> ensureWarshSeeded() async => const Success<void>(null);

  @override
  Future<Result<QuranIntegrityStats>> getIntegrityStats({
    QuranRiwayah riwayah = QuranRiwayah.hafs,
  }) async => const Success<QuranIntegrityStats>(
    QuranIntegrityStats(
      surahCount: 114,
      ayahCount: 6236,
      pageCount: 604,
      juzCount: 30,
      hizbCount: 60,
      sajdahCount: 15,
    ),
  );

  @override
  Future<Result<List<SurahInfo>>> getSurahs({
    QuranRiwayah riwayah = QuranRiwayah.hafs,
  }) async => const Success<List<SurahInfo>>([_fatiha, _tawbah]);

  @override
  Future<Result<List<HizbQuarterSummary>>> getHizbQuarterList({
    QuranRiwayah riwayah = QuranRiwayah.hafs,
  }) async => const Success<List<HizbQuarterSummary>>(<HizbQuarterSummary>[
    HizbQuarterSummary(
      quarterNumber: 1,
      hizbNumber: 1,
      juzNumber: 1,
      startPage: 1,
      startSurahId: 1,
      startSurahNameAr: 'الفاتحة',
      startAyahNumber: 1,
    ),
  ]);

  @override
  Future<Result<AyahEntry>> getAyahLocation({
    required int surahId,
    required int ayahNumber,
    QuranRiwayah riwayah = QuranRiwayah.hafs,
  }) async => Success<AyahEntry>(
    AyahEntry(
      id: 1,
      surahId: surahId,
      surahNameAr: surahId == 9 ? 'التوبة' : 'الفاتحة',
      ayahNumber: ayahNumber,
      pageNumber: surahId == 9 ? 187 : 1,
      juzNumber: surahId == 9 ? 10 : 1,
      hizbQuarter: 1,
      isSajdah: false,
      textUthmani: 'بِسْمِ ٱللَّهِ ٱلرَّحْمَٰنِ ٱلرَّحِيمِ',
      textSimpleClean: 'بسم الله الرحمن الرحيم',
      riwayah: riwayah,
    ),
  );

  @override
  Future<Result<MushafPageData>> getPage(
    int pageNumber, {
    QuranRiwayah riwayah = QuranRiwayah.hafs,
  }) async {
    if (pageNumber == 187) {
      return const Success<MushafPageData>(
        MushafPageData(
          pageNumber: 187,
          juzNumber: 10,
          hizbNumber: 19,
          surahHeaders: {9: _tawbah},
          ayahs: [
            AyahEntry(
              id: 1236,
              surahId: 9,
              surahNameAr: 'التوبة',
              ayahNumber: 1,
              pageNumber: 187,
              juzNumber: 10,
              hizbQuarter: 75,
              isSajdah: false,
              textUthmani: 'بَرَآءَةٌ مِّنَ ٱللَّهِ وَرَسُولِهِۦٓ',
              textSimpleClean: 'براءة من الله ورسوله',
            ),
          ],
        ),
      );
    }
    return const Success<MushafPageData>(
      MushafPageData(
        pageNumber: 1,
        juzNumber: 1,
        hizbNumber: 1,
        surahHeaders: {1: _fatiha},
        ayahs: [
          AyahEntry(
            id: 1,
            surahId: 1,
            surahNameAr: 'الفاتحة',
            ayahNumber: 1,
            pageNumber: 1,
            juzNumber: 1,
            hizbQuarter: 1,
            isSajdah: false,
            textUthmani: QuranConstants.basmalahUthmani,
            textSimpleClean: 'بسم الله الرحمن الرحيم',
          ),
        ],
      ),
    );
  }

  @override
  Future<Result<List<AyahEntry>>> getSurahAyahs(
    int surahId, {
    QuranRiwayah riwayah = QuranRiwayah.hafs,
  }) async => const Success<List<AyahEntry>>([]);

  @override
  Future<Result<List<JuzSummary>>> getJuzList({
    QuranRiwayah riwayah = QuranRiwayah.hafs,
  }) async => const Success<List<JuzSummary>>([]);

  @override
  Future<Result<List<HizbSummary>>> getHizbList({
    QuranRiwayah riwayah = QuranRiwayah.hafs,
  }) async => const Success<List<HizbSummary>>([]);

  @override
  Future<Result<List<QuranSearchHit>>> searchAyahs(
    String query, {
    QuranRiwayah riwayah = QuranRiwayah.hafs,
  }) async => const Success<List<QuranSearchHit>>([]);

  @override
  Stream<List<QuranBookmark>> watchBookmarks() =>
      Stream<List<QuranBookmark>>.value(const []);

  @override
  Future<Result<void>> saveBookmark({
    required int surahId,
    required int ayahNumber,
    required int pageNumber,
    required int colorHex,
    String note = '',
    QuranRiwayah riwayah = QuranRiwayah.hafs,
  }) async => const Success<void>(null);

  @override
  Future<Result<void>> deleteBookmark(int bookmarkId) async =>
      const Success<void>(null);

  @override
  Future<Result<void>> deleteBookmarkByAyah({
    required int surahId,
    required int ayahNumber,
    QuranRiwayah riwayah = QuranRiwayah.hafs,
  }) async => const Success<void>(null);
}

Future<void> _pumpWirdApp(
  WidgetTester tester, {
  Map<String, Object> initialPrefs = const <String, Object>{},
  Size surfaceSize = const Size(412, 915),
  LocationRepository? locationRepo,
}) async {
  SharedPreferences.setMockInitialValues(<String, Object>{
    'onboarding_completed_v1': true,
    ...initialPrefs,
  });
  final prefs = await SharedPreferences.getInstance();
  final db = AppDatabase(NativeDatabase.memory());
  addTearDown(db.close);

  tester.view.physicalSize = surfaceSize;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(() {
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
  });

  final mockAudio = _MockQuranAudioHandler();
  when(() => mockAudio.snapshot).thenReturn(const QuranAudioSnapshot());
  when(() => mockAudio.snapshotStream)
      .thenAnswer((_) => const Stream<QuranAudioSnapshot>.empty());
  when(() => mockAudio.dispose()).thenAnswer((_) async {});

  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        appDatabaseProvider.overrideWithValue(db),
        quranRepositoryProvider.overrideWithValue(_FakeQuranRepository()),
        quranAudioHandlerProvider.overrideWithValue(mockAudio),
        audioSnapshotProvider.overrideWith(
          (ref) => Stream<QuranAudioSnapshot>.value(const QuranAudioSnapshot()),
        ),
        tafsirStatusesProvider.overrideWith(
          (ref) async => const [
            TafsirEditionStatus(
              edition: TafsirEdition.muyassar,
              cachedAyahCount: QuranConstants.totalAyahs,
              isComplete: true,
            ),
            TafsirEditionStatus(
              edition: TafsirEdition.saadi,
              cachedAyahCount: 0,
              isComplete: false,
            ),
            TafsirEditionStatus(
              edition: TafsirEdition.ibnKathir,
              cachedAyahCount: 0,
              isComplete: false,
            ),
          ],
        ),
        downloadedSurahsProvider.overrideWith((ref) async => const []),
        adhkarDailySummaryProvider.overrideWith(
          (ref) => Stream<AdhkarDailySummary>.value(
            const AdhkarDailySummary(
              categories: [
                AdhkarCategory(
                  id: 1,
                  titleAr: 'أذكار الصباح',
                  iconKey: 'wb_sunny',
                  sortOrder: 1,
                  totalItems: 31,
                ),
                AdhkarCategory(
                  id: 2,
                  titleAr: 'أذكار المساء',
                  iconKey: 'nights_stay',
                  sortOrder: 2,
                  totalItems: 30,
                ),
              ],
              favoritesCount: 0,
            ),
          ),
        ),
        tasbihCountersProvider.overrideWith(
          (ref) => Stream<List<TasbihCounterModel>>.value(const [
            TasbihCounterModel(
              id: 1,
              titleAr: 'سُبْحَانَ اللَّهِ',
              target: 33,
              currentCount: 0,
              laps: 0,
              todayCount: 0,
              totalCount: 0,
              isPreset: true,
              sortOrder: 1,
            ),
          ]),
        ),
        isOnlineProvider.overrideWith((ref) => Stream<bool>.value(false)),
        clockProvider.overrideWith(
          (ref) => Stream<DateTime>.value(DateTime.utc(2026, 12, 23, 10)),
        ),
        adhanNotificationServiceProvider.overrideWithValue(
          _FakeNotificationService(),
        ),
        worldCountriesProvider.overrideWith((ref) async => _testWorldCountries),
        if (locationRepo != null)
          locationRepositoryProvider.overrideWithValue(locationRepo),
      ],
      child: const WirdApp(),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(tz_data.initializeTimeZones);

  testWidgets('renders Arabic RTL shell with Algerian Ministry default', (
    tester,
  ) async {
    await _pumpWirdApp(tester);

    expect(find.text(AppConstants.appName), findsOneWidget);
    final homeText = tester.widget<Text>(find.text(AppConstants.appName));
    final context = tester.element(find.byWidget(homeText));
    expect(Directionality.of(context), TextDirection.rtl);

    await tester.scrollUntilVisible(
      find.text('وزارة الشؤون الدينية والأوقاف الجزائرية'),
      300,
    );
    expect(
      find.text('وزارة الشؤون الدينية والأوقاف الجزائرية'),
      findsOneWidget,
    );
    expect(find.text('حفص عن عاصم'), findsOneWidget);
  });

  testWidgets('Quran tab opens Fatiha and Tawbah with correct Basmalah rules', (
    tester,
  ) async {
    await _pumpWirdApp(tester);

    await tester.tap(find.text('القرآن'));
    await tester.pumpAndSettle();

    expect(find.text('تابع قراءتك'), findsOneWidget);
    expect(find.text('السور'), findsOneWidget);
    expect(find.text('الأجزاء'), findsOneWidget);
    expect(find.text('الأحزاب'), findsOneWidget);

    await tester.tap(find.text('الفاتحة'));
    await tester.pumpAndSettle();
    expect(find.text('صفحة 1 / 604'), findsOneWidget);
    expect(find.text('سُورَةُ الفاتحة'), findsOneWidget);

    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();

    await tester.tap(find.text('التوبة'));
    await tester.pumpAndSettle();
    expect(find.text('صفحة 187 / 604'), findsOneWidget);
    expect(find.textContaining(QuranConstants.basmalahUthmani), findsNothing);
  });

  testWidgets(
    'Prayer tab handles GPS denial gracefully and allows manual city',
    (tester) async {
      await _pumpWirdApp(tester, locationRepo: _DeniedLocationRepository());

      await tester.tap(find.text('الصلاة'));
      await tester.pumpAndSettle();

      expect(find.text('الفجر'), findsOneWidget);
      expect(find.text('العشاء'), findsOneWidget);

      await tester.tap(find.text('GPS تلقائي'));
      await tester.pumpAndSettle();

      expect(
        find.text(
          'تم رفض صلاحية الموقع. يمكنك منح الصلاحية أو اختيار مدينتك يدوياً.',
        ),
        findsOneWidget,
      );

      await tester.tap(find.text('اختر مدينتك يدوياً'));
      await tester.pumpAndSettle();

      await tester.enterText(find.byType(TextField), 'وهران');
      await tester.pumpAndSettle();
      await tester.tap(find.text('وهران').last);
      await tester.pumpAndSettle();

      expect(find.textContaining('وهران، الجزائر'), findsOneWidget);
    },
  );

  testWidgets('navigates across all tabs, toggles dark mode, and opens About', (
    tester,
  ) async {
    await _pumpWirdApp(tester);

    await tester.tap(find.text('القرآن'));
    await tester.pumpAndSettle();
    expect(find.text('تابع قراءتك'), findsOneWidget);

    await tester.tap(find.text('الصلاة'));
    await tester.pumpAndSettle();
    expect(find.text('جدول اليوم'), findsOneWidget);

    await tester.tap(find.text('الأذكار'));
    await tester.pumpAndSettle();
    expect(find.text('المسبحة'), findsOneWidget);
    expect(find.text('التقويم الهجري'), findsOneWidget);

    await tester.tap(find.text('الإعدادات'));
    await tester.pumpAndSettle();
    expect(find.text('سمة التطبيق'), findsOneWidget);

    await tester.tap(find.text('ليلي'));
    await tester.pumpAndSettle();

    final materialApp = tester.widget<MaterialApp>(find.byType(MaterialApp));
    expect(materialApp.themeMode, ThemeMode.dark);

    final aboutFinder = find.text('المصادر والتراخيص وحول وِرد');
    await tester.scrollUntilVisible(aboutFinder, 250);
    await tester.drag(find.byType(ListView).last, const Offset(0, -220));
    await tester.pumpAndSettle();
    await tester.tap(aboutFinder);
    await tester.pumpAndSettle();
    expect(find.text('حول وِرد والمصادر'), findsOneWidget);
    expect(
      find.text('مشروع Tanzil — النص القرآني العثماني (v1.1)'),
      findsOneWidget,
    );
  });

  testWidgets('changes calculation method in Settings and updates Home', (
    tester,
  ) async {
    await _pumpWirdApp(tester);

    await tester.tap(find.text('الإعدادات'));
    await tester.pumpAndSettle();

    final methodTile = find.text('هيئة حساب مواقيت الصلاة');
    await tester.scrollUntilVisible(methodTile, 250);
    await tester.tap(methodTile);
    await tester.pumpAndSettle();

    await tester.tap(find.text('جامعة أم القرى (مكة المكرمة)'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('الرئيسية'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('جامعة أم القرى (مكة المكرمة)'),
      300,
    );
    expect(find.text('جامعة أم القرى (مكة المكرمة)'), findsOneWidget);
  });

  testWidgets(
    'no overflow at narrow 360x640 viewport with maximum UI font scale',
    (tester) async {
      await _pumpWirdApp(
        tester,
        initialPrefs: const <String, Object>{
          'pref_ui_font_scale': AppConstants.maxUiFontScale,
          'pref_quran_font_scale': AppConstants.maxQuranFontScale,
        },
        surfaceSize: const Size(360, 640),
      );

      expect(tester.takeException(), isNull);

      for (final tab in const ['القرآن', 'الصلاة', 'الأذكار', 'الإعدادات']) {
        await tester.tap(find.text(tab));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      }
    },
  );

  testWidgets(
    'Quran player shows Hafs/Warsh reciters and downloads shows Tafsirs',
    (tester) async {
      await _pumpWirdApp(tester);

      await tester.tap(find.text('القرآن'));
      await tester.pumpAndSettle();

      await tester.tap(find.byTooltip('مشغل التلاوة'));
      await tester.pumpAndSettle();
      expect(find.text('مشغل التلاوة'), findsOneWidget);
      expect(find.text('محمود خليل الحصري'), findsAtLeastNWidgets(1));

      await tester.scrollUntilVisible(find.text('القارئ ياسين الجزائري'), 300);
      expect(find.text('القارئ ياسين الجزائري'), findsOneWidget);
      expect(find.text('عمر القزابري'), findsOneWidget);

      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();

      final downloadsChip = find.text('التفاسير والتنزيلات');
      await tester.ensureVisible(downloadsChip);
      await tester.tap(downloadsChip);
      await tester.pumpAndSettle();
      expect(find.text('التفسير الميسّر'), findsOneWidget);
      expect(find.text('مدمج دون إنترنت'), findsOneWidget);
      expect(find.text('تفسير السعدي'), findsOneWidget);
      expect(find.text('تفسير ابن كثير'), findsOneWidget);
    },
  );
}
