import 'dart:convert';
import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:wird/app/theme/wird_theme.dart';
import 'package:wird/core/database/app_database.dart';
import 'package:wird/core/errors/result.dart';
import 'package:wird/core/providers/core_providers.dart';
import 'package:wird/features/adhkar/domain/adhkar_entities.dart';
import 'package:wird/features/adhkar/presentation/adhkar_category_screen.dart';
import 'package:wird/features/adhkar/presentation/adhkar_providers.dart';
import 'package:wird/features/backup/data/backup_service.dart';
import 'package:wird/features/backup/domain/backup_entities.dart';
import 'package:wird/features/kids_corner/data/kids_repository.dart';
import 'package:wird/features/kids_corner/domain/kids_entities.dart';
import 'package:wird/features/kids_corner/presentation/kids_corner_screen.dart';
import 'package:wird/features/kids_corner/presentation/kids_providers.dart';
import 'package:wird/features/knowledge_library/data/library_repository.dart';
import 'package:wird/features/knowledge_library/domain/library_entities.dart';
import 'package:wird/features/knowledge_library/presentation/knowledge_library_screen.dart';
import 'package:wird/features/knowledge_library/presentation/library_providers.dart';
import 'package:wird/features/prayer_times/domain/prayer_entities.dart';
import 'package:wird/features/prayer_times/domain/prayer_repositories.dart';
import 'package:wird/features/prayer_times/presentation/prayer_providers.dart';
import 'package:wird/features/quran/domain/audio_entities.dart';
import 'package:wird/features/senior_mode/domain/arabic_tts_service.dart';
import 'package:wird/features/senior_mode/presentation/senior_home_screen.dart';
import 'package:wird/features/senior_mode/presentation/senior_mode_providers.dart';

final class _FakeArabicTtsService implements ArabicTtsService {
  _FakeArabicTtsService({required this.available});

  final bool available;
  int speakCalls = 0;
  int stopCalls = 0;

  @override
  Future<bool> isAvailable() async => available;

  @override
  Future<bool> speak(String text, {double rate = 0.9}) async {
    speakCalls++;
    return available;
  }

  @override
  Future<void> stop() async {
    stopCalls++;
  }

  @override
  void setOnComplete(void Function()? handler) {}
}

final class _NoopNotificationService implements AdhanNotificationService {
  @override
  Future<void> initialize() async {}

  @override
  Future<NotificationPermissionStatus> getPermissionStatus() async =>
      const NotificationPermissionStatus(
        notificationsGranted: false,
        exactAlarmsGranted: false,
      );

  @override
  Future<Result<NotificationPermissionStatus>> requestPermissions() async =>
      const Success<NotificationPermissionStatus>(
        NotificationPermissionStatus(
          notificationsGranted: false,
          exactAlarmsGranted: false,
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

Widget _rtlApp({
  required Widget child,
  double textScale = 1.4,
  Brightness brightness = Brightness.light,
}) {
  return MaterialApp(
    locale: const Locale('ar'),
    supportedLocales: const <Locale>[Locale('ar')],
    localizationsDelegates: GlobalMaterialLocalizations.delegates,
    theme: brightness == Brightness.dark ? WirdTheme.dark() : WirdTheme.light(),
    builder: (context, inner) => MediaQuery(
      data: MediaQuery.of(context)
          .copyWith(textScaler: TextScaler.linear(textScale)),
      child: Directionality(
        textDirection: TextDirection.rtl,
        child: inner ?? const SizedBox.shrink(),
      ),
    ),
    home: child,
  );
}

void main() {
  setUpAll(() async {
    await initializeDateFormatting('ar');
  });

  group('Phase 18 dataset mathematical integrity', () {
    test('seerah.json has complete chronological parts and lessons', () {
      final raw = File('assets/data/seerah.json').readAsStringSync();
      final parts = KnowledgeLibraryData.parseSeerah(raw);
      expect(parts.length, 5);
      final chapters = parts.expand((p) => p.chapters).toList();
      expect(chapters.length, 16);
      final lessons = chapters.expand((c) => c.lessons).toList();
      expect(lessons.length, 135);
      for (final lesson in lessons) {
        expect(lesson.title.trim(), isNotEmpty);
        expect(lesson.blocks, isNotEmpty);
      }
    });

    test('prophet_stories.json has 24 complete Arabic prophet stories', () {
      final raw = File('assets/data/prophet_stories.json').readAsStringSync();
      final prophets = KnowledgeLibraryData.parseProphetStories(raw);
      expect(prophets.length, 24);
      final totalChapters = prophets.fold<int>(
        0,
        (sum, p) => sum + p.chapters.length,
      );
      expect(totalChapters, 169);
      for (final p in prophets) {
        expect(p.nameAr.trim(), isNotEmpty);
        expect(p.summaryAr.trim(), isNotEmpty);
        expect(p.chapters, isNotEmpty);
        for (final ch in p.chapters) {
          expect(ch.titleAr.trim(), isNotEmpty);
          expect(ch.contentAr.trim(), isNotEmpty);
        }
      }
    });

    test(
      'merged salah_guide.json + fiqh.json covers Tahara, Salah, Siyam, Zakah',
      () {
        final salahRaw = File('assets/data/salah_guide.json')
            .readAsStringSync();
        final fiqhRaw = File('assets/data/fiqh.json').readAsStringSync();
        final categories = KnowledgeLibraryData.mergeWorshipFiqh(
          salahGuideJson: salahRaw,
          fiqhJson: fiqhRaw,
        );
        expect(categories.length, 18);
        expect(categories.take(4).map((c) => c.id).toList(), <String>[
          'tahara',
          'how-to-pray',
          'siyam',
          'zakah',
        ]);
        final allTopics = categories.expand((c) => c.topics).toList();
        expect(allTopics.length, 83);
        for (final t in allTopics) {
          expect(t.question.trim(), isNotEmpty);
          expect(t.intro.isNotEmpty || t.blocks.isNotEmpty, isTrue);
        }
      },
    );

    test(
      'Juz Amma metadata matches exact 37 surahs (78..114) from Tanzil seed',
      () {
        final seed = jsonDecode(
          File('assets/data/quran_seed.json').readAsStringSync(),
        ) as Map<String, dynamic>;
        final rawSurahs = (seed['surahs'] as List<dynamic>)
            .cast<Map<String, dynamic>>()
            .where((s) => (s['id'] as int) >= 78 && (s['id'] as int) <= 114)
            .toList();

        expect(rawSurahs.length, 37);
        expect(JuzAmmaSurahMeta.all.length, 37);
        for (var i = 0; i < 37; i++) {
          final expected = rawSurahs[i];
          final actual = JuzAmmaSurahMeta.all[i];
          expect(actual.id, expected['id']);
          expect(actual.nameAr, expected['nameAr']);
          expect(actual.ayahCount, expected['count']);
          expect(actual.startPage, expected['startPage']);
        }
      },
    );

    test('Kids Muallim catalog URLs are valid and disjoint from 34-reciter catalog', () {
      final mainIds = QuranReciter.catalog.map((r) => r.id).toSet();
      expect(mainIds.length, 34);
      expect(KidsMuallimCatalog.reciters.length, 3);
      for (final r in KidsMuallimCatalog.reciters) {
        expect(mainIds.contains(r.id), isFalse);
        expect(r.surahUrl(78), endsWith('/078.mp3'));
        expect(r.surahUrl(114), endsWith('/114.mp3'));
        expect(Uri.parse(r.surahUrl(78)).scheme, 'https');
      }
    });
  });

  group('Kids stars/badges & Backup/Restore round-trip', () {
    test(
      'stars, multi-tap adhkar, badges, and reset work accurately',
      () async {
        SharedPreferences.setMockInitialValues(<String, Object>{});
        final prefs = await SharedPreferences.getInstance();
        final container = ProviderContainer(
          overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
        );
        addTearDown(container.dispose);

        final notifier = container.read(kidsProgressProvider.notifier);
        expect(container.read(kidsProgressProvider).totalStars, 0);
        expect(container.read(kidsProgressProvider).unlockedBadges, isEmpty);

        await notifier.toggleSurahCompleted(114);
        await notifier.toggleSurahCompleted(113);
        await notifier.toggleSurahCompleted(112);
        var state = container.read(kidsProgressProvider);
        expect(state.totalStars, 30);
        expect(
          state.unlockedBadges.map((b) => b.id),
          containsAll(<String>['first_star', 'young_reciter']),
        );

        final tasbih = KidDhikr.all.firstWhere((d) => d.id == 'tasbih_short');
        expect(await notifier.tapDhikr(tasbih), isFalse);
        expect(await notifier.tapDhikr(tasbih), isFalse);
        expect(await notifier.tapDhikr(tasbih), isTrue);

        for (final d
            in KidDhikr.all.where((d) => d.id != 'tasbih_short').take(4)) {
          await notifier.tapDhikr(d);
        }
        state = container.read(kidsProgressProvider);
        expect(state.completedDhikrIds.length, 5);
        expect(state.totalStars, 40);
        expect(state.unlockedBadges.map((b) => b.id), contains('dhikr_friend'));

        // Reset adhkar keeps surahs intact.
        await notifier.resetDhikrCounts();
        state = container.read(kidsProgressProvider);
        expect(state.completedDhikrIds, isEmpty);
        expect(state.completedSurahIds.length, 3);
        expect(state.totalStars, 30);
      },
    );

    test(
      'BackupService preserves Senior Mode, Kids progress, and Library state',
      () async {
        SharedPreferences.setMockInitialValues(<String, Object>{});
        final srcPrefs = await SharedPreferences.getInstance();
        final srcDb = AppDatabase(NativeDatabase.memory());
        addTearDown(srcDb.close);

        await srcPrefs.setBool(SeniorModeNotifier.storageKey, true);
        await KidsRepository(srcPrefs).saveProgress(
          const KidsProgress(
            completedSurahIds: <int>{112, 113, 114},
            completedDhikrIds: <String>{'sleep'},
            dhikrTapCounts: <String, int>{'sleep': 1},
          ),
        );
        final libRepo = LibraryRepository(srcPrefs);
        await libRepo.saveFavorites(<String>{'seerah:best', 'prophet:adam'});
        await libRepo.saveLastSeerahChapterId('best');

        final exportRes = await BackupService(
          db: srcDb,
          prefs: srcPrefs,
        ).exportJson();
        expect(exportRes.isSuccess, isTrue);

        final decoded = BackupCodec.decodeAndValidate(exportRes.valueOrNull!);
        expect(decoded.isSuccess, isTrue);

        SharedPreferences.setMockInitialValues(<String, Object>{});
        final dstPrefs = await SharedPreferences.getInstance();
        final dstDb = AppDatabase(NativeDatabase.memory());
        addTearDown(dstDb.close);

        final restoreRes = await BackupService(
          db: dstDb,
          prefs: dstPrefs,
        ).restore(decoded.valueOrNull!);
        expect(restoreRes.isSuccess, isTrue);

        expect(dstPrefs.getBool(SeniorModeNotifier.storageKey), isTrue);
        final restoredKids = KidsRepository(dstPrefs).loadProgress();
        expect(restoredKids.completedSurahIds, <int>{112, 113, 114});
        expect(restoredKids.totalStars, 32);

        final restoredLib = LibraryRepository(dstPrefs);
        expect(restoredLib.loadFavorites(), <String>{
          'prophet:adam',
          'seerah:best',
        });
        expect(restoredLib.loadLastSeerahChapterId(), 'best');
      },
    );
  });

  group('Senior Mode, missing TTS, and 360x640 (1.4x) overflow checks', () {
    testWidgets('SeniorHomeScreen renders 4 large buttons and exits cleanly', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(360, 640);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      SharedPreferences.setMockInitialValues(<String, Object>{
        SeniorModeNotifier.storageKey: true,
      });
      final prefs = await SharedPreferences.getInstance();
      final now = DateTime(2026, 12, 27, 10);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            sharedPreferencesProvider.overrideWithValue(prefs),
            clockProvider.overrideWith((_) => Stream.value(now)),
            adhanNotificationServiceProvider.overrideWithValue(
              _NoopNotificationService(),
            ),
          ],
          child: _rtlApp(child: const SeniorHomeScreen()),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('القرآن الكريم'), findsOneWidget);
      expect(find.text('مواقيت الصلاة'), findsOneWidget);
      expect(find.text('الأذكار'), findsOneWidget);
      expect(find.text('القبلة'), findsOneWidget);
      expect(find.text('العودة للوضع العادي'), findsOneWidget);
      expect(tester.takeException(), isNull);

      await tester.ensureVisible(find.text('العودة للوضع العادي'));
      await tester.tap(find.text('العودة للوضع العادي'));
      await tester.pumpAndSettle();
      expect(prefs.getBool(SeniorModeNotifier.storageKey), isFalse);
    });

    testWidgets('SeniorHomeScreen renders cleanly in dark mode at 360x640', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(360, 640);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      SharedPreferences.setMockInitialValues(<String, Object>{
        SeniorModeNotifier.storageKey: true,
      });
      final prefs = await SharedPreferences.getInstance();
      final now = DateTime(2026, 12, 27, 10);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            sharedPreferencesProvider.overrideWithValue(prefs),
            clockProvider.overrideWith((_) => Stream.value(now)),
            adhanNotificationServiceProvider.overrideWithValue(
              _NoopNotificationService(),
            ),
          ],
          child: _rtlApp(
            brightness: Brightness.dark,
            child: const SeniorHomeScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('القرآن الكريم'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('AdhkarCategoryScreen handles missing Arabic TTS safely', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(360, 640);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      SharedPreferences.setMockInitialValues(<String, Object>{
        SeniorModeNotifier.storageKey: true,
      });
      final prefs = await SharedPreferences.getInstance();
      final fakeTts = _FakeArabicTtsService(available: false);
      const sample = AdhkarItemModel(
        id: 1,
        categoryId: 1,
        categoryTitleAr: 'أذكار الصباح',
        contentAr: 'سُبْحَانَ اللَّهِ وَبِحَمْدِهِ',
        targetCount: 3,
        currentCount: 0,
        referenceAr: 'رواه مسلم',
        virtueAr: '',
        isFavorite: false,
        sortOrder: 1,
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            sharedPreferencesProvider.overrideWithValue(prefs),
            arabicTtsServiceProvider.overrideWithValue(fakeTts),
            adhkarItemsProvider(1).overrideWith((_) => Stream.value([sample])),
          ],
          child: _rtlApp(
            child: const AdhkarCategoryScreen(
              categoryId: 1,
              titleAr: 'أذكار الصباح',
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final ttsBtn = find.byIcon(Icons.volume_off_outlined);
      expect(ttsBtn, findsOneWidget);
      await tester.ensureVisible(ttsBtn);
      await tester.tap(ttsBtn);
      await tester.pumpAndSettle();

      expect(
        find.textContaining('محرك النطق العربي غير مثبّت'),
        findsOneWidget,
      );
      expect(fakeTts.speakCalls, 0);
      expect(tester.takeException(), isNull);
    });

    testWidgets('KidsCornerScreen renders both tabs cleanly at 360x640 1.4x', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(360, 640);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      SharedPreferences.setMockInitialValues(<String, Object>{});
      final prefs = await SharedPreferences.getInstance();

      await tester.pumpWidget(
        ProviderScope(
          overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
          child: _rtlApp(child: const KidsCornerScreen()),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('ركن الطفل المسلم'), findsOneWidget);
      expect(find.text('سورة النبإ'), findsOneWidget);
      expect(tester.takeException(), isNull);

      await tester.tap(find.text('أذكار الطفل'));
      await tester.pumpAndSettle();
      expect(find.text('دعاء قبل النوم'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets(
      'KnowledgeLibraryScreen renders all 3 tabs cleanly at 360x640 1.4x',
      (tester) async {
        tester.view.physicalSize = const Size(360, 640);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        SharedPreferences.setMockInitialValues(<String, Object>{});
        final prefs = await SharedPreferences.getInstance();
        final data = KnowledgeLibraryData(
          seerahParts: KnowledgeLibraryData.parseSeerah(
            File('assets/data/seerah.json').readAsStringSync(),
          ),
          prophets: KnowledgeLibraryData.parseProphetStories(
            File('assets/data/prophet_stories.json').readAsStringSync(),
          ),
          fiqhCategories: KnowledgeLibraryData.mergeWorshipFiqh(
            salahGuideJson: File('assets/data/salah_guide.json')
                .readAsStringSync(),
            fiqhJson: File('assets/data/fiqh.json').readAsStringSync(),
          ),
        );

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              sharedPreferencesProvider.overrideWithValue(prefs),
              knowledgeLibraryDataProvider.overrideWith((_) async => data),
            ],
            child: _rtlApp(child: const KnowledgeLibraryScreen()),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('المكتبة المعرفية'), findsOneWidget);
        expect(tester.takeException(), isNull);

        await tester.ensureVisible(find.text('قصص الأنبياء'));
        await tester.tap(find.text('قصص الأنبياء'));
        await tester.pumpAndSettle();
        expect(find.text('آدم عليه السلام'), findsOneWidget);
        expect(tester.takeException(), isNull);

        await tester.ensureVisible(find.text('فقه العبادات (س/ج)'));
        await tester.tap(find.text('فقه العبادات (س/ج)'));
        await tester.pumpAndSettle();
        expect(find.text('الطهارة'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );
  });
}
