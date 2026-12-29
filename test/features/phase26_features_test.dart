import 'dart:convert';
import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/data/latest.dart' as tz_data;
import 'package:wird/app/theme/wird_theme.dart';
import 'package:wird/core/constants/app_constants.dart';
import 'package:wird/core/database/app_database.dart';
import 'package:wird/core/platform/wird_platform_bridge.dart';
import 'package:wird/core/providers/core_providers.dart';
import 'package:wird/core/storage/user_preferences.dart';
import 'package:wird/features/backup/data/backup_service.dart';
import 'package:wird/features/backup/domain/backup_entities.dart';
import 'package:wird/features/prayer_times/domain/prayer_calculator.dart';
import 'package:wird/features/prayer_times/domain/prayer_entities.dart';
import 'package:wird/features/prayer_times/presentation/prayer_providers.dart';
import 'package:wird/features/widgets_studio/data/calligraphic_widget_repository.dart';
import 'package:wird/features/widgets_studio/domain/calligraphic_widget_entities.dart';
import 'package:wird/features/widgets_studio/presentation/widget_studio_screen.dart';

final _easternDigitsRegex = RegExp(r'[٠-٩۰-۹]');

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    tz_data.initializeTimeZones();
    await initializeDateFormatting('ar_DZ');
    await initializeDateFormatting('ar');
  });

  group('Phase 26 — Version & Bundled Fonts / XML Resources', () {
    test('version is 4.0.0+400 and both calligraphic fonts exist', () {
      expect(AppConstants.appVersion, '4.0.0');
      final pubspec = File('pubspec.yaml').readAsStringSync();
      expect(pubspec, contains('version: 4.0.0+400'));
      expect(pubspec, contains('family: BebasNeue'));
      expect(pubspec, contains('family: ArefRuqaa'));
      expect(
        File('android/app/src/main/res/font/bebas_neue.ttf').existsSync(),
        isTrue,
      );
      expect(
        File('android/app/src/main/res/font/aref_ruqaa.ttf').existsSync(),
        isTrue,
      );
      expect(
        File('android/app/src/main/res/font/amiri_quran.ttf').existsSync(),
        isTrue,
      );
      expect(
        File(
          'android/app/src/main/res/xml/wird_widget_calligraphic_prayer_info.xml',
        ).existsSync(),
        isTrue,
      );
      expect(
        File(
          'android/app/src/main/res/xml/wird_widget_calligraphic_ayah_info.xml',
        ).existsSync(),
        isTrue,
      );
    });

    test('AndroidManifest registers 8 appwidget providers', () {
      final manifest = File('android/app/src/main/AndroidManifest.xml')
          .readAsStringSync();
      final count = RegExp('android\\.appwidget\\.provider')
          .allMatches(manifest)
          .length;
      expect(count, 8);
      expect(manifest, contains('WirdCalligraphicPrayerWidgetProvider'));
      expect(manifest, contains('WirdCalligraphicAyahWidgetProvider'));
      expect(manifest, contains('com.wird.wird.ACTION_NEXT_AYAH'));
      expect(manifest, contains('com.wird.wird.ACTION_AUTO_NEXT_AYAH'));
    });

    test('offline calligraphic_ayahs.json matches Tanzil seed verbatim (150+ verses)', () {
      final rawAsset = File('assets/data/calligraphic_ayahs.json')
          .readAsStringSync();
      final rawAndroid = File(
        'android/app/src/main/res/raw/calligraphic_ayahs.json',
      ).readAsStringSync();
      expect(rawAsset, rawAndroid);

      final parsed = CalligraphicAyahPool.parseJson(rawAsset);
      expect(parsed.length, greaterThanOrEqualTo(150));
      final duas = CalligraphicAyahPool.filterBySource(
        parsed,
        CalligraphicAyahSource.duas,
      );
      expect(duas.length, greaterThanOrEqualTo(60));
      expect(duas.every((e) => e.isDua), isTrue);

      final seed = jsonDecode(
        File('assets/data/quran_seed.json').readAsStringSync(),
      ) as Map<String, dynamic>;
      final lookup = <(int, int), String>{};
      for (final row
          in (seed['ayahs'] as List<dynamic>).cast<Map<String, dynamic>>()) {
        lookup[(row['s'] as int, row['a'] as int)] = (row['u'] as String)
            .trim();
      }
      for (final entry in parsed) {
        expect(
          lookup[(entry.surahId, entry.ayahNumber)],
          entry.textUthmani,
          reason: 'Mismatch for ${entry.surahId}:${entry.ayahNumber}',
        );
      }
    });
  });

  group('Phase 26 — Calligraphic Config, Clamping & Backup/Restore', () {
    test(
      'defaults to 0% transparent dark ink and clamps all ranges cleanly',
      () {
        const def = CalligraphicWidgetConfig();
        expect(def.opacity, 0.0);
        expect(def.opacityPercent, 0);
        expect(def.scale, 1.0);
        expect(def.paddingDp, 8);
        expect(def.ayahTapAction, CalligraphicAyahTapAction.nextAyah);
        expect(CalligraphicWidgetConfig.presets.length, 6);
        expect(CalligraphicAyahInterval.values.length, 8);
        expect(CalligraphicAyahSource.values.length, 3);

        final clamped = def.copyWith(
          opacity: 5.0,
          scale: 9.0,
          paddingDp: 99,
          cornerRadiusDp: 1,
        );
        expect(clamped.opacity, 1.0);
        expect(clamped.scale, 1.40);
        expect(clamped.paddingDp, 32);
        expect(clamped.cornerRadiusDp, 8);

        final recovered = CalligraphicWidgetConfig.fromEncodedJson('{bad');
        expect(recovered, def);
      },
    );

    test('Backup/Restore preserves calligraphic widget settings', () async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final srcPrefs = await SharedPreferences.getInstance();
      final srcDb = AppDatabase(NativeDatabase.memory());
      addTearDown(srcDb.close);

      const custom = CalligraphicWidgetConfig(
        presetId: 'frosted_glass',
        bgColorArgb: 0xFF0F2622,
        opacity: 0.34,
        textColorArgb: 0xFFFFFFFF,
        accentColorArgb: 0xFFE8CC8E,
        scale: 1.25,
        paddingDp: 16,
        textShadowEnabled: true,
        ayahInterval: CalligraphicAyahInterval.min30,
        ayahSource: CalligraphicAyahSource.duas,
        ayahTapAction: CalligraphicAyahTapAction.openMushaf,
      );
      await CalligraphicWidgetRepository(srcPrefs).save(custom);

      final exported = await BackupService(
        db: srcDb,
        prefs: srcPrefs,
      ).exportJson();
      expect(exported.isSuccess, isTrue);

      SharedPreferences.setMockInitialValues(<String, Object>{});
      final dstPrefs = await SharedPreferences.getInstance();
      final dstDb = AppDatabase(NativeDatabase.memory());
      addTearDown(dstDb.close);

      final parsed = BackupCodec.decodeAndValidate(exported.valueOrNull!);
      expect(parsed.isSuccess, isTrue);
      final restored = await BackupService(
        db: dstDb,
        prefs: dstPrefs,
      ).restore(parsed.valueOrNull!);
      expect(restored.isSuccess, isTrue);

      expect(CalligraphicWidgetRepository(dstPrefs).load(), custom);
    });
  });

  group('Phase 26 — Digit Strictness & 6-Prayer Snapshot Payload', () {
    test('buildWidgetSnapshot emits 6 prayers + compact dates with zero Eastern digits', () {
      const calc = PrayerCalculator();
      final schedules = calc.calculateRollingDays(
        startDate: DateTime(2026, 12, 29),
        days: 2,
        location: PrayerLocation.defaultAlgiers,
        method: CalculationMethodId.algeria,
        madhab: MadhabPreference.shafi,
      );

      final western = WirdPlatformBridge.buildWidgetSnapshot(
        schedules: schedules,
        hijriOffsetDays: 0,
        useArabicDigits: false,
        iqamahEnabled: true,
        iqamahDelayMinutes: 15,
      );
      expect(western['iqamahEnabled'], isTrue);
      expect(western['iqamahDelayMinutes'], 15);
      final days = western['days']! as List<Map<String, Object>>;
      final allPrayers = days.first['allPrayers']! as List<Map<String, Object>>;
      expect(allPrayers.length, 6);
      expect(allPrayers[1]['key'], 'sunrise');

      final serializedWestern = jsonEncode(western);
      expect(_easternDigitsRegex.hasMatch(serializedWestern), isFalse);

      final eastern = WirdPlatformBridge.buildWidgetSnapshot(
        schedules: schedules,
        hijriOffsetDays: 0,
        useArabicDigits: true,
      );
      final eDays = eastern['days']! as List<Map<String, Object>>;
      expect(
        _easternDigitsRegex.hasMatch(eDays.first['hijriCompact']! as String),
        isTrue,
      );
      expect(
        _easternDigitsRegex.hasMatch(eDays.first['gregCompact']! as String),
        isTrue,
      );
    });
  });

  group('Phase 26 — WidgetStudioScreen UI at 360x640 Max Font Scale', () {
    testWidgets(
      'renders calligraphic transparent previews and controls cleanly without overflow or Eastern digits',
      (tester) async {
        SharedPreferences.setMockInitialValues(<String, Object>{
          'use_arabic_digits': false,
        });
        final prefs = await SharedPreferences.getInstance();
        final errors = <FlutterErrorDetails>[];
        final prev = FlutterError.onError;
        FlutterError.onError = errors.add;
        addTearDown(() => FlutterError.onError = prev);

        tester.view.physicalSize = const Size(360, 640);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              sharedPreferencesProvider.overrideWithValue(prefs),
              clockProvider.overrideWith(
                (ref) => Stream<DateTime>.value(DateTime(2026, 12, 29, 13, 7)),
              ),
            ],
            child: MaterialApp(
              locale: const Locale('ar'),
              supportedLocales: const <Locale>[Locale('ar')],
              localizationsDelegates: GlobalMaterialLocalizations.delegates,
              theme: WirdTheme.light(),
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
              home: const WidgetStudioScreen(),
            ),
          ),
        );
        await tester.pumpAndSettle();

        final headerFinder = find.text(
          'الويدجت الخطّية الشفافة (الصلاة والآية)',
        );
        await tester.scrollUntilVisible(headerFinder, 300);
        expect(headerFinder, findsOneWidget);

        final nextAyahBtn = find.text('تغيير الآية الآن (معاينة)');
        await tester.scrollUntilVisible(nextAyahBtn, 300);
        expect(nextAyahBtn, findsOneWidget);
        await tester.tap(nextAyahBtn);
        await tester.pumpAndSettle();

        final applyBtn = find.text('تطبيق على الويدجت الخطّية');
        await tester.scrollUntilVisible(applyBtn, 250);
        expect(applyBtn, findsOneWidget);

        expect(
          errors,
          isEmpty,
          reason: errors.map((e) => e.toString()).join('\n'),
        );

        final texts = tester
            .widgetList<Text>(find.byType(Text))
            .map((t) => t.data ?? t.textSpan?.toPlainText() ?? '');
        for (final text in texts) {
          if (text.contains('تُطبّق')) continue;
          expect(
            _easternDigitsRegex.hasMatch(text),
            isFalse,
            reason: 'Found leaked Eastern digit in WidgetStudioScreen: "$text"',
          );
        }
      },
    );
  });
}
