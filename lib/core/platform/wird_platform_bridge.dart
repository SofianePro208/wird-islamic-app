import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../../../features/hijri_calendar/domain/hijri_calendar_service.dart';
import '../../../features/prayer_times/domain/adhan_diagnostics_entities.dart';
import '../../../features/prayer_times/domain/prayer_calculator.dart';
import '../../../features/prayer_times/domain/prayer_entities.dart';
import '../utils/wird_number_formatter.dart';

/// Safe MethodChannel bridge connecting Flutter with Wird's native Android
/// home-screen widgets, deep-link launch intents, and `res/raw/` audio preview.
final class WirdPlatformBridge {
  WirdPlatformBridge({MethodChannel? channel})
    : _channel = channel ?? const MethodChannel(channelName);

  static const String channelName = 'com.wird.wird/platform';
  final MethodChannel _channel;

  void Function(String route)? _deepLinkHandler;
  void Function(String recordingId)? _recorderCompleteHandler;
  void Function()? _ttsCompleteHandler;
  bool _channelHandlerBound = false;

  void _ensureChannelHandler() {
    if (_channelHandlerBound) return;
    _channelHandlerBound = true;
    _channel.setMethodCallHandler((call) async {
      if (call.method == 'onOpenRoute') {
        final route = call.arguments;
        if (route is String && route.startsWith('/')) {
          _deepLinkHandler?.call(route);
        }
      } else if (call.method == 'onRecorderPlaybackComplete') {
        final id = call.arguments;
        if (id is String) {
          _recorderCompleteHandler?.call(id);
        }
      } else if (call.method == 'onTtsComplete') {
        _ttsCompleteHandler?.call();
      }
    });
  }

  void setDeepLinkHandler(void Function(String route) onRoute) {
    _deepLinkHandler = onRoute;
    _ensureChannelHandler();
  }

  void setRecorderPlaybackCompleteHandler(
    void Function(String recordingId)? handler,
  ) {
    _recorderCompleteHandler = handler;
    _ensureChannelHandler();
  }

  void setTtsCompleteHandler(void Function()? handler) {
    _ttsCompleteHandler = handler;
    _ensureChannelHandler();
  }

  Future<String?> takeLaunchRoute() async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) {
      return null;
    }
    try {
      final route = await _channel.invokeMethod<String>('takeLaunchRoute');
      if (route != null && route.startsWith('/')) {
        return route;
      }
      return null;
    } on Object {
      return null;
    }
  }

  Future<bool> playAdhanPreview(String rawResourceName) async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) {
      return false;
    }
    try {
      final ok = await _channel.invokeMethod<bool>(
        'playAdhanPreview',
        <String, String>{'resource': rawResourceName},
      );
      return ok ?? false;
    } on Object {
      return false;
    }
  }

  Future<void> stopAdhanPreview() async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) {
      return;
    }
    try {
      await _channel.invokeMethod<void>('stopAdhanPreview');
    } on Object {
      // Ignore on unsupported platforms or test bindings.
    }
  }

  /// Toggles Android `FLAG_KEEP_SCREEN_ON` safely during Mushaf recitation.
  Future<void> setKeepScreenOn({required bool enabled}) async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) {
      return;
    }
    try {
      await _channel.invokeMethod<void>('setKeepScreenOn', <String, bool>{
        'enabled': enabled,
      });
    } on Object {
      // Ignore safely in tests or unsupported platforms.
    }
  }

  /// Launches Android SAF CreateDocument dialog to save a JSON backup file.
  Future<bool> saveBackupFile({
    required String fileName,
    required String content,
  }) async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) {
      return false;
    }
    try {
      final ok = await _channel.invokeMethod<bool>(
        'saveBackupFile',
        <String, String>{'fileName': fileName, 'content': content},
      );
      return ok ?? false;
    } on Object {
      return false;
    }
  }

  /// Launches Android SAF OpenDocument picker and returns the UTF-8 JSON text
  /// or `null` when canceled by the user.
  Future<String?> pickBackupFile() async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) {
      return null;
    }
    return _channel.invokeMethod<String>('pickBackupFile');
  }

  /// Pushes a 7-day prayer + Hijri snapshot to Android SharedPreferences so
  /// home-screen widgets stay autonomous across prayer transitions and reboots.
  Future<void> updateHomeWidgets({
    required List<DailyPrayerSchedule> schedules,
    required int hijriOffsetDays,
    required bool useArabicDigits,
    bool iqamahEnabled = false,
    int iqamahDelayMinutes = 10,
  }) async {
    if (kIsWeb ||
        defaultTargetPlatform != TargetPlatform.android ||
        schedules.isEmpty) {
      return;
    }
    try {
      final payload = buildWidgetSnapshot(
        schedules: schedules,
        hijriOffsetDays: hijriOffsetDays,
        useArabicDigits: useArabicDigits,
        iqamahEnabled: iqamahEnabled,
        iqamahDelayMinutes: iqamahDelayMinutes,
      );
      await _channel.invokeMethod<void>('updateHomeWidgets', payload);
    } on Object {
      // Ignore gracefully in tests or when no native widget host is attached.
    }
  }

  /// Pure snapshot serializer shared between runtime pushes and unit tests.
  static Map<String, Object> buildWidgetSnapshot({
    required List<DailyPrayerSchedule> schedules,
    required int hijriOffsetDays,
    required bool useArabicDigits,
    bool iqamahEnabled = false,
    int iqamahDelayMinutes = 10,
  }) {
    final city = schedules.first.location.cityNameAr;
    final dayEntries = <Map<String, Object>>[];
    const obligatory = <PrayerType>[
      PrayerType.fajr,
      PrayerType.dhuhr,
      PrayerType.asr,
      PrayerType.maghrib,
      PrayerType.isha,
    ];

    for (final day in schedules) {
      final hijri = HijriCalendarService.toHijriWithOffset(
        day.date,
        offsetDays: hijriOffsetDays,
      );
      final hijriAr = HijriCalendarService.formatHijriDate(
        hijri,
        useArabicDigits: useArabicDigits,
      );
      final gregAr = WirdNumberFormatter.formatDate(
        day.date,
        'EEEE d MMMM yyyy',
        useArabicDigits: useArabicDigits,
      );
      final weekdayPlain = WirdNumberFormatter.formatDate(
        day.date,
        'EEEE',
        useArabicDigits: useArabicDigits,
      );
      final gregCompact = WirdNumberFormatter.formatDate(
        day.date,
        'dd MMMM yyyy',
        useArabicDigits: useArabicDigits,
      );
      final hijriDayText = WirdNumberFormatter.formatInt(
        hijri.day,
        useArabicDigits: useArabicDigits,
      ).padLeft(2, useArabicDigits ? '٠' : '0');
      final hijriYearText = WirdNumberFormatter.formatInt(
        hijri.year,
        useArabicDigits: useArabicDigits,
      );
      final hijriCompact = '$hijriDayText ${hijri.monthNameAr} $hijriYearText';
      final dateKey =
          '${day.date.year.toString().padLeft(4, '0')}-${day.date.month.toString().padLeft(2, '0')}-${day.date.day.toString().padLeft(2, '0')}';

      final prayersJson = <Map<String, Object>>[
        for (final p in obligatory)
          <String, Object>{
            'key': p.name,
            'labelAr': p.labelAr,
            'timeMs': day.timeOf(p).toUtc().millisecondsSinceEpoch,
            'timeText': PrayerCalculator.formatTime24(
              day.timeOf(p),
              useArabicDigits: useArabicDigits,
            ),
          },
      ];

      final allPrayersJson = <Map<String, Object>>[
        for (final p in PrayerType.values)
          <String, Object>{
            'key': p.name,
            'labelAr': p.labelAr,
            'timeMs': day.timeOf(p).toUtc().millisecondsSinceEpoch,
            'timeText': PrayerCalculator.formatTime24(
              day.timeOf(p),
              useArabicDigits: useArabicDigits,
            ),
          },
      ];

      dayEntries.add(<String, Object>{
        'dateKey': dateKey,
        'hijriAr': hijriAr,
        'hijriCompact': hijriCompact,
        'gregorianAr': gregAr,
        'weekdayPlain': weekdayPlain,
        'gregCompact': gregCompact,
        'prayers': prayersJson,
        'allPrayers': allPrayersJson,
        'tomorrowFajrMs': day.tomorrowFajr.toUtc().millisecondsSinceEpoch,
        'tomorrowFajrText': PrayerCalculator.formatTime24(
          day.tomorrowFajr,
          useArabicDigits: useArabicDigits,
        ),
      });
    }

    return <String, Object>{
      'cityNameAr': city,
      'useArabicDigits': useArabicDigits,
      'iqamahEnabled': iqamahEnabled,
      'iqamahDelayMinutes': iqamahDelayMinutes,
      'days': dayEntries,
    };
  }

  /// Checks whether Android `SYSTEM_ALERT_WINDOW` ("draw over other apps") is granted.
  Future<bool> hasOverlayPermission() async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) {
      return false;
    }
    try {
      return await _channel.invokeMethod<bool>('hasOverlayPermission') ?? false;
    } on Object {
      return false;
    }
  }

  /// Opens the Android system screen for granting `SYSTEM_ALERT_WINDOW` permission.
  Future<bool> requestOverlayPermission() async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) {
      return false;
    }
    try {
      return await _channel.invokeMethod<bool>('requestOverlayPermission') ??
          false;
    } on Object {
      return false;
    }
  }

  /// Persists floating adhkar settings natively and schedules/cancels the alarm.
  Future<bool> configureFloatingAdhkar(Map<String, Object> payload) async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) {
      return false;
    }
    try {
      return await _channel.invokeMethod<bool>(
            'configureFloatingAdhkar',
            payload,
          ) ??
          false;
    } on Object {
      return false;
    }
  }

  /// Immediately renders a live preview of the floating Dhikr overlay card.
  Future<bool> previewFloatingAdhkar(Map<String, Object> payload) async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) {
      return false;
    }
    try {
      return await _channel.invokeMethod<bool>(
            'previewFloatingAdhkar',
            payload,
          ) ??
          false;
    } on Object {
      return false;
    }
  }

  /// Pushes daily ayah, adhkar pool, Hijri/occasion, and Khatmah data to Android widgets.
  Future<void> updateExtraWidgetsSnapshot(Map<String, Object?> payload) async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) {
      return;
    }
    try {
      await _channel.invokeMethod<void>('updateExtraWidgetsSnapshot', payload);
    } on Object {
      // Safe no-op in tests or unsupported platforms.
    }
  }

  /// Saves custom rounded-bitmap colors/opacity and refreshes all 8 Android widgets.
  Future<bool> applyWidgetStyle(Map<String, Object> stylePayload) async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) {
      return false;
    }
    try {
      return await _channel.invokeMethod<bool>(
            'applyWidgetStyle',
            stylePayload,
          ) ??
          false;
    } on Object {
      return false;
    }
  }

  /// Saves Phase 26 calligraphic transparent widget config and refreshes both widgets.
  Future<bool> applyCalligraphicWidgetConfig(
    Map<String, Object> payload,
  ) async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) {
      return false;
    }
    try {
      return await _channel.invokeMethod<bool>(
            'applyCalligraphicWidgetConfig',
            payload,
          ) ??
          false;
    } on Object {
      return false;
    }
  }

  /// Immediately advances the displayed verse on the calligraphic Ayah widget.
  Future<bool> advanceCalligraphicAyah() async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) {
      return false;
    }
    try {
      return await _channel.invokeMethod<bool>('advanceCalligraphicAyah') ??
          false;
    } on Object {
      return false;
    }
  }

  /// Checks whether Android Do Not Disturb access (`ACCESS_NOTIFICATION_POLICY`) is granted.
  Future<bool> hasDndPermission() async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) {
      return false;
    }
    try {
      return await _channel.invokeMethod<bool>('hasDndPermission') ?? false;
    } on Object {
      return false;
    }
  }

  /// Opens Android Do Not Disturb access settings screen.
  Future<bool> requestDndPermission() async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) {
      return false;
    }
    try {
      return await _channel.invokeMethod<bool>('requestDndPermission') ?? false;
    } on Object {
      return false;
    }
  }

  /// Pushes Mosque Auto-Silent configuration & upcoming prayer windows to native alarms.
  Future<bool> configureMosqueDnd(Map<String, Object> payload) async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) {
      return false;
    }
    try {
      return await _channel.invokeMethod<bool>('configureMosqueDnd', payload) ??
          false;
    } on Object {
      return false;
    }
  }

  /// Immediately restores the previous ringer/interruption filter if silenced by Wird.
  Future<bool> restoreDndNow() async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) {
      return false;
    }
    try {
      return await _channel.invokeMethod<bool>('restoreDndNow') ?? false;
    } on Object {
      return false;
    }
  }

  /// Checks whether Mosque Auto-Silent is currently holding the device in DND mode.
  Future<bool> isMosqueSilenced() async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) {
      return false;
    }
    try {
      return await _channel.invokeMethod<bool>('isMosqueSilenced') ?? false;
    } on Object {
      return false;
    }
  }

  /// Opens the device maps app searching for nearby mosques near the given coordinates.
  Future<bool> openNearbyMosques({
    required double latitude,
    required double longitude,
  }) async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) {
      return false;
    }
    try {
      return await _channel.invokeMethod<bool>(
            'openNearbyMosques',
            <String, double>{'latitude': latitude, 'longitude': longitude},
          ) ??
          false;
    } on Object {
      return false;
    }
  }

  /// Checks whether an Android system Arabic Text-To-Speech voice is available.
  Future<bool> isArabicTtsAvailable() async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) {
      return false;
    }
    try {
      return await _channel.invokeMethod<bool>('isArabicTtsAvailable') ?? false;
    } on Object {
      return false;
    }
  }

  /// Speaks [text] using Android's system Arabic TTS engine.
  Future<bool> speakArabic(String text, {double rate = 0.9}) async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) {
      return false;
    }
    try {
      return await _channel.invokeMethod<bool>('speakArabic', <String, Object>{
            'text': text,
            'rate': rate,
          }) ??
          false;
    } on Object {
      return false;
    }
  }

  /// Stops any active Arabic TTS utterance safely.
  Future<void> stopArabicTts() async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) {
      return;
    }
    try {
      await _channel.invokeMethod<void>('stopArabicTts');
    } on Object {
      // Safe no-op on unsupported platforms or test bindings.
    }
  }

  /// Returns Android 12+ Material You primary accent ARGB color, or `null`
  /// on Android < 12 or unsupported platforms for graceful theme fallback.
  Future<int?> getMaterialYouSeedColor() async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) {
      return null;
    }
    try {
      return await _channel.invokeMethod<int>('getMaterialYouSeedColor');
    } on Object {
      return null;
    }
  }

  /// Queries live Android background-alarm, battery, notification, overlay,
  /// DND permissions, and device manufacturer info via Kotlin MethodChannel.
  Future<AdhanDiagnosticsStatus?> getAdhanDiagnostics() async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) {
      return null;
    }
    try {
      final raw = await _channel.invokeMethod<Map<Object?, Object?>>(
        'getAdhanDiagnostics',
      );
      if (raw == null) {
        return null;
      }
      return AdhanDiagnosticsStatus.fromPlatformMap(raw);
    } on Object {
      return null;
    }
  }

  Future<bool> openBatteryOptimizationSettings() async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) {
      return false;
    }
    try {
      return await _channel.invokeMethod<bool>(
            'openBatteryOptimizationSettings',
          ) ??
          false;
    } on Object {
      return false;
    }
  }

  Future<bool> openExactAlarmSettings() async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) {
      return false;
    }
    try {
      return await _channel.invokeMethod<bool>('openExactAlarmSettings') ??
          false;
    } on Object {
      return false;
    }
  }

  Future<bool> openNotificationSettings() async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) {
      return false;
    }
    try {
      return await _channel.invokeMethod<bool>('openNotificationSettings') ??
          false;
    } on Object {
      return false;
    }
  }

  Future<bool> openAppDetailsSettings() async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) {
      return false;
    }
    try {
      return await _channel.invokeMethod<bool>('openAppDetailsSettings') ??
          false;
    } on Object {
      return false;
    }
  }

  /// Saves PNG image bytes into Android MediaStore (`Pictures/Wird`) on API 29+
  /// without requiring legacy storage permissions.
  Future<bool> saveImageToGallery({
    required String fileName,
    required Uint8List bytes,
  }) async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) {
      return false;
    }
    try {
      return await _channel.invokeMethod<bool>(
            'saveImageToGallery',
            <String, Object>{'fileName': fileName, 'bytes': bytes},
          ) ??
          false;
    } on Object {
      return false;
    }
  }
}
