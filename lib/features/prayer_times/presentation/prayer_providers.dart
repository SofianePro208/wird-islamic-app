import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:timezone/timezone.dart' as tz;

import '../../../core/errors/failures.dart';
import '../../../core/platform/wird_platform_bridge.dart';
import '../../../core/providers/core_providers.dart';
import '../../../core/storage/user_preferences.dart';
import '../../mosque_dnd/data/mosque_dnd_repository.dart';
import '../data/adhan_notification_service_impl.dart';
import '../data/cities_repository_impl.dart';
import '../data/geolocator_location_repository.dart';
import '../data/prayer_settings_repository_impl.dart';
import '../domain/prayer_calculator.dart';
import '../domain/prayer_entities.dart';
import '../domain/prayer_repositories.dart';

final prayerCalculatorProvider = Provider<PrayerCalculator>((ref) {
  return const PrayerCalculator();
});

final citiesRepositoryProvider = Provider<CitiesRepository>((ref) {
  return AssetCitiesRepository();
});

final allCitiesProvider = FutureProvider<List<CityLocation>>((ref) {
  return ref.watch(citiesRepositoryProvider).loadAll();
});

final prayerSettingsRepositoryProvider = Provider<PrayerSettingsRepository>((
  ref,
) {
  return SharedPrayerSettingsRepository(ref.watch(sharedPreferencesProvider));
});

final locationRepositoryProvider = Provider<LocationRepository>((ref) {
  return GeolocatorLocationRepository(
    citiesRepository: ref.watch(citiesRepositoryProvider),
  );
});

final adhanNotificationServiceProvider = Provider<AdhanNotificationService>((
  ref,
) {
  return LocalAdhanNotificationService();
});

final wirdPlatformBridgeProvider = Provider<WirdPlatformBridge>((ref) {
  return WirdPlatformBridge();
});

/// Overridable clock stream ticking every second for accurate live countdowns
/// and midnight schedule rollovers.
final clockProvider = StreamProvider<DateTime>((ref) async* {
  yield DateTime.now();
  await for (final tick in Stream<DateTime>.periodic(
    const Duration(seconds: 1),
    (_) => DateTime.now(),
  )) {
    yield tick;
  }
});

/// Combined prayer feature state keeping a valid [schedule] visible even when
/// location or notification permissions fail.
@immutable
final class PrayerTimesState {
  const PrayerTimesState({
    required this.settings,
    required this.schedule,
    this.isLocating = false,
    this.locationFailure,
    this.notificationStatus,
    this.notificationFailure,
    this.scheduledCount = 0,
  });

  final PrayerSettings settings;
  final DailyPrayerSchedule schedule;
  final bool isLocating;
  final Failure? locationFailure;
  final NotificationPermissionStatus? notificationStatus;
  final Failure? notificationFailure;
  final int scheduledCount;

  PrayerTimesState copyWith({
    PrayerSettings? settings,
    DailyPrayerSchedule? schedule,
    bool? isLocating,
    Failure? locationFailure,
    bool clearLocationFailure = false,
    NotificationPermissionStatus? notificationStatus,
    Failure? notificationFailure,
    bool clearNotificationFailure = false,
    int? scheduledCount,
  }) {
    return PrayerTimesState(
      settings: settings ?? this.settings,
      schedule: schedule ?? this.schedule,
      isLocating: isLocating ?? this.isLocating,
      locationFailure: clearLocationFailure
          ? null
          : (locationFailure ?? this.locationFailure),
      notificationStatus: notificationStatus ?? this.notificationStatus,
      notificationFailure: clearNotificationFailure
          ? null
          : (notificationFailure ?? this.notificationFailure),
      scheduledCount: scheduledCount ?? this.scheduledCount,
    );
  }
}

/// Manages prayer settings, GPS lookups, manual city selection, midnight
/// schedule rollover, home-screen widget sync, and rolling 7-day Adhan +
/// smart Islamic reminder scheduling.
final class PrayerTimesController extends Notifier<PrayerTimesState> {
  static const int _rollingScheduleDays = 7;

  @override
  PrayerTimesState build() {
    final calc = ref.watch(prayerCalculatorProvider);
    final prefs = ref.watch(
      userPreferencesProvider.select(
        (p) => (
          method: p.calculationMethod,
          madhab: p.madhab,
          useArabicDigits: p.useArabicDigits,
          hijriOffsetDays: p.hijriOffsetDays,
        ),
      ),
    );
    final settings = ref.read(prayerSettingsRepositoryProvider).load();
    final now = DateTime.now();
    final scheduleDate = _dateInLocationTimezone(
      calc,
      now,
      settings.location.timezoneId,
    );
    final schedule = calc.calculateDay(
      date: scheduleDate,
      location: settings.location,
      method: prefs.method,
      madhab: prefs.madhab,
      offsets: settings.offsets,
      ramadanUmmAlQuraPlus30: settings.ramadanUmmAlQuraPlus30,
    );

    // Refresh permissions, notifications, reminders, and home-screen widgets
    // without blocking the first frame.
    unawaited(
      Future<void>.microtask(
        () => _syncNotificationsAndWidgets(
          settings: settings,
          method: prefs.method,
          madhab: prefs.madhab,
          useArabicDigits: prefs.useArabicDigits,
          hijriOffsetDays: prefs.hijriOffsetDays,
        ),
      ),
    );

    return PrayerTimesState(settings: settings, schedule: schedule);
  }

  DateTime _dateInLocationTimezone(
    PrayerCalculator calc,
    DateTime now,
    String timezoneId,
  ) {
    final tzLoc = calc.resolveLocation(timezoneId);
    final zoned = tz.TZDateTime.from(now.toUtc(), tzLoc);
    return DateTime(zoned.year, zoned.month, zoned.day);
  }

  DailyPrayerSchedule _buildSchedule({
    required PrayerSettings settings,
    required DateTime referenceNow,
  }) {
    final calc = ref.read(prayerCalculatorProvider);
    final prefs = ref.read(userPreferencesProvider);
    final date = _dateInLocationTimezone(
      calc,
      referenceNow,
      settings.location.timezoneId,
    );
    return calc.calculateDay(
      date: date,
      location: settings.location,
      method: prefs.calculationMethod,
      madhab: prefs.madhab,
      offsets: settings.offsets,
      ramadanUmmAlQuraPlus30: settings.ramadanUmmAlQuraPlus30,
    );
  }

  /// Called automatically on midnight rollover or app resume to keep times fresh.
  void refreshForDate(DateTime now) {
    final calc = ref.read(prayerCalculatorProvider);
    final targetDate = _dateInLocationTimezone(
      calc,
      now,
      state.settings.location.timezoneId,
    );
    final currentDate = state.schedule.date;
    if (targetDate.year != currentDate.year ||
        targetDate.month != currentDate.month ||
        targetDate.day != currentDate.day) {
      final prefs = ref.read(userPreferencesProvider);
      state = state.copyWith(
        schedule: _buildSchedule(settings: state.settings, referenceNow: now),
      );
      unawaited(
        _syncNotificationsAndWidgets(
          settings: state.settings,
          method: prefs.calculationMethod,
          madhab: prefs.madhab,
          useArabicDigits: prefs.useArabicDigits,
          hijriOffsetDays: prefs.hijriOffsetDays,
          now: now,
        ),
      );
    }
  }

  Future<Failure?> _persistAndUpdate(PrayerSettings nextSettings) async {
    final repo = ref.read(prayerSettingsRepositoryProvider);
    final result = await repo.save(nextSettings);
    return result.when(
      success: (saved) async {
        final prefs = ref.read(userPreferencesProvider);
        final now = DateTime.now();
        state = state.copyWith(
          settings: saved,
          schedule: _buildSchedule(settings: saved, referenceNow: now),
          clearLocationFailure: true,
        );
        await _syncNotificationsAndWidgets(
          settings: saved,
          method: prefs.calculationMethod,
          madhab: prefs.madhab,
          useArabicDigits: prefs.useArabicDigits,
          hijriOffsetDays: prefs.hijriOffsetDays,
          now: now,
        );
        return null;
      },
      failure: (failure) => failure,
    );
  }

  Future<void> _syncNotificationsAndWidgets({
    required PrayerSettings settings,
    required CalculationMethodId method,
    required MadhabPreference madhab,
    required bool useArabicDigits,
    required int hijriOffsetDays,
    DateTime? now,
  }) async {
    final service = ref.read(adhanNotificationServiceProvider);
    final bridge = ref.read(wirdPlatformBridgeProvider);
    final status = await service.getPermissionStatus();
    if (!ref.mounted) {
      return;
    }
    final referenceNow = now ?? DateTime.now();
    final calc = ref.read(prayerCalculatorProvider);
    final startDate = _dateInLocationTimezone(
      calc,
      referenceNow,
      settings.location.timezoneId,
    );
    final rolling = calc.calculateRollingDays(
      startDate: startDate,
      days: _rollingScheduleDays,
      location: settings.location,
      method: method,
      madhab: madhab,
      offsets: settings.offsets,
      ramadanUmmAlQuraPlus30: settings.ramadanUmmAlQuraPlus30,
    );

    unawaited(
      bridge.updateHomeWidgets(
        schedules: rolling,
        hijriOffsetDays: hijriOffsetDays,
        useArabicDigits: useArabicDigits,
        iqamahEnabled: settings.iqamahEnabled,
        iqamahDelayMinutes: settings.iqamahDelayMinutes,
      ),
    );
    final dndConfig = MosqueDndRepository(ref.read(sharedPreferencesProvider))
        .load();
    unawaited(
      bridge.configureMosqueDnd(
        dndConfig.toNativePayload(schedules: rolling, now: referenceNow),
      ),
    );

    final result = await service.scheduleRollingPrayers(
      schedules: rolling,
      settings: settings,
      now: referenceNow,
      useArabicDigits: useArabicDigits,
      hijriOffsetDays: hijriOffsetDays,
    );
    if (rolling.isNotEmpty) {
      unawaited(
        service.syncOngoingCountdownNotification(
          schedule: rolling.first,
          settings: settings,
          now: referenceNow,
          hijriOffsetDays: hijriOffsetDays,
          useArabicDigits: useArabicDigits,
        ),
      );
    }
    if (!ref.mounted) {
      return;
    }

    result.when(
      success: (count) {
        state = state.copyWith(
          notificationStatus: status,
          scheduledCount: count,
          clearNotificationFailure: true,
        );
      },
      failure: (failure) {
        state = state.copyWith(
          notificationStatus: status,
          notificationFailure: failure,
          scheduledCount: 0,
        );
      },
    );
  }

  /// Attempts to fetch device GPS coordinates; on failure preserves the active
  /// offline schedule and stores the typed [LocationFailure] for UI recovery.
  Future<Failure?> detectGpsLocation() async {
    state = state.copyWith(isLocating: true, clearLocationFailure: true);
    final result = await ref
        .read(locationRepositoryProvider)
        .getCurrentLocation();
    if (!ref.mounted) {
      return null;
    }

    return result.when(
      success: (gpsLocation) async {
        final saveFailure = await _persistAndUpdate(
          state.settings.copyWith(location: gpsLocation),
        );
        if (ref.mounted) {
          state = state.copyWith(isLocating: false);
        }
        return saveFailure;
      },
      failure: (failure) {
        state = state.copyWith(isLocating: false, locationFailure: failure);
        return failure;
      },
    );
  }

  Future<Failure?> selectManualCity(CityLocation city) {
    return _persistAndUpdate(
      state.settings.copyWith(location: city.toPrayerLocation()),
    );
  }

  Future<Failure?> setOffset(PrayerType prayer, int minutes) {
    return _persistAndUpdate(
      state.settings.copyWith(
        offsets: state.settings.offsets.withPrayer(prayer, minutes),
      ),
    );
  }

  Future<Failure?> resetOffsets() {
    return _persistAndUpdate(
      state.settings.copyWith(offsets: PrayerManualOffsets.zero),
    );
  }

  Future<Failure?> setNotificationsEnabled({required bool enabled}) {
    return _persistAndUpdate(
      state.settings.copyWith(notificationsEnabled: enabled),
    );
  }

  Future<Failure?> setPrayerNotificationMode(
    PrayerType prayer,
    PrayerNotificationMode mode,
  ) {
    final nextModes = Map<PrayerType, PrayerNotificationMode>.from(
      state.settings.prayerModes,
    )..[prayer] = mode;
    return _persistAndUpdate(
      state.settings.copyWith(
        prayerModes: Map<PrayerType, PrayerNotificationMode>.unmodifiable(
          nextModes,
        ),
      ),
    );
  }

  Future<Failure?> setPreAdhanReminderMinutes(int minutes) {
    return _persistAndUpdate(
      state.settings.copyWith(preAdhanReminderMinutes: minutes),
    );
  }

  Future<Failure?> setAdhanSound(AdhanSoundOption sound) {
    return _persistAndUpdate(state.settings.copyWith(adhanSound: sound));
  }

  Future<Failure?> setFajrAdhanSound(AdhanSoundOption? sound) {
    return _persistAndUpdate(
      sound == null
          ? state.settings.copyWith(clearFajrAdhanSound: true)
          : state.settings.copyWith(fajrAdhanSound: sound),
    );
  }

  Future<Failure?> setOngoingCountdownEnabled({required bool enabled}) {
    return _persistAndUpdate(
      state.settings.copyWith(ongoingCountdownEnabled: enabled),
    );
  }

  Future<Failure?> setOngoingCountdownShowHijri({required bool show}) {
    return _persistAndUpdate(
      state.settings.copyWith(ongoingCountdownShowHijri: show),
    );
  }

  Future<Failure?> setIqamahEnabled({required bool enabled}) {
    return _persistAndUpdate(state.settings.copyWith(iqamahEnabled: enabled));
  }

  Future<Failure?> setIqamahDelayMinutes(int minutes) {
    return _persistAndUpdate(
      state.settings.copyWith(iqamahDelayMinutes: minutes),
    );
  }

  Future<Failure?> updateSmartReminders(SmartRemindersSettings reminders) {
    return _persistAndUpdate(
      state.settings.copyWith(smartReminders: reminders),
    );
  }

  Future<Failure?> setRamadanUmmAlQuraPlus30({required bool enabled}) {
    return _persistAndUpdate(
      state.settings.copyWith(ramadanUmmAlQuraPlus30: enabled),
    );
  }

  Future<bool> previewAdhanSound(AdhanSoundOption sound) async {
    final bridge = ref.read(wirdPlatformBridgeProvider);
    final raw = sound.rawResource;
    if (raw == null) {
      await bridge.stopAdhanPreview();
      return false;
    }
    return bridge.playAdhanPreview(raw);
  }

  Future<void> stopAdhanPreview() =>
      ref.read(wirdPlatformBridgeProvider).stopAdhanPreview();

  Future<Failure?> requestNotificationPermissions() async {
    final service = ref.read(adhanNotificationServiceProvider);
    final result = await service.requestPermissions();
    if (!ref.mounted) {
      return null;
    }

    return result.when(
      success: (status) async {
        final prefs = ref.read(userPreferencesProvider);
        state = state.copyWith(
          notificationStatus: status,
          clearNotificationFailure: true,
        );
        await _syncNotificationsAndWidgets(
          settings: state.settings,
          method: prefs.calculationMethod,
          madhab: prefs.madhab,
          useArabicDigits: prefs.useArabicDigits,
          hijriOffsetDays: prefs.hijriOffsetDays,
        );
        return null;
      },
      failure: (failure) {
        state = state.copyWith(notificationFailure: failure);
        return failure;
      },
    );
  }

  Future<Failure?> sendTestNotification({AdhanSoundOption? sound}) async {
    final result = await ref
        .read(adhanNotificationServiceProvider)
        .sendTestNotification(sound: sound ?? state.settings.adhanSound);
    return result.failureOrNull;
  }

  Future<void> refreshPermissionStatus() async {
    final status = await ref
        .read(adhanNotificationServiceProvider)
        .getPermissionStatus();
    if (ref.mounted) {
      state = state.copyWith(notificationStatus: status);
    }
  }

  Future<bool> openAppLocationSettings() =>
      ref.read(locationRepositoryProvider).openAppSettings();

  Future<bool> openDeviceLocationServices() =>
      ref.read(locationRepositoryProvider).openLocationSettings();

  /// Re-schedules Adhan alarms, smart reminders, and Android Home Screen
  /// widgets immediately after restoring user data from a backup file.
  Future<void> rescheduleNotifications() async {
    final prefs = ref.read(userPreferencesProvider);
    await _syncNotificationsAndWidgets(
      settings: state.settings,
      method: prefs.calculationMethod,
      madhab: prefs.madhab,
      useArabicDigits: prefs.useArabicDigits,
      hijriOffsetDays: prefs.hijriOffsetDays,
    );
  }
}

final prayerTimesProvider =
    NotifierProvider<PrayerTimesController, PrayerTimesState>(
      PrayerTimesController.new,
    );
