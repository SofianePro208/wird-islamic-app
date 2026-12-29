import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:wird/app/theme/wird_theme.dart';
import 'package:wird/core/constants/app_constants.dart';
import 'package:wird/core/database/app_database.dart';
import 'package:wird/core/errors/result.dart';
import 'package:wird/core/providers/core_providers.dart';
import 'package:wird/features/backup/data/auto_backup_service.dart';
import 'package:wird/features/backup/data/backup_service.dart';
import 'package:wird/features/backup/domain/backup_entities.dart';
import 'package:wird/features/backup/presentation/backup_screen.dart';
import 'package:wird/features/mutashabihat/data/mutashabihat_repository.dart';
import 'package:wird/features/prayer_times/domain/adhan_diagnostics_entities.dart';
import 'package:wird/features/prayer_times/domain/prayer_entities.dart';
import 'package:wird/features/prayer_times/domain/prayer_repositories.dart';
import 'package:wird/features/prayer_times/presentation/adhan_diagnostics_screen.dart';
import 'package:wird/features/prayer_times/presentation/prayer_providers.dart';
import 'package:wird/features/qibla/data/device_qibla_sensor_source.dart';
import 'package:wird/features/qibla/domain/qibla_entities.dart';
import 'package:wird/features/qibla/domain/qibla_math.dart';
import 'package:wird/features/settings/presentation/sources_privacy_screen.dart';

final class _CountingAssetBundle extends CachingAssetBundle {
  _CountingAssetBundle(this._files);

  final Map<String, String> _files;
  final Map<String, int> loadCounts = <String, int>{};

  @override
  Future<ByteData> load(String key) async {
    throw UnimplementedError();
  }

  @override
  Future<String> loadString(String key, {bool cache = true}) async {
    loadCounts[key] = (loadCounts[key] ?? 0) + 1;
    final raw = _files[key];
    if (raw == null) {
      throw StateError('Missing asset: $key');
    }
    return raw;
  }
}

final class _FakeNotifications implements AdhanNotificationService {
  int sendCount = 0;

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
  }) async => const Success(0);

  @override
  Future<void> cancelAll() async {}

  @override
  Future<Result<void>> sendTestNotification({AdhanSoundOption? sound}) async {
    sendCount++;
    return const Success(null);
  }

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

Widget _wrap360(Widget child, List<dynamic> overrides) {
  return ProviderScope(
    overrides: overrides.cast(),
    child: MaterialApp(
      locale: const Locale('ar'),
      theme: WirdTheme.light(),
      home: Directionality(
        textDirection: TextDirection.rtl,
        child: MediaQuery(
          data: const MediaQueryData(
            size: Size(360, 640),
            textScaler: TextScaler.linear(1.35),
          ),
          child: child,
        ),
      ),
    ),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Phase 23 — Version & Native Kotlin Compass', () {
    test('appVersion is 4.0.0 and true_compass is removed', () {
      expect(AppConstants.appVersion, '4.0.0');
      final pubspec = File('pubspec.yaml').readAsStringSync();
      expect(pubspec.contains('true_compass'), isFalse);
      final proguard = File('android/app/proguard-rules.pro')
          .readAsStringSync();
      expect(proguard.contains('true_compass'), isFalse);
    });

    test(
      'DeviceQiblaSensorSource.parseEvent handles valid and invalid payloads',
      () {
        final parsed = DeviceQiblaSensorSource.parseEvent(<String, Object?>{
          'magneticHeading': 102.5,
          'trueHeading': 105.0,
          'declination': 2.5,
          'expectedFieldUt': 42.3,
          'fieldStrengthUt': 44.1,
          'accuracy': 'high',
          'sensorType': 'rotation_vector',
        });
        expect(parsed, isNotNull);
        expect(parsed!.reading.magneticHeadingDegrees, closeTo(102.5, 1e-6));
        expect(parsed.reading.trueHeadingDegrees, closeTo(105.0, 1e-6));
        expect(parsed.reading.declinationDegrees, closeTo(2.5, 1e-6));
        expect(parsed.reading.expectedFieldUt, closeTo(42.3, 1e-6));
        expect(parsed.reading.calibration, QiblaCalibrationLevel.high);
        expect(parsed.fieldStrengthUt, closeTo(44.1, 1e-6));

        expect(DeviceQiblaSensorSource.parseEvent('invalid'), isNull);
        expect(
          DeviceQiblaSensorSource.parseEvent(<String, Object?>{
            'magneticHeading': double.nan,
          }),
          isNull,
        );
        final lowAcc = DeviceQiblaSensorSource.parseEvent(<String, Object?>{
          'magneticHeading': 10.0,
          'accuracy': 'unreliable',
        });
        expect(lowAcc!.reading.calibration.needsCalibration, isTrue);
      },
    );

    test('QiblaMath.calculate accepts injected GeomagneticField values', () {
      final info = QiblaMath.calculate(
        latitude: 36.7538,
        longitude: 3.0588,
        declinationDegrees: 2.3,
        expectedFieldUt: 41.8,
      );
      expect(info.declinationDegrees, closeTo(2.3, 1e-6));
      expect(info.expectedFieldUt, closeTo(41.8, 1e-6));
      expect(info.bearingTrueDegrees, inInclusiveRange(104.5, 106.5));
      expect(info.isDeclinationModelValid, isTrue);
    });
  });

  group('Phase 23 — Lazy Loading & In-Memory Cache', () {
    test(
      'MutashabihatRepository parses once via compute and reuses cache',
      () async {
        final raw = File(MutashabihatRepository.assetPath).readAsStringSync();
        final bundle = _CountingAssetBundle(<String, String>{
          MutashabihatRepository.assetPath: raw,
        });
        final repo = MutashabihatRepository(bundle: bundle);

        expect(bundle.loadCounts[MutashabihatRepository.assetPath], isNull);

        final first = await repo.loadIndex();
        final second = await repo.loadIndex();
        expect(identical(first, second), isTrue);
        expect(bundle.loadCounts[MutashabihatRepository.assetPath], 1);
      },
    );
  });

  group('Phase 23 — Diagnostics & OEM Guidance', () {
    test('maps OEM manufacturers to tailored Arabic instructions', () {
      expect(
        OemBatteryGuidance.forDevice(manufacturer: 'Xiaomi').vendorKey,
        'xiaomi',
      );
      expect(
        OemBatteryGuidance.forDevice(manufacturer: 'samsung').vendorKey,
        'samsung',
      );
      expect(
        OemBatteryGuidance.forDevice(manufacturer: 'vivo').vendorKey,
        'vivo',
      );
      expect(
        OemBatteryGuidance.forDevice(manufacturer: 'OPPO').vendorKey,
        'oppo',
      );
      expect(
        OemBatteryGuidance.forDevice(manufacturer: 'HUAWEI').vendorKey,
        'huawei',
      );
      expect(
        OemBatteryGuidance.forDevice(manufacturer: 'Google').vendorKey,
        'generic',
      );
    });

    test('AdhanDiagnosticsStatus tracks critical readiness accurately', () {
      const missing = AdhanDiagnosticsStatus(
        isIgnoringBatteryOptimizations: false,
        canScheduleExactAlarms: true,
        notificationsEnabled: true,
        overlayPermissionGranted: false,
        dndPermissionGranted: false,
        manufacturer: 'Xiaomi',
        model: 'Redmi Note 13',
      );
      expect(missing.hasCriticalMissing, isTrue);
      expect(missing.readyCriticalCount, 2);

      const ready = AdhanDiagnosticsStatus(
        isIgnoringBatteryOptimizations: true,
        canScheduleExactAlarms: true,
        notificationsEnabled: true,
        overlayPermissionGranted: false,
        dndPermissionGranted: false,
      );
      expect(ready.isAllCriticalReady, isTrue);
      expect(ready.readyCriticalCount, 3);
    });

    testWidgets(
      'AdhanDiagnosticsScreen renders cleanly on 360x640 at max text scale',
      (tester) async {
        tester.view.physicalSize = const Size(360, 640);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        SharedPreferences.setMockInitialValues(<String, Object>{});
        final prefs = await SharedPreferences.getInstance();
        final fakeNotifs = _FakeNotifications();

        await tester.pumpWidget(
          _wrap360(const AdhanDiagnosticsScreen(), [
            sharedPreferencesProvider.overrideWithValue(prefs),
            adhanNotificationServiceProvider.overrideWithValue(fakeNotifs),
            adhanDiagnosticsProvider.overrideWith(
              (ref) async => const AdhanDiagnosticsStatus(
                isIgnoringBatteryOptimizations: false,
                canScheduleExactAlarms: false,
                notificationsEnabled: true,
                overlayPermissionGranted: false,
                dndPermissionGranted: false,
                manufacturer: 'Xiaomi',
                model: 'POCO F5',
                sdkInt: 34,
              ),
            ),
          ]),
        );
        await tester.pumpAndSettle();

        expect(find.text('تشخيص الأذان في الخلفية'), findsOneWidget);
        final listView = find.byType(ListView);
        await tester.scrollUntilVisible(
          find.text('اختبار تنبيه الأذان بعد 5 ثوانٍ'),
          250,
          scrollable: find
              .descendant(of: listView, matching: find.byType(Scrollable))
              .first,
        );
        expect(find.text('اختبار تنبيه الأذان بعد 5 ثوانٍ'), findsOneWidget);
        await tester.scrollUntilVisible(
          find.textContaining('Xiaomi / Redmi / POCO'),
          250,
          scrollable: find
              .descendant(of: listView, matching: find.byType(Scrollable))
              .first,
        );
        expect(find.textContaining('Xiaomi / Redmi / POCO'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );
  });

  group('Phase 23 — Auto-Backup Rotation & Sources/Privacy', () {
    test(
      'AutoBackupService rotates strictly keeping only the last 5 backups',
      () async {
        SharedPreferences.setMockInitialValues(<String, Object>{});
        final prefs = await SharedPreferences.getInstance();
        final db = AppDatabase(NativeDatabase.memory());
        addTearDown(db.close);

        final tmpDir = await Directory.systemTemp.createTemp(
          'wird_autobackup_',
        );
        addTearDown(() async {
          if (tmpDir.existsSync()) {
            await tmpDir.delete(recursive: true);
          }
        });

        final auto = AutoBackupService(
          backupService: BackupService(db: db, prefs: prefs),
          prefs: prefs,
          baseDirectoryProvider: () async => tmpDir,
        );

        expect(auto.frequency, AutoBackupFrequency.off);
        expect(auto.isBackupDue(), isFalse);

        await auto.setFrequency(AutoBackupFrequency.daily);
        expect(auto.isBackupDue(), isTrue);

        final base = DateTime(2026, 12, 20, 8);
        for (var i = 0; i < 7; i++) {
          final ts = base.add(Duration(days: i));
          final res = await auto.runBackupNow(now: ts);
          expect(res.isSuccess, isTrue);
          // Ensure distinct filesystem modification timestamps across rapid writes.
          final f = File(res.valueOrNull!.path);
          await f.setLastModified(ts);
        }

        final retained = await auto.listBackups();
        expect(retained.length, AutoBackupService.maxRetainedBackups);
        expect(auto.lastSuccessfulAt, base.add(const Duration(days: 6)));
        expect(
          auto.isBackupDue(now: base.add(const Duration(days: 6, hours: 12))),
          isFalse,
        );
        expect(
          auto.isBackupDue(now: base.add(const Duration(days: 7, hours: 1))),
          isTrue,
        );

        final raw = await auto.readBackupJson(retained.first);
        expect(raw.isSuccess, isTrue);
        final envelope = BackupCodec.decodeAndValidate(raw.valueOrNull!);
        expect(envelope.isSuccess, isTrue);
      },
    );

    testWidgets('SourcesPrivacyScreen renders cleanly on 360x640 at 1.35x', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(360, 640);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      SharedPreferences.setMockInitialValues(<String, Object>{});
      final prefs = await SharedPreferences.getInstance();

      await tester.pumpWidget(
        _wrap360(const SourcesPrivacyScreen(), [
          sharedPreferencesProvider.overrideWithValue(prefs),
        ]),
      );
      await tester.pumpAndSettle();
      expect(find.text('المصادر والخصوصية'), findsOneWidget);
      expect(find.textContaining('صفر إعلانات'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets(
      'BackupScreen renders auto-backup section cleanly on 360x640 at 1.35x',
      (tester) async {
        tester.view.physicalSize = const Size(360, 640);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        SharedPreferences.setMockInitialValues(<String, Object>{});
        final prefs = await SharedPreferences.getInstance();
        final db = AppDatabase(NativeDatabase.memory());
        addTearDown(db.close);

        await tester.pumpWidget(
          _wrap360(const BackupScreen(), [
            sharedPreferencesProvider.overrideWithValue(prefs),
            appDatabaseProvider.overrideWithValue(db),
          ]),
        );
        await tester.pumpAndSettle();
        expect(find.text('النسخ الاحتياطي والاستعادة'), findsOneWidget);
        await tester.scrollUntilVisible(
          find.textContaining('النسخ الاحتياطي التلقائي'),
          250,
          scrollable: find
              .descendant(
                of: find.byType(ListView),
                matching: find.byType(Scrollable),
              )
              .first,
        );
        expect(find.textContaining('النسخ الاحتياطي التلقائي'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );
  });

  group('Phase 23 — Signing & CI Files', () {
    test('key.properties.example, .gitignore, and release workflow exist', () {
      expect(File('android/key.properties.example').existsSync(), isTrue);
      final gitignore = File('.gitignore').readAsStringSync();
      expect(gitignore, contains('android/key.properties'));
      expect(gitignore, contains('*.jks'));
      expect(gitignore, contains('*.keystore'));
      final wf = File('.github/workflows/release.yml').readAsStringSync();
      expect(wf, contains('flutter build appbundle --release'));
      expect(wf, contains('flutter build apk --release --split-per-abi'));
      expect(wf, contains('SHA256SUMS.txt'));
      expect(wf, contains('GITHUB_TOKEN'));
    });
  });
}
