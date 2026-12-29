import 'dart:typed_data';

import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:wird/app/theme/wird_theme.dart';
import 'package:wird/core/database/app_database.dart';
import 'package:wird/core/errors/result.dart';
import 'package:wird/core/providers/core_providers.dart';
import 'package:wird/core/storage/user_preferences.dart';
import 'package:wird/features/backup/data/backup_service.dart';
import 'package:wird/features/backup/domain/backup_entities.dart';
import 'package:wird/features/prayer_times/domain/prayer_calculator.dart';
import 'package:wird/features/prayer_times/domain/prayer_entities.dart';
import 'package:wird/features/prayer_times/domain/prayer_repositories.dart';
import 'package:wird/features/prayer_times/presentation/prayer_providers.dart';
import 'package:wird/features/privacy_lock/data/biometric_auth_service.dart';
import 'package:wird/features/privacy_lock/data/privacy_lock_repository.dart';
import 'package:wird/features/privacy_lock/domain/privacy_lock_entities.dart';
import 'package:wird/features/privacy_lock/presentation/privacy_gate.dart';
import 'package:wird/features/privacy_lock/presentation/privacy_lock_providers.dart';
import 'package:wird/features/privacy_lock/presentation/privacy_lock_settings_screen.dart';
import 'package:wird/features/qada/data/qada_repository.dart';
import 'package:wird/features/qada/domain/qada_entities.dart';
import 'package:wird/features/qada/presentation/qada_screen.dart';
import 'package:wird/features/ramadan/data/ramadan_repository.dart';
import 'package:wird/features/ramadan/domain/ramadan_entities.dart';
import 'package:wird/features/ramadan/presentation/ramadan_screen.dart';
import 'package:wird/features/traveler/domain/traveler_entities.dart';
import 'package:wird/features/traveler/presentation/traveler_card.dart';

/// Minimal valid 1x1 PNG for PDF image embedding tests.
final Uint8List _kTinyPng = Uint8List.fromList(<int>[
  0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, // signature
  0x00, 0x00, 0x00, 0x0D, 0x49, 0x48, 0x44, 0x52, // IHDR
  0x00, 0x00, 0x00, 0x01, 0x00, 0x00, 0x00, 0x01,
  0x08, 0x06, 0x00, 0x00, 0x00, 0x1F, 0x15, 0xC4, 0x89,
  0x00, 0x00, 0x00, 0x0A, 0x49, 0x44, 0x41, 0x54, // IDAT
  0x78, 0x9C, 0x63, 0x00, 0x01, 0x00, 0x00, 0x05, 0x00, 0x01,
  0x0D, 0x0A, 0x2D, 0xB4,
  0x00, 0x00, 0x00, 0x00, 0x49, 0x45, 0x4E, 0x44, // IEND
  0xAE, 0x42, 0x60, 0x82,
]);

final class _FakeBiometricService implements BiometricAuthService {
  _FakeBiometricService({required this.available});

  final bool available;

  @override
  Future<bool> isAvailable() async => available;

  @override
  Future<bool> authenticate({required String reason}) async => false;
}

final class _NoopNotificationService implements AdhanNotificationService {
  @override
  Future<void> initialize() async {}

  @override
  Future<NotificationPermissionStatus> getPermissionStatus() async =>
      const NotificationPermissionStatus(
        notificationsGranted: false,
        exactAlarmsGranted: false,
      );

  @override
  Future<Result<NotificationPermissionStatus>> requestPermissions() async =>
      const Success<NotificationPermissionStatus>(
        NotificationPermissionStatus(
          notificationsGranted: false,
          exactAlarmsGranted: false,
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

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  tzdata.initializeTimeZones();

  setUpAll(() async {
    await initializeDateFormatting('ar');
  });

  const algiers = PrayerLocation.defaultAlgiers;

  group('Ramadan Mode & Imsakiyah', () {
    test('generates 29/30-day offline Imsakiyah respecting Hijri offset', () {
      const calc = PrayerCalculator();
      final baseRows = ImsakiyahCalculator.buildImsakiyah(
        calculator: calc,
        location: algiers,
        method: CalculationMethodId.algeria,
        madhab: MadhabPreference.shafi,
        offsets: PrayerManualOffsets.zero,
        hijriOffsetDays: 0,
        ramadanHijriYear: 1448,
      );
      final shiftedRows = ImsakiyahCalculator.buildImsakiyah(
        calculator: calc,
        location: algiers,
        method: CalculationMethodId.algeria,
        madhab: MadhabPreference.shafi,
        offsets: PrayerManualOffsets.zero,
        hijriOffsetDays: 1,
        ramadanHijriYear: 1448,
      );

      expect(baseRows.length, anyOf(29, 30));
      expect(shiftedRows.length, anyOf(29, 30));
      expect(
        baseRows.first.imsak,
        baseRows.first.fajr.subtract(const Duration(minutes: 10)),
      );
      // Shifting sighting +1 moves 1 Ramadan Gregorian start date back 1 day.
      expect(
        shiftedRows.first.gregorianDate,
        baseRows.first.gregorianDate.subtract(const Duration(days: 1)),
      );
      expect(baseRows.last.isLastTenNights, isTrue);
      expect(baseRows.any((r) => r.hijriDay == 27 && r.isOddNight), isTrue);
    });

    test('exports valid PDF bytes starting with %PDF-', () async {
      final pdfBytes = await ImsakiyahPdfExporter.buildPdfFromImage(_kTinyPng);
      expect(pdfBytes.length, greaterThan(500));
      final header = String.fromCharCodes(pdfBytes.take(5));
      expect(header, '%PDF-');
    });

    test('countdown targets Imsak before Fajr and Iftar before Maghrib', () {
      const calc = PrayerCalculator();
      final sched = calc.calculateDay(
        date: DateTime(2027, 2, 10),
        location: algiers,
        method: CalculationMethodId.algeria,
        madhab: MadhabPreference.shafi,
      );
      final fajr = sched.timeOf(PrayerType.fajr);
      final beforeImsak = ImsakiyahCalculator.countdown(
        schedule: sched,
        now: fajr.subtract(const Duration(minutes: 30)),
      );
      expect(beforeImsak.isIftar, isFalse);

      final beforeIftar = ImsakiyahCalculator.countdown(
        schedule: sched,
        now: sched.timeOf(PrayerType.dhuhr),
      );
      expect(beforeIftar.isIftar, isTrue);
      expect(beforeIftar.targetTime, sched.timeOf(PrayerType.maghrib));
    });
  });

  group('Qada Tracker invariants', () {
    test('never allows negative prayer or fasting counts and logs history', () {
      var qada = const QadaState();
      qada = qada.adjustPrayer(MissedPrayerType.fajr, -5);
      expect(qada.countFor(MissedPrayerType.fajr), 0);

      qada = qada.adjustPrayer(MissedPrayerType.dhuhr, 3);
      expect(qada.countFor(MissedPrayerType.dhuhr), 3);
      qada = qada.adjustPrayer(
        MissedPrayerType.dhuhr,
        -1,
        recordCompletion: true,
        now: DateTime(2026, 12, 26, 12),
      );
      expect(qada.countFor(MissedPrayerType.dhuhr), 2);
      expect(qada.history.length, 1);

      final fast = QadaFastEntry(
        id: 'f1',
        totalDays: 5,
        completedDays: 0,
        reason: 'سفر',
        hijriYear: 1447,
        createdAt: DateTime(2026, 12, 26),
      );
      qada = qada.copyWith(fastEntries: [fast]);
      qada = qada.adjustFastCompleted('f1', -3);
      expect(qada.fastEntries.single.completedDays, 0);
      qada = qada.adjustFastCompleted('f1', 2);
      expect(qada.fastEntries.single.completedDays, 2);
      expect(qada.fastEntries.single.remainingDays, 3);
      qada = qada.adjustFastCompleted('f1', 10);
      expect(qada.fastEntries.single.completedDays, 5);
      expect(qada.fastEntries.single.remainingDays, 0);
    });
  });

  group('Traveler Mode rules', () {
    test('identifies only 4-rakah prayers as eligible for Qasr', () {
      expect(TravelerModeGuide.isShortenable(PrayerType.dhuhr), isTrue);
      expect(TravelerModeGuide.isShortenable(PrayerType.asr), isTrue);
      expect(TravelerModeGuide.isShortenable(PrayerType.isha), isTrue);
      expect(TravelerModeGuide.isShortenable(PrayerType.fajr), isFalse);
      expect(TravelerModeGuide.isShortenable(PrayerType.maghrib), isFalse);
      expect(TravelerModeGuide.isShortenable(PrayerType.sunrise), isFalse);
      expect(TravelerModeGuide.travelDuaAr, isNotEmpty);
      expect(TravelerModeGuide.fiqhSummary.length, 4);
    });
  });

  group('Privacy Lock crypto, auto-relock & Backup exclusion', () {
    test(
      'hashes PIN with unique salt SHA-256 and never stores plaintext',
      () async {
        SharedPreferences.setMockInitialValues(<String, Object>{});
        final prefs = await SharedPreferences.getInstance();
        final repo = PrivacyLockRepository(prefs);

        expect(PinCrypto.isValidPin('123'), isFalse);
        expect(PinCrypto.isValidPin('1234567'), isFalse);
        expect(PinCrypto.isValidPin('12ab'), isFalse);
        expect(PinCrypto.isValidPin('2468'), isTrue);

        final ok = await repo.setPin('2468');
        expect(ok, isTrue);
        expect(repo.hasPin(), isTrue);
        expect(repo.verifyPin('2468'), isTrue);
        expect(repo.verifyPin('0000'), isFalse);

        // Plaintext PIN must never be stored anywhere in SharedPreferences.
        for (final key in prefs.getKeys()) {
          expect('${prefs.get(key)}', isNot('2468'));
        }
        final salt1 = PinCrypto.generateSalt();
        final salt2 = PinCrypto.generateSalt();
        expect(salt1, isNot(salt2));
      },
    );

    test('computes auto-relock timeout correctly', () {
      final t0 = DateTime(2026, 12, 26, 10);
      expect(
        PinCrypto.shouldRelock(
          backgroundedAt: t0,
          resumedAt: t0.add(const Duration(seconds: 2)),
          timeout: PrivacyLockTimeout.immediate,
        ),
        isTrue,
      );
      expect(
        PinCrypto.shouldRelock(
          backgroundedAt: t0,
          resumedAt: t0.add(const Duration(seconds: 40)),
          timeout: PrivacyLockTimeout.oneMinute,
        ),
        isFalse,
      );
      expect(
        PinCrypto.shouldRelock(
          backgroundedAt: t0,
          resumedAt: t0.add(const Duration(seconds: 65)),
          timeout: PrivacyLockTimeout.oneMinute,
        ),
        isTrue,
      );
      expect(
        PinCrypto.shouldRelock(
          backgroundedAt: t0,
          resumedAt: t0.add(const Duration(minutes: 6)),
          timeout: PrivacyLockTimeout.fiveMinutes,
        ),
        isTrue,
      );
    });

    test(
      'BackupService includes Ramadan & Qada but EXCLUDES PIN hash/salt/config',
      () async {
        SharedPreferences.setMockInitialValues(<String, Object>{});
        final prefs = await SharedPreferences.getInstance();
        final db = AppDatabase(NativeDatabase.memory());
        addTearDown(db.close);

        await RamadanRepository(prefs).saveLogs(1448, {
          1: const RamadanDayLog(hijriDay: 1, tarawihDone: true),
        });
        await QadaRepository(prefs)
            .save(const QadaState(missedPrayers: {MissedPrayerType.asr: 4}));
        final lockRepo = PrivacyLockRepository(prefs);
        await lockRepo.setPin('1357');
        await lockRepo.saveConfig(const PrivacyLockConfig(enabled: true));

        final service = BackupService(db: db, prefs: prefs);
        final exportRes = await service.exportJson(
          exportedAt: DateTime(2026, 12, 26),
        );
        expect(exportRes.isSuccess, isTrue);
        final rawJson = exportRes.valueOrNull!;
        expect(rawJson, isNot(contains('privacy_lock_pin_hash_v1')));
        expect(rawJson, isNot(contains('privacy_lock_pin_salt_v1')));
        expect(rawJson, isNot(contains('privacy_lock_config_v1')));
        expect(rawJson, isNot(contains('1357')));

        final envelope = BackupCodec.decodeAndValidate(rawJson);
        expect(envelope.isSuccess, isTrue);
        await prefs.clear();
        final restoreRes = await service.restore(envelope.valueOrNull!);
        expect(restoreRes.isSuccess, isTrue);

        expect(RamadanRepository(prefs).loadLogs(1448)[1]?.tarawihDone, isTrue);
        expect(QadaRepository(prefs).load().countFor(MissedPrayerType.asr), 4);
        expect(PrivacyLockRepository(prefs).hasPin(), isFalse);
      },
    );
  });

  group('360x640 max font scale zero-overflow widget tests', () {
    Future<void> pumpCompact(
      WidgetTester tester,
      Widget child, {
      Map<String, Object> initialPrefs = const {},
      List<dynamic> overrides = const [],
    }) async {
      tester.view.physicalSize = const Size(360, 640);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      SharedPreferences.setMockInitialValues(initialPrefs);
      final prefs = await SharedPreferences.getInstance();
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            sharedPreferencesProvider.overrideWithValue(prefs),
            clockProvider.overrideWith(
              (_) => Stream<DateTime>.value(DateTime(2027, 2, 10, 12)),
            ),
            adhanNotificationServiceProvider.overrideWithValue(
              _NoopNotificationService(),
            ),
            biometricAuthServiceProvider.overrideWithValue(
              _FakeBiometricService(available: false),
            ),
            ...overrides.cast(),
          ],
          child: MaterialApp(
            theme: WirdTheme.light(),
            locale: const Locale('ar'),
            home: Directionality(
              textDirection: TextDirection.rtl,
              child: MediaQuery(
                data: const MediaQueryData(
                  size: Size(360, 640),
                  textScaler: TextScaler.linear(1.4),
                ),
                child: child,
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    testWidgets('RamadanScreen renders all tabs without overflow', (
      tester,
    ) async {
      await pumpCompact(tester, const RamadanScreen());
      await tester.scrollUntilVisible(
        find.text('خطط الختمة الرمضانية السريعة'),
        200,
        scrollable: find
            .byWidgetPredicate(
              (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
            )
            .first,
      );
      expect(find.text('خطط الختمة الرمضانية السريعة'), findsOneWidget);
      await tester.ensureVisible(find.text('إمساكية الشهر'));
      await tester.tap(find.text('إمساكية الشهر'));
      await tester.pumpAndSettle();
      expect(find.text('تصدير PDF للطباعة'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('QadaScreen renders all tabs without overflow', (tester) async {
      await pumpCompact(tester, const QadaScreen());
      expect(find.text('متتبع القضاء'), findsOneWidget);
      await tester.ensureVisible(find.text('الصلوات (0)'));
      await tester.tap(find.text('الصلوات (0)'));
      await tester.pumpAndSettle();
      expect(find.text('الفجر'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('TravelerModeCard expands without overflow', (tester) async {
      await pumpCompact(
        tester,
        Scaffold(
          body: SingleChildScrollView(
            child: TravelerModeCard(
              enabled: true,
              isLocating: false,
              onToggle: (_) {},
              onRefreshGpsAndQibla: () {},
              onOpenQibla: () {},
            ),
          ),
        ),
      );
      expect(find.text('تحديث GPS والمواقيت'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('PrivacyLockSettingsScreen renders without overflow', (
      tester,
    ) async {
      await pumpCompact(tester, const PrivacyLockSettingsScreen());
      expect(find.text('قفل الخصوصية للعبادات'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('PrivacyGate unlocks cleanly with salted SHA-256 PIN', (
      tester,
    ) async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final prefs = await SharedPreferences.getInstance();
      final repo = PrivacyLockRepository(prefs);
      await repo.setPin('4321');
      await repo.saveConfig(const PrivacyLockConfig(enabled: true));

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            sharedPreferencesProvider.overrideWithValue(prefs),
            biometricAuthServiceProvider.overrideWithValue(
              _FakeBiometricService(available: false),
            ),
          ],
          child: MaterialApp(
            theme: WirdTheme.light(),
            home: const Directionality(
              textDirection: TextDirection.rtl,
              child: PrivacyGate(
                section: PrivacySection.qadaTracker,
                child: Scaffold(body: Text('unlocked-content')),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('unlocked-content'), findsNothing);
      await tester.enterText(find.byType(TextField), '4321');
      await tester.tap(find.text('فتح بالرمز'));
      await tester.pumpAndSettle();
      expect(find.text('unlocked-content'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });
}
