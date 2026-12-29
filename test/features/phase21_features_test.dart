import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/data/latest_all.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;
import 'package:wird/app/theme/wird_theme.dart';
import 'package:wird/core/constants/app_constants.dart';
import 'package:wird/core/database/app_database.dart';
import 'package:wird/core/errors/result.dart';
import 'package:wird/core/providers/core_providers.dart';
import 'package:wird/core/storage/user_preferences.dart';
import 'package:wird/features/audio_library/data/reciters_catalog_repository.dart';
import 'package:wird/features/audio_library/domain/audio_library_entities.dart';
import 'package:wird/features/audio_library/presentation/audio_library_screen.dart';
import 'package:wird/features/mushaf_scanned/domain/mushaf_edition_entities.dart';
import 'package:wird/features/mushaf_scanned/presentation/mushaf_editions_screen.dart';
import 'package:wird/features/prayer_times/data/world_locations_repository.dart';
import 'package:wird/features/prayer_times/domain/prayer_entities.dart';
import 'package:wird/features/prayer_times/domain/prayer_repositories.dart';
import 'package:wird/features/prayer_times/domain/world_location_entities.dart';
import 'package:wird/features/prayer_times/presentation/city_picker_sheet.dart';
import 'package:wird/features/prayer_times/presentation/prayer_providers.dart';
import 'package:wird/features/quran/domain/audio_entities.dart';

final class _NoopNotifications implements AdhanNotificationService {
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

Widget _rtlApp({
  required List<dynamic> overrides,
  required Widget child,
  double textScale = 1.4,
}) {
  return ProviderScope(
    overrides: overrides.cast(),
    child: MaterialApp(
      locale: const Locale('ar'),
      supportedLocales: const <Locale>[Locale('ar')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      theme: WirdTheme.light(),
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
  TestWidgetsFlutterBinding.ensureInitialized();

  late List<QuranReciter> preloadedReciters;
  late List<WorldCountryEntry> preloadedCountries;

  setUpAll(() async {
    tz_data.initializeTimeZones();
    await initializeDateFormatting('ar');
    preloadedReciters = RecitersCatalogRepository.parseCompactCatalogJson(
      File(RecitersCatalogRepository.assetPath).readAsStringSync(),
    );
    preloadedCountries = WorldLocationsRepository.parseCompactJson(
      File(WorldLocationsRepository.assetPath).readAsStringSync(),
    );
  });

  group('Phase 21: Full MP3Quran v3 Reciters Catalog', () {
    test('bundled reciters_catalog.json has 200+ reciters, 300+ moshafs, multi-riwayah, and strict surah_list', () {
      final reciters = preloadedReciters;

      expect(reciters.length, greaterThanOrEqualTo(300));
      final uniqueNames = reciters.map((r) => r.nameAr).toSet();
      expect(uniqueNames.length, greaterThanOrEqualTo(240));
      expect(reciters.map((r) => r.id).toSet().length, reciters.length);

      // Every curated legacy ID is preserved.
      final loadedIds = reciters.map((r) => r.id).toSet();
      for (final curated in QuranReciter.catalog) {
        expect(
          loadedIds.contains(curated.id),
          isTrue,
          reason: 'Missing curated legacy reciter ID: ${curated.id}',
        );
      }

      // All URLs are valid HTTPS ending in slash, and partial surah lists obey 1..114.
      for (final r in reciters) {
        expect(r.surahServerBaseUrl, startsWith('https://'));
        expect(r.surahServerBaseUrl, endsWith('/'));
        expect(r.surahUrl(1), endsWith('001.mp3'));
        if (!r.hasFullMushaf) {
          expect(r.availableSurahIds, isNotNull);
          expect(r.availableSurahIds, isNotEmpty);
          expect(r.availableSurahIds!.every((s) => s >= 1 && s <= 114), isTrue);
          final missing = List<int>.generate(
            114,
            (i) => i + 1,
          ).firstWhere((s) => !r.availableSurahIds!.contains(s));
          expect(r.hasSurah(missing), isFalse);
        }
      }

      // Verify riwayah groups and styles are all populated.
      expect(
        filterReciters(
          reciters: reciters,
          riwayahFilter: ReciterRiwayahFilter.hafs,
        ).length,
        greaterThan(200),
      );
      expect(
        filterReciters(
          reciters: reciters,
          riwayahFilter: ReciterRiwayahFilter.warsh,
        ).length,
        greaterThanOrEqualTo(14),
      );
      expect(
        filterReciters(
          reciters: reciters,
          riwayahFilter: ReciterRiwayahFilter.qalun,
        ).length,
        greaterThanOrEqualTo(10),
      );
      expect(
        filterReciters(
          reciters: reciters,
          riwayahFilter: ReciterRiwayahFilter.duri,
        ).length,
        greaterThanOrEqualTo(10),
      );
      expect(
        filterReciters(
          reciters: reciters,
          riwayahFilter: ReciterRiwayahFilter.other,
        ).length,
        greaterThanOrEqualTo(10),
      );
      expect(
        filterReciters(
          reciters: reciters,
          styleFilter: ReciterStyleFilter.muallim,
        ),
        isNotEmpty,
      );
      expect(
        filterReciters(reciters: reciters, completeOnly: true).length,
        greaterThan(200),
      );
      expect(
        filterReciters(
          reciters: reciters,
          completeOnly: true,
        ).every((r) => r.hasFullMushaf),
        isTrue,
      );

      // Normalized Arabic search finds non-curated reciters without hamzas/tashkeel.
      expect(
        filterReciters(reciters: reciters, query: 'احمد الحواشي'),
        isNotEmpty,
      );

      // Registering extended catalog allows QuranReciter.byId to resolve new MP3Quran IDs.
      QuranReciter.registerExtendedCatalog(reciters);
      final newEntry = reciters.firstWhere((r) => r.id.startsWith('mp3q_'));
      expect(QuranReciter.byId(newEntry.id).id, newEntry.id);
    });
  });

  group('Phase 21: Expanded Verified Scanned Mushaf Editions', () {
    test('all 15 editions across 6 riwayat + Tajweed + IndoPak 610p map cleanly with zero OOB', () {
      expect(MushafEditionRegistry.catalog.length, 15);
      expect(MushafEditionRegistry.catalog.map((e) => e.id).toSet().length, 15);

      for (final filter in MushafEditionFilter.values) {
        expect(
          MushafEditionRegistry.forFilter(filter),
          isNotEmpty,
          reason: 'Filter $filter returned no editions',
        );
      }

      final indopak = MushafEditionRegistry.byId('indopak_15_line');
      expect(indopak.totalPages, 610);
      expect(indopak.isIndoPak, isTrue);
      for (var p = 1; p <= indopak.totalPages; p++) {
        final ref604 = indopak.toReference604Page(p);
        expect(ref604, inInclusiveRange(1, 604));
      }
      expect(indopak.toReference604Page(1), 1);
      expect(indopak.toReference604Page(610), 604);

      expect(
        MushafEditionRegistry.byId('madinah_qalun_hd').pageUrl(1),
        endsWith('page001.png'),
      );
      expect(
        MushafEditionRegistry.byId('motakafi_shubah').pageUrl(604),
        endsWith('604.webp'),
      );
      expect(
        MushafEditionRegistry.byId('motakafi_duri').pageUrl(302),
        endsWith('302.webp'),
      );
      expect(
        MushafEditionRegistry.byId('motakafi_susi').pageUrl(1),
        endsWith('001.webp'),
      );
      expect(AppConstants.appVersion, '3.6.0');
    });
  });

  group('Phase 21: World Countries & Admin-1 States Database (Offline)', () {
    test('covers 250 countries, 0 empty countries, valid IANA timezones, exact 58 DZ wilayas, and smart methods', () {
      final countries = preloadedCountries;

      expect(countries.length, greaterThanOrEqualTo(195));
      expect(countries.where((c) => c.states.isEmpty), isEmpty);
      expect(countries.where((c) => c.isArab).length, 22);

      var totalStates = 0;
      for (final country in countries) {
        expect(country.iso2, isNotEmpty);
        expect(country.nameAr, isNotEmpty);
        expect(country.nameEn, isNotEmpty);
        for (final st in country.states) {
          totalStates++;
          expect(st.nameAr, isNotEmpty);
          expect(st.latitude, inInclusiveRange(-90.0, 90.0));
          expect(st.longitude, inInclusiveRange(-180.0, 180.0));
          // Throws LocationNotFoundException if invalid!
          expect(() => tz.getLocation(st.timezoneId), returnsNormally);
        }
      }
      expect(totalStates, greaterThan(5000));

      // Algeria: exact 58 audited wilayas ordered 01..58.
      final dz = countries.firstWhere((c) => c.iso2 == 'DZ');
      expect(dz.suggestedMethod, CalculationMethodId.algeria);
      expect(dz.states.length, 58);
      expect(dz.states.first.code, '01');
      expect(dz.states.first.nameAr, 'أدرار');
      expect(dz.states.last.code, '58');
      expect(dz.states.last.nameAr, 'المنيعة');
      expect(dz.states.every((s) => s.timezoneId == 'Africa/Algiers'), isTrue);

      // Key Arab & global countries.
      final eg = countries.firstWhere((c) => c.iso2 == 'EG');
      expect(eg.states.length, 27);
      expect(eg.suggestedMethod, CalculationMethodId.egyptian);

      final sa = countries.firstWhere((c) => c.iso2 == 'SA');
      expect(sa.states.length, 13);
      expect(sa.suggestedMethod, CalculationMethodId.ummAlQura);

      final tr = countries.firstWhere((c) => c.iso2 == 'TR');
      expect(tr.states.length, 81);
      expect(tr.suggestedMethod, CalculationMethodId.turkey);

      final us = countries.firstWhere((c) => c.iso2 == 'US');
      expect(us.states.length, greaterThanOrEqualTo(50));
      expect(us.suggestedMethod, CalculationMethodId.northAmerica);
      expect(us.states.map((s) => s.timezoneId).toSet().length, greaterThan(5));
    });
  });

  group('Phase 21: Responsive 360x640 1.4x Overflow & Flow Widget Tests', () {
    testWidgets(
      'CityPickerSheet two-level flow (Arab filter -> Algeria 58 wilayas -> search & pick) works with zero overflow',
      (tester) async {
        tester.view.physicalSize = const Size(360, 640);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        SharedPreferences.setMockInitialValues(<String, Object>{});
        final prefs = await SharedPreferences.getInstance();
        final db = AppDatabase(NativeDatabase.memory());
        addTearDown(db.close);
        CityLocation? picked;

        await tester.pumpWidget(
          _rtlApp(
            overrides: [
              sharedPreferencesProvider.overrideWithValue(prefs),
              appDatabaseProvider.overrideWithValue(db),
              adhanNotificationServiceProvider.overrideWithValue(
                _NoopNotifications(),
              ),
              worldCountriesProvider.overrideWith(
                (ref) async => preloadedCountries,
              ),
            ],
            child: Scaffold(
              body: Builder(
                builder: (context) => Center(
                  child: FilledButton(
                    onPressed: () async {
                      picked = await showCityPickerSheet(context);
                    },
                    child: const Text('فتح'),
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.tap(find.text('فتح'));
        await tester.pumpAndSettle();
        expect(find.text('الجزائر'), findsOneWidget);
        expect(tester.takeException(), isNull);

        // Filter Arab countries.
        await tester.tap(find.text('الدول العربية'));
        await tester.pumpAndSettle();
        expect(find.text('الجزائر'), findsOneWidget);

        // Open Algeria (Level 2).
        await tester.tap(find.text('الجزائر'));
        await tester.pumpAndSettle();
        expect(find.textContaining('58'), findsWidgets);
        expect(tester.takeException(), isNull);

        // Search by wilaya code 31 (Oran / وهران).
        await tester.enterText(find.byType(TextField), '31');
        await tester.pumpAndSettle();
        expect(find.text('وهران'), findsOneWidget);

        await tester.tap(find.text('وهران'));
        await tester.pumpAndSettle();

        expect(picked, isNotNull);
        expect(picked!.nameAr, 'وهران');
        expect(picked!.countryAr, 'الجزائر');
        expect(picked!.timezoneId, 'Africa/Algiers');
        expect(picked!.suggestedMethod, CalculationMethodId.algeria);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'AudioLibraryScreen (303 reciters) and one-handed filter sheet render cleanly at 360x640 1.4x',
      (tester) async {
        tester.view.physicalSize = const Size(360, 640);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        SharedPreferences.setMockInitialValues(<String, Object>{});
        final prefs = await SharedPreferences.getInstance();
        final db = AppDatabase(NativeDatabase.memory());
        addTearDown(db.close);

        await tester.pumpWidget(
          _rtlApp(
            overrides: [
              sharedPreferencesProvider.overrideWithValue(prefs),
              appDatabaseProvider.overrideWithValue(db),
              recitersCatalogProvider.overrideWith(
                () => _PreloadedRecitersNotifier(preloadedReciters),
              ),
            ],
            child: const AudioLibraryScreen(),
          ),
        );
        await tester.pumpAndSettle();
        expect(
          find.textContaining('القراء (${preloadedReciters.length})'),
          findsOneWidget,
        );
        expect(find.textContaining('مصحف كامل'), findsWidgets);
        expect(tester.takeException(), isNull);

        // Open one-handed filter sheet.
        await tester.tap(find.byTooltip('تصفية القراء'));
        await tester.pumpAndSettle();
        expect(find.text('مصاحف كاملة فقط (114 سورة)'), findsOneWidget);
        expect(tester.takeException(), isNull);
        await tester.ensureVisible(find.text('تطبيق'));
        await tester.tap(find.text('تطبيق'));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'MushafEditionsScreen (15 editions) renders cleanly with IndoPak & all filter chips at 360x640 1.4x',
      (tester) async {
        tester.view.physicalSize = const Size(360, 640);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        SharedPreferences.setMockInitialValues(<String, Object>{});
        final prefs = await SharedPreferences.getInstance();
        final db = AppDatabase(NativeDatabase.memory());
        addTearDown(db.close);

        await tester.pumpWidget(
          _rtlApp(
            overrides: [
              sharedPreferencesProvider.overrideWithValue(prefs),
              appDatabaseProvider.overrideWithValue(db),
            ],
            child: const MushafEditionsScreen(),
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 250));
        expect(find.text('المصاحف الورقية'), findsOneWidget);
        expect(find.textContaining('15 طبعة'), findsOneWidget);
        expect(find.text('الخط الهندي'), findsWidgets);
        expect(tester.takeException(), isNull);
      },
    );
  });
}

final class _PreloadedRecitersNotifier extends RecitersCatalogNotifier {
  _PreloadedRecitersNotifier(this._items);
  final List<QuranReciter> _items;

  @override
  Future<List<QuranReciter>> build() async => _items;
}
