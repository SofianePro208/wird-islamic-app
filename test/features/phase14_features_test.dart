import 'dart:convert';
import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mocktail/mocktail.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:wird/app/theme/wird_theme.dart';
import 'package:wird/core/database/app_database.dart';
import 'package:wird/core/providers/core_providers.dart';
import 'package:wird/core/storage/user_preferences.dart';
import 'package:wird/features/backup/data/backup_service.dart';
import 'package:wird/features/backup/domain/backup_entities.dart';
import 'package:wird/features/home/domain/quick_wird_helper.dart';
import 'package:wird/features/live_radio/domain/radio_entities.dart';
import 'package:wird/features/live_radio/presentation/live_radio_screen.dart';
import 'package:wird/features/live_radio/presentation/radio_providers.dart';
import 'package:wird/features/manasik/domain/manasik_entities.dart';
import 'package:wird/features/manasik/presentation/manasik_screen.dart';
import 'package:wird/features/mosque_dnd/data/mosque_dnd_repository.dart';
import 'package:wird/features/mosque_dnd/domain/mosque_dnd_entities.dart';
import 'package:wird/features/mosque_dnd/presentation/mosque_dnd_providers.dart';
import 'package:wird/features/mosque_dnd/presentation/mosque_dnd_screen.dart';
import 'package:wird/features/prayer_times/domain/prayer_calculator.dart';
import 'package:wird/features/prayer_times/domain/prayer_entities.dart';
import 'package:wird/features/quran/data/quran_audio_handler.dart';
import 'package:wird/features/quran/domain/audio_entities.dart';
import 'package:wird/features/quran/presentation/tafsir_audio_providers.dart';
import 'package:wird/features/ruqyah/domain/ruqyah_entities.dart';
import 'package:wird/features/ruqyah/presentation/ruqyah_providers.dart';
import 'package:wird/features/ruqyah/presentation/ruqyah_screen.dart';

class _MockQuranAudioHandler extends Mock implements QuranAudioHandler {}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() => registerFallbackValue(Duration.zero));

  group('Phase 14 offline JSON integrity (Ruqyah verbatim Tanzil & Manasik)', () {
    test('ruqyah_shariah.json has 24 complete items & verbatim Quran text', () {
      final ruqyahRaw = File('assets/data/ruqyah_shariah.json')
          .readAsStringSync();
      final quranRaw = File('assets/data/quran_seed.json').readAsStringSync();

      final ruqyahMap = jsonDecode(ruqyahRaw) as Map<String, dynamic>;
      final items = (ruqyahMap['items'] as List<dynamic>)
          .cast<Map<String, dynamic>>()
          .map(RuqyahItem.fromJson)
          .toList(growable: false);

      expect(items.length, 24);
      final ids = items.map((e) => e.id).toSet();
      expect(ids.length, 24);

      final quranMap = jsonDecode(quranRaw) as Map<String, dynamic>;
      final allAyahs = quranMap['ayahs'] as List<dynamic>;
      final ayahTexts = <String>{};
      for (final raw in allAyahs) {
        final a = raw as Map<String, dynamic>;
        final text = (a['u'] as String? ?? '').trim();
        if (text.isNotEmpty) {
          ayahTexts.add(text);
        }
      }

      var quranItemsCount = 0;
      for (final item in items) {
        expect(item.id, isNotEmpty);
        expect(item.category, isNotEmpty);
        expect(item.categoryAr, isNotEmpty);
        expect(item.title, isNotEmpty);
        expect(item.text, isNotEmpty);
        expect(item.reference, isNotEmpty);
        expect(item.source, isNotEmpty);
        expect(item.repeat, greaterThanOrEqualTo(1));

        if (item.isQuran) {
          quranItemsCount++;
          // Split by ayah markers ﴿n﴾ and verify each non-empty verse segment
          // matches an official Tanzil v1.1 verse verbatim.
          final segments = item.text
              .split(RegExp(r'\s*﴿\d+﴾\s*'))
              .map((s) => s.trim())
              .where((s) => s.isNotEmpty);
          expect(segments, isNotEmpty, reason: item.id);
          for (final seg in segments) {
            expect(
              ayahTexts.contains(seg),
              isTrue,
              reason: 'Non-verbatim Quran segment in ${item.id}: "$seg"',
            );
          }
        }
      }
      expect(quranItemsCount, 16);
    });

    test('manasik_guide.json has 5 Umrah, 6 Hajj, and 2 Fiqh entries', () {
      final raw = File('assets/data/manasik_guide.json').readAsStringSync();
      final data = ManasikGuideData.fromJson(
        jsonDecode(raw) as Map<String, dynamic>,
      );

      expect(data.umrahSteps.length, 5);
      for (final s in data.umrahSteps) {
        expect(s.title, isNotEmpty);
        expect(s.summary, isNotEmpty);
        expect(s.dua, isNotEmpty);
      }

      expect(data.hajjDays.length, 6);
      for (final d in data.hajjDays) {
        expect(d.dayLabel, isNotEmpty);
        expect(d.title, isNotEmpty);
        expect(d.summary, isNotEmpty);
        expect(d.dua, isNotEmpty);
      }

      expect(data.fiqhRules.length, 2);
      for (final r in data.fiqhRules) {
        expect(r.category, isNotEmpty);
        expect(r.title, isNotEmpty);
        expect(r.points, isNotEmpty);
        expect(r.source, isNotEmpty);
      }
    });
  });

  group('Live Radio, Ruqyah tracks, favorites & BackupService round-trip', () {
    test('all 16 radio stations & 6 Ruqyah MP3 URLs are unique HTTPS', () {
      expect(QuranRadioStation.catalog.length, 16);
      expect(QuranRadioStation.catalog.map((s) => s.id).toSet().length, 16);
      for (final s in QuranRadioStation.catalog) {
        expect(s.streamUrl, startsWith('https://'));
        expect(Uri.tryParse(s.streamUrl)?.host, isNotEmpty);
        expect(s.nameAr, isNotEmpty);
      }

      expect(RuqyahAudioTrack.catalog.length, 6);
      expect(RuqyahAudioTrack.catalog.map((t) => t.id).toSet().length, 6);
      for (final t in RuqyahAudioTrack.catalog) {
        expect(t.url, startsWith('https://'));
        expect(t.url, endsWith('.mp3'));
      }
    });

    test('filterRadioStations supports category, favorites, and Arabic normalization', () {
      final algiers = filterRadioStations(
        stations: QuranRadioStation.catalog,
        query: 'الجزائر',
      );
      expect(algiers.any((s) => s.id == 'algiers_live'), isTrue);

      final ruqyah = filterRadioStations(
        stations: QuranRadioStation.catalog,
        query: 'الرقيه',
      );
      expect(ruqyah.any((s) => s.id == 'ruqyah_live'), isTrue);

      final warshOnly = filterRadioStations(
        stations: QuranRadioStation.catalog,
        category: RadioCategory.reciters,
        query: 'ورش',
      );
      expect(warshOnly.length, 3);

      final favs = filterRadioStations(
        stations: QuranRadioStation.catalog,
        favoritesOnly: true,
        favoriteIds: const <String>{'makkah_live', 'algiers_live'},
      );
      expect(favs.length, 2);
    });

    test(
      'BackupService preserves radio favorites & Mosque DND config',
      () async {
        SharedPreferences.setMockInitialValues(<String, Object>{});
        final sourcePrefs = await SharedPreferences.getInstance();
        final sourceDb = AppDatabase(NativeDatabase.memory());
        addTearDown(sourceDb.close);

        await RadioFavoritesRepository(sourcePrefs)
            .save(const <String>{'makkah_live', 'algiers_live'});
        const dnd = MosqueDndConfig(
          enabled: true,
          delayMinutesAfterAdhan: 5,
          durationMinutes: 30,
          excludedPrayers: <PrayerType>{PrayerType.fajr},
        );
        await MosqueDndRepository(sourcePrefs).save(dnd);

        final exported = await BackupService(
          db: sourceDb,
          prefs: sourcePrefs,
        ).exportJson(exportedAt: DateTime.utc(2026, 12, 23));
        expect(exported.isSuccess, isTrue);
        final jsonStr = exported.valueOrNull!;
        final parsed = BackupCodec.decodeAndValidate(jsonStr);
        expect(parsed.isSuccess, isTrue);

        SharedPreferences.setMockInitialValues(<String, Object>{});
        final targetPrefs = await SharedPreferences.getInstance();
        final targetDb = AppDatabase(NativeDatabase.memory());
        addTearDown(targetDb.close);

        final restored = await BackupService(
          db: targetDb,
          prefs: targetPrefs,
        ).restore(parsed.valueOrNull!);
        expect(restored.isSuccess, isTrue);

        expect(RadioFavoritesRepository(targetPrefs).load(), const <String>{
          'algiers_live',
          'makkah_live',
        });
        final restoredDnd = MosqueDndRepository(targetPrefs).load();
        expect(restoredDnd.enabled, isTrue);
        expect(restoredDnd.delayMinutesAfterAdhan, 5);
        expect(restoredDnd.durationMinutes, 30);
        expect(restoredDnd.excludedPrayers, const <PrayerType>{
          PrayerType.fajr,
        });
      },
    );
  });

  group('MosqueDndConfig scheduling windows & persistence', () {
    test('builds sorted windows, respects exclusions, delay, duration & clamps active', () {
      const calc = PrayerCalculator();
      const location = PrayerLocation(
        cityNameAr: 'الجزائر العاصمة',
        countryAr: 'الجزائر',
        latitude: 36.7538,
        longitude: 3.0588,
        timezoneId: 'Africa/Algiers',
        source: LocationSourceType.manual,
      );
      final schedule = calc.calculateDay(
        date: DateTime(2026, 12, 23),
        location: location,
        method: CalculationMethodId.algeria,
        madhab: MadhabPreference.shafi,
      );

      // Disabled -> empty.
      expect(
        const MosqueDndConfig().buildWindows(
          schedules: <DailyPrayerSchedule>[schedule],
          now: schedule
              .timeOf(PrayerType.fajr)
              .subtract(const Duration(hours: 1)),
        ),
        isEmpty,
      );

      // Enabled with Fajr excluded, +5 delay, 30 duration.
      const cfg = MosqueDndConfig(
        enabled: true,
        delayMinutesAfterAdhan: 5,
        durationMinutes: 30,
        excludedPrayers: <PrayerType>{PrayerType.fajr},
      );
      final dhuhrTime = schedule.timeOf(PrayerType.dhuhr);
      final windows = cfg.buildWindows(
        schedules: <DailyPrayerSchedule>[schedule],
        now: dhuhrTime.add(const Duration(minutes: 10)),
      );

      // Fajr excluded, Dhuhr currently active (clamped start), Asr/Maghrib/Isha future -> 4 windows.
      expect(windows.length, 4);
      expect(windows.any((w) => w['prayerKey'] == 'fajr'), isFalse);

      final dhuhrWin = windows.firstWhere((w) => w['prayerKey'] == 'dhuhr');
      final expectedEnd = dhuhrTime
          .add(const Duration(minutes: 35))
          .toUtc()
          .millisecondsSinceEpoch;
      expect(dhuhrWin['endMs'], expectedEnd);
      expect(
        (dhuhrWin['startMs']! as int) < (dhuhrWin['endMs']! as int),
        isTrue,
      );

      for (var i = 1; i < windows.length; i++) {
        expect(
          (windows[i - 1]['startMs']! as int) <=
              (windows[i]['startMs']! as int),
          isTrue,
        );
      }
    });

    test('MosqueDndRepository safely falls back on corrupted JSON', () async {
      SharedPreferences.setMockInitialValues(<String, Object>{
        MosqueDndRepository.storageKey: '{not valid json',
      });
      final prefs = await SharedPreferences.getInstance();
      final loaded = MosqueDndRepository(prefs).load();
      expect(loaded.enabled, isFalse);
      expect(loaded.durationMinutes, 20);
    });
  });

  group('Tawaf/Sa\'i 7-lap counter & Quick Wird highlight logic', () {
    test('TawafSaiCounter increments 0->7, caps at 7, decrements & switches cleanly', () {
      var c = const TawafSaiCounter();
      expect(c.completedLaps, 0);
      expect(c.isComplete, isFalse);

      for (var i = 1; i <= 7; i++) {
        c = c.increment();
        expect(c.completedLaps, i);
      }
      expect(c.isComplete, isTrue);
      // Clamped at 7.
      expect(c.increment().completedLaps, 7);

      c = c.decrement();
      expect(c.completedLaps, 6);
      expect(c.isComplete, isFalse);

      c = c.switchMode(ManasikCounterMode.sai);
      expect(c.mode, ManasikCounterMode.sai);
      expect(c.completedLaps, 0);
      expect(c.decrement().completedLaps, 0);

      c = c.increment().increment().reset();
      expect(c.completedLaps, 0);
    });

    test(
      'QuickWirdHelper highlights Al-Kahf on Friday & Al-Mulk in evening',
      () {
        final fridayMorning = DateTime(2026, 12, 25, 10);
        expect(fridayMorning.weekday, DateTime.friday);
        final friItems = QuickWirdHelper.itemsFor(fridayMorning);
        expect(friItems.length, 3);
        expect(
          friItems.firstWhere((i) => i.id == 'surah_kahf').isHighlighted,
          isTrue,
        );
        expect(
          friItems.firstWhere((i) => i.id == 'surah_mulk').isHighlighted,
          isFalse,
        );

        final wednesdayEvening = DateTime(2026, 12, 23, 21);
        final eveItems = QuickWirdHelper.itemsFor(wednesdayEvening);
        expect(
          eveItems.firstWhere((i) => i.id == 'surah_kahf').isHighlighted,
          isFalse,
        );
        expect(
          eveItems.firstWhere((i) => i.id == 'surah_mulk').isHighlighted,
          isTrue,
        );

        final fridayEvening = DateTime(2026, 12, 25, 20);
        final friEveItems = QuickWirdHelper.itemsFor(fridayEvening);
        expect(
          friEveItems.firstWhere((i) => i.id == 'surah_kahf').isHighlighted,
          isTrue,
        );
        expect(
          friEveItems.firstWhere((i) => i.id == 'surah_mulk').isHighlighted,
          isTrue,
        );

        final wednesdayNoon = DateTime(2026, 12, 23, 12);
        final noonItems = QuickWirdHelper.itemsFor(wednesdayNoon);
        expect(noonItems.every((i) => !i.isHighlighted), isTrue);
      },
    );
  });

  group('Phase 14 narrow 360x640 max UI font scale overflow tests', () {
    Future<void> pumpNarrow(
      WidgetTester tester, {
      required Widget child,
      required List<dynamic> overrides,
    }) async {
      tester.view.physicalSize = const Size(360, 640);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        ProviderScope(
          overrides: overrides.cast(),
          child: MaterialApp(
            theme: WirdTheme.light(),
            builder: (context, widget) => Directionality(
              textDirection: TextDirection.rtl,
              child: MediaQuery(
                data: MediaQuery.of(context)
                    .copyWith(textScaler: const TextScaler.linear(1.4)),
                child: widget!,
              ),
            ),
            home: child,
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    testWidgets('LiveRadioScreen renders cleanly at 360x640 max font scale', (
      tester,
    ) async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final prefs = await SharedPreferences.getInstance();
      final mockHandler = _MockQuranAudioHandler();
      const activeSnap = QuranAudioSnapshot(
        isActive: true,
        isLiveStream: true,
        streamStatus: LiveStreamStatus.disconnected,
        liveStationId: 'algiers_live',
        customTitleAr: 'إذاعة القرآن الكريم من الجزائر',
        customSubtitleAr: 'البث المباشر — الإذاعة الجزائرية (TDA)',
        errorMessage: 'انقطع البث المباشر.',
      );
      when(() => mockHandler.snapshot).thenReturn(activeSnap);
      when(() => mockHandler.snapshotStream)
          .thenAnswer((_) => Stream<QuranAudioSnapshot>.value(activeSnap));

      await pumpNarrow(
        tester,
        child: const LiveRadioScreen(),
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          quranAudioHandlerProvider.overrideWithValue(mockHandler),
          audioSnapshotProvider.overrideWith(
            (_) => Stream<QuranAudioSnapshot>.value(activeSnap),
          ),
        ],
      );

      expect(find.text('إذاعات القرآن المباشرة'), findsOneWidget);
      expect(find.text('انقطع الاتصال'), findsWidgets);
      expect(tester.takeException(), isNull);
    });

    testWidgets('RuqyahScreen both tabs render cleanly at 360x640 max scale', (
      tester,
    ) async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final prefs = await SharedPreferences.getInstance();
      final mockHandler = _MockQuranAudioHandler();
      when(() => mockHandler.snapshot).thenReturn(const QuranAudioSnapshot());
      when(() => mockHandler.snapshotStream).thenAnswer(
        (_) => Stream<QuranAudioSnapshot>.value(const QuranAudioSnapshot()),
      );
      final ruqyahItems =
          (jsonDecode(
                File('assets/data/ruqyah_shariah.json').readAsStringSync(),
              ) as Map<String, dynamic>)['items']
              as List<dynamic>;
      final parsed = ruqyahItems
          .cast<Map<String, dynamic>>()
          .map(RuqyahItem.fromJson)
          .toList(growable: false);

      await pumpNarrow(
        tester,
        child: const RuqyahScreen(),
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          quranAudioHandlerProvider.overrideWithValue(mockHandler),
          audioSnapshotProvider.overrideWith(
            (_) => Stream<QuranAudioSnapshot>.value(const QuranAudioSnapshot()),
          ),
          ruqyahItemsProvider.overrideWith((_) async => parsed),
        ],
      );

      expect(find.text('الرقية الشرعية'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.text('سورة الفاتحة (الرقية والشفاء)'),
        200,
        scrollable: find
            .byWidgetPredicate(
              (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
            )
            .first,
      );
      expect(find.text('سورة الفاتحة (الرقية والشفاء)'), findsOneWidget);

      await tester.tap(find.text('الاستماع والتحميل'));
      await tester.pumpAndSettle();
      expect(find.text('مشاري راشد العفاسي'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('MosqueDndScreen renders cleanly at 360x640 max font scale', (
      tester,
    ) async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final prefs = await SharedPreferences.getInstance();

      await pumpNarrow(
        tester,
        child: const MosqueDndScreen(),
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          mosqueDndProvider.overrideWith(_StaticMosqueDndController.new),
        ],
      );

      expect(find.text('الوضع الصامت للمسجد'), findsOneWidget);
      expect(find.text('الهاتف حالياً في وضع المسجد الصامت'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets(
      'ManasikScreen all 3 tabs render cleanly at 360x640 max scale',
      (tester) async {
        SharedPreferences.setMockInitialValues(<String, Object>{});
        final prefs = await SharedPreferences.getInstance();
        final guideData = ManasikGuideData.fromJson(
          jsonDecode(File('assets/data/manasik_guide.json').readAsStringSync())
              as Map<String, dynamic>,
        );

        await pumpNarrow(
          tester,
          child: const ManasikScreen(),
          overrides: [
            sharedPreferencesProvider.overrideWithValue(prefs),
            manasikGuideProvider.overrideWith((_) async => guideData),
          ],
        );

        expect(find.text('العمرة والحج والفقه'), findsOneWidget);
        await tester.tap(find.text('إتمام شوط'));
        await tester.pumpAndSettle();
        expect(find.text('1 / 7'), findsOneWidget);

        await tester.tap(find.text('الحج'));
        await tester.pumpAndSettle();
        expect(find.text('يوم التروية'), findsOneWidget);

        await tester.tap(find.text('فقه الصلاة'));
        await tester.pumpAndSettle();
        expect(find.text('متى يُشرع سجود السهو؟'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );
  });
}

class _StaticMosqueDndController extends MosqueDndController {
  @override
  MosqueDndState build() => const MosqueDndState(
    config: MosqueDndConfig(enabled: true, durationMinutes: 30),
    isCurrentlySilenced: true,
  );
}
