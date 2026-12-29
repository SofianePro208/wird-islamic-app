import '../../../core/errors/result.dart';
import 'prayer_entities.dart';

/// Contract for loading and searching bundled offline cities.
abstract interface class CitiesRepository {
  Future<List<CityLocation>> loadAll();
  Future<List<CityLocation>> search(String query);
  Future<CityLocation?> findNearest({
    required double latitude,
    required double longitude,
  });
}

/// Contract for persisting prayer-specific user settings locally.
abstract interface class PrayerSettingsRepository {
  PrayerSettings load();
  Future<Result<PrayerSettings>> save(PrayerSettings settings);
  Future<Result<PrayerSettings>> reset();
}

/// Contract for retrieving device GPS coordinates with explicit failure states.
abstract interface class LocationRepository {
  Future<Result<PrayerLocation>> getCurrentLocation();
  Future<bool> openAppSettings();
  Future<bool> openLocationSettings();
}

/// Contract for scheduling and managing local offline Adhan notifications
/// and smart Islamic reminders.
abstract interface class AdhanNotificationService {
  Future<void> initialize();
  Future<NotificationPermissionStatus> getPermissionStatus();
  Future<Result<NotificationPermissionStatus>> requestPermissions();
  Future<Result<int>> scheduleRollingPrayers({
    required List<DailyPrayerSchedule> schedules,
    required PrayerSettings settings,
    required DateTime now,
    bool useArabicDigits = false,
    int hijriOffsetDays = 0,
  });
  Future<void> cancelAll();
  Future<Result<void>> sendTestNotification({AdhanSoundOption? sound});
  Future<void> syncKhatmahReminder({
    required bool enabled,
    required int hour,
    required int minute,
    required DateTime now,
  }) async {}
  Future<void> syncMemorizationReminder({
    required bool enabled,
    required int hour,
    required int minute,
    required DateTime now,
  }) async {}
  Future<void> syncQadaReminder({
    required bool enabled,
    required int hour,
    required int minute,
    required DateTime now,
  }) async {}
  Future<void> syncOngoingCountdownNotification({
    required DailyPrayerSchedule schedule,
    required PrayerSettings settings,
    required DateTime now,
    required int hijriOffsetDays,
    required bool useArabicDigits,
  }) async {}
  void setNotificationTapHandler(void Function(String route) onRoute) {}
  Future<String?> takeLaunchRoute() async => null;
}
