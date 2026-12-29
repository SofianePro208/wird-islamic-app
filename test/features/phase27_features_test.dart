import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:wird/app/router/app_shell.dart';
import 'package:wird/app/theme/wird_theme.dart';
import 'package:wird/core/constants/app_constants.dart';
import 'package:wird/core/errors/result.dart';
import 'package:wird/core/platform/platform_capabilities.dart';
import 'package:wird/core/platform/wird_platform_bridge.dart';
import 'package:wird/core/providers/core_providers.dart';
import 'package:wird/features/home/domain/tools_catalog.dart';
import 'package:wird/features/prayer_times/data/adhan_notification_service_impl.dart';
import 'package:wird/features/prayer_times/domain/ios_notification_window_planner.dart';
import 'package:wird/features/prayer_times/domain/prayer_entities.dart';
import 'package:wird/features/prayer_times/domain/prayer_repositories.dart';
import 'package:wird/features/prayer_times/presentation/adhan_diagnostics_screen.dart';
import 'package:wird/features/prayer_times/presentation/prayer_providers.dart';
import 'package:wird/features/settings/presentation/settings_screen.dart';

/// Parses duration in seconds directly from a Core Audio Format (`.caf`)
/// linear PCM file's `desc` and `data` chunks without spawning `ffprobe`.
double _readCafPcmDurationSeconds(File file) {
  final bytes = file.readAsBytesSync();
  final bd = ByteData.sublistView(bytes);
  expect(String.fromCharCodes(bytes.sublist(0, 4)), 'caff');

  var offset = 8; // 4B magic + 2B version + 2B flags
  double? sampleRate;
  int? bytesPerPacket;
  int? framesPerPacket;
  int? dataSize;

  while (offset + 12 <= bytes.length) {
    final chunkType = String.fromCharCodes(bytes.sublist(offset, offset + 4));
    final chunkSize = bd.getInt64(offset + 4);
    final bodyOffset = offset + 12;

    if (chunkType == 'desc' && chunkSize >= 32) {
      sampleRate = bd.getFloat64(bodyOffset);
      bytesPerPacket = bd.getUint32(bodyOffset + 16);
      framesPerPacket = bd.getUint32(bodyOffset + 20);
    } else if (chunkType == 'data' && chunkSize >= 4) {
      dataSize = (chunkSize - 4).clamp(0, bytes.length);
    }

    if (chunkSize < 0 || bodyOffset + chunkSize > bytes.length) {
      break;
    }
    offset = bodyOffset + chunkSize;
  }

  expect(sampleRate, isNotNull);
  expect(bytesPerPacket, greaterThan(0));
  expect(framesPerPacket, greaterThan(0));
  expect(dataSize, greaterThan(0));

  final packets = dataSize! / bytesPerPacket!;
  final frames = packets * framesPerPacket!;
  return frames / sampleRate!;
}

void main() {
  setUpAll(() async {
    await initializeDateFormatting('ar');
  });

  tearDown(() {
    debugDefaultTargetPlatformOverride = null;
  });

  group('Phase 27 — Version & PlatformCapabilities', () {
    test('AppConstants.appVersion and pubspec.yaml match 4.0.0+400', () {
      expect(AppConstants.appVersion, '4.0.0');
      final pubspec = File('pubspec.yaml').readAsStringSync();
      expect(pubspec, contains('version: 4.0.0+400'));
    });

    test('PlatformCapabilities distinguishes Android and iOS accurately', () {
      const android = PlatformCapabilities(platform: TargetPlatform.android);
      const ios = PlatformCapabilities(platform: TargetPlatform.iOS);

      expect(android.supportsFloatingAdhkar, isTrue);
      expect(android.supportsMosqueAutoDnd, isTrue);
      expect(android.supportsHomeWidgets, isTrue);
      expect(android.supportsMaterialYou, isTrue);
      expect(android.supportsBatteryOptimization, isTrue);
      expect(android.supportsQuickSettingsTiles, isTrue);
      expect(android.supportsNativeCompass, isTrue);
      expect(android.supportsIosNotificationCap, isFalse);

      expect(ios.supportsFloatingAdhkar, isFalse);
      expect(ios.supportsMosqueAutoDnd, isFalse);
      expect(ios.supportsHomeWidgets, isFalse);
      expect(ios.supportsMaterialYou, isFalse);
      expect(ios.supportsBatteryOptimization, isFalse);
      expect(ios.supportsQuickSettingsTiles, isFalse);
      expect(ios.supportsAndroidExactAlarms, isFalse);
      expect(ios.supportsOngoingCountdownNotification, isFalse);
      expect(ios.supportsSafFilePicker, isFalse);
      expect(ios.supportsIosNotificationCap, isTrue);
      expect(ios.supportsNativeCompass, isTrue);
      expect(ios.supportsNativeAdhanPreview, isTrue);
      expect(ios.supportsNativeGallerySave, isTrue);
      expect(ios.supportsNativeArabicTts, isTrue);
    });

    test('Android-only bridge calls return safely on simulated iOS', () async {
      debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
      final bridge = WirdPlatformBridge();

      expect(await bridge.hasOverlayPermission(), isFalse);
      expect(await bridge.hasDndPermission(), isFalse);
      expect(await bridge.isMosqueSilenced(), isFalse);
      expect(await bridge.getMaterialYouSeedColor(), isNull);
      expect(await bridge.getAdhanDiagnostics(), isNull);
      expect(await bridge.openBatteryOptimizationSettings(), isFalse);
      expect(await bridge.openExactAlarmSettings(), isFalse);
      expect(await bridge.applyWidgetStyle(<String, Object>{}), isFalse);
      expect(
        await bridge.saveBackupFile(fileName: 'a', content: '{}'),
        isFalse,
      );
      expect(await bridge.pickBackupFile(), isNull);
    });

    test('ToolsCatalog filters Android-exclusive entries on iOS', () {
      debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
      final iosIds = ToolsCatalog.available.map((t) => t.id).toSet();
      expect(iosIds.contains('floating_adhkar'), isFalse);
      expect(iosIds.contains('widget_studio'), isFalse);
      expect(iosIds.contains('mosque_dnd'), isFalse);
      expect(iosIds.contains('privacy_lock'), isTrue);
      expect(iosIds.contains('backup'), isTrue);

      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      final androidIds = ToolsCatalog.available.map((t) => t.id).toSet();
      expect(androidIds.contains('floating_adhkar'), isTrue);
      expect(androidIds.contains('widget_studio'), isTrue);
      expect(androidIds.contains('mosque_dnd'), isTrue);
    });
  });

  group('Phase 27 — iOS 60-Notification Rolling Window', () {
    test('never exceeds 60 notifications and preserves obligatory prayers', () {
      final now = DateTime.utc(2026, 12, 29, 8);
      final candidates = <IosScheduledNotificationCandidate>[];
      var id = 1;

      // Add a past obligatory prayer (must be excluded).
      candidates.add(
        IosScheduledNotificationCandidate(
          id: 99999,
          priorityTier: 0,
          scheduledAt: now.subtract(const Duration(minutes: 5)),
          title: 'past',
          body: 'past',
          payload: 'prayer:fajr',
          category: IosNotificationCategory.prayer,
        ),
      );

      // 7 days * 5 obligatory prayers = 35 Tier-0 prayers.
      for (var d = 0; d < 7; d++) {
        for (var p = 0; p < 5; p++) {
          candidates.add(
            IosScheduledNotificationCandidate(
              id: id++,
              priorityTier: 0,
              scheduledAt: now.add(Duration(days: d, hours: 1 + p * 3)),
              title: 'P$d-$p',
              body: 'B',
              payload: 'prayer:fajr',
              category: IosNotificationCategory.prayer,
            ),
          );
        }
      }

      // 70 Tier-1 reminders (pre-Adhan + Iqamah).
      for (var i = 0; i < 70; i++) {
        candidates.add(
          IosScheduledNotificationCandidate(
            id: id++,
            priorityTier: 1,
            scheduledAt: now.add(Duration(minutes: 30 + i * 15)),
            title: 'T1-$i',
            body: 'B',
            payload: 'iqamah:fajr',
            category: IosNotificationCategory.iqamah,
          ),
        );
      }

      // 45 Tier-2 smart reminders (must NOT evict Tier-0 prayers).
      for (var i = 0; i < 45; i++) {
        candidates.add(
          IosScheduledNotificationCandidate(
            id: id++,
            priorityTier: 2,
            scheduledAt: now.add(Duration(minutes: 2 + i)),
            title: 'T2-$i',
            body: 'B',
            payload: 'route:/adhkar',
            category: IosNotificationCategory.smartReminder,
          ),
        );
      }

      final window = IosNotificationWindowPlanner.selectWindow(
        candidates: candidates,
        now: now,
      );

      expect(window.length, PlatformCapabilities.maxIosPendingNotifications);
      expect(window.length, lessThanOrEqualTo(60));
      expect(window.where((e) => e.priorityTier == 0).length, 35);
      expect(window.any((e) => e.id == 99999), isFalse);
      expect(window.where((e) => e.priorityTier == 2), isEmpty);

      // Output must be sorted chronologically ascending.
      for (var i = 1; i < window.length; i++) {
        expect(
          window[i].scheduledAt.isBefore(window[i - 1].scheduledAt),
          isFalse,
        );
      }
    });

    test('maps every non-silent AdhanSoundOption to a .caf filename', () {
      for (final option in AdhanSoundOption.values) {
        final name = LocalAdhanNotificationService.iosSoundFileName(option);
        if (option.isSilent) {
          expect(name, isNull);
        } else {
          expect(name, '${option.rawResource}.caf');
          final details = LocalAdhanNotificationService.detailsForMode(
            PrayerNotificationMode.adhan,
            sound: option,
          );
          expect(details.iOS?.sound, '${option.rawResource}.caf');
        }
      }
    });
  });

  group('Phase 27 — iOS Bundle Assets, Configs & Workflow', () {
    test('all 6 iOS .caf sounds exist and are strictly <= 29 seconds', () {
      const expected = <String>[
        'wird_adhan_alert.caf',
        'adhan_takbir_short.caf',
        'adhan_calm_tone.caf',
        'adhan_makkah.caf',
        'adhan_madinah.caf',
        'adhan_algeria.caf',
      ];
      for (final fileName in expected) {
        final file = File('ios/Runner/$fileName');
        expect(file.existsSync(), isTrue, reason: 'Missing $fileName');
        expect(file.lengthSync(), greaterThan(1024));
        final dur = _readCafPcmDurationSeconds(file);
        expect(
          dur,
          lessThanOrEqualTo(29.0),
          reason: '$fileName duration $dur exceeds 29s Apple cap',
        );
      }
    });

    test('all 15 iOS AppIcon PNGs exist without alpha channel', () {
      final iconDir = Directory(
        'ios/Runner/Assets.xcassets/AppIcon.appiconset',
      );
      final pngs = iconDir
          .listSync()
          .whereType<File>()
          .where((f) => f.path.endsWith('.png'))
          .toList();
      expect(pngs.length, 15);
      for (final png in pngs) {
        final header = png.readAsBytesSync().sublist(0, 26);
        // PNG IHDR colorType byte at offset 25: 2 = RGB (no alpha), 4/6 have alpha.
        final colorType = header[25];
        expect(
          colorType,
          2,
          reason: '${png.path} must be opaque RGB (no alpha channel)',
        );
      }
    });

    test(
      'Info.plist, Podfile, Swift handlers, pbxproj & release.yml valid',
      () {
        final plist = File('ios/Runner/Info.plist').readAsStringSync();
        for (final key in <String>[
          'NSLocationWhenInUseUsageDescription',
          'NSMicrophoneUsageDescription',
          'NSFaceIDUsageDescription',
          'NSPhotoLibraryAddUsageDescription',
          'UIBackgroundModes',
          '<string>audio</string>',
          '<string>fetch</string>',
          'UIFileSharingEnabled',
          'LSSupportsOpeningDocumentsInPlace',
          'UIApplicationShortcutItems',
          'com.wird.wird.shortcut.quran',
          'com.wird.wird.shortcut.adhkar',
          'com.wird.wird.shortcut.qibla',
          'com.wird.wird.shortcut.tasbih',
        ]) {
          expect(plist, contains(key));
        }

        final podfile = File('ios/Podfile').readAsStringSync();
        expect(podfile, contains("platform :ios, '15.0'"));

        final appDelegate = File('ios/Runner/AppDelegate.swift')
            .readAsStringSync();
        expect(appDelegate, contains('AVAudioSession'));
        expect(appDelegate, contains('.playback'));
        expect(appDelegate, contains('com.wird.wird/compass'));
        expect(appDelegate, contains('com.wird.wird/compass_control'));
        expect(appDelegate, contains('WirdPlatformHandler'));
        expect(appDelegate, contains('UNUserNotificationCenter'));

        final sceneDelegate = File('ios/Runner/SceneDelegate.swift')
            .readAsStringSync();
        expect(sceneDelegate, contains('WirdShortcutRouter'));

        final compassSwift = File('ios/Runner/CompassStreamHandler.swift')
            .readAsStringSync();
        expect(compassSwift, contains('CLLocationManager'));
        expect(compassSwift, contains('trueHeading'));
        expect(compassSwift, contains('headingAccuracy'));

        final platformSwift = File('ios/Runner/WirdPlatformHandler.swift')
            .readAsStringSync();
        expect(platformSwift, contains('PHPhotoLibrary'));
        expect(platformSwift, contains('AVSpeechSynthesizer'));
        expect(platformSwift, contains('AVAudioPlayer'));

        final pbxproj = File('ios/Runner.xcodeproj/project.pbxproj')
            .readAsStringSync();
        expect(pbxproj, contains('CompassStreamHandler.swift'));
        expect(pbxproj, contains('WirdPlatformHandler.swift'));
        expect(pbxproj, contains('adhan_algeria.caf'));
        expect(pbxproj, contains('IPHONEOS_DEPLOYMENT_TARGET = 15.0'));

        final releaseYml = File('.github/workflows/release.yml')
            .readAsStringSync();
        expect(releaseYml, contains('build-android:'));
        expect(releaseYml, contains('build-ios:'));
        expect(releaseYml, contains('macos-latest'));
        expect(
          releaseYml,
          contains('flutter build ios --release --no-codesign'),
        );
        expect(releaseYml, contains('ios-unsigned.ipa'));

        final docsHtml = File('docs/index.html').readAsStringSync();
        expect(docsHtml, contains('data-dl="ios"'));
        expect(docsHtml, contains('AltStore'));
        expect(docsHtml, contains('SideStore'));
        expect(docsHtml, contains('Sideloadly'));

        final docsJs = File('docs/js/main.js').readAsStringSync();
        expect(docsJs, contains(".endsWith('.ipa')"));
      },
    );
  });

  group('Phase 27 — Simulated iOS UI & Dynamic Island SafeArea', () {
    testWidgets(
      'SettingsScreen hides Android-only controls on iOS with zero overflow',
      (tester) async {
        debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
        SharedPreferences.setMockInitialValues(<String, Object>{});
        final prefs = await SharedPreferences.getInstance();

        tester.view.physicalSize = const Size(393, 852);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              sharedPreferencesProvider.overrideWithValue(prefs),
              clockProvider.overrideWith(
                (ref) => Stream<DateTime>.value(DateTime(2026, 12, 29, 12)),
              ),
              adhanNotificationServiceProvider.overrideWithValue(
                _NoopNotificationService(),
              ),
            ],
            child: MaterialApp(
              theme: WirdTheme.light(),
              home: const Directionality(
                textDirection: TextDirection.rtl,
                child: MediaQuery(
                  data: MediaQueryData(
                    size: Size(393, 852),
                    padding: EdgeInsets.only(top: 59, bottom: 34),
                    viewPadding: EdgeInsets.only(top: 59, bottom: 34),
                  ),
                  child: SettingsScreen(),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.textContaining('Material You'), findsNothing);
        expect(find.text('الأذكار العائمة فوق التطبيقات'), findsNothing);
        expect(find.text('استوديو تخصيص الويدجت'), findsNothing);
        await tester.scrollUntilVisible(
          find.text('تشخيص الأذان والتنبيهات على iOS'),
          250,
          scrollable: find.byType(Scrollable).first,
        );
        expect(find.text('تشخيص الأذان والتنبيهات على iOS'), findsOneWidget);
        expect(tester.takeException(), isNull);
        debugDefaultTargetPlatformOverride = null;
      },
    );

    testWidgets(
      'AdhanDiagnosticsScreen shows iOS 60-window & Shortcuts guide with zero overflow',
      (tester) async {
        debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
        SharedPreferences.setMockInitialValues(<String, Object>{});
        final prefs = await SharedPreferences.getInstance();

        tester.view.physicalSize = const Size(393, 852);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              sharedPreferencesProvider.overrideWithValue(prefs),
              adhanNotificationServiceProvider.overrideWithValue(
                _NoopNotificationService(),
              ),
              iosAdhanDiagnosticsProvider.overrideWith(
                (ref) async => (
                  notificationsGranted: true,
                  locationGranted: true,
                  pendingCount: 54,
                ),
              ),
            ],
            child: MaterialApp(
              theme: WirdTheme.light(),
              home: const Directionality(
                textDirection: TextDirection.rtl,
                child: MediaQuery(
                  data: MediaQueryData(
                    size: Size(393, 852),
                    padding: EdgeInsets.only(top: 59, bottom: 34),
                    viewPadding: EdgeInsets.only(top: 59, bottom: 34),
                  ),
                  child: AdhanDiagnosticsScreen(),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('تشخيص الأذان والتنبيهات (iOS)'), findsOneWidget);
        await tester.scrollUntilVisible(find.textContaining('54 / 60'), 200);
        expect(find.textContaining('54 / 60'), findsOneWidget);
        await tester.scrollUntilVisible(
          find.byIcon(Icons.play_arrow_rounded),
          200,
        );
        expect(find.text('اختبار صوت الأذان الآن'), findsWidgets);
        await tester.scrollUntilVisible(
          find.text('كتم الصوت في المسجد عبر اختصارات أبل'),
          250,
        );
        expect(find.textContaining('الاختصارات'), findsWidgets);
        expect(tester.takeException(), isNull);
        debugDefaultTargetPlatformOverride = null;
      },
    );

    testWidgets('AppShell respects iPhone Dynamic Island & Home Indicator', (
      tester,
    ) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final prefs = await SharedPreferences.getInstance();

      final router = GoRouter(
        initialLocation: '/tab0',
        routes: [
          StatefulShellRoute.indexedStack(
            builder: (context, state, shell) =>
                AppShell(navigationShell: shell),
            branches: [
              for (var i = 0; i < 5; i++)
                StatefulShellBranch(
                  routes: [
                    GoRoute(
                      path: '/tab$i',
                      builder: (context, state) =>
                          Scaffold(body: Center(child: Text('تبويب $i'))),
                    ),
                  ],
                ),
            ],
          ),
        ],
      );
      addTearDown(router.dispose);

      tester.view.physicalSize = const Size(393, 852);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            sharedPreferencesProvider.overrideWithValue(prefs),
            adhanNotificationServiceProvider.overrideWithValue(
              _NoopNotificationService(),
            ),
          ],
          child: MaterialApp.router(
            theme: WirdTheme.light(),
            routerConfig: router,
            builder: (context, child) => Directionality(
              textDirection: TextDirection.rtl,
              child: MediaQuery(
                data: const MediaQueryData(
                  size: Size(393, 852),
                  padding: EdgeInsets.only(top: 59, bottom: 34),
                  viewPadding: EdgeInsets.only(top: 59, bottom: 34),
                ),
                child: child!,
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(NavigationBar), findsOneWidget);
      expect(tester.takeException(), isNull);
      debugDefaultTargetPlatformOverride = null;
    });
  });
}

final class _NoopNotificationService implements AdhanNotificationService {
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
      const Success<NotificationPermissionStatus>(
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
  }) async => const Success<int>(0);

  @override
  Future<void> cancelAll() async {}

  @override
  Future<Result<void>> sendTestNotification({AdhanSoundOption? sound}) async =>
      const Success<void>(null);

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
