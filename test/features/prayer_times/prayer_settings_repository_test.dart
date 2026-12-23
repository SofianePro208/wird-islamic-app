import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:wird/features/prayer_times/data/prayer_settings_repository_impl.dart';
import 'package:wird/features/prayer_times/domain/prayer_entities.dart';

void main() {
  test('returns Algiers default and zero offsets when empty', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final prefs = await SharedPreferences.getInstance();
    final repo = SharedPrayerSettingsRepository(prefs);

    final loaded = repo.load();
    expect(loaded.location, PrayerLocation.defaultAlgiers);
    expect(loaded.offsets, PrayerManualOffsets.zero);
    expect(loaded.notificationsEnabled, isTrue);
    expect(loaded.preAdhanReminderMinutes, 0);
  });

  test('persists, reloads, and resets prayer settings accurately', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final prefs = await SharedPreferences.getInstance();
    final repo = SharedPrayerSettingsRepository(prefs);

    const next = PrayerSettings(
      location: PrayerLocation(
        latitude: 35.6971,
        longitude: -0.6308,
        cityNameAr: 'وهران',
        countryAr: 'الجزائر',
        timezoneId: 'Africa/Algiers',
        source: LocationSourceType.manual,
      ),
      offsets: PrayerManualOffsets(fajr: -2, maghrib: 3),
      notificationsEnabled: false,
      prayerModes: {
        PrayerType.fajr: PrayerNotificationMode.adhan,
        PrayerType.sunrise: PrayerNotificationMode.off,
        PrayerType.dhuhr: PrayerNotificationMode.silent,
        PrayerType.asr: PrayerNotificationMode.adhan,
        PrayerType.maghrib: PrayerNotificationMode.adhan,
        PrayerType.isha: PrayerNotificationMode.off,
      },
      preAdhanReminderMinutes: 10,
      ramadanUmmAlQuraPlus30: true,
    );

    final saveRes = await repo.save(next);
    expect(saveRes.isSuccess, isTrue);
    expect(repo.load(), next);

    final resetRes = await repo.reset();
    expect(resetRes.isSuccess, isTrue);
    expect(repo.load(), const PrayerSettings());
  });

  test('recovers safely from malformed persisted JSON', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      'prayer_location_json': '{broken json',
      'prayer_manual_offsets_json': 'not-json',
      'prayer_notification_modes_json': '[]',
      'prayer_pre_adhan_reminder_minutes': 999,
    });
    final prefs = await SharedPreferences.getInstance();
    final repo = SharedPrayerSettingsRepository(prefs);

    final loaded = repo.load();
    expect(loaded.location, PrayerLocation.defaultAlgiers);
    expect(loaded.offsets, PrayerManualOffsets.zero);
    expect(loaded.preAdhanReminderMinutes, 0);
  });
}
