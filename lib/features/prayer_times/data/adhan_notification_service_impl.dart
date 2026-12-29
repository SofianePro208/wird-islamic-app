import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/timezone.dart' as tz;

import '../../../core/errors/failures.dart';
import '../../../core/errors/result.dart';
import '../../../core/platform/platform_capabilities.dart';
import '../../../core/utils/wird_number_formatter.dart';
import '../../hijri_calendar/domain/hijri_calendar_service.dart';
import '../domain/ios_notification_window_planner.dart';
import '../domain/prayer_calculator.dart';
import '../domain/prayer_entities.dart';
import '../domain/prayer_repositories.dart';
import '../domain/smart_reminders_planner.dart';

/// Local offline notification scheduler backed by `flutter_local_notifications`.
///
/// Creates a dedicated immutable Android 8+ NotificationChannel per
/// [AdhanSoundOption] so switching sounds takes effect immediately, and
/// schedules a rolling 7-day window of prayers, pre-Adhan alerts, Iqamah
/// alerts, and smart Islamic reminders (respecting Hijri offset).
final class LocalAdhanNotificationService implements AdhanNotificationService {
  LocalAdhanNotificationService({FlutterLocalNotificationsPlugin? plugin})
    : _plugin = plugin ?? FlutterLocalNotificationsPlugin();

  final FlutterLocalNotificationsPlugin _plugin;
  bool _initialized = false;
  void Function(String route)? _onTapRoute;
  ({bool enabled, int hour, int minute})? _khatmahReminder;
  ({bool enabled, int hour, int minute})? _memorizationReminder;
  ({bool enabled, int hour, int minute})? _qadaReminder;

  static const int _khatmahReminderBaseId = 3500;
  static const String khatmahRoutePayload = 'route:/quran/khatmah';
  static const int _memorizationReminderBaseId = 3600;
  static const String memorizationRoutePayload = 'route:/quran/memorization';
  static const int _qadaReminderBaseId = 3700;
  static const String qadaRoutePayload = 'route:/qada';

  static const String silentChannelId = 'wird_adhan_ch_silent_v2';
  static const String silentChannelName = 'تنبيهات الصلاة — صامت';
  static const String silentChannelDesc =
      'إشعارات صامتة لمواقيت الصلاة والتذكير قبل الأذان';

  static const String vibrateChannelId = 'wird_adhan_ch_vibrate_v3';
  static const String vibrateChannelName = 'تنبيهات الصلاة — اهتزاز فقط';
  static const String vibrateChannelDesc =
      'تنبيهات بالاهتزاز فقط دون صوت عند دخول وقت الصلاة';

  static const String ongoingCountdownChannelId = 'wird_ongoing_countdown_v1';
  static const String ongoingCountdownChannelName =
      'العداد الدائم للصلاة القادمة';
  static const String ongoingCountdownChannelDesc =
      'إشعار دائم منخفض الأولوية يعرض الوقت المتبقي للصلاة القادمة دون إزعاج';
  static const int ongoingCountdownNotificationId = 8990;

  static const String iqamahChannelId = 'wird_iqamah_channel_v2';
  static const String iqamahChannelName = 'تنبيه الإقامة';
  static const String iqamahChannelDesc = 'تذكير هادئ بدخول وقت إقامة الصلاة';

  static const String smartRemindersChannelId = 'wird_smart_reminders_v2';
  static const String smartRemindersChannelName = 'التذكيرات الدينية الذكية';
  static const String smartRemindersChannelDesc =
      'تذكير سورة الكهف، أذكار الصباح والمساء والنوم، وصيام الإثنين والخميس والأيام البيض';

  static const String _calmSoundResource = 'adhan_calm_tone';
  static const int _testNotificationId = 9900;

  /// Resolves a notification payload string to a GoRouter destination path.
  static String? resolveRouteFromPayload(String? payload) {
    if (payload == null || payload.isEmpty) {
      return null;
    }
    if (payload.startsWith('route:/')) {
      return payload.substring('route:'.length);
    }
    if (payload.startsWith('prayer:') ||
        payload.startsWith('iqamah:') ||
        payload.startsWith('reminder:')) {
      return '/prayer-times';
    }
    return null;
  }

  @override
  void setNotificationTapHandler(void Function(String route) onRoute) {
    _onTapRoute = onRoute;
  }

  @override
  Future<String?> takeLaunchRoute() async {
    try {
      await initialize();
      final details = await _plugin.getNotificationAppLaunchDetails();
      if (details?.didNotificationLaunchApp ?? false) {
        return resolveRouteFromPayload(details?.notificationResponse?.payload);
      }
      return null;
    } on Object {
      return null;
    }
  }

  void _handleNotificationResponse(NotificationResponse response) {
    final route = resolveRouteFromPayload(response.payload);
    if (route != null) {
      _onTapRoute?.call(route);
    }
  }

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
      await _plugin.initialize(
        settings: settings,
        onDidReceiveNotificationResponse: _handleNotificationResponse,
      );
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

    // One immutable channel per Adhan sound so Android 8+ updates audio cleanly.
    for (final option in AdhanSoundOption.values) {
      await android.createNotificationChannel(buildAdhanChannel(option));
    }

    await android.createNotificationChannel(
      const AndroidNotificationChannel(
        vibrateChannelId,
        vibrateChannelName,
        description: vibrateChannelDesc,
        importance: Importance.high,
        playSound: false,
      ),
    );

    await android.createNotificationChannel(
      const AndroidNotificationChannel(
        ongoingCountdownChannelId,
        ongoingCountdownChannelName,
        description: ongoingCountdownChannelDesc,
        importance: Importance.low,
        playSound: false,
        enableVibration: false,
        showBadge: false,
      ),
    );

    await android.createNotificationChannel(
      const AndroidNotificationChannel(
        iqamahChannelId,
        iqamahChannelName,
        description: iqamahChannelDesc,
        importance: Importance.high,
        sound: RawResourceAndroidNotificationSound(_calmSoundResource),
        audioAttributesUsage: AudioAttributesUsage.alarm,
      ),
    );

    await android.createNotificationChannel(
      const AndroidNotificationChannel(
        smartRemindersChannelId,
        smartRemindersChannelName,
        description: smartRemindersChannelDesc,
        importance: Importance.high,
        sound: RawResourceAndroidNotificationSound(_calmSoundResource),
      ),
    );
  }

  /// Pure channel builder shared with unit tests to verify unique IDs & audio.
  static AndroidNotificationChannel buildAdhanChannel(AdhanSoundOption option) {
    if (option.isSilent) {
      return AndroidNotificationChannel(
        option.channelId,
        option.channelNameAr,
        description: silentChannelDesc,
        importance: Importance.high,
        playSound: false,
      );
    }
    return AndroidNotificationChannel(
      option.channelId,
      option.channelNameAr,
      description: 'تنبيهات مواقيت الصلاة بصوت: ${option.labelAr}',
      importance: Importance.max,
      sound: RawResourceAndroidNotificationSound(option.rawResource!),
      audioAttributesUsage: AudioAttributesUsage.alarm,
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

  /// Returns the live count of pending scheduled local notifications.
  Future<int> getPendingNotificationCount() async {
    try {
      await initialize();
      final pending = await _plugin.pendingNotificationRequests();
      return pending.length;
    } on Object {
      return 0;
    }
  }

  /// Resolves the bundled iOS `.caf` filename (`<= 29s`) for [option].
  static String? iosSoundFileName(AdhanSoundOption option) {
    final raw = option.rawResource;
    if (option.isSilent || raw == null || raw.isEmpty) {
      return null;
    }
    return '$raw.caf';
  }

  @override
  Future<Result<int>> scheduleRollingPrayers({
    required List<DailyPrayerSchedule> schedules,
    required PrayerSettings settings,
    required DateTime now,
    bool useArabicDigits = false,
    int hijriOffsetDays = 0,
  }) async {
    try {
      await initialize();
      await _plugin.cancelAll();

      final hasAnySmart = settings.smartReminders.hasAnyEnabled;
      if (!settings.notificationsEnabled && !hasAnySmart) {
        return const Success<int>(0);
      }

      final permissions = await getPermissionStatus();
      if (!permissions.notificationsGranted) {
        return const Err<int>(NotificationFailure.permissionDenied());
      }

      if (PlatformCapabilities.currentIsIOS) {
        return await _scheduleIosRollingWindow(
          schedules: schedules,
          settings: settings,
          now: now,
          useArabicDigits: useArabicDigits,
          hijriOffsetDays: hijriOffsetDays,
        );
      }

      final scheduleMode = permissions.exactAlarmsGranted
          ? AndroidScheduleMode.exactAllowWhileIdle
          : AndroidScheduleMode.inexactAllowWhileIdle;

      final nowUtc = now.toUtc();
      var scheduledCount = 0;

      if (settings.notificationsEnabled) {
        for (var dayIndex = 0; dayIndex < schedules.length; dayIndex++) {
          final day = schedules[dayIndex];
          for (final prayer in PrayerType.values) {
            final mode = settings.modeFor(prayer);
            if (mode == PrayerNotificationMode.off) {
              continue;
            }

            final prayerTime = day.timeOf(prayer);
            final tzTime = tz.TZDateTime.from(prayerTime.toUtc(), tz.local);

            final effectiveSound = settings.soundFor(prayer, mode);

            if (tzTime.toUtc().isAfter(nowUtc)) {
              final formatted = PrayerCalculator.formatTime24(
                prayerTime,
                useArabicDigits: useArabicDigits,
              );
              final id = 1000 + dayIndex * 30 + prayer.index * 3;
              await _plugin.zonedSchedule(
                id: id,
                title: prayer.isObligatory
                    ? 'حان الآن وقت صلاة ${prayer.labelAr}'
                    : 'وقت ${prayer.labelAr}',
                body: '${day.location.cityNameAr} • الساعة $formatted',
                scheduledDate: tzTime,
                notificationDetails: detailsForMode(
                  mode,
                  sound: effectiveSound,
                ),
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
                final reminderId = 1000 + dayIndex * 30 + prayer.index * 3 + 1;
                final minsText = WirdNumberFormatter.formatInt(
                  reminderMins,
                  useArabicDigits: useArabicDigits,
                );
                await _plugin.zonedSchedule(
                  id: reminderId,
                  title: 'اقترب وقت صلاة ${prayer.labelAr}',
                  body:
                      'تبقى $minsText دقائق على أذان ${prayer.labelAr} في ${day.location.cityNameAr}',
                  scheduledDate: reminderTime,
                  notificationDetails: detailsForMode(
                    PrayerNotificationMode.silent,
                    sound: AdhanSoundOption.silent,
                  ),
                  androidScheduleMode: scheduleMode,
                  payload: 'reminder:${prayer.name}',
                );
                scheduledCount++;
              }
            }

            if (settings.iqamahEnabled && prayer.isObligatory) {
              final iqamahTime = tzTime.add(
                Duration(minutes: settings.iqamahDelayMinutes),
              );
              if (iqamahTime.toUtc().isAfter(nowUtc)) {
                final iqamahId = 1000 + dayIndex * 30 + prayer.index * 3 + 2;
                final iqamahMinsText = WirdNumberFormatter.formatInt(
                  settings.iqamahDelayMinutes,
                  useArabicDigits: useArabicDigits,
                );
                await _plugin.zonedSchedule(
                  id: iqamahId,
                  title: 'إقامة صلاة ${prayer.labelAr}',
                  body:
                      'مضى $iqamahMinsText دقائق على أذان ${prayer.labelAr} — حان وقت الإقامة.',
                  scheduledDate: iqamahTime,
                  notificationDetails: _iqamahDetails(),
                  androidScheduleMode: scheduleMode,
                  payload: 'iqamah:${prayer.name}',
                );
                scheduledCount++;
              }
            }
          }
        }
      }

      if (hasAnySmart && schedules.isNotEmpty) {
        final targetTz = const PrayerCalculator().resolveLocation(
          schedules.first.location.timezoneId,
        );
        final reminders = SmartRemindersPlanner.plan(
          rollingSchedules: schedules,
          reminders: settings.smartReminders,
          now: now,
          tzLocation: targetTz,
          hijriOffsetDays: hijriOffsetDays,
          useArabicDigits: useArabicDigits,
        );
        for (final entry in reminders) {
          final scheduledLocal = tz.TZDateTime.from(
            entry.scheduledAt.toUtc(),
            tz.local,
          );
          await _plugin.zonedSchedule(
            id: entry.id,
            title: entry.title,
            body: entry.body,
            scheduledDate: scheduledLocal,
            notificationDetails: _smartReminderDetails(),
            androidScheduleMode: scheduleMode,
            payload: entry.routePayload,
          );
          scheduledCount++;
        }
      }

      final cachedKhatmah = _khatmahReminder;
      if (cachedKhatmah != null && cachedKhatmah.enabled) {
        await _scheduleKhatmahSlots(
          hour: cachedKhatmah.hour,
          minute: cachedKhatmah.minute,
          now: now,
          scheduleMode: scheduleMode,
        );
      }

      final cachedMem = _memorizationReminder;
      if (cachedMem != null && cachedMem.enabled) {
        await _scheduleMemorizationSlots(
          hour: cachedMem.hour,
          minute: cachedMem.minute,
          now: now,
          scheduleMode: scheduleMode,
        );
      }

      final cachedQada = _qadaReminder;
      if (cachedQada != null && cachedQada.enabled) {
        await _scheduleQadaSlots(
          hour: cachedQada.hour,
          minute: cachedQada.minute,
          now: now,
          scheduleMode: scheduleMode,
        );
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

  Future<Result<int>> _scheduleIosRollingWindow({
    required List<DailyPrayerSchedule> schedules,
    required PrayerSettings settings,
    required DateTime now,
    required bool useArabicDigits,
    required int hijriOffsetDays,
  }) async {
    final candidates = <IosScheduledNotificationCandidate>[];
    final nowUtc = now.toUtc();

    if (settings.notificationsEnabled) {
      for (var dayIndex = 0; dayIndex < schedules.length; dayIndex++) {
        final day = schedules[dayIndex];
        for (final prayer in PrayerType.values) {
          final mode = settings.modeFor(prayer);
          if (mode == PrayerNotificationMode.off) {
            continue;
          }
          final prayerTime = day.timeOf(prayer);
          final tzTime = tz.TZDateTime.from(prayerTime.toUtc(), tz.local);
          final effectiveSound = settings.soundFor(prayer, mode);
          final wantsAudio =
              mode == PrayerNotificationMode.adhan ||
              mode == PrayerNotificationMode.shortTakbir ||
              mode == PrayerNotificationMode.calmTone;
          final playAudio = wantsAudio && !effectiveSound.isSilent;
          final soundFile = playAudio ? iosSoundFileName(effectiveSound) : null;

          if (tzTime.toUtc().isAfter(nowUtc)) {
            final formatted = PrayerCalculator.formatTime24(
              prayerTime,
              useArabicDigits: useArabicDigits,
            );
            candidates.add(
              IosScheduledNotificationCandidate(
                id: 1000 + dayIndex * 30 + prayer.index * 3,
                priorityTier: prayer.isObligatory ? 0 : 1,
                scheduledAt: tzTime.toUtc(),
                title: prayer.isObligatory
                    ? 'حان الآن وقت صلاة ${prayer.labelAr}'
                    : 'وقت ${prayer.labelAr}',
                body: '${day.location.cityNameAr} • الساعة $formatted',
                payload: 'prayer:${prayer.name}',
                category: IosNotificationCategory.prayer,
                soundResource: soundFile,
                playSound: playAudio,
              ),
            );
          }

          final reminderMins = settings.preAdhanReminderMinutes;
          if (reminderMins > 0 && prayer.isObligatory) {
            final reminderTime = tzTime.subtract(
              Duration(minutes: reminderMins),
            );
            if (reminderTime.toUtc().isAfter(nowUtc)) {
              final minsText = WirdNumberFormatter.formatInt(
                reminderMins,
                useArabicDigits: useArabicDigits,
              );
              candidates.add(
                IosScheduledNotificationCandidate(
                  id: 1000 + dayIndex * 30 + prayer.index * 3 + 1,
                  priorityTier: 1,
                  scheduledAt: reminderTime.toUtc(),
                  title: 'اقترب وقت صلاة ${prayer.labelAr}',
                  body:
                      'تبقى $minsText دقائق على أذان ${prayer.labelAr} في ${day.location.cityNameAr}',
                  payload: 'reminder:${prayer.name}',
                  category: IosNotificationCategory.preAdhan,
                  playSound: false,
                ),
              );
            }
          }

          if (settings.iqamahEnabled && prayer.isObligatory) {
            final iqamahTime = tzTime.add(
              Duration(minutes: settings.iqamahDelayMinutes),
            );
            if (iqamahTime.toUtc().isAfter(nowUtc)) {
              final iqamahMinsText = WirdNumberFormatter.formatInt(
                settings.iqamahDelayMinutes,
                useArabicDigits: useArabicDigits,
              );
              candidates.add(
                IosScheduledNotificationCandidate(
                  id: 1000 + dayIndex * 30 + prayer.index * 3 + 2,
                  priorityTier: 1,
                  scheduledAt: iqamahTime.toUtc(),
                  title: 'إقامة صلاة ${prayer.labelAr}',
                  body:
                      'مضى $iqamahMinsText دقائق على أذان ${prayer.labelAr} — حان وقت الإقامة.',
                  payload: 'iqamah:${prayer.name}',
                  category: IosNotificationCategory.iqamah,
                  soundResource: '$_calmSoundResource.caf',
                ),
              );
            }
          }
        }
      }
    }

    if (settings.smartReminders.hasAnyEnabled && schedules.isNotEmpty) {
      final targetTz = const PrayerCalculator().resolveLocation(
        schedules.first.location.timezoneId,
      );
      final reminders = SmartRemindersPlanner.plan(
        rollingSchedules: schedules,
        reminders: settings.smartReminders,
        now: now,
        tzLocation: targetTz,
        hijriOffsetDays: hijriOffsetDays,
        useArabicDigits: useArabicDigits,
      );
      for (final entry in reminders) {
        candidates.add(
          IosScheduledNotificationCandidate(
            id: entry.id,
            priorityTier: 2,
            scheduledAt: entry.scheduledAt.toUtc(),
            title: entry.title,
            body: entry.body,
            payload: entry.routePayload,
            category: IosNotificationCategory.smartReminder,
            soundResource: '$_calmSoundResource.caf',
          ),
        );
      }
    }

    void addDailyReminder(
      ({bool enabled, int hour, int minute})? cfg, {
      required int baseId,
      required String title,
      required String body,
      required String payload,
    }) {
      if (cfg == null || !cfg.enabled) return;
      for (var i = 0; i < 7; i++) {
        final localCandidate = DateTime(
          now.year,
          now.month,
          now.day + i,
          cfg.hour,
          cfg.minute,
        );
        if (!localCandidate.toUtc().isAfter(nowUtc)) continue;
        candidates.add(
          IosScheduledNotificationCandidate(
            id: baseId + i,
            priorityTier: 2,
            scheduledAt: localCandidate.toUtc(),
            title: title,
            body: body,
            payload: payload,
            category: IosNotificationCategory.smartReminder,
            soundResource: '$_calmSoundResource.caf',
          ),
        );
      }
    }

    addDailyReminder(
      _khatmahReminder,
      baseId: _khatmahReminderBaseId,
      title: 'ورد الختمة اليومي — وِرد',
      body:
          'حان وقت وردك اليومي من القرآن الكريم. افتح خطة الختمة وتابع إنجازك.',
      payload: khatmahRoutePayload,
    );
    addDailyReminder(
      _memorizationReminder,
      baseId: _memorizationReminderBaseId,
      title: 'مراجعة الحفظ اليومية — وِرد',
      body: 'لديك ورد مراجعة محفوظ وفق جدول التكرار المتباعد. ابدأ الآن!',
      payload: memorizationRoutePayload,
    );
    addDailyReminder(
      _qadaReminder,
      baseId: _qadaReminderBaseId,
      title: 'تذكير قضاء الصيام والصلوات — وِرد',
      body: 'تابع قضاء ما عليك من أيام الصيام أو الصلوات الفائتة بهدوء وتدرّج.',
      payload: qadaRoutePayload,
    );

    final window = IosNotificationWindowPlanner.selectWindow(
      candidates: candidates,
      now: now,
    );

    for (final item in window) {
      final tzAt = tz.TZDateTime.from(item.scheduledAt.toUtc(), tz.local);
      final details = NotificationDetails(
        iOS: DarwinNotificationDetails(
          presentAlert: true,
          presentSound: item.playSound,
          presentBanner: true,
          sound: item.playSound ? item.soundResource : null,
        ),
      );
      await _plugin.zonedSchedule(
        id: item.id,
        title: item.title,
        body: item.body,
        scheduledDate: tzAt,
        notificationDetails: details,
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        payload: item.payload,
      );
    }

    return Success<int>(window.length);
  }

  /// Builds notification details targeting the sound option's own channel ID
  /// or the dedicated vibrate-only channel when [mode] is
  /// [PrayerNotificationMode.silent].
  static NotificationDetails detailsForMode(
    PrayerNotificationMode mode, {
    required AdhanSoundOption sound,
  }) {
    if (mode == PrayerNotificationMode.silent) {
      return const NotificationDetails(
        android: AndroidNotificationDetails(
          vibrateChannelId,
          vibrateChannelName,
          channelDescription: vibrateChannelDesc,
          importance: Importance.high,
          priority: Priority.high,
          category: AndroidNotificationCategory.alarm,
          playSound: false,
          audioAttributesUsage: AudioAttributesUsage.alarm,
          visibility: NotificationVisibility.public,
        ),
        iOS: DarwinNotificationDetails(
          presentAlert: true,
          presentSound: false,
          presentBanner: true,
        ),
      );
    }

    final wantsAudio =
        mode == PrayerNotificationMode.adhan ||
        mode == PrayerNotificationMode.shortTakbir ||
        mode == PrayerNotificationMode.calmTone;
    final playAudio = wantsAudio && !sound.isSilent;
    final effectiveOption = playAudio ? sound : AdhanSoundOption.silent;
    final iosSound = playAudio ? iosSoundFileName(effectiveOption) : null;
    return NotificationDetails(
      android: AndroidNotificationDetails(
        effectiveOption.channelId,
        effectiveOption.channelNameAr,
        channelDescription: playAudio
            ? 'تنبيهات مواقيت الصلاة بصوت: ${effectiveOption.labelAr}'
            : silentChannelDesc,
        importance: playAudio ? Importance.max : Importance.high,
        priority: playAudio ? Priority.max : Priority.high,
        category: AndroidNotificationCategory.alarm,
        playSound: playAudio,
        sound: playAudio
            ? RawResourceAndroidNotificationSound(effectiveOption.rawResource!)
            : null,
        audioAttributesUsage: AudioAttributesUsage.alarm,
        visibility: NotificationVisibility.public,
      ),
      iOS: DarwinNotificationDetails(
        presentAlert: true,
        presentSound: playAudio,
        presentBanner: true,
        sound: iosSound,
      ),
    );
  }

  NotificationDetails _iqamahDetails() {
    return const NotificationDetails(
      android: AndroidNotificationDetails(
        iqamahChannelId,
        iqamahChannelName,
        channelDescription: iqamahChannelDesc,
        importance: Importance.high,
        priority: Priority.high,
        category: AndroidNotificationCategory.alarm,
        sound: RawResourceAndroidNotificationSound(_calmSoundResource),
        audioAttributesUsage: AudioAttributesUsage.alarm,
        visibility: NotificationVisibility.public,
      ),
      iOS: DarwinNotificationDetails(
        presentAlert: true,
        presentSound: true,
        presentBanner: true,
        sound: '$_calmSoundResource.caf',
      ),
    );
  }

  NotificationDetails _smartReminderDetails() {
    return const NotificationDetails(
      android: AndroidNotificationDetails(
        smartRemindersChannelId,
        smartRemindersChannelName,
        channelDescription: smartRemindersChannelDesc,
        importance: Importance.high,
        priority: Priority.high,
        category: AndroidNotificationCategory.reminder,
        sound: RawResourceAndroidNotificationSound(_calmSoundResource),
        visibility: NotificationVisibility.public,
      ),
      iOS: DarwinNotificationDetails(
        presentAlert: true,
        presentSound: true,
        presentBanner: true,
        sound: '$_calmSoundResource.caf',
      ),
    );
  }

  @override
  Future<void> cancelAll() async {
    await initialize();
    await _plugin.cancelAll();
  }

  @override
  Future<Result<void>> sendTestNotification({AdhanSoundOption? sound}) async {
    try {
      await initialize();
      final status = await getPermissionStatus();
      if (!status.notificationsGranted) {
        return const Err<void>(NotificationFailure.permissionDenied());
      }
      final effective = sound ?? AdhanSoundOption.defaultAlert;
      await _plugin.show(
        id: _testNotificationId,
        title: 'اختبار تنبيه الأذان — وِرد',
        body: 'القناة النشطة: ${effective.labelAr}',
        notificationDetails: detailsForMode(
          effective.isSilent
              ? PrayerNotificationMode.silent
              : PrayerNotificationMode.adhan,
          sound: effective,
        ),
        payload: 'prayer:fajr',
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

  /// Schedules a real local Adhan test notification [delay] from now (default
  /// 5 seconds) so users can lock the screen or close the app and verify
  /// background alarm delivery end-to-end.
  Future<Result<void>> scheduleDelayedTestNotification({
    AdhanSoundOption? sound,
    Duration delay = const Duration(seconds: 5),
  }) async {
    try {
      await initialize();
      final status = await getPermissionStatus();
      if (!status.notificationsGranted) {
        return const Err<void>(NotificationFailure.permissionDenied());
      }
      final effective = sound ?? AdhanSoundOption.defaultAlert;
      final scheduleMode = status.exactAlarmsGranted
          ? AndroidScheduleMode.exactAllowWhileIdle
          : AndroidScheduleMode.inexactAllowWhileIdle;
      final scheduledAt = tz.TZDateTime.now(tz.local).add(delay);
      await _plugin.zonedSchedule(
        id: _testNotificationId + 1,
        title: 'نجح اختبار الأذان في الخلفية — وِرد',
        body: 'الإشعارات والجدولة تعمل بنجاح • الصوت: ${effective.labelAr}',
        scheduledDate: scheduledAt,
        notificationDetails: detailsForMode(
          effective.isSilent
              ? PrayerNotificationMode.silent
              : PrayerNotificationMode.adhan,
          sound: effective,
        ),
        androidScheduleMode: scheduleMode,
        payload: 'prayer:fajr',
      );
      return const Success<void>(null);
    } on Object catch (error) {
      return Err<void>(
        NotificationFailure(
          code: 'delayed_test_notification_failed',
          message: 'تعذّر جدولة اختبار الأذان المؤجل.',
          cause: error,
        ),
      );
    }
  }

  @override
  Future<void> syncKhatmahReminder({
    required bool enabled,
    required int hour,
    required int minute,
    required DateTime now,
  }) async {
    _khatmahReminder = (
      enabled: enabled,
      hour: hour.clamp(0, 23),
      minute: minute.clamp(0, 59),
    );
    try {
      await initialize();
      for (var i = 0; i < 7; i++) {
        await _plugin.cancel(id: _khatmahReminderBaseId + i);
      }
      if (!enabled) {
        return;
      }
      final perms = await getPermissionStatus();
      if (!perms.notificationsGranted) {
        return;
      }
      final scheduleMode = perms.exactAlarmsGranted
          ? AndroidScheduleMode.exactAllowWhileIdle
          : AndroidScheduleMode.inexactAllowWhileIdle;
      await _scheduleKhatmahSlots(
        hour: hour.clamp(0, 23),
        minute: minute.clamp(0, 59),
        now: now,
        scheduleMode: scheduleMode,
      );
    } on Object {
      // Fail gracefully when notification permissions are absent or unsupported.
    }
  }

  Future<void> _scheduleKhatmahSlots({
    required int hour,
    required int minute,
    required DateTime now,
    required AndroidScheduleMode scheduleMode,
  }) async {
    final nowUtc = now.toUtc();
    var remaining = PlatformCapabilities.currentIsIOS
        ? PlatformCapabilities.maxIosPendingNotifications -
              await getPendingNotificationCount()
        : 7;
    if (remaining <= 0) return;
    for (var i = 0; i < 7 && remaining > 0; i++) {
      final candidate = DateTime(
        now.year,
        now.month,
        now.day + i,
        hour,
        minute,
      );
      final tzAt = tz.TZDateTime.from(candidate.toUtc(), tz.local);
      if (!tzAt.toUtc().isAfter(nowUtc)) {
        continue;
      }
      await _plugin.zonedSchedule(
        id: _khatmahReminderBaseId + i,
        title: 'ورد الختمة اليومي — وِرد',
        body: 'حان وقت وردك اليومي من القرآن الكريم. افتح خطة الختمة وتابع إنجازك.',
        scheduledDate: tzAt,
        notificationDetails: _smartReminderDetails(),
        androidScheduleMode: scheduleMode,
        payload: khatmahRoutePayload,
      );
      remaining--;
    }
  }

  @override
  Future<void> syncMemorizationReminder({
    required bool enabled,
    required int hour,
    required int minute,
    required DateTime now,
  }) async {
    _memorizationReminder = (
      enabled: enabled,
      hour: hour.clamp(0, 23),
      minute: minute.clamp(0, 59),
    );
    try {
      await initialize();
      for (var i = 0; i < 7; i++) {
        await _plugin.cancel(id: _memorizationReminderBaseId + i);
      }
      if (!enabled) {
        return;
      }
      final perms = await getPermissionStatus();
      if (!perms.notificationsGranted) {
        return;
      }
      final scheduleMode = perms.exactAlarmsGranted
          ? AndroidScheduleMode.exactAllowWhileIdle
          : AndroidScheduleMode.inexactAllowWhileIdle;
      await _scheduleMemorizationSlots(
        hour: hour.clamp(0, 23),
        minute: minute.clamp(0, 59),
        now: now,
        scheduleMode: scheduleMode,
      );
    } on Object {
      // Fail gracefully when notification permissions are absent or unsupported.
    }
  }

  Future<void> _scheduleMemorizationSlots({
    required int hour,
    required int minute,
    required DateTime now,
    required AndroidScheduleMode scheduleMode,
  }) async {
    final nowUtc = now.toUtc();
    var remaining = PlatformCapabilities.currentIsIOS
        ? PlatformCapabilities.maxIosPendingNotifications -
              await getPendingNotificationCount()
        : 7;
    if (remaining <= 0) return;
    for (var i = 0; i < 7 && remaining > 0; i++) {
      final candidate = DateTime(
        now.year,
        now.month,
        now.day + i,
        hour,
        minute,
      );
      final tzAt = tz.TZDateTime.from(candidate.toUtc(), tz.local);
      if (!tzAt.toUtc().isAfter(nowUtc)) {
        continue;
      }
      await _plugin.zonedSchedule(
        id: _memorizationReminderBaseId + i,
        title: 'مراجعة الحفظ اليومية — وِرد',
        body: 'لديك ورد مراجعة محفوظ وفق جدول التكرار المتباعد. ابدأ الآن!',
        scheduledDate: tzAt,
        notificationDetails: _smartReminderDetails(),
        androidScheduleMode: scheduleMode,
        payload: memorizationRoutePayload,
      );
      remaining--;
    }
  }

  @override
  Future<void> syncQadaReminder({
    required bool enabled,
    required int hour,
    required int minute,
    required DateTime now,
  }) async {
    _qadaReminder = (
      enabled: enabled,
      hour: hour.clamp(0, 23),
      minute: minute.clamp(0, 59),
    );
    try {
      await initialize();
      for (var i = 0; i < 7; i++) {
        await _plugin.cancel(id: _qadaReminderBaseId + i);
      }
      if (!enabled) {
        return;
      }
      final perms = await getPermissionStatus();
      if (!perms.notificationsGranted) {
        return;
      }
      final scheduleMode = perms.exactAlarmsGranted
          ? AndroidScheduleMode.exactAllowWhileIdle
          : AndroidScheduleMode.inexactAllowWhileIdle;
      await _scheduleQadaSlots(
        hour: hour.clamp(0, 23),
        minute: minute.clamp(0, 59),
        now: now,
        scheduleMode: scheduleMode,
      );
    } on Object {
      // Fail gracefully when notification permissions are absent or unsupported.
    }
  }

  Future<void> _scheduleQadaSlots({
    required int hour,
    required int minute,
    required DateTime now,
    required AndroidScheduleMode scheduleMode,
  }) async {
    final nowUtc = now.toUtc();
    var remaining = PlatformCapabilities.currentIsIOS
        ? PlatformCapabilities.maxIosPendingNotifications -
              await getPendingNotificationCount()
        : 7;
    if (remaining <= 0) return;
    for (var i = 0; i < 7 && remaining > 0; i++) {
      final candidate = DateTime(
        now.year,
        now.month,
        now.day + i,
        hour,
        minute,
      );
      final tzAt = tz.TZDateTime.from(candidate.toUtc(), tz.local);
      if (!tzAt.toUtc().isAfter(nowUtc)) {
        continue;
      }
      await _plugin.zonedSchedule(
        id: _qadaReminderBaseId + i,
        title: 'تذكير قضاء الصيام والصلوات — وِرد',
        body:
            'تابع قضاء ما عليك من أيام الصيام أو الصلوات الفائتة بهدوء وتدرّج.',
        scheduledDate: tzAt,
        notificationDetails: _smartReminderDetails(),
        androidScheduleMode: scheduleMode,
        payload: qadaRoutePayload,
      );
      remaining--;
    }
  }

  /// Shows or cancels the persistent low-priority ongoing countdown
  /// notification using Android's native chronometer (zero wakeups/sec).
  @override
  Future<void> syncOngoingCountdownNotification({
    required DailyPrayerSchedule schedule,
    required PrayerSettings settings,
    required DateTime now,
    required int hijriOffsetDays,
    required bool useArabicDigits,
  }) async {
    if (!PlatformCapabilities.currentSupportsOngoingCountdown) {
      return;
    }
    try {
      await initialize();
      if (!settings.ongoingCountdownEnabled) {
        await _plugin.cancel(id: ongoingCountdownNotificationId);
        return;
      }
      final perms = await getPermissionStatus();
      if (!perms.notificationsGranted) {
        return;
      }
      final next = schedule.nextPrayer(now);
      final targetMs = next.time.toUtc().millisecondsSinceEpoch;
      final formattedTime = PrayerCalculator.formatTime24(
        next.time,
        useArabicDigits: useArabicDigits,
      );
      final title = 'الصلاة القادمة: ${next.type.labelAr} • $formattedTime';
      final bodyParts = <String>[schedule.location.cityNameAr];
      if (settings.ongoingCountdownShowHijri) {
        final hijri = HijriCalendarService.toHijriWithOffset(
          now,
          offsetDays: hijriOffsetDays,
        );
        bodyParts.add(
          HijriCalendarService.formatHijriDate(
            hijri,
            useArabicDigits: useArabicDigits,
          ),
        );
      }
      final details = NotificationDetails(
        android: AndroidNotificationDetails(
          ongoingCountdownChannelId,
          ongoingCountdownChannelName,
          channelDescription: ongoingCountdownChannelDesc,
          importance: Importance.low,
          priority: Priority.low,
          playSound: false,
          enableVibration: false,
          silent: true,
          ongoing: true,
          autoCancel: false,
          onlyAlertOnce: true,
          usesChronometer: true,
          chronometerCountDown: true,
          when: targetMs,
          visibility: NotificationVisibility.public,
          category: AndroidNotificationCategory.status,
        ),
        iOS: const DarwinNotificationDetails(
          presentAlert: false,
          presentSound: false,
          presentBadge: false,
        ),
      );
      await _plugin.show(
        id: ongoingCountdownNotificationId,
        title: title,
        body: bodyParts.join(' • '),
        notificationDetails: details,
        payload: 'prayer:${next.type.name}',
      );
    } on Object {
      // Fail safely on unsupported platforms or missing permissions.
    }
  }
}
