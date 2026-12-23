import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/timezone.dart' as tz;

import '../../../core/errors/failures.dart';
import '../../../core/errors/result.dart';
import '../domain/prayer_calculator.dart';
import '../domain/prayer_entities.dart';
import '../domain/prayer_repositories.dart';

/// Local offline notification scheduler backed by `flutter_local_notifications`.
///
/// Schedules a rolling 7-day window of upcoming prayers and optional pre-adhan
/// reminders using exact alarms on Android when granted, with safe fallback to
/// inexact alarms if the user declines `SCHEDULE_EXACT_ALARM`.
final class LocalAdhanNotificationService implements AdhanNotificationService {
  LocalAdhanNotificationService({FlutterLocalNotificationsPlugin? plugin})
    : _plugin = plugin ?? FlutterLocalNotificationsPlugin();

  final FlutterLocalNotificationsPlugin _plugin;
  bool _initialized = false;

  static const String _adhanChannelId = 'wird_adhan_channel_v1';
  static const String _adhanChannelName = 'أذان ومواقيت الصلاة';
  static const String _adhanChannelDesc =
      'تنبيهات مواقيت الصلاة والأذان مع صوت التنبيه المخصص';

  static const String _silentChannelId = 'wird_silent_prayer_channel_v1';
  static const String _silentChannelName = 'تنبيهات صامتة للصلاة';
  static const String _silentChannelDesc =
      'إشعارات صامتة لمواقيت الصلاة والتذكير قبل الأذان';

  static const String _adhanSoundResource = 'wird_adhan_alert';
  static const int _testNotificationId = 9900;

  @override
  Future<void> initialize() async {
    if (_initialized) {
      return;
    }
    const androidSettings = AndroidInitializationSettings(
      '@mipmap/ic_launcher',
    );
    const darwinSettings = DarwinInitializationSettings(
      requestAlertPermission: false,
      requestBadgePermission: false,
      requestSoundPermission: false,
    );
    const settings = InitializationSettings(
      android: androidSettings,
      iOS: darwinSettings,
    );

    try {
      await _plugin.initialize(settings: settings);
      await _createAndroidChannels();
      _initialized = true;
    } on Object {
      // Keep initialized false so a subsequent attempt can retry safely.
      _initialized = false;
    }
  }

  Future<void> _createAndroidChannels() async {
    if (defaultTargetPlatform != TargetPlatform.android) {
      return;
    }
    final android = _plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
    if (android == null) {
      return;
    }

    await android.createNotificationChannel(
      const AndroidNotificationChannel(
        _adhanChannelId,
        _adhanChannelName,
        description: _adhanChannelDesc,
        importance: Importance.max,
        sound: RawResourceAndroidNotificationSound(_adhanSoundResource),
        audioAttributesUsage: AudioAttributesUsage.alarm,
      ),
    );

    await android.createNotificationChannel(
      const AndroidNotificationChannel(
        _silentChannelId,
        _silentChannelName,
        description: _silentChannelDesc,
        importance: Importance.high,
        playSound: false,
      ),
    );
  }

  @override
  Future<NotificationPermissionStatus> getPermissionStatus() async {
    await initialize();
    if (defaultTargetPlatform == TargetPlatform.android) {
      final android = _plugin
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >();
      final notifEnabled = await android?.areNotificationsEnabled() ?? false;
      final exactEnabled =
          await android?.canScheduleExactNotifications() ?? false;
      return NotificationPermissionStatus(
        notificationsGranted: notifEnabled,
        exactAlarmsGranted: exactEnabled,
      );
    }

    if (defaultTargetPlatform == TargetPlatform.iOS) {
      final ios = _plugin
          .resolvePlatformSpecificImplementation<
            IOSFlutterLocalNotificationsPlugin
          >();
      final perms = await ios?.checkPermissions();
      final granted = perms?.isEnabled ?? false;
      return NotificationPermissionStatus(
        notificationsGranted: granted,
        exactAlarmsGranted: granted,
      );
    }

    return const NotificationPermissionStatus(
      notificationsGranted: true,
      exactAlarmsGranted: true,
    );
  }

  @override
  Future<Result<NotificationPermissionStatus>> requestPermissions() async {
    try {
      await initialize();
      if (defaultTargetPlatform == TargetPlatform.android) {
        final android = _plugin
            .resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin
            >();
        final notifGranted =
            await android?.requestNotificationsPermission() ?? false;
        var exactGranted =
            await android?.canScheduleExactNotifications() ?? false;
        if (!exactGranted) {
          exactGranted = await android?.requestExactAlarmsPermission() ?? false;
        }
        return Success<NotificationPermissionStatus>(
          NotificationPermissionStatus(
            notificationsGranted: notifGranted,
            exactAlarmsGranted: exactGranted,
          ),
        );
      }

      if (defaultTargetPlatform == TargetPlatform.iOS) {
        final ios = _plugin
            .resolvePlatformSpecificImplementation<
              IOSFlutterLocalNotificationsPlugin
            >();
        final granted =
            await ios?.requestPermissions(
              alert: true,
              badge: true,
              sound: true,
            ) ??
            false;
        return Success<NotificationPermissionStatus>(
          NotificationPermissionStatus(
            notificationsGranted: granted,
            exactAlarmsGranted: granted,
          ),
        );
      }

      return const Success<NotificationPermissionStatus>(
        NotificationPermissionStatus(
          notificationsGranted: true,
          exactAlarmsGranted: true,
        ),
      );
    } on Object catch (error) {
      return Err<NotificationPermissionStatus>(
        NotificationFailure(
          code: 'notification_permission_error',
          message: 'تعذّر طلب صلاحيات الإشعارات والمنبه الدقيق.',
          cause: error,
        ),
      );
    }
  }

  @override
  Future<Result<int>> scheduleRollingPrayers({
    required List<DailyPrayerSchedule> schedules,
    required PrayerSettings settings,
    required DateTime now,
    bool useArabicDigits = false,
  }) async {
    try {
      await initialize();
      await _plugin.cancelAll();

      if (!settings.notificationsEnabled) {
        return const Success<int>(0);
      }

      final permissions = await getPermissionStatus();
      if (!permissions.notificationsGranted) {
        return const Err<int>(NotificationFailure.permissionDenied());
      }

      final scheduleMode = permissions.exactAlarmsGranted
          ? AndroidScheduleMode.exactAllowWhileIdle
          : AndroidScheduleMode.inexactAllowWhileIdle;

      final nowUtc = now.toUtc();
      var scheduledCount = 0;

      for (var dayIndex = 0; dayIndex < schedules.length; dayIndex++) {
        final day = schedules[dayIndex];
        for (final prayer in PrayerType.values) {
          final mode = settings.modeFor(prayer);
          if (mode == PrayerNotificationMode.off) {
            continue;
          }

          final prayerTime = day.timeOf(prayer);
          final tzTime = tz.TZDateTime.from(prayerTime.toUtc(), tz.local);

          if (tzTime.toUtc().isAfter(nowUtc)) {
            final formatted = PrayerCalculator.formatTime24(
              prayerTime,
              useArabicDigits: useArabicDigits,
            );
            final id = 1000 + dayIndex * 20 + prayer.index * 2;
            await _plugin.zonedSchedule(
              id: id,
              title: prayer.isObligatory
                  ? 'حان الآن وقت صلاة ${prayer.labelAr}'
                  : 'وقت ${prayer.labelAr}',
              body: '${day.location.cityNameAr} • الساعة $formatted',
              scheduledDate: tzTime,
              notificationDetails: _detailsForMode(mode),
              androidScheduleMode: scheduleMode,
              payload: 'prayer:${prayer.name}',
            );
            scheduledCount++;
          }

          final reminderMins = settings.preAdhanReminderMinutes;
          if (reminderMins > 0 && prayer.isObligatory) {
            final reminderTime = tzTime.subtract(
              Duration(minutes: reminderMins),
            );
            if (reminderTime.toUtc().isAfter(nowUtc)) {
              final reminderId = 1000 + dayIndex * 20 + prayer.index * 2 + 1;
              await _plugin.zonedSchedule(
                id: reminderId,
                title: 'اقترب وقت صلاة ${prayer.labelAr}',
                body:
                    'تبقى $reminderMins دقائق على أذان ${prayer.labelAr} في ${day.location.cityNameAr}',
                scheduledDate: reminderTime,
                notificationDetails: _detailsForMode(
                  PrayerNotificationMode.silent,
                ),
                androidScheduleMode: scheduleMode,
                payload: 'reminder:${prayer.name}',
              );
              scheduledCount++;
            }
          }
        }
      }

      return Success<int>(scheduledCount);
    } on Object catch (error) {
      return Err<int>(
        NotificationFailure(
          code: 'notification_schedule_failed',
          message: 'تعذّرت جدولة تنبيهات الأذان. تحقّق من صلاحيات الإشعارات والمنبهات الدقيقة.',
          cause: error,
        ),
      );
    }
  }

  NotificationDetails _detailsForMode(PrayerNotificationMode mode) {
    final isAdhan = mode == PrayerNotificationMode.adhan;
    return NotificationDetails(
      android: AndroidNotificationDetails(
        isAdhan ? _adhanChannelId : _silentChannelId,
        isAdhan ? _adhanChannelName : _silentChannelName,
        channelDescription: isAdhan ? _adhanChannelDesc : _silentChannelDesc,
        importance: isAdhan ? Importance.max : Importance.high,
        priority: isAdhan ? Priority.max : Priority.high,
        category: AndroidNotificationCategory.alarm,
        playSound: isAdhan,
        sound: isAdhan
            ? const RawResourceAndroidNotificationSound(_adhanSoundResource)
            : null,
        audioAttributesUsage: AudioAttributesUsage.alarm,
        visibility: NotificationVisibility.public,
      ),
      iOS: DarwinNotificationDetails(
        presentAlert: true,
        presentSound: isAdhan,
        presentBanner: true,
      ),
    );
  }

  @override
  Future<void> cancelAll() async {
    await initialize();
    await _plugin.cancelAll();
  }

  @override
  Future<Result<void>> sendTestNotification() async {
    try {
      await initialize();
      final status = await getPermissionStatus();
      if (!status.notificationsGranted) {
        return const Err<void>(NotificationFailure.permissionDenied());
      }
      await _plugin.show(
        id: _testNotificationId,
        title: 'اختبار تنبيه الأذان — وِرد',
        body: 'الإشعارات وصوت التنبيه يعملان بنجاح على جهازك.',
        notificationDetails: _detailsForMode(PrayerNotificationMode.adhan),
      );
      return const Success<void>(null);
    } on Object catch (error) {
      return Err<void>(
        NotificationFailure(
          code: 'test_notification_failed',
          message: 'تعذّر إرسال إشعار الاختبار.',
          cause: error,
        ),
      );
    }
  }
}
