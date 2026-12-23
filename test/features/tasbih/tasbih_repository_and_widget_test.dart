import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:wird/app/theme/wird_theme.dart';
import 'package:wird/core/database/app_database.dart';
import 'package:wird/core/providers/core_providers.dart';
import 'package:wird/core/storage/preferences_repository.dart';
import 'package:wird/features/prayer_times/presentation/prayer_providers.dart';
import 'package:wird/features/tasbih/data/drift_tasbih_repository.dart';
import 'package:wird/features/tasbih/presentation/tasbih_view.dart';

void main() {
  late AppDatabase db;
  late DriftTasbihRepository repo;

  setUp(() async {
    db = AppDatabase(NativeDatabase.memory());
    repo = DriftTasbihRepository(db);
  });

  tearDown(() => db.close());

  group('DriftTasbihRepository', () {
    test('persists every tap immediately, rolls over todayCount, and wraps target laps', () async {
      await repo.ensurePresets();
      final list = await repo.watchAll('2026-12-23').first;
      expect(list.length, greaterThanOrEqualTo(6));

      final first = list.first;
      expect(first.target, 33);

      for (var i = 0; i < 32; i++) {
        final tap = await repo.increment(first.id, '2026-12-23');
        expect(tap.valueOrNull!.reachedTarget, isFalse);
      }

      // 33rd tap completes lap 1 and resets currentCount to 0.
      final finalTap = await repo.increment(first.id, '2026-12-23');
      expect(finalTap.valueOrNull!.reachedTarget, isTrue);

      // Re-open fresh repository wrapper over the same DB to verify persistence.
      final reloadedRepo = DriftTasbihRepository(db);
      final sameDay = (await reloadedRepo.watchAll('2026-12-23').first)
          .firstWhere((e) => e.id == first.id);
      expect(sameDay.currentCount, 0);
      expect(sameDay.laps, 1);
      expect(sameDay.todayCount, 33);
      expect(sameDay.totalCount, 33);

      // Tap once more then advance date: todayCount rolls over, totalCount stays.
      await reloadedRepo.increment(first.id, '2026-12-23');
      final nextDay = (await reloadedRepo.watchAll('2026-12-24').first)
          .firstWhere((e) => e.id == first.id);
      expect(nextDay.currentCount, 1);
      expect(nextDay.todayCount, 0);
      expect(nextDay.totalCount, 34);

      // resetCurrent preserves lifetime totalCount.
      await reloadedRepo.resetCurrent(first.id, '2026-12-24');
      final afterResetCurrent =
          (await reloadedRepo.watchAll('2026-12-24').first).firstWhere(
            (e) => e.id == first.id,
          );
      expect(afterResetCurrent.currentCount, 0);
      expect(afterResetCurrent.totalCount, 34);

      // resetAllCounts clears everything.
      await reloadedRepo.resetAllCounts(first.id, '2026-12-24');
      final afterResetAll = (await reloadedRepo.watchAll('2026-12-24').first)
          .firstWhere((e) => e.id == first.id);
      expect(afterResetAll.currentCount, 0);
      expect(afterResetAll.todayCount, 0);
      expect(afterResetAll.totalCount, 0);
    });

    test(
      'supports custom dhikr CRUD while protecting built-in presets',
      () async {
        await repo.ensurePresets();
        final list = await repo.watchAll('2026-12-23').first;
        final preset = list.first;

        final deletePreset = await repo.deleteCustom(preset.id);
        expect(deletePreset.isFailure, isTrue);

        final created = await repo.createCustom(
          titleAr: 'لا حول ولا قوة إلا بالله',
          target: 99,
        );
        expect(created.isSuccess, isTrue);
        final customId = created.valueOrNull!;

        final updated = await repo.updateCustom(
          id: customId,
          titleAr: 'حسبي الله ونعم الوكيل',
          target: 0, // Open goal
        );
        expect(updated.isSuccess, isTrue);

        await repo.increment(customId, '2026-12-23');
        final custom = (await repo.watchAll('2026-12-23').first).firstWhere(
          (e) => e.id == customId,
        );
        expect(custom.titleAr, 'حسبي الله ونعم الوكيل');
        expect(custom.isOpenGoal, isTrue);
        expect(custom.currentCount, 1);

        final deleted = await repo.deleteCustom(customId);
        expect(deleted.isSuccess, isTrue);
      },
    );
  });

  group('TasbihView widget tests', () {
    testWidgets(
      'renders at 360x640 with zero overflow and confirms before reset',
      (tester) async {
        tester.view.physicalSize = const Size(360, 640);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        SharedPreferences.setMockInitialValues({});
        final prefs = await SharedPreferences.getInstance();

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              sharedPreferencesProvider.overrideWithValue(prefs),
              preferencesRepositoryProvider.overrideWithValue(
                SharedPreferencesRepository(prefs),
              ),
              appDatabaseProvider.overrideWithValue(db),
              clockProvider.overrideWith(
                (ref) => Stream<DateTime>.value(DateTime.utc(2026, 12, 23, 10)),
              ),
            ],
            child: MaterialApp(
              theme: WirdTheme.light(),
              home: const Directionality(
                textDirection: TextDirection.rtl,
                child: TasbihScreen(),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const Key('tasbih_tap_pad')));
        await tester.pumpAndSettle();
        expect(find.text('1'), findsAtLeastNWidgets(1));

        // Scroll down to reset button and cancel confirmation dialog.
        await tester.drag(find.byType(ListView), const Offset(0, -300));
        await tester.pumpAndSettle();
        await tester.tap(find.text('تصفير العداد'));
        await tester.pumpAndSettle();
        expect(find.text('تأكيد التصفير'), findsOneWidget);

        await tester.tap(find.text('إلغاء'));
        await tester.pumpAndSettle();
        expect(find.text('1'), findsAtLeastNWidgets(1));
        expect(tester.takeException(), isNull);

        // Flush Drift StreamQueryStore zero-duration close timer cleanly.
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump(const Duration(milliseconds: 50));
      },
    );
  });
}
