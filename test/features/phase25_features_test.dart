import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/data/latest.dart' as tz_data;
import 'package:wird/app/theme/wird_theme.dart';
import 'package:wird/core/constants/app_constants.dart';
import 'package:wird/core/database/app_database.dart';
import 'package:wird/core/errors/result.dart';
import 'package:wird/core/platform/wird_platform_bridge.dart';
import 'package:wird/core/providers/core_providers.dart';
import 'package:wird/core/storage/user_preferences.dart';
import 'package:wird/core/utils/wird_number_formatter.dart';
import 'package:wird/features/backup/data/backup_service.dart';
import 'package:wird/features/backup/domain/backup_entities.dart';
import 'package:wird/features/floating_adhkar/data/floating_adhkar_repository.dart';
import 'package:wird/features/floating_adhkar/domain/floating_adhkar_entities.dart';
import 'package:wird/features/floating_adhkar/presentation/floating_adhkar_providers.dart';
import 'package:wird/features/hijri_calendar/domain/hijri_calendar_service.dart';
import 'package:wird/features/hijri_calendar/presentation/hijri_calendar_view.dart';
import 'package:wird/features/home/domain/quick_wird_helper.dart';
import 'package:wird/features/home/domain/time_aware_card.dart';
import 'package:wird/features/prayer_times/data/adhan_notification_service_impl.dart';
import 'package:wird/features/prayer_times/data/prayer_settings_repository_impl.dart';
import 'package:wird/features/prayer_times/domain/prayer_calculator.dart';
import 'package:wird/features/prayer_times/domain/prayer_entities.dart';
import 'package:wird/features/prayer_times/domain/prayer_repositories.dart';
import 'package:wird/features/prayer_times/domain/smart_reminders_planner.dart';
import 'package:wird/features/prayer_times/presentation/prayer_providers.dart';
import 'package:wird/features/prayer_times/presentation/prayer_settings_screen.dart';
import 'package:wird/features/prayer_times/presentation/prayer_times_screen.dart';
import 'package:wird/features/quran/domain/quran_navigation_helper.dart';
import 'package:wird/features/widgets_studio/data/widget_studio_repository.dart';
import 'package:wird/features/widgets_studio/domain/widget_style_entities.dart';

final _easternDigitsRegex = RegExp(r'[٠-٩۰-۹]');

class _FakeNotifService implements AdhanNotificationService {
  _FakeNotifService({this.granted = true});
  bool granted;

  @override
  Future<void> cancelAll() async {}

  @override
  Future<NotificationPermissionStatus> getPermissionStatus() async =>
      NotificationPermissionStatus(
        notificationsGranted: granted,
        exactAlarmsGranted: granted,
      );

  @override
  Future<void> initialize() async {}

  @override
  Future<Result<NotificationPermissionStatus>> requestPermissions() async =>
      Success<NotificationPermissionStatus>(
        NotificationPermissionStatus(
          notificationsGranted: granted,
          exactAlarmsGranted: granted,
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
  Future<Result<void>> sendTestNotification({AdhanSoundOption? sound}) async =>
      const Success<void>(null);

  @override
  void setNotificationTapHandler(void Function(String route) onRoute) {}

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
  Future<String?> takeLaunchRoute() async => null;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    tz_data.initializeTimeZones();
    await initializeDateFormatting('ar_DZ');
    await initializeDateFormatting('ar');
  });

  group('Phase 25 — Version Metadata', () {
    test('AppConstants.appVersion and pubspec.yaml match 4.0.0+400', () {
      expect(AppConstants.appVersion, '4.0.0');
      final pubspec = File('pubspec.yaml').readAsStringSync();
      expect(pubspec, contains('version: 4.0.0+400'));
    });
  });

  group('Phase 25 — First-Launch Floating Adhkar Fix & Customization', () {
    test('auto-enables, clears pending flag, and triggers immediate preview on resume', () async {
      var overlayGranted = false;
      var configureCalls = 0;
      var previewCalls = 0;
      Map<Object?, Object?>? lastConfiguredPayload;

      const channel = MethodChannel(WirdPlatformBridge.channelName);
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (call) async {
            switch (call.method) {
              case 'hasOverlayPermission':
                return overlayGranted;
              case 'requestOverlayPermission':
                return true;
              case 'configureFloatingAdhkar':
                configureCalls++;
                lastConfiguredPayload =
                    call.arguments as Map<Object?, Object?>?;
                return true;
              case 'previewFloatingAdhkar':
                previewCalls++;
                return true;
              default:
                return true;
            }
          });
      addTearDown(() {
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(channel, null);
      });

      SharedPreferences.setMockInitialValues(<String, Object>{});
      final prefs = await SharedPreferences.getInstance();
      final notif = _FakeNotifService(granted: false);

      final container = ProviderContainer(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          wirdPlatformBridgeProvider.overrideWithValue(WirdPlatformBridge()),
          adhanNotificationServiceProvider.overrideWithValue(notif),
        ],
      );
      addTearDown(container.dispose);

      final notifier = container.read(floatingAdhkarProvider.notifier);
      await Future<void>.delayed(Duration.zero);

      await notifier.requestEnableAfterPermission();
      expect(
        container.read(floatingAdhkarProvider).pendingEnableFloatingAdhkar,
        isTrue,
      );
      expect(prefs.getBool(FloatingAdhkarController.pendingEnableKey), isTrue);

      // User grants SYSTEM_ALERT_WINDOW in Android Settings and returns.
      overlayGranted = true;
      final autoActivated = await notifier.refreshPermission();

      expect(autoActivated, isTrue);
      final state = container.read(floatingAdhkarProvider);
      expect(state.pendingEnableFloatingAdhkar, isFalse);
      expect(state.config.enabled, isTrue);
      expect(state.notificationsMissingWarning, isTrue);
      expect(configureCalls, greaterThanOrEqualTo(1));
      expect(lastConfiguredPayload?['enabled'], isTrue);

      // Wait for the immediate preview callback (~400ms).
      await Future<void>.delayed(const Duration(milliseconds: 500));
      expect(previewCalls, 1);
    });

    test('supports 4 themes, 5 categories, legacy alias, and 4..20s clamp', () {
      expect(FloatingDhikrTheme.values.length, 4);
      expect(FloatingDhikrCategory.values.length, 5);
      expect(
        FloatingDhikrCategory.fromKey('varied'),
        FloatingDhikrCategory.quranicDuas,
      );
      for (final cat in FloatingDhikrCategory.values) {
        expect(
          kDefaultFloatingDhikrPool.any((entry) => entry.category == cat),
          isTrue,
          reason: 'Missing offline entries for $cat',
        );
      }

      const base = FloatingAdhkarConfig();
      expect(base.copyWith(durationSeconds: 1).durationSeconds, 4);
      expect(base.copyWith(durationSeconds: 45).durationSeconds, 20);
      final payload = base
          .copyWith(
            themeStyle: FloatingDhikrTheme.glass,
            position: FloatingDhikrPosition.center,
            durationSeconds: 4,
          )
          .toNativePayload(themePrimaryArgb: 0xFF0F5C4A);
      expect(payload['themeStyle'], 'glass');
      expect(payload['position'], 'center');
      expect(payload['durationSeconds'], 4);
      expect(payload['themePrimaryArgb'], 0xFF0F5C4A);
    });
  });

  group('Phase 25 — Smart Context Card & Mushaf Deep-Link Fix', () {
    const calc = PrayerCalculator();
    final fridaySchedule = calc.calculateDay(
      date: DateTime(2026, 12, 25),
      location: PrayerLocation.defaultAlgiers,
      method: CalculationMethodId.algeria,
      madhab: MadhabPreference.shafi,
    );

    test(
      'QuranNavigationHelper resolves Al-Kahf (18->293) and Al-Mulk (67->562)',
      () {
        expect(QuranNavigationHelper.hafsStartPages.length, 114);
        expect(QuranNavigationHelper.startPageForSurah(1), 1);
        expect(QuranNavigationHelper.startPageForSurah(18), 293);
        expect(QuranNavigationHelper.startPageForSurah(67), 562);
        expect(QuranNavigationHelper.resolvePage(surahId: 67), 562);
        expect(QuranNavigationHelper.resolvePage(page: 1, surahId: 67), 562);
        expect(QuranNavigationHelper.resolvePage(surahId: 18), 293);
      },
    );

    test('TimeAwareSmartCard never routes Al-Mulk or Al-Kahf to page 1', () {
      // Night (after Isha): Surah Al-Mulk + Sleep Adhkar secondary button.
      final night = TimeAwareSmartCard.resolve(
        schedule: fridaySchedule,
        now: DateTime(2026, 12, 25, 22, 30),
      );
      expect(night.route, contains('surah=67'));
      expect(night.route, contains('page=562'));
      expect(night.secondaryActionLabelAr, 'أذكار النوم');
      expect(night.secondaryRoute, startsWith('/adhkar/category/4'));

      // Friday daytime: Surah Al-Kahf in scanned mode too.
      final friday = TimeAwareSmartCard.resolve(
        schedule: fridaySchedule,
        now: DateTime(2026, 12, 25, 10),
        preferScanned: true,
      );
      expect(friday.route, contains('/quran/scanned'));
      expect(friday.route, contains('surah=18'));
      expect(friday.route, contains('page=293'));

      // Morning & Evening Adhkar categories.
      final saturday = calc.calculateDay(
        date: DateTime(2026, 12, 26),
        location: PrayerLocation.defaultAlgiers,
        method: CalculationMethodId.algeria,
        madhab: MadhabPreference.shafi,
      );
      final morning = TimeAwareSmartCard.resolve(
        schedule: saturday,
        now: DateTime(2026, 12, 26, 8, 30),
      );
      expect(morning.route, startsWith('/adhkar/category/1'));

      final evening = TimeAwareSmartCard.resolve(
        schedule: saturday,
        now: DateTime(2026, 12, 26, 16),
      );
      expect(evening.route, startsWith('/adhkar/category/2'));
    });
  });

  group('Phase 25 — Centralized Numeral Formatting', () {
    test(
      'WirdNumberFormatter enforces Western default and Eastern when enabled',
      () {
        expect(
          WirdNumberFormatter.normalizeDigits(
            'ص ١٢٣ / ۴۵۶ - 789',
            useArabicDigits: false,
          ),
          'ص 123 / 456 - 789',
        );
        expect(
          WirdNumberFormatter.normalizeDigits('12:05', useArabicDigits: true),
          '١٢:٠٥',
        );
        final formattedDate = WirdNumberFormatter.formatDate(
          DateTime(2026, 12, 29),
          'EEEE d MMMM yyyy',
          useArabicDigits: false,
        );
        expect(_easternDigitsRegex.hasMatch(formattedDate), isFalse);
        expect(formattedDate, contains('2026'));

        final formattedDateEastern = WirdNumberFormatter.formatDate(
          DateTime(2026, 12, 29),
          'EEEE d MMMM yyyy',
          useArabicDigits: true,
        );
        expect(formattedDateEastern, contains('٢٠٢٦'));
      },
    );

    test(
      'QuickWirdHelper and SmartRemindersPlanner respect digit preference',
      () {
        final quickWestern = QuickWirdHelper.itemsFor(
          DateTime(2026, 12, 29, 8),
        );
        for (final item in quickWestern) {
          expect(_easternDigitsRegex.hasMatch(item.subtitleAr), isFalse);
        }

        const calc = PrayerCalculator();
        final loc = calc.resolveLocation('Africa/Algiers');
        final schedules = calc.calculateRollingDays(
          startDate: DateTime(2026, 12, 25),
          days: 7,
          location: PrayerLocation.defaultAlgiers,
          method: CalculationMethodId.algeria,
          madhab: MadhabPreference.shafi,
        );
        final planned = SmartRemindersPlanner.plan(
          rollingSchedules: schedules,
          reminders: const SmartRemindersSettings(
            kahfReminderHour: 10,
            kahfReminderMinute: 15,
            morningAdhkarEnabled: true,
            useFixedMorningTime: true,
            morningAdhkarMinute: 45,
            eveningAdhkarEnabled: true,
            useFixedEveningTime: true,
            eveningAdhkarMinute: 15,
            sleepAdhkarEnabled: true,
            witrQiyamEnabled: true,
            witrQiyamMinutesBeforeFajr: 45,
          ),
          now: DateTime(2026, 12, 25),
          tzLocation: loc,
        );

        final kahf = planned.firstWhere(
          (r) => r.kind == SmartReminderKind.fridayKahf,
        );
        expect(kahf.scheduledAt.hour, 10);
        expect(kahf.scheduledAt.minute, 15);
        final morning = planned.firstWhere(
          (r) => r.kind == SmartReminderKind.morningAdhkar,
        );
        expect(morning.scheduledAt.hour, 6);
        expect(morning.scheduledAt.minute, 45);
        final sleep = planned.firstWhere(
          (r) => r.kind == SmartReminderKind.sleepAdhkar,
        );
        expect(sleep.scheduledAt.hour, 22);
        expect(sleep.scheduledAt.minute, 30);
        expect(sleep.routePayload, contains('/adhkar/category/4'));

        for (final item in planned) {
          expect(_easternDigitsRegex.hasMatch(item.title), isFalse);
          expect(_easternDigitsRegex.hasMatch(item.body), isFalse);
        }
      },
    );
  });

  group('Phase 25 — Deeper Customization & Backup/Restore Round-Trip', () {
    test('PrayerSettings resolves 5 modes and independent Fajr sound', () {
      const settings = PrayerSettings(
        adhanSound: AdhanSoundOption.algeria,
        fajrAdhanSound: AdhanSoundOption.makkah,
        ongoingCountdownEnabled: true,
        ongoingCountdownShowHijri: false,
      );
      expect(
        settings.soundFor(PrayerType.fajr, PrayerNotificationMode.adhan),
        AdhanSoundOption.makkah,
      );
      expect(
        settings.soundFor(PrayerType.dhuhr, PrayerNotificationMode.adhan),
        AdhanSoundOption.algeria,
      );
      expect(
        settings.soundFor(PrayerType.asr, PrayerNotificationMode.shortTakbir),
        AdhanSoundOption.takbirShort,
      );
      expect(
        settings.soundFor(PrayerType.maghrib, PrayerNotificationMode.calmTone),
        AdhanSoundOption.calmTone,
      );
      expect(
        settings.soundFor(PrayerType.isha, PrayerNotificationMode.silent),
        AdhanSoundOption.silent,
      );
      expect(
        PrayerNotificationMode.fromName('fullAdhan'),
        PrayerNotificationMode.adhan,
      );
      expect(
        PrayerNotificationMode.fromName('vibrateOnly'),
        PrayerNotificationMode.silent,
      );
      expect(
        LocalAdhanNotificationService.detailsForMode(
          PrayerNotificationMode.silent,
          sound: AdhanSoundOption.silent,
        ).android?.channelId,
        LocalAdhanNotificationService.vibrateChannelId,
      );
    });

    test(
      'Backup/Restore preserves widgets, floating adhkar, and prayer settings',
      () async {
        SharedPreferences.setMockInitialValues(<String, Object>{});
        final srcPrefs = await SharedPreferences.getInstance();
        final srcDb = AppDatabase(NativeDatabase.memory());
        addTearDown(srcDb.close);

        await WidgetStudioRepository(srcPrefs).save(
          const WidgetStyleConfig(
            presetId: 'warm_gold',
            useSystemDefault: false,
            opacity: 0.82,
            fontSize: WidgetFontSize.large,
            showHijriDate: false,
            showDailyDhikr: false,
          ),
        );
        await FloatingAdhkarRepository(srcPrefs).save(
          const FloatingAdhkarConfig(
            enabled: true,
            intervalMinutes: 10,
            durationSeconds: 5,
            position: FloatingDhikrPosition.bottom,
            themeStyle: FloatingDhikrTheme.appTheme,
            categories: {
              FloatingDhikrCategory.tasbih,
              FloatingDhikrCategory.morningEvening,
            },
          ),
        );
        await SharedPrayerSettingsRepository(srcPrefs).save(
          const PrayerSettings(
            adhanSound: AdhanSoundOption.madinah,
            fajrAdhanSound: AdhanSoundOption.algeria,
            ongoingCountdownEnabled: true,
            ongoingCountdownShowHijri: false,
            prayerModes: {
              PrayerType.fajr: PrayerNotificationMode.adhan,
              PrayerType.sunrise: PrayerNotificationMode.off,
              PrayerType.dhuhr: PrayerNotificationMode.shortTakbir,
              PrayerType.asr: PrayerNotificationMode.calmTone,
              PrayerType.maghrib: PrayerNotificationMode.silent,
              PrayerType.isha: PrayerNotificationMode.adhan,
            },
            smartReminders: SmartRemindersSettings(
              kahfReminderHour: 11,
              kahfReminderMinute: 20,
              useFixedMorningTime: true,
              morningAdhkarHour: 7,
              morningAdhkarMinute: 0,
              sleepAdhkarEnabled: true,
              sleepAdhkarHour: 23,
              sleepAdhkarMinute: 15,
            ),
          ),
        );

        final exported = await BackupService(
          db: srcDb,
          prefs: srcPrefs,
        ).exportJson();
        expect(exported.isSuccess, isTrue);

        SharedPreferences.setMockInitialValues(<String, Object>{});
        final dstPrefs = await SharedPreferences.getInstance();
        final dstDb = AppDatabase(NativeDatabase.memory());
        addTearDown(dstDb.close);

        final parsed = BackupCodec.decodeAndValidate(exported.valueOrNull!);
        expect(parsed.isSuccess, isTrue);
        final restored = await BackupService(
          db: dstDb,
          prefs: dstPrefs,
        ).restore(parsed.valueOrNull!);
        expect(restored.isSuccess, isTrue);

        final dstWidget = WidgetStudioRepository(dstPrefs).load();
        expect(dstWidget.presetId, 'warm_gold');
        expect(dstWidget.fontSize, WidgetFontSize.large);
        expect(dstWidget.showHijriDate, isFalse);
        expect(dstWidget.showDailyDhikr, isFalse);

        final dstOverlay = FloatingAdhkarRepository(dstPrefs).load();
        expect(dstOverlay.themeStyle, FloatingDhikrTheme.appTheme);
        expect(dstOverlay.durationSeconds, 5);
        expect(dstOverlay.categories, {
          FloatingDhikrCategory.tasbih,
          FloatingDhikrCategory.morningEvening,
        });

        final dstPrayer = SharedPrayerSettingsRepository(dstPrefs).load();
        expect(dstPrayer.fajrAdhanSound, AdhanSoundOption.algeria);
        expect(dstPrayer.ongoingCountdownEnabled, isTrue);
        expect(dstPrayer.ongoingCountdownShowHijri, isFalse);
        expect(
          dstPrayer.modeFor(PrayerType.dhuhr),
          PrayerNotificationMode.shortTakbir,
        );
        expect(
          dstPrayer.modeFor(PrayerType.asr),
          PrayerNotificationMode.calmTone,
        );
        expect(
          dstPrayer.modeFor(PrayerType.maghrib),
          PrayerNotificationMode.silent,
        );
        expect(dstPrayer.smartReminders.kahfReminderHour, 11);
        expect(dstPrayer.smartReminders.kahfReminderMinute, 20);
        expect(dstPrayer.smartReminders.useFixedMorningTime, isTrue);
        expect(dstPrayer.smartReminders.sleepAdhkarEnabled, isTrue);
        expect(dstPrayer.smartReminders.sleepAdhkarHour, 23);
      },
    );
  });

  group('Phase 25 — Narrow RTL UI, Zero Eastern Digits & Hijri Alignment', () {
    Future<List<FlutterErrorDetails>> pumpScreen(
      WidgetTester tester,
      Widget child, {
      double textScale = 1.35,
    }) async {
      SharedPreferences.setMockInitialValues(<String, Object>{
        'use_arabic_digits': false,
      });
      final prefs = await SharedPreferences.getInstance();
      final errors = <FlutterErrorDetails>[];
      final previous = FlutterError.onError;
      FlutterError.onError = errors.add;
      addTearDown(() => FlutterError.onError = previous);

      tester.view.physicalSize = const Size(360, 640);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            sharedPreferencesProvider.overrideWithValue(prefs),
            clockProvider.overrideWith(
              (ref) => Stream<DateTime>.value(DateTime(2026, 12, 29, 10)),
            ),
            adhanNotificationServiceProvider.overrideWithValue(
              _FakeNotifService(),
            ),
          ],
          child: MaterialApp(
            locale: const Locale('ar'),
            supportedLocales: const <Locale>[Locale('ar')],
            localizationsDelegates: GlobalMaterialLocalizations.delegates,
            theme: WirdTheme.light(),
            builder: (context, inner) => Directionality(
              textDirection: TextDirection.rtl,
              child: MediaQuery(
                data: MediaQuery.of(context)
                    .copyWith(textScaler: TextScaler.linear(textScale)),
                child: inner ?? const SizedBox.shrink(),
              ),
            ),
            home: Scaffold(body: child),
          ),
        ),
      );
      await tester.pumpAndSettle();
      return errors;
    }

    testWidgets(
      'HijriCalendarView renders 7 full weekday names aligned on 360dp @ 1.35x with zero Eastern digits',
      (tester) async {
        final errors = await pumpScreen(tester, const HijriCalendarView());
        expect(errors, isEmpty, reason: errors.join('\n'));

        for (final label in HijriCalendarService.weekdayLabelsAr) {
          expect(find.text(label), findsOneWidget);
        }

        // Verify mathematical weekday-to-column RTL alignment for every day.
        final todayHijri = HijriCalendarService.toHijriWithOffset(
          DateTime(2026, 12, 29),
        );
        final grid = HijriCalendarService.buildMonthGrid(
          year: todayHijri.year,
          month: todayHijri.month,
          offsetDays: 0,
          today: DateTime(2026, 12, 29),
        );
        expect(
          grid.leadingEmptySlots,
          (grid.cells.first.gregorianDate.weekday + 1) % 7,
        );

        // No Eastern Arabic numerals anywhere when useArabicDigits is false.
        final allTexts = tester
            .widgetList<Text>(find.byType(Text))
            .map((t) => t.data ?? t.textSpan?.toPlainText() ?? '')
            .toList();
        for (final text in allTexts) {
          expect(
            _easternDigitsRegex.hasMatch(text),
            isFalse,
            reason: 'Found leaked Eastern digit in: "$text"',
          );
        }
      },
    );

    testWidgets(
      'PrayerSettingsScreen and PrayerTimesScreen render with zero Eastern digits and no overflow',
      (tester) async {
        final errorsSettings = await pumpScreen(
          tester,
          const PrayerSettingsScreen(),
          textScale: 1.2,
        );
        expect(errorsSettings, isEmpty, reason: errorsSettings.join('\n'));
        final settingsTexts = tester
            .widgetList<Text>(find.byType(Text))
            .map((t) => t.data ?? t.textSpan?.toPlainText() ?? '');
        for (final text in settingsTexts) {
          expect(
            _easternDigitsRegex.hasMatch(text),
            isFalse,
            reason: 'PrayerSettings leaked Eastern digit in: "$text"',
          );
        }

        final errorsTimes = await pumpScreen(
          tester,
          const PrayerTimesScreen(),
          textScale: 1.2,
        );
        expect(errorsTimes, isEmpty, reason: errorsTimes.join('\n'));
        final timesTexts = tester
            .widgetList<Text>(find.byType(Text))
            .map((t) => t.data ?? t.textSpan?.toPlainText() ?? '');
        for (final text in timesTexts) {
          expect(
            _easternDigitsRegex.hasMatch(text),
            isFalse,
            reason: 'PrayerTimes leaked Eastern digit in: "$text"',
          );
        }
      },
    );
  });
}
