import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:wird/app/theme/wird_theme.dart';
import 'package:wird/core/errors/result.dart';
import 'package:wird/core/providers/core_providers.dart';
import 'package:wird/core/storage/preferences_repository.dart';
import 'package:wird/features/prayer_times/domain/prayer_entities.dart';
import 'package:wird/features/prayer_times/domain/prayer_repositories.dart';
import 'package:wird/features/prayer_times/presentation/prayer_providers.dart';
import 'package:wird/features/qibla/domain/qibla_entities.dart';
import 'package:wird/features/qibla/domain/qibla_sensor_source.dart';
import 'package:wird/features/qibla/presentation/qibla_providers.dart';
import 'package:wird/features/qibla/presentation/qibla_screen.dart';

class _FakeAdhanNotificationService implements AdhanNotificationService {
  @override
  Future<void> initialize() async {}

  @override
  Future<NotificationPermissionStatus> getPermissionStatus() async {
    return const NotificationPermissionStatus(
      notificationsGranted: true,
      exactAlarmsGranted: true,
    );
  }

  @override
  Future<Result<NotificationPermissionStatus>> requestPermissions() async {
    return const Success(
      NotificationPermissionStatus(
        notificationsGranted: true,
        exactAlarmsGranted: true,
      ),
    );
  }

  @override
  Future<Result<int>> scheduleRollingPrayers({
    required List<DailyPrayerSchedule> schedules,
    required PrayerSettings settings,
    required DateTime now,
    bool useArabicDigits = false,
    int hijriOffsetDays = 0,
  }) async {
    return const Success(0);
  }

  @override
  Future<void> cancelAll() async {}

  @override
  Future<Result<void>> sendTestNotification({AdhanSoundOption? sound}) async =>
      const Success(null);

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

class _FakeQiblaSensorSource implements QiblaSensorSource {
  _FakeQiblaSensorSource({
    this.availability = QiblaSensorAvailability.available,
  });

  QiblaSensorAvailability availability;
  bool disposed = false;
  int activeReadingListeners = 0;
  int activeFieldListeners = 0;
  final List<(double, double)> locationUpdates = [];

  late final StreamController<QiblaSensorReading> _readings =
      StreamController<QiblaSensorReading>.broadcast(
        onListen: () => activeReadingListeners++,
        onCancel: () => activeReadingListeners--,
      );

  late final StreamController<double> _fieldStrength =
      StreamController<double>.broadcast(
        onListen: () => activeFieldListeners++,
        onCancel: () => activeFieldListeners--,
      );

  void emitReading(QiblaSensorReading reading) => _readings.add(reading);

  void emitError(Object error) => _readings.addError(error);

  void emitFieldUt(double microTesla) => _fieldStrength.add(microTesla);

  @override
  Future<QiblaSensorAvailability> checkAvailability() async => availability;

  @override
  Future<QiblaSensorAvailability> requestPermission() async => availability;

  @override
  void updateLocation({required double latitude, required double longitude}) {
    locationUpdates.add((latitude, longitude));
  }

  @override
  Stream<QiblaSensorReading> get readings => _readings.stream;

  @override
  Stream<double> get fieldStrengthUt => _fieldStrength.stream;

  @override
  Future<void> dispose() async {
    disposed = true;
    await _readings.close();
    await _fieldStrength.close();
  }
}

Future<(ProviderContainer, SharedPreferences)> _createContainer(
  _FakeQiblaSensorSource fakeSource,
) async {
  SharedPreferences.setMockInitialValues({});
  final prefs = await SharedPreferences.getInstance();
  final container = ProviderContainer(
    overrides: [
      sharedPreferencesProvider.overrideWithValue(prefs),
      preferencesRepositoryProvider.overrideWithValue(
        SharedPreferencesRepository(prefs),
      ),
      adhanNotificationServiceProvider.overrideWithValue(
        _FakeAdhanNotificationService(),
      ),
      qiblaSensorSourceProvider.overrideWith((ref) {
        ref.onDispose(() {
          unawaited(fakeSource.dispose());
        });
        return fakeSource;
      }),
    ],
  );
  return (container, prefs);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('QiblaCompassController', () {
    test('applies declination, tracks ±2° alignment with hysteresis, and detects interference', () async {
      final fake = _FakeQiblaSensorSource();
      final (container, _) = await _createContainer(fake);
      addTearDown(container.dispose);

      // Keep autoDispose provider alive during assertions.
      final sub = container.listen(qiblaCompassProvider, (_, _) {});
      addTearDown(sub.close);

      await Future<void>.delayed(Duration.zero);
      await Future<void>.delayed(Duration.zero);

      expect(fake.activeReadingListeners, 1);
      expect(fake.activeFieldListeners, 1);

      final info = container.read(qiblaCompassProvider).info;
      final magAligned = info.bearingMagneticDegrees;

      // Feed several identical readings so the low-pass smoother converges onto Qibla.
      for (var i = 0; i < 30; i++) {
        fake.emitReading(
          QiblaSensorReading(
            magneticHeadingDegrees: magAligned,
            calibration: QiblaCalibrationLevel.high,
          ),
        );
      }
      await Future<void>.delayed(Duration.zero);

      final alignedState = container.read(qiblaCompassProvider);
      expect(alignedState.isAligned, isTrue);
      expect(alignedState.hapticTriggerCount, 1);
      expect(alignedState.needsCalibrationWarning, isFalse);

      // Small wobble across boundary stays hysteresis-locked (no repeated buzz).
      fake.emitReading(
        QiblaSensorReading(
          magneticHeadingDegrees: (magAligned + 2.5) % 360.0,
          calibration: QiblaCalibrationLevel.high,
        ),
      );
      fake.emitReading(
        QiblaSensorReading(
          magneticHeadingDegrees: magAligned,
          calibration: QiblaCalibrationLevel.high,
        ),
      );
      await Future<void>.delayed(Duration.zero);
      expect(container.read(qiblaCompassProvider).hapticTriggerCount, 1);

      // Magnetic interference spikes flag calibration warning banner.
      for (var i = 0; i < 10; i++) {
        fake.emitFieldUt(135.0);
      }
      await Future<void>.delayed(Duration.zero);
      expect(
        container.read(qiblaCompassProvider).isMagneticInterference,
        isTrue,
      );
      expect(
        container.read(qiblaCompassProvider).needsCalibrationWarning,
        isTrue,
      );
    });

    test(
      'switches to no-sensor fallback gracefully without starting streams',
      () async {
        final fake = _FakeQiblaSensorSource(
          availability: QiblaSensorAvailability.noSensor,
        );
        final (container, _) = await _createContainer(fake);
        addTearDown(container.dispose);

        final sub = container.listen(qiblaCompassProvider, (_, _) {});
        addTearDown(sub.close);

        await Future<void>.delayed(Duration.zero);
        await Future<void>.delayed(Duration.zero);

        final state = container.read(qiblaCompassProvider);
        expect(state.hasSensorFailure, isTrue);
        expect(state.isListening, isFalse);
        expect(fake.activeReadingListeners, 0);
        expect(fake.activeFieldListeners, 0);
      },
    );

    test(
      'pauses and resumes hardware subscriptions cleanly on lifecycle changes',
      () async {
        final fake = _FakeQiblaSensorSource();
        final (container, _) = await _createContainer(fake);
        final sub = container.listen(qiblaCompassProvider, (_, _) {});

        await Future<void>.delayed(Duration.zero);
        await Future<void>.delayed(Duration.zero);
        expect(fake.activeReadingListeners, 1);
        expect(fake.activeFieldListeners, 1);

        container.read(qiblaCompassProvider.notifier).pauseListening();
        await Future<void>.delayed(Duration.zero);
        expect(fake.activeReadingListeners, 0);
        expect(fake.activeFieldListeners, 0);

        container.read(qiblaCompassProvider.notifier).resumeListening();
        await Future<void>.delayed(Duration.zero);
        expect(fake.activeReadingListeners, 1);
        expect(fake.activeFieldListeners, 1);

        sub.close();
        container.dispose();
        await Future<void>.delayed(Duration.zero);
        expect(fake.activeReadingListeners, 0);
        expect(fake.activeFieldListeners, 0);
        expect(fake.disposed, isTrue);
      },
    );

    test(
      'handles stream errors by switching safely to fallback state',
      () async {
        final fake = _FakeQiblaSensorSource();
        final (container, _) = await _createContainer(fake);
        addTearDown(container.dispose);

        final sub = container.listen(qiblaCompassProvider, (_, _) {});
        addTearDown(sub.close);

        await Future<void>.delayed(Duration.zero);
        await Future<void>.delayed(Duration.zero);
        expect(fake.activeReadingListeners, 1);

        fake.emitError(PlatformException(code: 'sensor_error'));
        await Future<void>.delayed(Duration.zero);

        final state = container.read(qiblaCompassProvider);
        expect(state.hasSensorFailure, isTrue);
        expect(fake.activeReadingListeners, 0);
      },
    );
  });

  group('QiblaScreen widget tests', () {
    testWidgets(
      'renders no-sensor fallback cleanly with zero overflow at 360x640',
      (tester) async {
        tester.view.physicalSize = const Size(360, 640);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        SharedPreferences.setMockInitialValues({});
        final prefs = await SharedPreferences.getInstance();
        final fake = _FakeQiblaSensorSource(
          availability: QiblaSensorAvailability.noSensor,
        );

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              sharedPreferencesProvider.overrideWithValue(prefs),
              preferencesRepositoryProvider.overrideWithValue(
                SharedPreferencesRepository(prefs),
              ),
              adhanNotificationServiceProvider.overrideWithValue(
                _FakeAdhanNotificationService(),
              ),
              qiblaSensorSourceProvider.overrideWithValue(fake),
            ],
            child: MaterialApp(
              theme: WirdTheme.light(),
              home: const Directionality(
                textDirection: TextDirection.rtl,
                child: QiblaScreen(),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('لا يتوفر مستشعر بوصلة مغناطيسية'), findsOneWidget);
        expect(
          find.text('المرجع: الشمال الحقيقي أعلى الدائرة (ش)'),
          findsOneWidget,
        );
        expect(find.text('إعادة فحص الحساس'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'displays aligned state and figure-8 calibration warning when low accuracy',
      (tester) async {
        SharedPreferences.setMockInitialValues({});
        final prefs = await SharedPreferences.getInstance();
        final fake = _FakeQiblaSensorSource();

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              sharedPreferencesProvider.overrideWithValue(prefs),
              preferencesRepositoryProvider.overrideWithValue(
                SharedPreferencesRepository(prefs),
              ),
              adhanNotificationServiceProvider.overrideWithValue(
                _FakeAdhanNotificationService(),
              ),
              qiblaSensorSourceProvider.overrideWithValue(fake),
            ],
            child: MaterialApp(
              theme: WirdTheme.light(),
              home: const Directionality(
                textDirection: TextDirection.rtl,
                child: QiblaScreen(),
              ),
            ),
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 50));

        final element = tester.element(find.byType(QiblaScreen));
        final container = ProviderScope.containerOf(element);
        final qiblaBearing = container
            .read(qiblaCompassProvider)
            .info
            .bearingTrueDegrees;

        // Feed aligned heading with low calibration to show both aligned indicator and ∞ guide.
        fake.emitReading(
          QiblaSensorReading(
            magneticHeadingDegrees: qiblaBearing,
            trueHeadingDegrees: qiblaBearing,
            calibration: QiblaCalibrationLevel.low,
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 100));

        expect(find.text('أنت الآن متجه نحو القبلة بدقة'), findsOneWidget);
        expect(find.text('دقة البوصلة منخفضة — أعد المعايرة'), findsOneWidget);
        expect(tester.takeException(), isNull);

        // Popping widget disposes listeners cleanly.
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump();
        expect(fake.activeReadingListeners, 0);
        expect(fake.activeFieldListeners, 0);
      },
    );
  });
}
