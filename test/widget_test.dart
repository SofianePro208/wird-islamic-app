import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/data/latest_all.dart' as tz_data;
import 'package:wird/app/app.dart';
import 'package:wird/core/constants/app_constants.dart';
import 'package:wird/core/errors/failures.dart';
import 'package:wird/core/errors/result.dart';
import 'package:wird/core/providers/core_providers.dart';
import 'package:wird/features/prayer_times/domain/prayer_entities.dart';
import 'package:wird/features/prayer_times/domain/prayer_repositories.dart';
import 'package:wird/features/prayer_times/presentation/prayer_providers.dart';

class _FakeNotificationService implements AdhanNotificationService {
  @override
  Future<void> cancelAll() async {}

  @override
  Future<NotificationPermissionStatus> getPermissionStatus() async {
    return const NotificationPermissionStatus(
      notificationsGranted: true,
      exactAlarmsGranted: true,
    );
  }

  @override
  Future<void> initialize() async {}

  @override
  Future<Result<NotificationPermissionStatus>> requestPermissions() async {
    return const Success<NotificationPermissionStatus>(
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
  }) async {
    return const Success<int>(35);
  }

  @override
  Future<Result<void>> sendTestNotification() async =>
      const Success<void>(null);
}

class _DeniedLocationRepository implements LocationRepository {
  @override
  Future<Result<PrayerLocation>> getCurrentLocation() async {
    return const Err<PrayerLocation>(LocationFailure.permissionDenied());
  }

  @override
  Future<bool> openAppSettings() async => true;

  @override
  Future<bool> openLocationSettings() async => true;
}

Future<void> _pumpWirdApp(
  WidgetTester tester, {
  Map<String, Object> initialPrefs = const <String, Object>{},
  Size surfaceSize = const Size(412, 915),
  LocationRepository? locationRepo,
}) async {
  SharedPreferences.setMockInitialValues(initialPrefs);
  final prefs = await SharedPreferences.getInstance();

  tester.view.physicalSize = surfaceSize;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(() {
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
  });

  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        isOnlineProvider.overrideWith((ref) => Stream<bool>.value(false)),
        clockProvider.overrideWith(
          (ref) => Stream<DateTime>.value(DateTime.utc(2026, 12, 23, 10)),
        ),
        adhanNotificationServiceProvider.overrideWithValue(
          _FakeNotificationService(),
        ),
        if (locationRepo != null)
          locationRepositoryProvider.overrideWithValue(locationRepo),
      ],
      child: const WirdApp(),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(tz_data.initializeTimeZones);

  testWidgets('renders Arabic RTL shell with Algerian Ministry default', (
    tester,
  ) async {
    await _pumpWirdApp(tester);

    expect(find.text(AppConstants.appName), findsOneWidget);
    expect(
      find.text('وزارة الشؤون الدينية والأوقاف الجزائرية'),
      findsOneWidget,
    );
    expect(find.text('حفص عن عاصم'), findsOneWidget);

    final homeText = tester.widget<Text>(find.text(AppConstants.appName));
    final context = tester.element(find.byWidget(homeText));
    expect(Directionality.of(context), TextDirection.rtl);
  });

  testWidgets(
    'Prayer tab handles GPS denial gracefully and allows manual city',
    (tester) async {
      await _pumpWirdApp(tester, locationRepo: _DeniedLocationRepository());

      await tester.tap(find.text('الصلاة'));
      await tester.pumpAndSettle();

      expect(find.text('الفجر'), findsOneWidget);
      expect(find.text('العشاء'), findsOneWidget);

      await tester.tap(find.text('GPS تلقائي'));
      await tester.pumpAndSettle();

      expect(
        find.text(
          'تم رفض صلاحية الموقع. يمكنك منح الصلاحية أو اختيار مدينتك يدوياً.',
        ),
        findsOneWidget,
      );

      await tester.tap(find.text('اختر مدينتك يدوياً'));
      await tester.pumpAndSettle();

      await tester.enterText(find.byType(TextField), 'وهران');
      await tester.pumpAndSettle();
      await tester.tap(find.text('وهران').last);
      await tester.pumpAndSettle();

      expect(find.textContaining('وهران، الجزائر'), findsOneWidget);
    },
  );

  testWidgets('navigates across all tabs, toggles dark mode, and opens About', (
    tester,
  ) async {
    await _pumpWirdApp(tester);

    await tester.tap(find.text('القرآن'));
    await tester.pumpAndSettle();
    expect(find.text('حجم الخط القرآني'), findsOneWidget);

    await tester.tap(find.text('الصلاة'));
    await tester.pumpAndSettle();
    expect(find.text('جدول اليوم'), findsOneWidget);

    await tester.tap(find.text('الأذكار'));
    await tester.pumpAndSettle();
    expect(find.text('تعديل رؤية الهلال اليدوي'), findsOneWidget);

    await tester.tap(find.text('الإعدادات'));
    await tester.pumpAndSettle();
    expect(find.text('سمة التطبيق'), findsOneWidget);

    await tester.tap(find.text('ليلي'));
    await tester.pumpAndSettle();

    final materialApp = tester.widget<MaterialApp>(find.byType(MaterialApp));
    expect(materialApp.themeMode, ThemeMode.dark);

    final aboutFinder = find.text('المصادر والتراخيص وحول وِرد');
    await tester.scrollUntilVisible(aboutFinder, 250);
    await tester.drag(find.byType(ListView).last, const Offset(0, -220));
    await tester.pumpAndSettle();
    await tester.tap(aboutFinder);
    await tester.pumpAndSettle();
    expect(find.text('حول وِرد والمصادر'), findsOneWidget);
    expect(
      find.text('مشروع Tanzil — النص القرآني العثماني (v1.1)'),
      findsOneWidget,
    );
  });

  testWidgets('changes calculation method in Settings and updates Home', (
    tester,
  ) async {
    await _pumpWirdApp(tester);

    await tester.tap(find.text('الإعدادات'));
    await tester.pumpAndSettle();

    final methodTile = find.text('هيئة حساب مواقيت الصلاة');
    await tester.scrollUntilVisible(methodTile, 250);
    await tester.tap(methodTile);
    await tester.pumpAndSettle();

    await tester.tap(find.text('جامعة أم القرى (مكة المكرمة)'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('الرئيسية'));
    await tester.pumpAndSettle();
    expect(find.text('جامعة أم القرى (مكة المكرمة)'), findsOneWidget);
  });

  testWidgets(
    'no overflow at narrow 360x640 viewport with maximum UI font scale',
    (tester) async {
      await _pumpWirdApp(
        tester,
        initialPrefs: const <String, Object>{
          'pref_ui_font_scale': AppConstants.maxUiFontScale,
          'pref_quran_font_scale': AppConstants.maxQuranFontScale,
        },
        surfaceSize: const Size(360, 640),
      );

      expect(tester.takeException(), isNull);

      for (final tab in const ['القرآن', 'الصلاة', 'الأذكار', 'الإعدادات']) {
        await tester.tap(find.text(tab));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      }
    },
  );
}
