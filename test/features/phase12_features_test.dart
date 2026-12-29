import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:wird/app/theme/wird_theme.dart';
import 'package:wird/core/constants/app_constants.dart';
import 'package:wird/core/database/app_database.dart';
import 'package:wird/core/providers/core_providers.dart';
import 'package:wird/core/storage/preferences_repository.dart';
import 'package:wird/core/storage/user_preferences.dart';
import 'package:wird/features/backup/data/backup_service.dart';
import 'package:wird/features/backup/domain/backup_entities.dart';
import 'package:wird/features/floating_adhkar/data/floating_adhkar_repository.dart';
import 'package:wird/features/floating_adhkar/domain/floating_adhkar_entities.dart';
import 'package:wird/features/floating_adhkar/presentation/floating_adhkar_screen.dart';
import 'package:wird/features/prayer_times/presentation/prayer_providers.dart';
import 'package:wird/features/settings/presentation/settings_screen.dart';
import 'package:wird/features/widgets_studio/data/widget_studio_repository.dart';
import 'package:wird/features/widgets_studio/domain/widget_style_entities.dart';
import 'package:wird/features/widgets_studio/presentation/widget_studio_screen.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Floating Adhkar Overlay domain & quiet hours', () {
    test('handles midnight-crossing quiet hours (23:00..06:00)', () {
      const cfg = FloatingAdhkarConfig();
      expect(cfg.isWithinQuietHours(23 * 60), isTrue);
      expect(cfg.isWithinQuietHours(23 * 60 + 45), isTrue);
      expect(cfg.isWithinQuietHours(0), isTrue);
      expect(cfg.isWithinQuietHours(5 * 60 + 59), isTrue);
      expect(cfg.isWithinQuietHours(6 * 60), isFalse);
      expect(cfg.isWithinQuietHours(12 * 60), isFalse);
      expect(cfg.isWithinQuietHours(22 * 60 + 59), isFalse);
    });

    test('handles same-day quiet hours and disabled state', () {
      const sameDay = FloatingAdhkarConfig(
        quietStartMinutes: 9 * 60,
        quietEndMinutes: 12 * 60,
      );
      expect(sameDay.isWithinQuietHours(8 * 60 + 59), isFalse);
      expect(sameDay.isWithinQuietHours(9 * 60), isTrue);
      expect(sameDay.isWithinQuietHours(11 * 60 + 30), isTrue);
      expect(sameDay.isWithinQuietHours(12 * 60), isFalse);

      final disabled = sameDay.copyWith(quietHoursEnabled: false);
      expect(disabled.isWithinQuietHours(10 * 60), isFalse);

      final equal = sameDay.copyWith(
        quietStartMinutes: 10 * 60,
        quietEndMinutes: 10 * 60,
      );
      expect(equal.isWithinQuietHours(10 * 60), isFalse);
    });

    test('delays next overlay until end of quiet hours when crossing in', () {
      const cfg = FloatingAdhkarConfig(intervalMinutes: 30);
      final lateNight = DateTime(2026, 12, 23, 22, 45);
      // 22:45 + 30m = 23:15 (inside 23:00..06:00), wait +405m until 06:00.
      expect(cfg.nextDelayMinutes(lateNight), 30 + 405);

      final morning = DateTime(2026, 12, 23, 10);
      expect(cfg.nextDelayMinutes(morning), 30);
    });

    test(
      'normalizes intervals, clamps sliders, and guards empty categories',
      () {
        final cfg = const FloatingAdhkarConfig().copyWith(
          intervalMinutes: 22,
          durationSeconds: 99,
          fontScale: 3.0,
          opacity: 0.1,
          categories: <FloatingDhikrCategory>{},
        );
        expect(kFloatingDhikrIntervals, contains(cfg.intervalMinutes));
        expect(cfg.intervalMinutes, 15);
        expect(cfg.durationSeconds, 20);
        expect(cfg.fontScale, 1.4);
        expect(cfg.opacity, 0.4);
        expect(cfg.categories, isNotEmpty);
        expect(cfg.activeEntries(), isNotEmpty);
      },
    );

    test('covers all 4 categories and round-trips JSON safely', () async {
      for (final cat in FloatingDhikrCategory.values) {
        expect(
          kDefaultFloatingDhikrPool.any((entry) => entry.category == cat),
          isTrue,
        );
      }

      SharedPreferences.setMockInitialValues(<String, Object>{});
      final prefs = await SharedPreferences.getInstance();
      final repo = FloatingAdhkarRepository(prefs);
      const custom = FloatingAdhkarConfig(
        enabled: true,
        intervalMinutes: 60,
        durationSeconds: 14,
        position: FloatingDhikrPosition.bottom,
        fontScale: 1.2,
        opacity: 0.8,
        categories: <FloatingDhikrCategory>{
          FloatingDhikrCategory.istighfar,
          FloatingDhikrCategory.salawat,
        },
        quietStartMinutes: 22 * 60,
        quietEndMinutes: 5 * 60 + 30,
      );
      await repo.save(custom);
      final loaded = repo.load();
      expect(loaded.enabled, isTrue);
      expect(loaded.intervalMinutes, 60);
      expect(loaded.durationSeconds, 14);
      expect(loaded.position, FloatingDhikrPosition.bottom);
      expect(loaded.fontScale, 1.2);
      expect(loaded.opacity, 0.8);
      expect(loaded.categories, custom.categories);
      expect(loaded.quietStartMinutes, 22 * 60);
      expect(loaded.quietEndMinutes, 5 * 60 + 30);

      final recovered = FloatingAdhkarConfig.fromEncodedJson('{corrupt json');
      expect(recovered.intervalMinutes, 15);
      expect(recovered.enabled, isFalse);
    });
  });

  group('Multi-Theme System (8 palettes, WCAG AA, AMOLED)', () {
    test(
      'provides 8 unique themes with valid Light and Dark WCAG AA contrast',
      () {
        expect(WirdThemePalette.values.length, 8);
        final labels = WirdThemePalette.values.map((p) => p.labelAr).toSet();
        expect(labels.length, 8);

        for (final palette in WirdThemePalette.values) {
          for (final brightness in Brightness.values) {
            final theme = brightness == Brightness.light
                ? WirdTheme.light(palette)
                : WirdTheme.dark(palette);
            final scheme = theme.colorScheme;
            final ext = theme.extension<WirdThemeColors>()!;

            expect(
              WirdTheme.contrastRatio(scheme.onSurface, scheme.surface),
              greaterThanOrEqualTo(4.5),
              reason: '$palette ($brightness) onSurface/surface contrast',
            );
            expect(
              WirdTheme.contrastRatio(scheme.onPrimary, scheme.primary),
              greaterThanOrEqualTo(4.5),
              reason: '$palette ($brightness) onPrimary/primary contrast',
            );
            expect(
              WirdTheme.contrastRatio(ext.mushafText, ext.mushafSurface),
              greaterThanOrEqualTo(4.5),
              reason:
                  '$palette ($brightness) mushafText/mushafSurface contrast',
            );
          }
        }
      },
    );

    test('Kaaba Gold AMOLED uses pure #000000 dark surface', () {
      final amoled = WirdTheme.dark(WirdThemePalette.kaabaGoldAmoled);
      expect(amoled.colorScheme.surface, const Color(0xFF000000));
      expect(
        amoled.colorScheme.surfaceContainerLowest,
        const Color(0xFF000000),
      );
      expect(
        amoled.extension<WirdThemeColors>()!.mushafSurface,
        const Color(0xFF000000),
      );
    });

    test('persists selected palette in SharedPreferences', () async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final prefs = await SharedPreferences.getInstance();
      final repo = SharedPreferencesRepository(prefs);

      const saved = UserPreferences(
        themeMode: ThemeModePreference.dark,
        themePalette: WirdThemePalette.andalusianBlue,
      );
      await repo.save(saved);
      final loaded = repo.load();
      expect(loaded.themePalette, WirdThemePalette.andalusianBlue);
      expect(prefs.getString('pref_theme_palette'), 'andalusianBlue');
    });
  });

  group('Widget Customization Studio domain', () {
    test('computes ARGB opacity correctly across 0%..100% range', () {
      const transparent = WidgetStyleConfig(
        bgColorArgb: 0xFF0E2B24,
        opacity: 0.0,
      );
      expect((transparent.effectiveBgColorArgb() >> 24) & 0xFF, 0);
      expect(transparent.effectiveBgColorArgb() & 0x00FFFFFF, 0x0E2B24);

      const half = WidgetStyleConfig(bgColorArgb: 0xFF102030, opacity: 0.5);
      expect((half.effectiveBgColorArgb() >> 24) & 0xFF, 128);

      const opaque = WidgetStyleConfig(opacity: 1.0);
      expect((opaque.effectiveBgColorArgb() >> 24) & 0xFF, 255);
    });

    test(
      'BackupService preserves Phase 12 theme, overlay, and widget settings',
      () async {
        SharedPreferences.setMockInitialValues(<String, Object>{});
        final sourcePrefs = await SharedPreferences.getInstance();
        final sourceDb = AppDatabase(NativeDatabase.memory());
        addTearDown(sourceDb.close);

        await SharedPreferencesRepository(
          sourcePrefs,
        ).save(const UserPreferences(themePalette: WirdThemePalette.burgundy));
        await FloatingAdhkarRepository(sourcePrefs).save(
          const FloatingAdhkarConfig(
            enabled: true,
            intervalMinutes: 30,
            position: FloatingDhikrPosition.center,
          ),
        );
        await WidgetStudioRepository(sourcePrefs).save(
          const WidgetStyleConfig(
            presetId: 'amoled_gold',
            useSystemDefault: false,
            bgColorArgb: 0xFF000000,
            opacity: 0.75,
            textColorArgb: 0xFFF5EEDB,
            accentColorArgb: 0xFFE3BE62,
          ),
        );

        final exported = await BackupService(
          db: sourceDb,
          prefs: sourcePrefs,
        ).exportJson(exportedAt: DateTime.utc(2026, 12, 23, 12));
        expect(exported.isSuccess, isTrue);

        SharedPreferences.setMockInitialValues(<String, Object>{});
        final targetPrefs = await SharedPreferences.getInstance();
        final targetDb = AppDatabase(NativeDatabase.memory());
        addTearDown(targetDb.close);

        final targetService = BackupService(db: targetDb, prefs: targetPrefs);
        final parsed = BackupCodec.decodeAndValidate(exported.valueOrNull!);
        expect(parsed.isSuccess, isTrue);
        final restored = await targetService.restore(parsed.valueOrNull!);
        expect(restored.isSuccess, isTrue);

        expect(
          SharedPreferencesRepository(targetPrefs).load().themePalette,
          WirdThemePalette.burgundy,
        );
        final restoredOverlay = FloatingAdhkarRepository(targetPrefs).load();
        expect(restoredOverlay.enabled, isTrue);
        expect(restoredOverlay.intervalMinutes, 30);
        expect(restoredOverlay.position, FloatingDhikrPosition.center);

        final restoredStyle = WidgetStudioRepository(targetPrefs).load();
        expect(restoredStyle.presetId, 'amoled_gold');
        expect(restoredStyle.opacity, 0.75);
        expect(restoredStyle.accentColorArgb, 0xFFE3BE62);
      },
    );

    test(
      'clamps bounds, round-trips persistence, and recovers corrupt JSON',
      () async {
        final clamped = const WidgetStyleConfig().copyWith(
          opacity: 4.0,
          cornerRadiusDp: 100,
        );
        expect(clamped.opacity, 1.0);
        expect(clamped.cornerRadiusDp, 28);

        SharedPreferences.setMockInitialValues(<String, Object>{});
        final prefs = await SharedPreferences.getInstance();
        final repo = WidgetStudioRepository(prefs);

        const custom = WidgetStyleConfig(
          presetId: 'custom',
          useSystemDefault: false,
          bgColorArgb: 0xFF123456,
          opacity: 0.65,
          textColorArgb: 0xFFF5F5F5,
          accentColorArgb: 0xFFE3BE62,
          cornerRadiusDp: 24,
        );
        await repo.save(custom);
        final loaded = repo.load();
        expect(loaded, custom);

        final recovered = WidgetStyleConfig.fromEncodedJson('invalid');
        expect(recovered.useSystemDefault, isTrue);
        expect(recovered.cornerRadiusDp, 20);
        expect(WidgetStyleConfig.presets.length, 7);
      },
    );
  });

  group('Phase 12 UI overflow checks (360×640 max UI font scale)', () {
    Future<void> pumpNarrowScreen(
      WidgetTester tester,
      Widget child, {
      WirdThemePalette palette = WirdThemePalette.emerald,
      Brightness brightness = Brightness.light,
    }) async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final prefs = await SharedPreferences.getInstance();
      final errors = <FlutterErrorDetails>[];
      final previousOnError = FlutterError.onError;
      FlutterError.onError = errors.add;
      addTearDown(() => FlutterError.onError = previousOnError);

      tester.view.physicalSize = const Size(360, 640);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            sharedPreferencesProvider.overrideWithValue(prefs),
            clockProvider.overrideWith(
              (ref) => Stream<DateTime>.value(DateTime(2026, 12, 23, 12)),
            ),
          ],
          child: MaterialApp(
            locale: const Locale('ar'),
            supportedLocales: const <Locale>[Locale('ar')],
            localizationsDelegates: GlobalMaterialLocalizations.delegates,
            theme: brightness == Brightness.light
                ? WirdTheme.light(palette)
                : WirdTheme.dark(palette),
            builder: (context, inner) => Directionality(
              textDirection: TextDirection.rtl,
              child: MediaQuery(
                data: MediaQuery.of(context).copyWith(
                  textScaler: const TextScaler.linear(
                    AppConstants.maxUiFontScale,
                  ),
                ),
                child: inner ?? const SizedBox.shrink(),
              ),
            ),
            home: child,
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(
        errors,
        isEmpty,
        reason: errors.map((e) => e.toString()).join('\n'),
      );
    }

    testWidgets('FloatingAdhkarScreen renders cleanly at 360x640 max scale', (
      tester,
    ) async {
      await pumpNarrowScreen(tester, const FloatingAdhkarScreen());
      expect(find.text('الأذكار العائمة'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.text('ساعات الهدوء (إيقاف أثناء النوم)'),
        250,
      );
      expect(find.text('ساعات الهدوء (إيقاف أثناء النوم)'), findsOneWidget);
    });

    testWidgets('WidgetStudioScreen renders cleanly at 360x640 max scale', (
      tester,
    ) async {
      await pumpNarrowScreen(
        tester,
        const WidgetStudioScreen(),
        palette: WirdThemePalette.kaabaGoldAmoled,
        brightness: Brightness.dark,
      );
      expect(find.text('استوديو تخصيص الويدجت'), findsOneWidget);
      await tester.scrollUntilVisible(find.text('تطبيق على الويدجت'), 250);
      expect(find.text('تطبيق على الويدجت'), findsOneWidget);
    });

    testWidgets(
      'SettingsScreen theme gallery & Phase 12 tiles render cleanly',
      (tester) async {
        await pumpNarrowScreen(tester, const SettingsScreen());
        expect(find.text('لوحة الألوان والثيمات (8 ثيمات)'), findsOneWidget);
        expect(find.text('الزمردي الكلاسيكي'), findsOneWidget);
        expect(find.text('الأسود الذهبي'), findsOneWidget);
        await tester.scrollUntilVisible(
          find.text('استوديو تخصيص الويدجت'),
          250,
        );
        expect(find.text('الأذكار العائمة فوق التطبيقات'), findsOneWidget);
        expect(find.text('استوديو تخصيص الويدجت'), findsOneWidget);
      },
    );
  });
}
