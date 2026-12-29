import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/data/latest_all.dart' as tz_data;
import 'package:wird/core/errors/failures.dart';
import 'package:wird/core/errors/result.dart';
import 'package:wird/core/providers/core_providers.dart';
import 'package:wird/features/prayer_times/domain/prayer_entities.dart';
import 'package:wird/features/prayer_times/domain/prayer_repositories.dart';
import 'package:wird/features/prayer_times/presentation/prayer_providers.dart';

class _MockLocationRepository extends Mock implements LocationRepository {}

class _MockNotificationService extends Mock
    implements AdhanNotificationService {}

void main() {
  setUpAll(() {
    tz_data.initializeTimeZones();
    registerFallbackValue(const PrayerSettings());
    registerFallbackValue(<DailyPrayerSchedule>[]);
    registerFallbackValue(
      DailyPrayerSchedule(
        date: DateTime(2026, 12, 29),
        location: PrayerLocation.defaultAlgiers,
        times: <PrayerType, DateTime>{},
        tomorrowFajr: DateTime(2026, 12, 30, 6),
      ),
    );
  });

  late _MockLocationRepository mockLocation;
  late _MockNotificationService mockNotifications;

  Future<ProviderContainer> makeContainer() async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final prefs = await SharedPreferences.getInstance();
    mockLocation = _MockLocationRepository();
    mockNotifications = _MockNotificationService();

    when(() => mockNotifications.getPermissionStatus()).thenAnswer(
      (_) async => const NotificationPermissionStatus(
        notificationsGranted: true,
        exactAlarmsGranted: true,
      ),
    );
    when(
      () => mockNotifications.scheduleRollingPrayers(
        schedules: any(named: 'schedules'),
        settings: any(named: 'settings'),
        now: any(named: 'now'),
        useArabicDigits: any(named: 'useArabicDigits'),
        hijriOffsetDays: any(named: 'hijriOffsetDays'),
      ),
    ).thenAnswer((_) async => const Success<int>(35));
    when(
      () => mockNotifications.syncOngoingCountdownNotification(
        schedule: any(named: 'schedule'),
        settings: any(named: 'settings'),
        now: any(named: 'now'),
        hijriOffsetDays: any(named: 'hijriOffsetDays'),
        useArabicDigits: any(named: 'useArabicDigits'),
      ),
    ).thenAnswer((_) async {});

    final container = ProviderContainer(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        locationRepositoryProvider.overrideWithValue(mockLocation),
        adhanNotificationServiceProvider.overrideWithValue(mockNotifications),
      ],
    );
    addTearDown(container.dispose);
    return container;
  }

  test(
    'GPS permission denial preserves offline schedule and surfaces failure',
    () async {
      final container = await makeContainer();
      when(() => mockLocation.getCurrentLocation()).thenAnswer(
        (_) async =>
            const Err<PrayerLocation>(LocationFailure.permissionDenied()),
      );

      final notifier = container.read(prayerTimesProvider.notifier);
      final failure = await notifier.detectGpsLocation();
      final state = container.read(prayerTimesProvider);

      expect(failure?.code, 'location_permission_denied');
      expect(state.locationFailure?.code, 'location_permission_denied');
      expect(state.isLocating, isFalse);
      expect(state.schedule.location, PrayerLocation.defaultAlgiers);
    },
  );

  test(
    'selecting manual city updates schedule and reschedules notifications',
    () async {
      final container = await makeContainer();
      const oran = CityLocation(
        id: 'dz-31',
        code: '31',
        nameAr: 'وهران',
        countryAr: 'الجزائر',
        latitude: 35.6971,
        longitude: -0.6308,
        timezoneId: 'Africa/Algiers',
      );

      final failure = await container
          .read(prayerTimesProvider.notifier)
          .selectManualCity(oran);
      final state = container.read(prayerTimesProvider);

      expect(failure, isNull);
      expect(state.settings.location.cityNameAr, 'وهران');
      expect(state.settings.location.source, LocationSourceType.manual);
      expect(state.scheduledCount, 35);
      verify(
        () => mockNotifications.scheduleRollingPrayers(
          schedules: any(named: 'schedules'),
          settings: any(named: 'settings'),
          now: any(named: 'now'),
          useArabicDigits: any(named: 'useArabicDigits'),
          hijriOffsetDays: any(named: 'hijriOffsetDays'),
        ),
      ).called(greaterThanOrEqualTo(1));
    },
  );

  test('manual offset shifts computed prayer time immediately', () async {
    final container = await makeContainer();
    final beforeFajr = container
        .read(prayerTimesProvider)
        .schedule
        .timeOf(PrayerType.fajr);

    final failure = await container
        .read(prayerTimesProvider.notifier)
        .setOffset(PrayerType.fajr, 7);
    final afterFajr = container
        .read(prayerTimesProvider)
        .schedule
        .timeOf(PrayerType.fajr);

    expect(failure, isNull);
    expect(afterFajr.difference(beforeFajr).inMinutes, 7);
  });

  test('refreshForDate recalculates schedule when crossing midnight', () async {
    final container = await makeContainer();
    final initialDate = container.read(prayerTimesProvider).schedule.date;
    final nextDay = DateTime(
      initialDate.year,
      initialDate.month,
      initialDate.day + 1,
      0,
      1,
    );

    container.read(prayerTimesProvider.notifier).refreshForDate(nextDay);
    final updatedDate = container.read(prayerTimesProvider).schedule.date;

    expect(updatedDate.day, nextDay.day);
  });
}
