import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/data/latest.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;
import 'package:wird/app/theme/wird_theme.dart';
import 'package:wird/core/constants/app_constants.dart';
import 'package:wird/core/providers/core_providers.dart';
import 'package:wird/core/storage/user_preferences.dart';
import 'package:wird/features/hijri_calendar/domain/hijri_calendar_service.dart';
import 'package:wird/features/home/domain/time_aware_card.dart';
import 'package:wird/features/memorization/data/memorization_repository.dart';
import 'package:wird/features/memorization/domain/sm2_entities.dart';
import 'package:wird/features/memorization/presentation/memorization_review_screen.dart';
import 'package:wird/features/prayer_times/domain/prayer_calculator.dart';
import 'package:wird/features/prayer_times/domain/prayer_entities.dart';
import 'package:wird/features/prayer_times/domain/smart_reminders_planner.dart';
import 'package:wird/features/privacy_lock/data/privacy_lock_repository.dart';
import 'package:wird/features/privacy_lock/domain/privacy_lock_entities.dart';
import 'package:wird/features/quran/domain/quran_entities.dart';
import 'package:wird/features/quran/presentation/mushaf_reader_screen.dart';
import 'package:wird/features/quran/presentation/quran_providers.dart';
import 'package:wird/features/share_studio/domain/share_card_entities.dart';
import 'package:wird/features/share_studio/presentation/share_card_studio.dart';
import 'package:wird/features/worship_tracker/data/worship_repository.dart';
import 'package:wird/features/worship_tracker/domain/worship_entities.dart';
import 'package:wird/features/worship_tracker/domain/worship_heatmap.dart';
import 'package:wird/features/worship_tracker/presentation/worship_heatmap_screen.dart';
import 'package:wird/features/worship_tracker/presentation/worship_tracker_screen.dart';

DateTime _findFirstGregorianMatching({
  required DateTime start,
  required bool Function(int hMonth, int hDay, DateTime gDate) predicate,
  int hijriOffsetDays = 0,
}) {
  for (var i = 0; i < 420; i++) {
    final d = DateTime(start.year, start.month, start.day + i);
    final h = HijriCalendarService.toHijriWithOffset(
      d,
      offsetDays: hijriOffsetDays,
    );
    if (predicate(h.month, h.day, d)) {
      return d;
    }
  }
  throw StateError('No matching Hijri date found within 420 days');
}

Widget _wrapRtl(
  Widget child, {
  required SharedPreferences prefs,
  List<dynamic> overrides = const [],
  double textScale = 1.35,
  Key? scopeKey,
}) {
  return ProviderScope(
    key: scopeKey,
    overrides: [
      sharedPreferencesProvider.overrideWithValue(prefs),
      ...overrides.cast(),
    ],
    child: MaterialApp(
      theme: WirdTheme.light(),
      builder: (context, widget) => Directionality(
        textDirection: TextDirection.rtl,
        child: MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: TextScaler.linear(textScale)),
          child: widget!,
        ),
      ),
      home: child,
    ),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    tz_data.initializeTimeZones();
    await initializeDateFormatting('ar');
  });

  group('Phase 24 — Version Metadata', () {
    test('AppConstants.appVersion and pubspec.yaml match 3.6.0', () {
      expect(AppConstants.appVersion, '3.6.0');
      final pubspec = File('pubspec.yaml').readAsStringSync();
      expect(pubspec, contains('version: 3.6.0+360'));
    });
  });

  group('Phase 24 — Hifz Blur / Mask Mode & SM-2 Link', () {
    test('MemorizationMaskHelper.maskedTextForMode handles all modes', () {
      expect(
        MemorizationMaskHelper.maskedTextForMode(
          'ٱلْحَمْدُ لِلَّهِ رَبِّ ٱلْعَٰلَمِينَ',
          mode: HifzMaskMode.full,
        ),
        '◌  • • • • •',
      );
      expect(
        MemorizationMaskHelper.maskedTextForMode(
          'ٱلْحَمْدُ لِلَّهِ رَبِّ ٱلْعَٰلَمِينَ',
          mode: HifzMaskMode.firstTwoWords,
        ),
        'ٱلْحَمْدُ لِلَّهِ  • • •',
      );
      expect(
        MemorizationMaskHelper.maskedTextForMode(
          'وَمَا أَدْرَاكَ',
          mode: HifzMaskMode.firstTwoWords,
        ),
        'وَمَا  • • •',
      );
      expect(
        MemorizationMaskHelper.maskedTextForMode(
          '   ',
          mode: HifzMaskMode.firstTwoWords,
        ),
        '◌  • • • • •',
      );
    });

    testWidgets(
      'MushafReaderScreen renders Hifz mode bar, modes, reveal-all & SM-2 button on 360x640 1.35x',
      (tester) async {
        SharedPreferences.setMockInitialValues(<String, Object>{
          'quran_reading_mode': QuranReadingMode.ayahList.name,
        });
        final prefs = await SharedPreferences.getInstance();
        tester.view.physicalSize = const Size(360, 640);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        const surah = SurahInfo(
          id: 1,
          nameAr: 'الفاتحة',
          nameTranslit: 'Al-Fatihah',
          revelationType: 'meccan',
          ayahCount: 7,
          startPage: 1,
        );
        const page = MushafPageData(
          pageNumber: 1,
          juzNumber: 1,
          hizbNumber: 1,
          surahHeaders: <int, SurahInfo>{1: surah},
          ayahs: <AyahEntry>[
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
          ],
        );

        await tester.pumpWidget(
          _wrapRtl(
            const MushafReaderScreen(
              initialPage: 1,
              startInHifzMode: true,
              hifzSurahId: 1,
            ),
            prefs: prefs,
            overrides: [
              activeQuranSeedProvider.overrideWith((ref) async {}),
              surahsProvider.overrideWith((ref) async => const [surah]),
              mushafPageProvider.overrideWith((ref, pageNumber) async => page),
              quranBookmarksProvider.overrideWith(
                (ref) => Stream.value(const <QuranBookmark>[]),
              ),
            ],
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('إخفاء كامل'), findsOneWidget);
        expect(find.text('أول كلمتين'), findsOneWidget);
        expect(find.text('إظهار الصفحة كلها'), findsOneWidget);
        expect(find.text('تقييم الإتقان'), findsOneWidget);
        expect(find.textContaining('• • •'), findsWidgets);

        // Scroll to ayah 2 in compact 360x640 1.35x viewport.
        final ayah2Masked = find.textContaining('ٱلْحَمْدُ لِلَّهِ  • • •');
        await tester.scrollUntilVisible(
          ayah2Masked,
          200,
          scrollable: find.byType(Scrollable).last,
        );
        expect(ayah2Masked, findsOneWidget);

        // Switch to full mask mode.
        await tester.tap(find.text('إخفاء كامل'));
        await tester.pumpAndSettle();
        expect(find.textContaining('◌  • • • • •'), findsWidgets);

        // Reveal full page then hide again.
        await tester.tap(find.text('إظهار الصفحة كلها'));
        await tester.pumpAndSettle();
        expect(find.text('إخفاء الكل'), findsOneWidget);
        expect(
          find.textContaining('ٱلْحَمْدُ لِلَّهِ رَبِّ ٱلْعَٰلَمِينَ'),
          findsOneWidget,
        );

        await tester.tap(find.text('إخفاء الكل'));
        await tester.pumpAndSettle();
        expect(find.text('إظهار الصفحة كلها'), findsOneWidget);

        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'MemorizationReviewScreen due card shows test button on 360x640 1.35x',
      (tester) async {
        SharedPreferences.setMockInitialValues(<String, Object>{});
        final prefs = await SharedPreferences.getInstance();
        final dueItem = SurahReviewItem.initial(
          112,
          DateTime.now().subtract(const Duration(days: 1)),
        );
        await MemorizationRepository(prefs)
            .saveItems(<int, SurahReviewItem>{112: dueItem});

        tester.view.physicalSize = const Size(360, 640);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        const surah = SurahInfo(
          id: 112,
          nameAr: 'الإخلاص',
          nameTranslit: 'Al-Ikhlas',
          revelationType: 'meccan',
          ayahCount: 4,
          startPage: 604,
        );

        await tester.pumpWidget(
          _wrapRtl(
            const MemorizationReviewScreen(),
            prefs: prefs,
            overrides: [
              activeQuranSeedProvider.overrideWith((ref) async {}),
              surahsProvider.overrideWith((ref) async => const [surah]),
            ],
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('اختبار التسميع'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );
  });

  group('Phase 24 — Last Third of Night, Witr/Qiyam & Voluntary Fasting', () {
    const algiers = PrayerLocation.defaultAlgiers;

    test(
      'calculateExtraTimes computes exact Islamic midnight & last third',
      () {
        const calc = PrayerCalculator();
        final schedule = calc.calculateDay(
          date: DateTime(2026, 12, 27),
          location: algiers,
          method: CalculationMethodId.algeria,
          madhab: MadhabPreference.shafi,
        );
        final extra = calc.calculateExtraTimes(schedule);
        final maghrib = schedule.timeOf(PrayerType.maghrib).toUtc();
        final nextFajr = schedule.tomorrowFajr.toUtc();
        final totalMs = nextFajr.difference(maghrib).inMilliseconds;

        expect(extra.nightDuration.inMilliseconds, totalMs);
        expect(
          extra.islamicMidnight.toUtc().difference(maghrib).inMilliseconds,
          closeTo(totalMs ~/ 2, 1000),
        );
        expect(
          extra.lastThirdOfNight.toUtc().difference(maghrib).inMilliseconds,
          closeTo((totalMs * 2) ~/ 3, 1000),
        );
        expect(extra.lastThirdOfNight.isAfter(extra.islamicMidnight), isTrue);
        expect(extra.lastThirdOfNight.isBefore(schedule.tomorrowFajr), isTrue);
      },
    );

    test(
      'SmartRemindersSettings serializes and clamps new Phase 24 fields',
      () {
        const original = SmartRemindersSettings(
          annualSunnahFastingEnabled: true,
          fastingReminderHour: 21,
          fastingReminderMinute: 30,
          witrQiyamEnabled: true,
          witrQiyamMinutesBeforeFajr: 45,
        );
        final roundTrip = SmartRemindersSettings.fromJson(original.toJson());
        expect(roundTrip, equals(original));
        expect(roundTrip.hasAnyEnabled, isTrue);

        final clamped = original.copyWith(
          fastingReminderHour: 99,
          fastingReminderMinute: -5,
          witrQiyamMinutesBeforeFajr: 77,
        );
        expect(clamped.fastingReminderHour, 23);
        expect(clamped.fastingReminderMinute, 0);
        expect(clamped.witrQiyamMinutesBeforeFajr, 0);
      },
    );

    test('voluntaryFastingLabelForDate covers Sunnah days and exclusions', () {
      final base = DateTime(2026);

      final ramadan = _findFirstGregorianMatching(
        start: base,
        predicate: (m, d, _) => m == 9 && d == 10,
      );
      expect(
        SmartRemindersPlanner.voluntaryFastingLabelForDate(ramadan),
        isNull,
      );

      final eidFitr = _findFirstGregorianMatching(
        start: base,
        predicate: (m, d, _) => m == 10 && d == 1,
      );
      expect(
        SmartRemindersPlanner.voluntaryFastingLabelForDate(eidFitr),
        isNull,
      );

      final shawwal2 = _findFirstGregorianMatching(
        start: base,
        predicate: (m, d, _) => m == 10 && d == 2,
      );
      expect(
        SmartRemindersPlanner.voluntaryFastingLabelForDate(shawwal2),
        'سُنّة: ست من شوال',
      );

      final arafah = _findFirstGregorianMatching(
        start: base,
        predicate: (m, d, _) => m == 12 && d == 9,
      );
      expect(
        SmartRemindersPlanner.voluntaryFastingLabelForDate(arafah),
        'سُنّة: صيام يوم عرفة',
      );

      final eidAdha = _findFirstGregorianMatching(
        start: base,
        predicate: (m, d, _) => m == 12 && d == 10,
      );
      expect(
        SmartRemindersPlanner.voluntaryFastingLabelForDate(eidAdha),
        isNull,
      );

      final tashreeq = _findFirstGregorianMatching(
        start: base,
        predicate: (m, d, _) => m == 12 && d == 12,
      );
      expect(
        SmartRemindersPlanner.voluntaryFastingLabelForDate(tashreeq),
        isNull,
      );

      final tasua = _findFirstGregorianMatching(
        start: base,
        predicate: (m, d, _) => m == 1 && d == 9,
      );
      expect(
        SmartRemindersPlanner.voluntaryFastingLabelForDate(tasua),
        'سُنّة: صيام تاسوعاء',
      );

      final ashura = _findFirstGregorianMatching(
        start: base,
        predicate: (m, d, _) => m == 1 && d == 10,
      );
      expect(
        SmartRemindersPlanner.voluntaryFastingLabelForDate(ashura),
        'سُنّة: صيام عاشوراء',
      );

      // Hijri offset shifts Arafah check accordingly.
      expect(
        SmartRemindersPlanner.voluntaryFastingLabelForDate(
          arafah,
          hijriOffsetDays: 1,
        ),
        isNull,
      );

      final whiteDay = _findFirstGregorianMatching(
        start: base,
        predicate: (m, d, _) => m == 2 && d == 14,
      );
      expect(
        SmartRemindersPlanner.voluntaryFastingLabelForDate(whiteDay),
        'سُنّة: الأيام البيض (14)',
      );
      expect(
        SmartRemindersPlanner.voluntaryFastingLabelForDate(
          whiteDay,
          useArabicDigits: true,
        ),
        'سُنّة: الأيام البيض (١٤)',
      );

      // Ordinary Monday & Thursday outside special months/days.
      final monday = _findFirstGregorianMatching(
        start: base,
        predicate: (m, d, g) =>
            m == 2 && (d < 13 || d > 15) && g.weekday == DateTime.monday,
      );
      expect(
        SmartRemindersPlanner.voluntaryFastingLabelForDate(monday),
        'سُنّة: صيام الإثنين',
      );
      final thursday = _findFirstGregorianMatching(
        start: base,
        predicate: (m, d, g) =>
            m == 2 && (d < 13 || d > 15) && g.weekday == DateTime.thursday,
      );
      expect(
        SmartRemindersPlanner.voluntaryFastingLabelForDate(thursday),
        'سُنّة: صيام الخميس',
      );
    });

    test(
      'SmartRemindersPlanner schedules Witr/Qiyam & custom fasting time',
      () {
        const calc = PrayerCalculator();
        final tzLoc = calc.resolveLocation(algiers.timezoneId);
        final arafah = _findFirstGregorianMatching(
          start: DateTime(2026),
          predicate: (m, d, _) => m == 12 && d == 9,
        );
        final eveOfArafah = DateTime(arafah.year, arafah.month, arafah.day - 1);
        final rolling = calc.calculateRollingDays(
          startDate: eveOfArafah,
          days: 3,
          location: algiers,
          method: CalculationMethodId.algeria,
          madhab: MadhabPreference.shafi,
        );
        final now = tz.TZDateTime(
          tzLoc,
          eveOfArafah.year,
          eveOfArafah.month,
          eveOfArafah.day,
          12,
        );

        final lastThirdReminders = SmartRemindersPlanner.plan(
          rollingSchedules: rolling,
          reminders: const SmartRemindersSettings(
            kahfFridayEnabled: false,
            annualSunnahFastingEnabled: true,
            fastingReminderHour: 21,
            fastingReminderMinute: 15,
            witrQiyamEnabled: true,
          ),
          now: now,
          tzLocation: tzLoc,
        );

        final annual = lastThirdReminders
            .where((r) => r.kind == SmartReminderKind.annualFasting)
            .toList();
        expect(annual, isNotEmpty);
        expect(annual.first.title, contains('عرفة'));
        for (final r in annual) {
          expect(r.scheduledAt.hour, 21);
          expect(r.scheduledAt.minute, 15);
        }

        final witr = lastThirdReminders
            .where((r) => r.kind == SmartReminderKind.witrQiyam)
            .toList();
        expect(witr, isNotEmpty);
        final expectedLastThird = calc.calculateExtraTimes(rolling.first);
        expect(
          witr.first.scheduledAt.toUtc(),
          expectedLastThird.lastThirdOfNight.toUtc(),
        );

        final beforeFajrReminders = SmartRemindersPlanner.plan(
          rollingSchedules: rolling,
          reminders: const SmartRemindersSettings(
            kahfFridayEnabled: false,
            witrQiyamEnabled: true,
            witrQiyamMinutesBeforeFajr: 45,
          ),
          now: now,
          tzLocation: tzLoc,
        );
        final witr45 = beforeFajrReminders.firstWhere(
          (r) => r.kind == SmartReminderKind.witrQiyam,
        );
        expect(
          witr45.scheduledAt.toUtc(),
          rolling.first.tomorrowFajr.toUtc().subtract(
            const Duration(minutes: 45),
          ),
        );
      },
    );

    test(
      'TimeAwareSmartCard includes fastingBadgeAr on Sunnah fasting day',
      () {
        const calc = PrayerCalculator();
        final arafah = _findFirstGregorianMatching(
          start: DateTime(2026),
          predicate: (m, d, _) => m == 12 && d == 9,
        );
        final schedule = calc.calculateDay(
          date: arafah,
          location: algiers,
          method: CalculationMethodId.algeria,
          madhab: MadhabPreference.shafi,
        );
        final card = TimeAwareSmartCard.resolve(
          schedule: schedule,
          now: schedule
              .timeOf(PrayerType.dhuhr)
              .add(const Duration(minutes: 5)),
        );
        expect(card.fastingBadgeAr, 'سُنّة: صيام يوم عرفة');
      },
    );
  });

  group('Phase 24 — Unified Shareable Card Studio', () {
    test('defines 2 aspect ratios and 6 calm Islamic templates', () {
      expect(ShareCardAspect.values, hasLength(2));
      expect(ShareCardAspect.square.aspectRatio, 1.0);
      expect(ShareCardAspect.story.aspectRatio, closeTo(9 / 16, 0.0001));
      expect(ShareCardTemplate.values, hasLength(6));
    });

    testWidgets(
      'ShareCardStudioView switches aspect, template, toggles & slider cleanly on 360x640 1.35x',
      (tester) async {
        SharedPreferences.setMockInitialValues(<String, Object>{});
        final prefs = await SharedPreferences.getInstance();
        tester.view.physicalSize = const Size(360, 640);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        await tester.pumpWidget(
          _wrapRtl(
            const Scaffold(
              body: ShareCardStudioView(
                headerLabel: 'سورة الإخلاص',
                bodyText: 'قُلْ هُوَ ٱللَّهُ أَحَدٌ',
                translationText: 'Say, He is Allah, the One.',
                referenceText: 'سورة الإخلاص • الآية 1',
                shareCaption: 'سورة الإخلاص',
                filePrefix: 'test_card_',
              ),
            ),
            prefs: prefs,
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('تطبيق وِرد'), findsOneWidget);
        expect(find.text('Say, He is Allah, the One.'), findsOneWidget);

        await tester.ensureVisible(find.text('Story 9:16'));
        await tester.tap(find.text('Story 9:16'));
        await tester.pumpAndSettle();

        await tester.ensureVisible(find.text('ورق دافئ'));
        await tester.tap(find.text('ورق دافئ'));
        await tester.pumpAndSettle();

        await tester.ensureVisible(find.text('إظهار الترجمة'));
        await tester.tap(find.text('إظهار الترجمة'));
        await tester.pumpAndSettle();
        expect(find.text('Say, He is Allah, the One.'), findsNothing);

        await tester.ensureVisible(find.text('توقيع «تطبيق وِرد»'));
        await tester.tap(find.text('توقيع «تطبيق وِرد»'));
        await tester.pumpAndSettle();
        expect(find.text('تطبيق وِرد'), findsNothing);

        await tester.ensureVisible(find.byType(Slider));
        await tester.drag(find.byType(Slider), const Offset(30, 0));
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
      },
    );
  });

  group('Phase 24 — Quick Settings Tiles & App Shortcuts', () {
    test(
      'resolveShortcutRoute maps all 4 static shortcuts and rejects unknown',
      () {
        expect(
          WorshipHeatmapCalculator.resolveShortcutRoute('wird://open/quran'),
          '/quran',
        );
        expect(
          WorshipHeatmapCalculator.resolveShortcutRoute('wird://open/adhkar'),
          '/adhkar',
        );
        expect(
          WorshipHeatmapCalculator.resolveShortcutRoute('wird://open/qibla'),
          '/qibla',
        );
        expect(
          WorshipHeatmapCalculator.resolveShortcutRoute('wird://open/tasbih'),
          '/tasbih',
        );
        expect(
          WorshipHeatmapCalculator.resolveShortcutRoute(
            'wird://open/prayer-times',
          ),
          '/prayer-times',
        );
        expect(
          WorshipHeatmapCalculator.resolveShortcutRoute('wird://evil/quran'),
          isNull,
        );
        expect(
          WorshipHeatmapCalculator.resolveShortcutRoute('https://open/quran'),
          isNull,
        );
        expect(
          WorshipHeatmapCalculator.resolveShortcutRoute('wird://open/unknown'),
          isNull,
        );
      },
    );

    test('Android manifest, TileServices & shortcuts XML are configured', () {
      final manifest = File('android/app/src/main/AndroidManifest.xml')
          .readAsStringSync();
      expect(manifest, contains('FloatingAdhkarTileService'));
      expect(manifest, contains('MosqueDndTileService'));
      expect(manifest, contains('BIND_QUICK_SETTINGS_TILE'));
      expect(manifest, contains('android.app.shortcuts'));
      expect(manifest, contains('android:scheme="wird"'));

      final shortcutsXml = File('android/app/src/main/res/xml/shortcuts.xml')
          .readAsStringSync();
      expect(shortcutsXml, contains('shortcut_quran'));
      expect(shortcutsXml, contains('shortcut_adhkar'));
      expect(shortcutsXml, contains('shortcut_qibla'));
      expect(shortcutsXml, contains('shortcut_tasbih'));

      expect(
        File('android/app/src/main/res/values/shortcut_strings.xml')
            .existsSync(),
        isTrue,
      );
      for (final fileName in [
        'FloatingAdhkarTileService.kt',
        'MosqueDndTileService.kt',
      ]) {
        final src = File('android/app/src/main/kotlin/com/wird/wird/$fileName')
            .readAsStringSync();
        expect(src, contains('startActivityAndCollapse(pi)'));
      }
    });
  });

  group('Phase 24 — Worship Consistency Heatmap', () {
    test(
      'intensityFor covers 0..4, leap years & longestStreak skips future',
      () {
        expect(WorshipHeatmapCalculator.intensityFor(null), 0);
        expect(
          WorshipHeatmapCalculator.intensityFor(
            const DailyWorshipLog(dateKey: '2026-12-01'),
          ),
          0,
        );
        expect(
          WorshipHeatmapCalculator.intensityFor(
            const DailyWorshipLog(
              dateKey: '2026-12-01',
              fajr: FardStatus.onTime,
              morningAdhkar: true,
            ),
          ),
          1,
        );
        expect(
          WorshipHeatmapCalculator.intensityFor(
            const DailyWorshipLog(
              dateKey: '2026-12-01',
              fajr: FardStatus.congregation,
              dhuhr: FardStatus.onTime,
              asr: FardStatus.onTime,
              quranWird: true,
            ),
          ),
          2,
        );
        expect(
          WorshipHeatmapCalculator.intensityFor(
            const DailyWorshipLog(
              dateKey: '2026-12-01',
              fajr: FardStatus.congregation,
              dhuhr: FardStatus.congregation,
              asr: FardStatus.onTime,
              maghrib: FardStatus.onTime,
              isha: FardStatus.onTime,
              quranWird: true,
            ),
          ),
          3,
        );
        expect(
          WorshipHeatmapCalculator.intensityFor(
            const DailyWorshipLog(
              dateKey: '2026-12-01',
              fajr: FardStatus.congregation,
              dhuhr: FardStatus.congregation,
              asr: FardStatus.congregation,
              maghrib: FardStatus.congregation,
              isha: FardStatus.congregation,
              quranWird: true,
              morningAdhkar: true,
              eveningAdhkar: true,
            ),
          ),
          4,
        );

        // Qada does not count as completed on time.
        expect(
          WorshipHeatmapCalculator.intensityFor(
            const DailyWorshipLog(dateKey: '2026-12-01', fajr: FardStatus.qada),
          ),
          0,
        );

        expect(
          WorshipHeatmapCalculator.buildMonthlyDays(
            const {},
            year: 2024,
            month: 2,
          ),
          hasLength(29),
        );
        expect(
          WorshipHeatmapCalculator.buildYearlyDays(const {}, year: 2024),
          hasLength(366),
        );
        expect(
          WorshipHeatmapCalculator.buildYearlyDays(const {}, year: 2026),
          hasLength(365),
        );

        final logs = <String, DailyWorshipLog>{
          '2026-12-10': const DailyWorshipLog(
            dateKey: '2026-12-10',
            quranWird: true,
          ),
          '2026-12-11': const DailyWorshipLog(
            dateKey: '2026-12-11',
            quranWird: true,
          ),
          '2026-12-12': const DailyWorshipLog(
            dateKey: '2026-12-12',
            quranWird: true,
          ),
          // Future entries after today must be ignored.
          '2026-12-28': const DailyWorshipLog(
            dateKey: '2026-12-28',
            quranWird: true,
          ),
          '2026-12-29': const DailyWorshipLog(
            dateKey: '2026-12-29',
            quranWird: true,
          ),
          '2026-12-30': const DailyWorshipLog(
            dateKey: '2026-12-30',
            quranWird: true,
          ),
          '2026-12-31': const DailyWorshipLog(
            dateKey: '2026-12-31',
            quranWird: true,
          ),
        };
        expect(
          WorshipHeatmapCalculator.longestStreak(
            logs,
            today: DateTime(2026, 12, 27),
          ),
          3,
        );
      },
    );

    testWidgets(
      'WorshipHeatmapScreen toggles monthly/yearly, inspects day & enforces PrivacyGate on 360x640 1.35x',
      (tester) async {
        SharedPreferences.setMockInitialValues(<String, Object>{});
        final prefs = await SharedPreferences.getInstance();
        final todayKey = WorshipCalculator.dateKey(DateTime.now());
        final sampleLogs = <String, DailyWorshipLog>{
          todayKey: DailyWorshipLog(
            dateKey: todayKey,
            fajr: FardStatus.congregation,
            dhuhr: FardStatus.onTime,
            quranWird: true,
            morningAdhkar: true,
          ),
        };
        await WorshipRepository(prefs).saveAll(sampleLogs);

        tester.view.physicalSize = const Size(360, 640);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        await tester.pumpWidget(
          _wrapRtl(
            const WorshipHeatmapScreen(),
            prefs: prefs,
            scopeKey: UniqueKey(),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('خريطة المواظبة'), findsOneWidget);
        expect(find.text('الأقل'), findsOneWidget);
        expect(find.text('الأكثر'), findsOneWidget);

        // Scroll to and tap day 1 inside the monthly GridView (not stat card '1').
        final dayOneCell = find.descendant(
          of: find.byType(GridView),
          matching: find.text('1'),
        );
        await tester.scrollUntilVisible(
          dayOneCell,
          150,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.tap(dayOneCell);
        await tester.pumpAndSettle();
        await tester.scrollUntilVisible(
          find.textContaining('الفروض:'),
          200,
          scrollable: find.byType(Scrollable).first,
        );
        expect(find.textContaining('الفروض:'), findsOneWidget);

        // Switch to yearly heatmap (scroll back up after inspecting day card).
        await tester.scrollUntilVisible(
          find.text('سنوي'),
          -200,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.tap(find.text('سنوي'));
        await tester.pumpAndSettle();
        expect(find.text('أيام السنة النشطة'), findsOneWidget);
        expect(tester.takeException(), isNull);

        // Verify PrivacyGate blocks when worshipTracker is locked.
        final lockRepo = PrivacyLockRepository(prefs);
        await lockRepo.setPin('1234');
        await lockRepo.saveConfig(
          const PrivacyLockConfig(enabled: true, biometricEnabled: false),
        );

        await tester.pumpWidget(
          _wrapRtl(
            const WorshipHeatmapScreen(),
            prefs: prefs,
            scopeKey: UniqueKey(),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('الأقل'), findsNothing);
        expect(find.text('فتح بالرمز'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'WorshipTrackerScreen renders heatmap shortcut card cleanly on 360x640 1.35x',
      (tester) async {
        SharedPreferences.setMockInitialValues(<String, Object>{});
        final prefs = await SharedPreferences.getInstance();
        tester.view.physicalSize = const Size(360, 640);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        await tester.pumpWidget(
          _wrapRtl(const WorshipTrackerScreen(), prefs: prefs),
        );
        await tester.pumpAndSettle();

        expect(find.text('خريطة المواظبة (شهري وسنوي)'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );
  });
}
