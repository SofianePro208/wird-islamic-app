import 'dart:convert';
import 'dart:io';

import 'package:audio_service/audio_service.dart';
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:wird/app/theme/wird_theme.dart';
import 'package:wird/core/constants/app_constants.dart';
import 'package:wird/core/database/app_database.dart';
import 'package:wird/core/errors/result.dart';
import 'package:wird/core/providers/core_providers.dart';
import 'package:wird/features/audio_library/domain/audio_library_entities.dart';
import 'package:wird/features/backup/data/backup_service.dart';
import 'package:wird/features/backup/domain/backup_entities.dart';
import 'package:wird/features/home/domain/home_layout.dart';
import 'package:wird/features/home/presentation/home_customize_screen.dart';
import 'package:wird/features/home/presentation/home_layout_providers.dart';
import 'package:wird/features/live_radio/domain/radio_entities.dart';
import 'package:wird/features/onboarding/presentation/onboarding_providers.dart';
import 'package:wird/features/onboarding/presentation/onboarding_screen.dart';
import 'package:wird/features/prayer_times/domain/prayer_entities.dart';
import 'package:wird/features/prayer_times/domain/prayer_repositories.dart';
import 'package:wird/features/prayer_times/presentation/prayer_providers.dart';
import 'package:wird/features/quran/data/android_auto_media_tree.dart';
import 'package:wird/features/quran/domain/audio_entities.dart';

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

Widget _rtlApp({required Widget child, double textScale = 1.4}) {
  return MaterialApp(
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
  );
}

void main() {
  setUpAll(() async {
    await initializeDateFormatting('ar');
  });

  group('Phase 19 Onboarding & version metadata', () {
    test('appVersion is 4.0.0', () {
      expect(AppConstants.appVersion, '4.0.0');
    });

    test(
      'shows onboarding on fresh install and skips for v2.0.0 upgrades',
      () async {
        SharedPreferences.setMockInitialValues(<String, Object>{});
        final freshPrefs = await SharedPreferences.getInstance();
        expect(
          OnboardingCompletedNotifier.shouldShowOnboarding(freshPrefs),
          isTrue,
        );

        SharedPreferences.setMockInitialValues(<String, Object>{
          'theme_mode': 'dark',
        });
        final upgradePrefs = await SharedPreferences.getInstance();
        expect(
          OnboardingCompletedNotifier.shouldShowOnboarding(upgradePrefs),
          isFalse,
        );

        final container = ProviderContainer(
          overrides: [sharedPreferencesProvider.overrideWithValue(freshPrefs)],
        );
        addTearDown(container.dispose);

        expect(container.read(onboardingCompletedProvider), isFalse);
        await container.read(onboardingCompletedProvider.notifier).complete();
        expect(container.read(onboardingCompletedProvider), isTrue);
        expect(
          freshPrefs.getBool(OnboardingCompletedNotifier.storageKey),
          isTrue,
        );

        await container
            .read(onboardingCompletedProvider.notifier)
            .resetForReplay();
        expect(container.read(onboardingCompletedProvider), isFalse);
      },
    );
  });

  group('Modular Home Dashboard & Backup/Restore', () {
    test('supports reorder, hide/show, malformed recovery, and defaults', () {
      var config = HomeLayoutConfig.defaults();
      expect(config.order.length, HomeCardId.values.length);
      expect(config.visibleCards.length, 10);

      config = config.toggleVisibility(HomeCardId.dailyAyah, visible: false);
      expect(config.isVisible(HomeCardId.dailyAyah), isFalse);
      expect(config.visibleCards.length, 9);

      final first = config.order.first;
      config = config.reorder(0, 3);
      expect(config.order[2], first);

      final roundTripped = HomeLayoutConfig.fromJsonString(
        config.toJsonString(),
      );
      expect(roundTripped.order, config.order);
      expect(roundTripped.hidden, config.hidden);

      final recovered = HomeLayoutConfig.fromJsonString(
        '{"order":["nextPrayer","unknown_card"],"hidden":["dailyHadith"]}',
      );
      expect(recovered.order.first, HomeCardId.nextPrayer);
      expect(recovered.order.length, HomeCardId.values.length);
      expect(recovered.isVisible(HomeCardId.dailyHadith), isFalse);

      final fallback = HomeLayoutConfig.fromJsonString('not-valid-json');
      expect(fallback.order, HomeLayoutConfig.defaultOrder);
    });

    test(
      'BackupService preserves home layout & preferred Mushaf style',
      () async {
        SharedPreferences.setMockInitialValues(<String, Object>{});
        final srcPrefs = await SharedPreferences.getInstance();
        final srcDb = AppDatabase(NativeDatabase.memory());
        addTearDown(srcDb.close);

        final customLayout = HomeLayoutConfig.defaults()
            .toggleVisibility(HomeCardId.dailyHadith, visible: false)
            .reorder(1, 4);
        await srcPrefs.setString(
          HomeLayoutConfig.storageKey,
          customLayout.toJsonString(),
        );
        await srcPrefs.setString(
          PreferredMushafStyleNotifier.storageKey,
          PreferredMushafStyle.scanned.storageValue,
        );

        final exported = await BackupService(
          db: srcDb,
          prefs: srcPrefs,
        ).exportJson();
        expect(exported.isSuccess, isTrue);

        final decoded = BackupCodec.decodeAndValidate(exported.valueOrNull!);
        expect(decoded.isSuccess, isTrue);

        SharedPreferences.setMockInitialValues(<String, Object>{});
        final dstPrefs = await SharedPreferences.getInstance();
        final dstDb = AppDatabase(NativeDatabase.memory());
        addTearDown(dstDb.close);

        final restored = await BackupService(
          db: dstDb,
          prefs: dstPrefs,
        ).restore(decoded.valueOrNull!);
        expect(restored.isSuccess, isTrue);

        final restoredLayout = HomeLayoutConfig.fromJsonString(
          dstPrefs.getString(HomeLayoutConfig.storageKey),
        );
        expect(restoredLayout.order, customLayout.order);
        expect(restoredLayout.isVisible(HomeCardId.dailyHadith), isFalse);
        expect(
          PreferredMushafStyle.fromStorage(
            dstPrefs.getString(PreferredMushafStyleNotifier.storageKey),
          ),
          PreferredMushafStyle.scanned,
        );
      },
    );
  });

  group('Android Auto Media Browse Tree', () {
    test('surahNamesAr matches exact 114 surahs from Tanzil seed', () {
      final seed = jsonDecode(
        File('assets/data/quran_seed.json').readAsStringSync(),
      ) as Map<String, dynamic>;
      final expectedNames = (seed['surahs'] as List<dynamic>)
          .cast<Map<String, dynamic>>()
          .map((s) => s['nameAr'] as String)
          .toList();
      expect(AndroidAutoMediaTree.surahNamesAr, expectedNames);
      expect(AndroidAutoMediaTree.surahNamesAr.length, 114);
    });

    test('exposes favorites, live radio, Hafs, Warsh, and reciter surahs', () {
      final favRadioId = QuranRadioStation.catalog.first.id;
      const tree = AndroidAutoMediaTree(
        favoriteReciterIds: <String>{'husary_hafs'},
        playlists: <AudioPlaylist>[
          AudioPlaylist(
            id: 'sleep',
            nameAr: 'سور النوم',
            tracks: <AudioTrackRef>[
              AudioTrackRef(
                reciterId: 'husary_hafs',
                surahId: 67,
                surahNameAr: 'الملك',
                totalAyahs: 30,
              ),
            ],
          ),
        ],
      );
      final treeWithRadioFav = AndroidAutoMediaTree(
        favoriteReciterIds: const <String>{'husary_hafs'},
        favoriteRadioIds: <String>{favRadioId},
        playlists: tree.playlists,
      );

      final root = treeWithRadioFav.getChildren(AudioService.browsableRootId);
      expect(root.map((e) => e.title).toList(), <String>[
        'المفضلة الصوتية',
        'إذاعات القرآن المباشرة',
        'قراء حفص',
        'قراء ورش',
      ]);
      expect(root.every((e) => e.playable == false), isTrue);

      final favs = treeWithRadioFav.getChildren(
        AndroidAutoMediaTree.favFolderId,
      );
      expect(favs.length, 3);
      expect(favs.any((e) => e.id == 'play:radio:$favRadioId'), isTrue);
      expect(favs.any((e) => e.id == 'reciter:husary_hafs'), isTrue);
      expect(favs.any((e) => e.id == 'play:surah:husary_hafs:67'), isTrue);

      final radios = treeWithRadioFav.getChildren(
        AndroidAutoMediaTree.radioFolderId,
      );
      expect(radios.length, QuranRadioStation.catalog.length);
      expect(radios.every((e) => e.playable == true), isTrue);

      final hafs = treeWithRadioFav.getChildren(
        AndroidAutoMediaTree.hafsFolderId,
      );
      expect(hafs.length, 22);

      final warsh = treeWithRadioFav.getChildren(
        AndroidAutoMediaTree.warshFolderId,
      );
      expect(warsh.length, 12);

      final husarySurahs = treeWithRadioFav.getChildren('reciter:husary_hafs');
      expect(husarySurahs.length, 114);
      expect(husarySurahs.first.title, 'سورة الفاتحة');
      expect(husarySurahs.last.title, 'سورة الناس');
      expect(husarySurahs.first.id, 'play:surah:husary_hafs:1');

      // Partial reciter must expose only verified available surahs (zero 404).
      final hazza = QuranReciter.byId('hazza_balushi_hafs');
      final hazzaSurahs = treeWithRadioFav.getChildren('reciter:${hazza.id}');
      expect(hazzaSurahs.length, hazza.availableSurahCount);
    });
  });

  group('Phase 19 UI checks at 360x640 with 1.4x font scale', () {
    testWidgets('OnboardingScreen walks all 4 steps cleanly without overflow', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(360, 640);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      SharedPreferences.setMockInitialValues(<String, Object>{});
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
          child: _rtlApp(child: const OnboardingScreen()),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.textContaining('مرحباً بك'), findsOneWidget);
      expect(tester.takeException(), isNull);

      await tester.tap(find.text('التالي'));
      await tester.pumpAndSettle();
      expect(find.text('الموقع وهيئة حساب المواقيت'), findsOneWidget);
      expect(tester.takeException(), isNull);

      await tester.tap(find.text('التالي'));
      await tester.pumpAndSettle();
      expect(find.text('المصحف وأسلوب القراءة'), findsOneWidget);
      expect(tester.takeException(), isNull);

      await tester.tap(find.text('التالي'));
      await tester.pumpAndSettle();
      expect(find.text('الإشعارات والتذكيرات'), findsOneWidget);
      expect(tester.takeException(), isNull);

      await tester.tap(find.text('ابدأ الآن'));
      await tester.pumpAndSettle();
      expect(prefs.getBool(OnboardingCompletedNotifier.storageKey), isTrue);
    });

    testWidgets('HomeCustomizeScreen toggles and resets cleanly at 360x640', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(360, 640);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      SharedPreferences.setMockInitialValues(<String, Object>{});
      final prefs = await SharedPreferences.getInstance();
      final container = ProviderContainer(
        overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
      );
      addTearDown(container.dispose);

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: _rtlApp(child: const HomeCustomizeScreen()),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('تخصيص الرئيسية'), findsOneWidget);
      expect(find.text('وضع رمضان والإمساكية'), findsOneWidget);
      expect(tester.takeException(), isNull);

      final firstSwitch = find.byType(Switch).first;
      await tester.tap(firstSwitch);
      await tester.pumpAndSettle();
      expect(
        container.read(homeLayoutProvider).isVisible(HomeCardId.ramadanBanner),
        isFalse,
      );

      await tester.tap(find.text('الافتراضي'));
      await tester.pumpAndSettle();
      expect(
        container.read(homeLayoutProvider).isVisible(HomeCardId.ramadanBanner),
        isTrue,
      );
      expect(tester.takeException(), isNull);
    });
  });
}
