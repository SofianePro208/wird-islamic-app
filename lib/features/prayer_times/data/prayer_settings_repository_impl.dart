import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/errors/failures.dart';
import '../../../core/errors/result.dart';
import '../domain/prayer_entities.dart';
import '../domain/prayer_repositories.dart';

/// [SharedPreferences]-backed persistence for prayer location, manual offsets,
/// and notification preferences with safe fallback on malformed JSON.
final class SharedPrayerSettingsRepository implements PrayerSettingsRepository {
  const SharedPrayerSettingsRepository(this._prefs);

  final SharedPreferences _prefs;

  static const _kLocation = 'prayer_location_json';
  static const _kOffsets = 'prayer_manual_offsets_json';
  static const _kNotificationsEnabled = 'prayer_notifications_enabled';
  static const _kPrayerModes = 'prayer_notification_modes_json';
  static const _kReminderMinutes = 'prayer_pre_adhan_reminder_minutes';
  static const _kAdhanSound = 'prayer_adhan_sound';
  static const _kFajrAdhanSound = 'prayer_fajr_adhan_sound';
  static const _kOngoingCountdownEnabled = 'prayer_ongoing_countdown_enabled';
  static const _kOngoingCountdownShowHijri =
      'prayer_ongoing_countdown_show_hijri';
  static const _kIqamahEnabled = 'prayer_iqamah_enabled';
  static const _kIqamahMinutes = 'prayer_iqamah_delay_minutes';
  static const _kSmartReminders = 'prayer_smart_reminders_json';
  static const _kRamadanPlus30 = 'prayer_umm_al_qura_ramadan_plus_30';

  @override
  PrayerSettings load() {
    final location = _readLocation();
    final offsets = _readOffsets();
    final modes = _readModes();
    final reminder = _prefs.getInt(_kReminderMinutes) ?? 0;
    final iqamahMinutes = _prefs.getInt(_kIqamahMinutes) ?? 10;
    final rawFajrSound = _prefs.getString(_kFajrAdhanSound);

    return PrayerSettings(
      location: location,
      offsets: offsets,
      notificationsEnabled: _prefs.getBool(_kNotificationsEnabled) ?? true,
      prayerModes: modes,
      preAdhanReminderMinutes:
          PrayerSettings.supportedReminderMinutes.contains(reminder)
          ? reminder
          : 0,
      adhanSound: AdhanSoundOption.fromName(_prefs.getString(_kAdhanSound)),
      fajrAdhanSound: rawFajrSound == null || rawFajrSound.isEmpty
          ? null
          : AdhanSoundOption.fromName(rawFajrSound),
      ongoingCountdownEnabled:
          _prefs.getBool(_kOngoingCountdownEnabled) ?? false,
      ongoingCountdownShowHijri:
          _prefs.getBool(_kOngoingCountdownShowHijri) ?? true,
      iqamahEnabled: _prefs.getBool(_kIqamahEnabled) ?? false,
      iqamahDelayMinutes:
          PrayerSettings.supportedIqamahMinutes.contains(iqamahMinutes)
          ? iqamahMinutes
          : 10,
      smartReminders: _readSmartReminders(),
      ramadanUmmAlQuraPlus30: _prefs.getBool(_kRamadanPlus30) ?? false,
    );
  }

  SmartRemindersSettings _readSmartReminders() {
    final raw = _prefs.getString(_kSmartReminders);
    if (raw == null || raw.isEmpty) {
      return const SmartRemindersSettings();
    }
    try {
      final decoded = jsonDecode(raw) as Map<String, dynamic>;
      return SmartRemindersSettings.fromJson(decoded);
    } on Object {
      return const SmartRemindersSettings();
    }
  }

  PrayerLocation _readLocation() {
    final raw = _prefs.getString(_kLocation);
    if (raw == null || raw.isEmpty) {
      return PrayerLocation.defaultAlgiers;
    }
    try {
      final decoded = jsonDecode(raw) as Map<String, dynamic>;
      return PrayerLocation.fromJson(decoded);
    } on Object {
      return PrayerLocation.defaultAlgiers;
    }
  }

  PrayerManualOffsets _readOffsets() {
    final raw = _prefs.getString(_kOffsets);
    if (raw == null || raw.isEmpty) {
      return PrayerManualOffsets.zero;
    }
    try {
      final decoded = jsonDecode(raw) as Map<String, dynamic>;
      return PrayerManualOffsets.fromJson(decoded);
    } on Object {
      return PrayerManualOffsets.zero;
    }
  }

  Map<PrayerType, PrayerNotificationMode> _readModes() {
    final raw = _prefs.getString(_kPrayerModes);
    if (raw == null || raw.isEmpty) {
      return PrayerSettings.defaultPrayerModes;
    }
    try {
      final decoded = jsonDecode(raw) as Map<String, dynamic>;
      final modes = Map<PrayerType, PrayerNotificationMode>.from(
        PrayerSettings.defaultPrayerModes,
      );
      for (final entry in decoded.entries) {
        final prayer = PrayerType.fromName(entry.key);
        if (prayer != null) {
          modes[prayer] = PrayerNotificationMode.fromName(
            entry.value as String?,
          );
        }
      }
      return Map<PrayerType, PrayerNotificationMode>.unmodifiable(modes);
    } on Object {
      return PrayerSettings.defaultPrayerModes;
    }
  }

  @override
  Future<Result<PrayerSettings>> save(PrayerSettings settings) async {
    try {
      await _prefs.setString(
        _kLocation,
        jsonEncode(settings.location.toJson()),
      );
      await _prefs.setString(_kOffsets, jsonEncode(settings.offsets.toJson()));
      await _prefs.setBool(
        _kNotificationsEnabled,
        settings.notificationsEnabled,
      );
      final encodedModes = <String, String>{
        for (final prayer in PrayerType.values)
          prayer.name: settings.modeFor(prayer).name,
      };
      await _prefs.setString(_kPrayerModes, jsonEncode(encodedModes));
      await _prefs.setInt(_kReminderMinutes, settings.preAdhanReminderMinutes);
      await _prefs.setString(_kAdhanSound, settings.adhanSound.name);
      if (settings.fajrAdhanSound == null) {
        await _prefs.remove(_kFajrAdhanSound);
      } else {
        await _prefs.setString(_kFajrAdhanSound, settings.fajrAdhanSound!.name);
      }
      await _prefs.setBool(
        _kOngoingCountdownEnabled,
        settings.ongoingCountdownEnabled,
      );
      await _prefs.setBool(
        _kOngoingCountdownShowHijri,
        settings.ongoingCountdownShowHijri,
      );
      await _prefs.setBool(_kIqamahEnabled, settings.iqamahEnabled);
      await _prefs.setInt(_kIqamahMinutes, settings.iqamahDelayMinutes);
      await _prefs.setString(
        _kSmartReminders,
        jsonEncode(settings.smartReminders.toJson()),
      );
      await _prefs.setBool(_kRamadanPlus30, settings.ramadanUmmAlQuraPlus30);
      return Success<PrayerSettings>(settings);
    } on Object catch (error) {
      return Err<PrayerSettings>(
        StorageFailure(
          message: 'تعذّر حفظ إعدادات الصلاة محلياً. يرجى المحاولة مرة أخرى.',
          cause: error,
        ),
      );
    }
  }

  @override
  Future<Result<PrayerSettings>> reset() => save(const PrayerSettings());
}
