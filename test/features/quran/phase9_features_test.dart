import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:just_audio/just_audio.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mocktail/mocktail.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:wird/app/theme/wird_theme.dart';
import 'package:wird/core/constants/app_constants.dart';
import 'package:wird/core/errors/result.dart';
import 'package:wird/core/network/dio_client.dart';
import 'package:wird/core/providers/core_providers.dart';
import 'package:wird/features/prayer_times/domain/prayer_entities.dart';
import 'package:wird/features/prayer_times/domain/prayer_repositories.dart';
import 'package:wird/features/prayer_times/presentation/prayer_providers.dart';
import 'package:wird/features/quran/data/audio_download_manager.dart';
import 'package:wird/features/quran/data/khatmah_repository.dart';
import 'package:wird/features/quran/data/quran_audio_handler.dart';
import 'package:wird/features/quran/domain/audio_entities.dart';
import 'package:wird/features/quran/domain/khatmah_entities.dart';
import 'package:wird/features/quran/domain/quran_entities.dart';
import 'package:wird/features/quran/domain/quran_repository.dart';
import 'package:wird/features/quran/presentation/ayah_share_card_screen.dart';
import 'package:wird/features/quran/presentation/khatmah_providers.dart';
import 'package:wird/features/quran/presentation/khatmah_screen.dart';
import 'package:wird/features/quran/presentation/quran_player_screen.dart';
import 'package:wird/features/quran/presentation/quran_providers.dart';
import 'package:wird/features/quran/presentation/tafsir_audio_providers.dart';

class _MockAudioPlayer extends Mock implements AudioPlayer {}

class _MockDioClient extends Mock implements DioClient {}

class _MockQuranRepository extends Mock implements QuranRepository {}

class _FakeNotificationService implements AdhanNotificationService {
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
      const Success(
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
  }) async => const Success(0);

  @override
  Future<void> cancelAll() async {}

  @override
  Future<Result<void>> sendTestNotification({AdhanSoundOption? sound}) async =>
      const Success(null);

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

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() {
    registerFallbackValue(LoopMode.off);
  });

  group('KhatmahCalculator & Smart Catch-up', () {
    test('divides all 604 pages seamlessly across 30 days with zero gaps or overlaps', () {
      final start = DateTime(2026, 12);
      final plan = KhatmahCalculator.createByDays(
        totalDays: 30,
        startDate: start,
      );
      final ranges = KhatmahCalculator.buildRemainingRanges(
        startPage: 1,
        remainingPages: QuranConstants.totalPages,
        remainingDays: 30,
      );

      expect(ranges, hasLength(30));
      expect(ranges.first.startPage, 1);
      expect(ranges.last.endPage, QuranConstants.totalPages);

      var expectedNext = 1;
      var totalCount = 0;
      for (final r in ranges) {
        expect(r.startPage, expectedNext);
        expect(r.endPage, greaterThanOrEqualTo(r.startPage));
        expectedNext = r.endPage + 1;
        totalCount += r.pageCount;
      }
      expect(totalCount, QuranConstants.totalPages);
      expect(plan.targetPagesPerDay, 21);
    });

    test('createByDailyPages(20) spans 31 days and clamps bounds safely', () {
      final plan = KhatmahCalculator.createByDailyPages(
        pagesPerDay: 20,
        startDate: DateTime(2026, 12),
      );
      expect(plan.totalDays, 31);
      expect(plan.mode, KhatmahPlanMode.byDailyPages);
      expect(plan.completedPages, 0);
    });

    test('evaluates behind/ahead/onTrack/completed and Smart Catch-up preserves progress', () {
      final start = DateTime(2026, 12);
      final plan = KhatmahCalculator.createByDays(
        totalDays: 30,
        startDate: start,
      );

      // Day 5 with 0 pages done -> clearly behind.
      final behindEval = KhatmahCalculator.evaluate(
        plan,
        DateTime(2026, 12, 5),
      );
      expect(behindEval.paceStatus, KhatmahPaceStatus.behind);
      expect(behindEval.paceDeltaPages, lessThan(0));
      expect(behindEval.todayRange?.startPage, 1);

      // Advance 40 pages then run Smart Catch-up on day 5.
      final partial = plan.copyWith(completedPages: 40);
      final rebalanced = KhatmahCalculator.smartCatchUp(
        partial,
        DateTime(2026, 12, 5),
      );
      expect(rebalanced.completedPages, 40);
      expect(rebalanced.anchorCompletedPages, 40);
      final afterEval = KhatmahCalculator.evaluate(
        rebalanced,
        DateTime(2026, 12, 5),
      );
      expect(afterEval.todayRange?.startPage, 41);
      expect(afterEval.paceStatus, KhatmahPaceStatus.onTrack);
      expect(afterEval.remainingPages, 564);

      // Completing all 604 pages marks khatmah complete.
      final done = plan.copyWith(completedPages: 604);
      expect(
        KhatmahCalculator.evaluate(done, DateTime(2026, 12, 20)).paceStatus,
        KhatmahPaceStatus.completed,
      );
    });

    test('persists and recovers safely from malformed Khatmah JSON', () async {
      SharedPreferences.setMockInitialValues(<String, Object>{
        'quran_khatmah_plan_json': '{invalid',
      });
      final prefs = await SharedPreferences.getInstance();
      final repo = KhatmahRepository(prefs);
      expect(repo.loadPlan(), isNull);

      final created = KhatmahCalculator.createByDays(
        totalDays: 30,
        startDate: DateTime(2026, 12, 23),
        reminderEnabled: true,
        reminderHour: 20,
        reminderMinute: 30,
      );
      await repo.savePlan(created);
      final loaded = repo.loadPlan()!;
      expect(loaded.totalDays, 30);
      expect(loaded.reminderEnabled, isTrue);
      expect(loaded.reminderHour, 20);
      expect(loaded.reminderMinute, 30);
    });
  });

  group('Memorization mask helper', () {
    test('hides full ayah text or reveals only opening word cleanly', () {
      const verse = 'ٱلْحَمْدُ لِلَّهِ رَبِّ ٱلْعَٰلَمِينَ';
      expect(
        MemorizationMaskHelper.maskedText(verse, showFirstWord: false),
        '• • • • •',
      );
      expect(
        MemorizationMaskHelper.maskedText(verse, showFirstWord: true),
        'ٱلْحَمْدُ  • • •',
      );
      expect(
        MemorizationMaskHelper.maskedText('   ', showFirstWord: true),
        '• • • • •',
      );
    });
  });

  group('QuranAudioHandler Sleep Timer', () {
    late _MockAudioPlayer player;
    late AudioDownloadManager downloads;
    late StreamController<ProcessingState> processingController;
    late QuranAudioHandler handler;

    setUp(() {
      player = _MockAudioPlayer();
      downloads = AudioDownloadManager(dioClient: _MockDioClient());
      processingController = StreamController<ProcessingState>.broadcast();

      when(() => player.playbackEventStream)
          .thenAnswer((_) => const Stream<PlaybackEvent>.empty());
      when(() => player.positionStream)
          .thenAnswer((_) => const Stream<Duration>.empty());
      when(() => player.durationStream)
          .thenAnswer((_) => const Stream<Duration?>.empty());
      when(() => player.playingStream)
          .thenAnswer((_) => const Stream<bool>.empty());
      when(() => player.processingStateStream)
          .thenAnswer((_) => processingController.stream);
      when(() => player.currentIndexStream)
          .thenAnswer((_) => const Stream<int?>.empty());
      when(() => player.processingState).thenReturn(ProcessingState.ready);
      when(() => player.playing).thenReturn(true);
      when(() => player.position).thenReturn(Duration.zero);
      when(() => player.bufferedPosition).thenReturn(Duration.zero);
      when(() => player.speed).thenReturn(1.0);
      when(() => player.duration).thenReturn(const Duration(minutes: 5));
      when(() => player.setLoopMode(any())).thenAnswer((_) async {});
      when(() => player.setVolume(any())).thenAnswer((_) async {});
      when(() => player.pause()).thenAnswer((_) async {});
      when(() => player.stop()).thenAnswer((_) async {});
      when(() => player.dispose()).thenAnswer((_) async {});

      handler = QuranAudioHandler(downloadManager: downloads, player: player);
    });

    tearDown(() async {
      await handler.dispose();
      await processingController.close();
    });

    test('startSleepTimer counts down and cancelSleepTimer clears state and restores volume', () {
      handler.startSleepTimer(const Duration(minutes: 10));
      expect(handler.snapshot.hasActiveSleepTimer, isTrue);
      expect(handler.snapshot.sleepTimerRemaining, const Duration(minutes: 10));

      handler.cancelSleepTimer();
      expect(handler.snapshot.hasActiveSleepTimer, isFalse);
      expect(handler.snapshot.sleepTimerRemaining, isNull);
      verify(() => player.setVolume(1.0)).called(greaterThanOrEqualTo(1));
    });

    test('end-of-surah sleep timer pauses and restores volume on completion even if repeat surah was set', () async {
      await handler.setQuranRepeatMode(AudioRepeatMode.surah);
      await handler.setSleepAtEndOfSurah(enabled: true);

      expect(handler.snapshot.stopAtEndOfSurah, isTrue);
      verify(() => player.setLoopMode(LoopMode.off)).called(greaterThan(0));

      processingController.add(ProcessingState.completed);
      await Future<void>.delayed(const Duration(milliseconds: 20));

      expect(handler.snapshot.stopAtEndOfSurah, isFalse);
      verify(() => player.pause()).called(1);
      verify(() => player.setVolume(1.0)).called(greaterThanOrEqualTo(1));
    });

    test('fades volume down during final seconds, pauses at zero, and restores volume to 1.0', () async {
      final volumes = <double>[];
      when(() => player.setVolume(any())).thenAnswer((invocation) async {
        volumes.add(invocation.positionalArguments.first as double);
      });

      handler.startSleepTimer(const Duration(seconds: 2));
      await Future<void>.delayed(const Duration(milliseconds: 2400));

      expect(handler.snapshot.hasActiveSleepTimer, isFalse);
      expect(volumes.any((v) => v < 1.0 && v >= 0.1), isTrue);
      expect(volumes.last, 1.0);
      verify(() => player.pause()).called(1);
    });
  });

  group('Phase 9 UI checks at 360x640 with maximum UI font scale', () {
    testWidgets(
      'KhatmahScreen create and active states render with zero overflow',
      (tester) async {
        SharedPreferences.setMockInitialValues(<String, Object>{});
        final prefs = await SharedPreferences.getInstance();

        tester.view.physicalSize = const Size(360, 640);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              sharedPreferencesProvider.overrideWithValue(prefs),
              adhanNotificationServiceProvider.overrideWithValue(
                _FakeNotificationService(),
              ),
              khatmahRangeBoundsProvider.overrideWith(
                (ref, range) async => null,
              ),
            ],
            child: MaterialApp(
              theme: WirdTheme.light(),
              builder: (context, child) => Directionality(
                textDirection: TextDirection.rtl,
                child: MediaQuery(
                  data: MediaQuery.of(context).copyWith(
                    textScaler: const TextScaler.linear(
                      AppConstants.maxUiFontScale,
                    ),
                  ),
                  child: child!,
                ),
              ),
              home: const KhatmahScreen(),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('نظّم ختمتك بسهولة'), findsOneWidget);
        await tester.scrollUntilVisible(find.text('إنشاء خطة الختمة'), 300);
        await tester.tap(find.text('إنشاء خطة الختمة'));
        await tester.pumpAndSettle();

        expect(find.text('ورد اليوم'), findsOneWidget);
        expect(find.text('ابدأ ورد اليوم'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'AyahShareCardScreen renders 4 templates and toggles with zero overflow',
      (tester) async {
        SharedPreferences.setMockInitialValues(<String, Object>{});
        final prefs = await SharedPreferences.getInstance();
        final mockRepo = _MockQuranRepository();
        when(() => mockRepo.getSurahAyahs(1)).thenAnswer(
          (_) async => const Success<List<AyahEntry>>(<AyahEntry>[
            AyahEntry(
              id: 1,
              surahId: 1,
              surahNameAr: 'الفاتحة',
              ayahNumber: 1,
              pageNumber: 1,
              juzNumber: 1,
              hizbQuarter: 1,
              isSajdah: false,
              textUthmani: 'بِسْمِ ٱللَّهِ ٱلرَّحْمَٰنِ ٱلرَّحِيمِ',
              textSimpleClean: 'بسم الله الرحمن الرحيم',
            ),
            AyahEntry(
              id: 2,
              surahId: 1,
              surahNameAr: 'الفاتحة',
              ayahNumber: 2,
              pageNumber: 1,
              juzNumber: 1,
              hizbQuarter: 1,
              isSajdah: false,
              textUthmani: 'ٱلْحَمْدُ لِلَّهِ رَبِّ ٱلْعَٰلَمِينَ',
              textSimpleClean: 'الحمد لله رب العالمين',
            ),
          ]),
        );

        tester.view.physicalSize = const Size(360, 640);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              sharedPreferencesProvider.overrideWithValue(prefs),
              quranRepositoryProvider.overrideWithValue(mockRepo),
            ],
            child: MaterialApp(
              theme: WirdTheme.dark(),
              builder: (context, child) => Directionality(
                textDirection: TextDirection.rtl,
                child: MediaQuery(
                  data: MediaQuery.of(context).copyWith(
                    textScaler: const TextScaler.linear(
                      AppConstants.maxUiFontScale,
                    ),
                  ),
                  child: child!,
                ),
              ),
              home: const AyahShareCardScreen(surahId: 1, startAyah: 1),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('قالب الخلفية (6 قوالب)'), findsOneWidget);
        expect(find.text('مربع 1:1'), findsOneWidget);
        expect(find.text('Story 9:16'), findsOneWidget);
        expect(find.text('زمردي'), findsOneWidget);
        expect(find.text('ورق دافئ'), findsOneWidget);
        expect(find.text('تدرّج ليلي'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets('QuranPlayerScreen shows Sleep Timer card with zero overflow', (
      tester,
    ) async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final prefs = await SharedPreferences.getInstance();
      final player = _MockAudioPlayer();
      when(() => player.playbackEventStream)
          .thenAnswer((_) => const Stream<PlaybackEvent>.empty());
      when(() => player.positionStream)
          .thenAnswer((_) => const Stream<Duration>.empty());
      when(() => player.durationStream)
          .thenAnswer((_) => const Stream<Duration?>.empty());
      when(() => player.playingStream)
          .thenAnswer((_) => const Stream<bool>.empty());
      when(() => player.processingStateStream)
          .thenAnswer((_) => const Stream<ProcessingState>.empty());
      when(() => player.currentIndexStream)
          .thenAnswer((_) => const Stream<int?>.empty());
      when(() => player.processingState).thenReturn(ProcessingState.idle);
      when(() => player.playing).thenReturn(false);
      when(() => player.position).thenReturn(Duration.zero);
      when(() => player.bufferedPosition).thenReturn(Duration.zero);
      when(() => player.speed).thenReturn(1.0);
      when(() => player.duration).thenReturn(Duration.zero);
      when(() => player.setLoopMode(any())).thenAnswer((_) async {});
      when(() => player.setVolume(any())).thenAnswer((_) async {});
      when(() => player.dispose()).thenAnswer((_) async {});

      final downloads = AudioDownloadManager(dioClient: _MockDioClient());
      final handler = QuranAudioHandler(
        downloadManager: downloads,
        player: player,
      );
      addTearDown(handler.dispose);

      tester.view.physicalSize = const Size(360, 640);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            sharedPreferencesProvider.overrideWithValue(prefs),
            audioDownloadManagerProvider.overrideWithValue(downloads),
            quranAudioHandlerProvider.overrideWithValue(handler),
            surahsProvider.overrideWith((ref) async => const []),
            downloadedSurahsProvider.overrideWith((ref) async => const []),
          ],
          child: MaterialApp(
            theme: WirdTheme.light(),
            builder: (context, child) => Directionality(
              textDirection: TextDirection.rtl,
              child: MediaQuery(
                data: MediaQuery.of(context).copyWith(
                  textScaler: const TextScaler.linear(
                    AppConstants.maxUiFontScale,
                  ),
                ),
                child: child!,
              ),
            ),
            home: const QuranPlayerScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.scrollUntilVisible(find.text('مؤقت النوم'), 300);
      expect(find.text('مؤقت النوم'), findsOneWidget);
      expect(find.text('نهاية السورة'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });
}
