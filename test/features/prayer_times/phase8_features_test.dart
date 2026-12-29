import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/data/latest_all.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;
import 'package:wird/app/theme/wird_theme.dart';
import 'package:wird/core/constants/app_constants.dart';
import 'package:wird/core/errors/result.dart';
import 'package:wird/core/platform/wird_platform_bridge.dart';
import 'package:wird/core/providers/core_providers.dart';
import 'package:wird/core/storage/user_preferences.dart';
import 'package:wird/features/hijri_calendar/domain/hijri_calendar_service.dart';
import 'package:wird/features/prayer_times/data/adhan_notification_service_impl.dart';
import 'package:wird/features/prayer_times/data/prayer_settings_repository_impl.dart';
import 'package:wird/features/prayer_times/domain/prayer_calculator.dart';
import 'package:wird/features/prayer_times/domain/prayer_entities.dart';
import 'package:wird/features/prayer_times/domain/prayer_repositories.dart';
import 'package:wird/features/prayer_times/domain/smart_reminders_planner.dart';
import 'package:wird/features/prayer_times/presentation/prayer_providers.dart';
import 'package:wird/features/prayer_times/presentation/prayer_settings_screen.dart';
import 'package:wird/features/prayer_times/presentation/prayer_times_screen.dart';

class _NoopNotificationService implements AdhanNotificationService {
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
  }) async => const Success(42);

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
  setUpAll(() async {
    await initializeDateFormatting('ar');
    tz_data.initializeTimeZones();
    tz.setLocalLocation(tz.getLocation('Africa/Algiers'));
  });

  group('Extra Islamic times calculations', () {
    const calculator = PrayerCalculator();

    test('computes Duha, Islamic midnight, and last third accurately across midnight', () {
      final algiersTz = tz.getLocation('Africa/Algiers');
      final schedule = DailyPrayerSchedule(
        date: DateTime(2026, 6, 21),
        location: PrayerLocation.defaultAlgiers,
        times: <PrayerType, DateTime>{
          PrayerType.fajr: tz.TZDateTime(algiersTz, 2026, 6, 21, 4),
          PrayerType.sunrise: tz.TZDateTime(algiersTz, 2026, 6, 21, 5, 30),
          PrayerType.dhuhr: tz.TZDateTime(algiersTz, 2026, 6, 21, 12, 50),
          PrayerType.asr: tz.TZDateTime(algiersTz, 2026, 6, 21, 16, 30),
          PrayerType.maghrib: tz.TZDateTime(algiersTz, 2026, 6, 21, 20),
          PrayerType.isha: tz.TZDateTime(algiersTz, 2026, 6, 21, 21, 30),
        },
        tomorrowFajr: tz.TZDateTime(algiersTz, 2026, 6, 22, 5),
      );

      final extra = calculator.calculateExtraTimes(schedule);

      // Duha: 05:30 + 15m = 05:45 .. 12:50 - 10m = 12:40
      expect(extra.duhaStart.hour, 5);
      expect(extra.duhaStart.minute, 45);
      expect(extra.duhaEnd.hour, 12);
      expect(extra.duhaEnd.minute, 40);

      // Night: 20:00 -> 05:00 = 9 hours -> midnight = +4h30m = 00:30 next day
      expect(extra.nightDuration, const Duration(hours: 9));
      expect(extra.islamicMidnight.day, 22);
      expect(extra.islamicMidnight.hour, 0);
      expect(extra.islamicMidnight.minute, 30);

      // Last third: 20:00 + 6h = 02:00 next day
      expect(extra.lastThirdOfNight.day, 22);
      expect(extra.lastThirdOfNight.hour, 2);
      expect(extra.lastThirdOfNight.minute, 0);
    });

    test('computes valid ordered extra times from live Algiers astronomical calculation', () {
      final schedule = calculator.calculateDay(
        date: DateTime(2026, 12, 23),
        location: PrayerLocation.defaultAlgiers,
        method: CalculationMethodId.algeria,
        madhab: MadhabPreference.shafi,
      );
      final extra = calculator.calculateExtraTimes(schedule);

      expect(extra.duhaEnd.isAfter(extra.duhaStart), isTrue);
      expect(
        extra.islamicMidnight.isAfter(schedule.timeOf(PrayerType.maghrib)),
        isTrue,
      );
      expect(extra.lastThirdOfNight.isAfter(extra.islamicMidnight), isTrue);
      expect(extra.lastThirdOfNight.isBefore(schedule.tomorrowFajr), isTrue);
    });
  });

  group('SmartRemindersPlanner & Hijri offset', () {
    const calculator = PrayerCalculator();

    test('plans Friday Al-Kahf, Morning/Evening Adhkar, and Mon/Thu reminders with correct deep links', () {
      final tzLoc = calculator.resolveLocation('Africa/Algiers');
      final startDate = DateTime(2026, 12, 21); // Monday
      final rolling = calculator.calculateRollingDays(
        startDate: startDate,
        days: 7,
        location: PrayerLocation.defaultAlgiers,
        method: CalculationMethodId.algeria,
        madhab: MadhabPreference.shafi,
      );
      final now = tz.TZDateTime(tzLoc, 2026, 12, 21, 0, 1);

      final reminders = const SmartRemindersSettings().copyWith(
        morningAdhkarEnabled: true,
        morningAdhkarDelayMinutes: 25, // falls back safely to 20
        eveningAdhkarEnabled: true,
        eveningAdhkarDelayMinutes: 30,
        mondayThursdayEnabled: true,
      );

      final planned = SmartRemindersPlanner.plan(
        rollingSchedules: rolling,
        reminders: reminders,
        now: now,
        tzLocation: tzLoc,
      );

      final kahf = planned
          .where((e) => e.kind == SmartReminderKind.fridayKahf)
          .toList();
      expect(kahf, hasLength(1));
      expect(kahf.first.scheduledAt.weekday, DateTime.friday);
      expect(kahf.first.scheduledAt.hour, 9);
      expect(kahf.first.routePayload, SmartRemindersPlanner.kahfRoutePayload);

      final morning = planned
          .where((e) => e.kind == SmartReminderKind.morningAdhkar)
          .toList();
      expect(morning, hasLength(7));
      expect(
        morning.first.scheduledAt.difference(
          rolling.first.timeOf(PrayerType.fajr),
        ),
        const Duration(minutes: 20),
      );
      expect(
        morning.first.routePayload,
        SmartRemindersPlanner.morningAdhkarRoutePayload,
      );

      final evening = planned
          .where((e) => e.kind == SmartReminderKind.eveningAdhkar)
          .toList();
      expect(evening, hasLength(7));
      expect(
        evening.first.scheduledAt.difference(
          rolling.first.timeOf(PrayerType.asr),
        ),
        const Duration(minutes: 30),
      );
      expect(
        evening.first.routePayload,
        SmartRemindersPlanner.eveningAdhkarRoutePayload,
      );

      final monThu = planned
          .where((e) => e.kind == SmartReminderKind.mondayThursday)
          .toList();
      expect(monThu, hasLength(2));
      expect(
        monThu.map((e) => e.scheduledAt.weekday).toSet(),
        equals(<int>{DateTime.wednesday, DateTime.sunday}),
      );
    });

    test('Hijri offset shifts White Days reminders (evenings 12, 13, 14) by exact day delta', () {
      final tzLoc = calculator.resolveLocation('Africa/Algiers');
      final startDate = DateTime(2026, 12, 15);
      final rolling = calculator.calculateRollingDays(
        startDate: startDate,
        days: 7,
        location: PrayerLocation.defaultAlgiers,
        method: CalculationMethodId.algeria,
        madhab: MadhabPreference.shafi,
      );
      final now = tz.TZDateTime(tzLoc, 2026, 12, 15, 0, 1);
      const reminders = SmartRemindersSettings(
        kahfFridayEnabled: false,
        whiteDaysEnabled: true,
      );

      final basePlan = SmartRemindersPlanner.plan(
        rollingSchedules: rolling,
        reminders: reminders,
        now: now,
        tzLocation: tzLoc,
      );
      final plusOnePlan = SmartRemindersPlanner.plan(
        rollingSchedules: rolling,
        reminders: reminders,
        now: now,
        tzLocation: tzLoc,
        hijriOffsetDays: 1,
      );
      final minusOnePlan = SmartRemindersPlanner.plan(
        rollingSchedules: rolling,
        reminders: reminders,
        now: now,
        tzLocation: tzLoc,
        hijriOffsetDays: -1,
      );

      expect(basePlan, hasLength(3));
      expect(plusOnePlan, hasLength(3));
      expect(minusOnePlan, hasLength(3));

      // Verify every scheduled evening corresponds to Hijri 12/13/14 with offset.
      for (final item in basePlan) {
        final h = HijriCalendarService.toHijriWithOffset(item.scheduledAt);
        expect(<int>[12, 13, 14], contains(h.day));
        expect(item.scheduledAt.hour, 20);
      }

      // +1 Hijri offset means local crescent arrived earlier -> reminders shift -1 day.
      final diffPlus = plusOnePlan.first.scheduledAt.difference(
        basePlan.first.scheduledAt,
      );
      expect(diffPlus.inDays, -1);

      // -1 Hijri offset shifts reminders +1 day later.
      final diffMinus = minusOnePlan.first.scheduledAt.difference(
        basePlan.first.scheduledAt,
      );
      expect(diffMinus.inDays, 1);
    });
  });

  group('Adhan sound channels, persistence & widget snapshot', () {
    test('every AdhanSoundOption defines a unique Android 8+ channel ID and valid resource', () {
      final ids = <String>{};
      final rawNames = <String>{};
      for (final option in AdhanSoundOption.values) {
        expect(ids.add(option.channelId), isTrue);
        final channel = LocalAdhanNotificationService.buildAdhanChannel(option);
        expect(channel.id, option.channelId);
        if (option.isSilent) {
          expect(channel.playSound, isFalse);
          expect(channel.sound, isNull);
        } else {
          expect(channel.playSound, isTrue);
          expect(channel.sound, isNotNull);
          expect(rawNames.add(option.rawResource!), isTrue);
        }
      }
      expect(ids, hasLength(AdhanSoundOption.values.length));
    });

    test('persists Adhan sound, Iqamah, and smart reminders with corrupt JSON fallback', () async {
      SharedPreferences.setMockInitialValues(<String, Object>{
        'prayer_smart_reminders_json': '{broken',
      });
      final prefs = await SharedPreferences.getInstance();
      final repo = SharedPrayerSettingsRepository(prefs);

      // Recovers safely from malformed JSON.
      final initial = repo.load();
      expect(initial.smartReminders, const SmartRemindersSettings());

      const custom = PrayerSettings(
        adhanSound: AdhanSoundOption.algeria,
        preAdhanReminderMinutes: 15,
        iqamahEnabled: true,
        iqamahDelayMinutes: 20,
        smartReminders: SmartRemindersSettings(
          kahfFridayEnabled: false,
          morningAdhkarEnabled: true,
          morningAdhkarDelayMinutes: 15,
          eveningAdhkarEnabled: true,
          eveningAdhkarDelayMinutes: 45,
          whiteDaysEnabled: true,
          mondayThursdayEnabled: true,
        ),
      );

      final saved = await repo.save(custom);
      expect(saved.isSuccess, isTrue);

      final reloaded = repo.load();
      expect(reloaded.adhanSound, AdhanSoundOption.algeria);
      expect(reloaded.preAdhanReminderMinutes, 15);
      expect(reloaded.iqamahEnabled, isTrue);
      expect(reloaded.iqamahDelayMinutes, 20);
      expect(reloaded.smartReminders, custom.smartReminders);
    });

    test('resolves notification payloads and builds 7-day widget snapshot with Hijri offset', () {
      expect(
        LocalAdhanNotificationService.resolveRouteFromPayload('prayer:fajr'),
        '/prayer-times',
      );
      expect(
        LocalAdhanNotificationService.resolveRouteFromPayload('iqamah:dhuhr'),
        '/prayer-times',
      );
      expect(
        LocalAdhanNotificationService.resolveRouteFromPayload(
          SmartRemindersPlanner.kahfRoutePayload,
        ),
        '/quran/read?page=293&surah=18&ayah=1',
      );
      expect(
        LocalAdhanNotificationService.resolveRouteFromPayload(
          SmartRemindersPlanner.morningAdhkarRoutePayload,
        ),
        startsWith('/adhkar/category/1'),
      );

      const calc = PrayerCalculator();
      final rolling = calc.calculateRollingDays(
        startDate: DateTime(2026, 12, 23),
        days: 7,
        location: PrayerLocation.defaultAlgiers,
        method: CalculationMethodId.algeria,
        madhab: MadhabPreference.shafi,
      );

      final snap0 = WirdPlatformBridge.buildWidgetSnapshot(
        schedules: rolling,
        hijriOffsetDays: 0,
        useArabicDigits: false,
      );
      final snap1 = WirdPlatformBridge.buildWidgetSnapshot(
        schedules: rolling,
        hijriOffsetDays: 1,
        useArabicDigits: false,
      );

      final days0 = snap0['days']! as List<Map<String, Object>>;
      final days1 = snap1['days']! as List<Map<String, Object>>;
      expect(days0, hasLength(7));
      expect((days0.first['prayers']! as List).length, 5);
      expect(days0.first['hijriAr'], isNot(equals(days1.first['hijriAr'])));
    });
  });

  group('Phase 8 UI checks at 360x640 with maximum UI font scale', () {
    testWidgets('PrayerTimesScreen shows extra times card with zero overflow', (
      tester,
    ) async {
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
              _NoopNotificationService(),
            ),
            clockProvider.overrideWith(
              (ref) => Stream<DateTime>.value(DateTime(2026, 12, 23, 10)),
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
            home: const PrayerTimesScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.scrollUntilVisible(find.text('أوقات إيمانية إضافية'), 300);
      await tester.pumpAndSettle();

      expect(find.text('وقت صلاة الضحى'), findsOneWidget);
      expect(find.text('منتصف الليل الشرعي'), findsOneWidget);
      expect(find.text('الثلث الأخير من الليل'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets(
      'PrayerSettingsScreen renders sounds, Iqamah, and smart reminders with zero overflow',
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
                _NoopNotificationService(),
              ),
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
              home: const PrayerSettingsScreen(),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('أذان الحرم المكي'), findsOneWidget);
        await tester.scrollUntilVisible(
          find.text('الأذان الجزائري / المغاربي'),
          250,
        );
        expect(find.text('الأذان الجزائري / المغاربي'), findsOneWidget);

        await tester.scrollUntilVisible(
          find.text('تنبيه الإقامة بعد الأذان'),
          300,
        );
        expect(find.text('تنبيه الإقامة بعد الأذان'), findsOneWidget);

        await tester.scrollUntilVisible(
          find.text('تذكير صيام الأيام البيض'),
          300,
        );
        expect(find.text('تذكير سورة الكهف يوم الجمعة'), findsOneWidget);
        expect(find.text('تذكير أذكار الصباح'), findsOneWidget);
        expect(find.text('تذكير أذكار المساء'), findsOneWidget);
        expect(find.text('تذكير صيام الأيام البيض'), findsOneWidget);
        expect(find.text('تذكير صيام الإثنين والخميس'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );
  });
}
