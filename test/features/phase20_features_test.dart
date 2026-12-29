import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/data/latest_all.dart' as tz_data;
import 'package:wird/app/theme/wird_design_tokens.dart';
import 'package:wird/app/theme/wird_theme.dart';
import 'package:wird/core/constants/app_constants.dart';
import 'package:wird/core/database/app_database.dart';
import 'package:wird/core/errors/failures.dart';
import 'package:wird/core/errors/result.dart';
import 'package:wird/core/providers/core_providers.dart';
import 'package:wird/core/storage/user_preferences.dart';
import 'package:wird/core/widgets/shimmer_box.dart';
import 'package:wird/core/widgets/state_views.dart';
import 'package:wird/features/backup/data/backup_service.dart';
import 'package:wird/features/backup/domain/backup_entities.dart';
import 'package:wird/features/hadith/domain/hadith_entities.dart';
import 'package:wird/features/hadith/presentation/hadith_providers.dart';
import 'package:wird/features/home/domain/home_layout.dart';
import 'package:wird/features/home/domain/time_aware_card.dart';
import 'package:wird/features/home/domain/tools_catalog.dart';
import 'package:wird/features/home/presentation/home_screen.dart';
import 'package:wird/features/home/presentation/recent_tools_provider.dart';
import 'package:wird/features/prayer_times/domain/prayer_calculator.dart';
import 'package:wird/features/prayer_times/domain/prayer_entities.dart';
import 'package:wird/features/prayer_times/domain/prayer_repositories.dart';
import 'package:wird/features/prayer_times/presentation/prayer_providers.dart';
import 'package:wird/features/prayer_times/presentation/prayer_times_screen.dart';
import 'package:wird/features/quran/domain/audio_entities.dart';
import 'package:wird/features/quran/domain/quran_entities.dart';
import 'package:wird/features/quran/domain/quran_repository.dart';
import 'package:wird/features/quran/presentation/quran_mini_player.dart';
import 'package:wird/features/quran/presentation/quran_providers.dart';
import 'package:wird/features/quran/presentation/tafsir_audio_providers.dart';
import 'package:wird/features/universal_search/presentation/universal_search_screen.dart';

final class _NoopNotificationService implements AdhanNotificationService {
  @override
  Future<void> initialize() async {}

  @override
  Future<NotificationPermissionStatus> getPermissionStatus() async =>
      const NotificationPermissionStatus(
        notificationsGranted: true,
        exactAlarmsGranted: true,
      );

  @override
  Future<Result<NotificationPermissionStatus>> requestPermissions() async =>
      const Success<NotificationPermissionStatus>(
        NotificationPermissionStatus(
          notificationsGranted: true,
          exactAlarmsGranted: true,
        ),
      );

  @override
  Future<Result<int>> scheduleRollingPrayers({
    required List<DailyPrayerSchedule> schedules,
    required PrayerSettings settings,
    required DateTime now,
    bool useArabicDigits = false,
    int hijriOffsetDays = 0,
  }) async => const Success<int>(0);

  @override
  Future<void> cancelAll() async {}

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

final class _EmptyQuranRepository implements QuranRepository {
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
  }) async => const Success<List<SurahInfo>>(<SurahInfo>[]);

  @override
  Future<Result<MushafPageData>> getPage(
    int pageNumber, {
    QuranRiwayah riwayah = QuranRiwayah.hafs,
  }) async => Success<MushafPageData>(
    MushafPageData(
      pageNumber: pageNumber,
      juzNumber: 1,
      hizbNumber: 1,
      ayahs: const <AyahEntry>[],
      surahHeaders: const <int, SurahInfo>{},
    ),
  );

  @override
  Future<Result<List<AyahEntry>>> getSurahAyahs(
    int surahId, {
    QuranRiwayah riwayah = QuranRiwayah.hafs,
  }) async => const Success<List<AyahEntry>>(<AyahEntry>[]);

  @override
  Future<Result<List<JuzSummary>>> getJuzList({
    QuranRiwayah riwayah = QuranRiwayah.hafs,
  }) async => const Success<List<JuzSummary>>(<JuzSummary>[]);

  @override
  Future<Result<List<HizbSummary>>> getHizbList({
    QuranRiwayah riwayah = QuranRiwayah.hafs,
  }) async => const Success<List<HizbSummary>>(<HizbSummary>[]);

  @override
  Future<Result<List<HizbQuarterSummary>>> getHizbQuarterList({
    QuranRiwayah riwayah = QuranRiwayah.hafs,
  }) async => const Success<List<HizbQuarterSummary>>(<HizbQuarterSummary>[]);

  @override
  Future<Result<AyahEntry>> getAyahLocation({
    required int surahId,
    required int ayahNumber,
    QuranRiwayah riwayah = QuranRiwayah.hafs,
  }) async => const Err<AyahEntry>(StorageFailure(message: 'آية غير متاحة.'));

  @override
  Future<Result<List<QuranSearchHit>>> searchAyahs(
    String query, {
    QuranRiwayah riwayah = QuranRiwayah.hafs,
  }) async => const Success<List<QuranSearchHit>>(<QuranSearchHit>[]);

  @override
  Stream<List<QuranBookmark>> watchBookmarks() =>
      Stream<List<QuranBookmark>>.value(const <QuranBookmark>[]);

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

DailyPrayerSchedule _fixedSchedule(DateTime date) {
  final day = DateTime(date.year, date.month, date.day);
  return DailyPrayerSchedule(
    date: day,
    location: PrayerLocation.defaultAlgiers,
    times: <PrayerType, DateTime>{
      PrayerType.fajr: day.add(const Duration(hours: 6)),
      PrayerType.sunrise: day.add(const Duration(hours: 7, minutes: 30)),
      PrayerType.dhuhr: day.add(const Duration(hours: 12, minutes: 45)),
      PrayerType.asr: day.add(const Duration(hours: 15, minutes: 30)),
      PrayerType.maghrib: day.add(const Duration(hours: 17, minutes: 45)),
      PrayerType.isha: day.add(const Duration(hours: 19, minutes: 15)),
    },
    tomorrowFajr: day.add(const Duration(days: 1, hours: 6)),
  );
}

const QuranAudioSnapshot _activeSnapshot = QuranAudioSnapshot(
  isActive: true,
  isPlaying: true,
  surahId: 18,
  surahNameAr: 'الكهف',
  totalAyahs: 110,
  position: Duration(seconds: 42),
  duration: Duration(minutes: 28),
);

Widget _rtlTestApp({
  required List<dynamic> overrides,
  required Widget child,
  double textScale = 1.4,
  Brightness brightness = Brightness.light,
}) {
  return ProviderScope(
    overrides: overrides.cast(),
    child: MaterialApp(
      locale: const Locale('ar'),
      supportedLocales: const <Locale>[Locale('ar')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      theme: brightness == Brightness.dark
          ? WirdTheme.dark()
          : WirdTheme.light(),
      builder: (context, inner) => MediaQuery(
        data: MediaQuery.of(context)
            .copyWith(textScaler: TextScaler.linear(textScale)),
        child: Directionality(
          textDirection: TextDirection.rtl,
          child: inner ?? const SizedBox.shrink(),
        ),
      ),
      home: child,
    ),
  );
}

void main() {
  setUpAll(() async {
    tz_data.initializeTimeZones();
    await initializeDateFormatting('ar');
  });

  group('Phase 20: Dynamic Sky Prayer Header', () {
    test('resolves all 6 sky periods accurately across the day', () {
      final day = DateTime(2026, 12, 27);
      final schedule = _fixedSchedule(day);

      expect(
        DynamicSkyHeader.resolvePeriod(
          schedule,
          day.add(const Duration(hours: 6, minutes: 30)),
        ),
        PrayerSkyPeriod.fajr,
      );
      expect(
        DynamicSkyHeader.resolvePeriod(
          schedule,
          day.add(const Duration(hours: 9)),
        ),
        PrayerSkyPeriod.sunrise,
      );
      expect(
        DynamicSkyHeader.resolvePeriod(
          schedule,
          day.add(const Duration(hours: 13, minutes: 30)),
        ),
        PrayerSkyPeriod.dhuhr,
      );
      expect(
        DynamicSkyHeader.resolvePeriod(
          schedule,
          day.add(const Duration(hours: 16)),
        ),
        PrayerSkyPeriod.asr,
      );
      expect(
        DynamicSkyHeader.resolvePeriod(
          schedule,
          day.add(const Duration(hours: 18, minutes: 10)),
        ),
        PrayerSkyPeriod.maghrib,
      );
      expect(
        DynamicSkyHeader.resolvePeriod(
          schedule,
          day.add(const Duration(hours: 21)),
        ),
        PrayerSkyPeriod.isha,
      );
      expect(
        DynamicSkyHeader.resolvePeriod(
          schedule,
          day.add(const Duration(hours: 3)),
        ),
        PrayerSkyPeriod.isha,
      );
    });

    test('guarantees WCAG AA contrast (>= 4.5) in Light & Dark modes', () {
      for (final brightness in Brightness.values) {
        for (final period in PrayerSkyPeriod.values) {
          final palette = DynamicSkyHeader.paletteFor(
            period,
            brightness: brightness,
          );
          final startContrast = WirdTheme.contrastRatio(
            palette.foreground,
            palette.start,
          );
          final endContrast = WirdTheme.contrastRatio(
            palette.foreground,
            palette.end,
          );
          expect(
            startContrast,
            greaterThanOrEqualTo(4.5),
            reason: '$period ($brightness) start contrast was $startContrast',
          );
          expect(
            endContrast,
            greaterThanOrEqualTo(4.5),
            reason: '$period ($brightness) end contrast was $endContrast',
          );
        }
      }
    });
  });

  group('Phase 20: Time-Aware Smart Card', () {
    test('resolves all contextual windows including Friday priority', () {
      // 2026-12-25 is a Friday.
      final friday = DateTime(2026, 12, 25);
      final fridaySchedule = _fixedSchedule(friday);

      final fridayMorning = TimeAwareSmartCard.resolve(
        schedule: fridaySchedule,
        now: friday.add(const Duration(hours: 9)),
      );
      expect(fridayMorning.tagAr, 'سُنّة الجمعة');
      expect(fridayMorning.route, contains('surah=18'));

      // After Maghrib on Friday falls into night card (Surah Al-Mulk).
      final fridayNight = TimeAwareSmartCard.resolve(
        schedule: fridaySchedule,
        now: friday.add(const Duration(hours: 20)),
      );
      expect(fridayNight.tagAr, 'ورد الليل');
      expect(fridayNight.route, contains('surah=67'));

      // Regular Sunday (2026-12-27) windows.
      final sunday = DateTime(2026, 12, 27);
      final sunSchedule = _fixedSchedule(sunday);

      expect(
        TimeAwareSmartCard.resolve(
          schedule: sunSchedule,
          now: sunday.add(const Duration(hours: 7)),
        ).titleAr,
        contains('أذكار الصباح'),
      );
      expect(
        TimeAwareSmartCard.resolve(
          schedule: sunSchedule,
          now: sunday.add(const Duration(hours: 13)),
        ).actionLabelAr,
        'فتح الختمة',
      );
      expect(
        TimeAwareSmartCard.resolve(
          schedule: sunSchedule,
          now: sunday.add(const Duration(hours: 16)),
        ).titleAr,
        'أذكار المساء',
      );
      expect(
        TimeAwareSmartCard.resolve(
          schedule: sunSchedule,
          now: sunday.add(const Duration(hours: 22)),
        ).route,
        contains('surah=67'),
      );
    });
  });

  group('Phase 20: Recent Tools & Preferences Backup/Restore', () {
    test(
      'deduplicates, caps at 4, persists, and ignores unknown IDs',
      () async {
        SharedPreferences.setMockInitialValues(<String, Object>{});
        final prefs = await SharedPreferences.getInstance();
        final container = ProviderContainer(
          overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
        );
        addTearDown(container.dispose);

        final notifier = container.read(recentToolsProvider.notifier);
        await notifier.recordOpen('invalid_unknown_id');
        expect(container.read(recentToolsProvider), isEmpty);

        await notifier.recordOpen('zakat');
        await notifier.recordOpen('qada');
        await notifier.recordOpen('ramadan');
        await notifier.recordOpen('khatmah');
        await notifier.recordOpen('live_radio');
        await notifier.recordOpen('qada'); // move existing to front

        final ids = container.read(recentToolsProvider);
        expect(ids, hasLength(4));
        expect(ids, <String>['qada', 'live_radio', 'khatmah', 'ramadan']);
        expect(prefs.getStringList(RecentToolsNotifier.storageKey), <String>[
          'qada',
          'live_radio',
          'khatmah',
          'ramadan',
        ]);
      },
    );

    test('Backup/Restore round-trip preserves recent tools, dynamic color, and haptics', () async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final sourcePrefs = await SharedPreferences.getInstance();
      final sourceDb = AppDatabase(NativeDatabase.memory());
      addTearDown(sourceDb.close);

      await sourcePrefs.setStringList(RecentToolsNotifier.storageKey, <String>[
        'zakat',
        'ramadan',
      ]);
      final sourceContainer = ProviderContainer(
        overrides: [sharedPreferencesProvider.overrideWithValue(sourcePrefs)],
      );
      addTearDown(sourceContainer.dispose);
      await sourceContainer
          .read(userPreferencesProvider.notifier)
          .setUseDynamicColor(enabled: true);
      await sourceContainer
          .read(userPreferencesProvider.notifier)
          .setHapticsEnabled(enabled: false);

      final service = BackupService(db: sourceDb, prefs: sourcePrefs);
      final exported = await service.exportJson(
        exportedAt: DateTime(2026, 12, 27, 10),
      );
      expect(exported.isSuccess, isTrue);
      final payloadJson = exported.valueOrNull!;

      // Restore into fresh container + DB.
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final targetPrefs = await SharedPreferences.getInstance();
      final targetDb = AppDatabase(NativeDatabase.memory());
      addTearDown(targetDb.close);
      final restoreService = BackupService(db: targetDb, prefs: targetPrefs);

      final preview = BackupCodec.decodeAndValidate(payloadJson);
      expect(preview.isSuccess, isTrue);
      final restored = await restoreService.restore(preview.valueOrNull!);
      expect(restored.isSuccess, isTrue);

      final targetContainer = ProviderContainer(
        overrides: [sharedPreferencesProvider.overrideWithValue(targetPrefs)],
      );
      addTearDown(targetContainer.dispose);

      expect(
        targetContainer.read(userPreferencesProvider).useDynamicColor,
        isTrue,
      );
      expect(
        targetContainer.read(userPreferencesProvider).hapticsEnabled,
        isFalse,
      );
      expect(targetContainer.read(recentToolsProvider), <String>[
        'zakat',
        'ramadan',
      ]);
    });

    test('HomeLayout includes smartContext card and ToolsCatalog covers 4 categories', () {
      expect(HomeCardId.values, contains(HomeCardId.smartContext));
      expect(ToolsCatalog.all.length, greaterThanOrEqualTo(20));
      for (final cat in ToolCategory.values) {
        expect(ToolsCatalog.byCategory(cat), isNotEmpty);
      }
      expect(AppConstants.appVersion, '4.0.0');
    });
  });

  group(
    'Phase 20: Universal Search & Responsive 360x640 1.4x Overflow Checks',
    () {
      testWidgets(
        'UniversalSearchScreen searches tools, surahs, hadiths, adhkar, reciters, radio & shows empty state',
        (tester) async {
          tester.view.physicalSize = const Size(360, 640);
          tester.view.devicePixelRatio = 1.0;
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);

          SharedPreferences.setMockInitialValues(<String, Object>{});
          final prefs = await SharedPreferences.getInstance();
          const sampleHadith = NawawiHadith(
            id: 1,
            title: 'الأعمال بالنيات',
            text: 'إنما الأعمال بالنيات وإنما لكل امرئ ما نوى',
            narrator: 'عمر بن الخطاب',
            source: 'متفق عليه',
            explanation: 'أصل عظيم في الإخلاص',
            benefits: <String>['أهمية النية'],
          );

          await tester.pumpWidget(
            _rtlTestApp(
              overrides: [
                sharedPreferencesProvider.overrideWithValue(prefs),
                quranRepositoryProvider.overrideWithValue(
                  _EmptyQuranRepository(),
                ),
                nawawiHadithsProvider.overrideWith(
                  (ref) async => const <NawawiHadith>[sampleHadith],
                ),
                searchableAdhkarProvider.overrideWith(
                  (ref) async => const <SearchableDhikr>[
                    SearchableDhikr(
                      categoryId: 1,
                      categoryTitleAr: 'أذكار الصباح',
                      textAr: 'أصبحنا وأصبح الملك لله والحمد لله',
                    ),
                  ],
                ),
              ],
              child: const UniversalSearchScreen(),
            ),
          );
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);

          // Search tool: الزكاة
          await tester.enterText(find.byType(TextField), 'الزكاة');
          await tester.pumpAndSettle();
          expect(find.textContaining('الزكاة'), findsWidgets);
          expect(tester.takeException(), isNull);

          // Search surah: الكهف
          await tester.enterText(find.byType(TextField), 'الكهف');
          await tester.pumpAndSettle();
          expect(find.textContaining('الكهف'), findsWidgets);

          // Search hadith: بالنيات
          await tester.enterText(find.byType(TextField), 'بالنيات');
          await tester.pumpAndSettle();
          expect(find.text('الأعمال بالنيات'), findsOneWidget);

          // Search dhikr: الملك لله
          await tester.enterText(find.byType(TextField), 'الملك لله');
          await tester.pumpAndSettle();
          expect(find.textContaining('أذكار الصباح'), findsWidgets);

          // Search reciter: المنشاوي
          await tester.enterText(find.byType(TextField), 'المنشاوي');
          await tester.pumpAndSettle();
          expect(find.textContaining('المنشاوي'), findsWidgets);

          // Search radio: مكة
          await tester.enterText(find.byType(TextField), 'مكة');
          await tester.pumpAndSettle();
          expect(find.textContaining('مكة'), findsWidgets);

          // Nonsense query shows EmptyStateWidget
          await tester.enterText(find.byType(TextField), 'xyzzy999qqq');
          await tester.pumpAndSettle();
          expect(find.byType(EmptyStateWidget), findsOneWidget);
          expect(tester.takeException(), isNull);
        },
      );

      testWidgets(
        'HomeScreen & PrayerTimesScreen render with active QuranMiniPlayer at 360x640 1.4x with zero overflow',
        (tester) async {
          tester.view.physicalSize = const Size(360, 640);
          tester.view.devicePixelRatio = 1.0;
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);

          SharedPreferences.setMockInitialValues(<String, Object>{});
          final prefs = await SharedPreferences.getInstance();
          final db = AppDatabase(NativeDatabase.memory());
          addTearDown(db.close);

          final overrides = [
            sharedPreferencesProvider.overrideWithValue(prefs),
            appDatabaseProvider.overrideWithValue(db),
            adhanNotificationServiceProvider.overrideWithValue(
              _NoopNotificationService(),
            ),
            audioSnapshotProvider.overrideWith(
              (ref) => Stream<QuranAudioSnapshot>.value(_activeSnapshot),
            ),
            clockProvider.overrideWith(
              (ref) => Stream<DateTime>.value(DateTime(2026, 12, 27, 10, 30)),
            ),
            isOnlineProvider.overrideWith((ref) => Stream<bool>.value(false)),
            quranRepositoryProvider.overrideWithValue(_EmptyQuranRepository()),
          ];

          await tester.pumpWidget(
            _rtlTestApp(
              overrides: overrides,
              child: const Scaffold(
                body: Column(
                  children: [
                    Expanded(child: HomeScreen()),
                    QuranMiniPlayer(),
                  ],
                ),
              ),
            ),
          );
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 200));
          expect(find.byType(QuranMiniPlayer), findsOneWidget);
          expect(find.textContaining('الكهف'), findsWidgets);
          expect(tester.takeException(), isNull);

          await tester.pumpWidget(
            _rtlTestApp(
              overrides: overrides,
              child: const Scaffold(
                body: Column(
                  children: [
                    Expanded(child: PrayerTimesScreen()),
                    QuranMiniPlayer(),
                  ],
                ),
              ),
            ),
          );
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 200));
          expect(find.textContaining('الصلاة القادمة'), findsOneWidget);
          expect(tester.takeException(), isNull);

          // RTL swipe left moves to tomorrow and reveals reset-to-today chip.
          await tester.fling(
            find.byType(ListView).first,
            const Offset(-220, 0),
            900,
          );
          await tester.pump(const Duration(milliseconds: 300));
          expect(find.textContaining('عرض مواقيت غداً'), findsOneWidget);
          expect(tester.takeException(), isNull);
        },
      );

      testWidgets(
        'EmptyStateWidget & ShimmerListSkeleton respect Reduce Motion with zero overflow',
        (tester) async {
          tester.view.physicalSize = const Size(360, 640);
          tester.view.devicePixelRatio = 1.0;
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);

          await tester.pumpWidget(
            MaterialApp(
              theme: WirdTheme.dark(),
              builder: (context, inner) => MediaQuery(
                data: MediaQuery.of(context).copyWith(
                  disableAnimations: true,
                  textScaler: const TextScaler.linear(1.4),
                ),
                child: Directionality(
                  textDirection: TextDirection.rtl,
                  child: inner ?? const SizedBox.shrink(),
                ),
              ),
              home: Scaffold(
                body: Column(
                  children: [
                    const Expanded(child: ShimmerListSkeleton(itemCount: 3)),
                    Expanded(
                      child: EmptyStateWidget(
                        icon: Icons.search_off_rounded,
                        title: 'لا توجد نتائج',
                        subtitle: 'جرّب عبارة أخرى أو تحقق من الإملاء.',
                        actionLabel: 'مسح البحث',
                        onAction: () {},
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
          await tester.pump();
          expect(find.text('لا توجد نتائج'), findsOneWidget);
          expect(find.text('مسح البحث'), findsOneWidget);
          expect(tester.takeException(), isNull);
        },
      );

      test('PrayerCalculator produces non-null schedules for dynamic sky & swipe day offset', () {
        const calc = PrayerCalculator();
        const loc = PrayerLocation.defaultAlgiers;
        final today = calc.calculateDay(
          date: DateTime(2026, 12, 27),
          location: loc,
          method: CalculationMethodId.algeria,
          madhab: MadhabPreference.shafi,
        );
        final period = DynamicSkyHeader.resolvePeriod(
          today,
          today.timeOf(PrayerType.dhuhr).add(const Duration(minutes: 5)),
        );
        expect(period, PrayerSkyPeriod.dhuhr);
      });
    },
  );
}
