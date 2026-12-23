import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart' hide isNotNull, isNull;
import 'package:drift/native.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:wird/app/theme/wird_theme.dart';
import 'package:wird/core/constants/app_constants.dart';
import 'package:wird/core/database/app_database.dart';
import 'package:wird/core/providers/core_providers.dart';
import 'package:wird/features/asma_allah/data/asma_repository.dart';
import 'package:wird/features/backup/data/backup_service.dart';
import 'package:wird/features/backup/domain/backup_entities.dart';
import 'package:wird/features/backup/presentation/backup_screen.dart';
import 'package:wird/features/hadith/data/hadith_repository.dart';
import 'package:wird/features/quran/data/drift_quran_repository.dart';
import 'package:wird/features/quran/domain/quran_entities.dart';
import 'package:wird/features/worship_tracker/data/worship_repository.dart';
import 'package:wird/features/worship_tracker/domain/worship_entities.dart';
import 'package:wird/features/worship_tracker/presentation/worship_providers.dart';
import 'package:wird/features/worship_tracker/presentation/worship_tracker_screen.dart';

final class _DiskAssetBundle extends CachingAssetBundle {
  @override
  Future<ByteData> load(String key) async {
    final bytes = await File(key).readAsBytes();
    return ByteData.sublistView(bytes);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    await initializeDateFormatting('ar');
  });

  group('Worship Tracker logic & persistence', () {
    test('tracks statuses, computes weekly/monthly %, streak, and blocks future dates', () async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final prefs = await SharedPreferences.getInstance();
      final repo = WorshipRepository(prefs);
      final today = DateTime(2026, 12, 23);

      // Build a 3-day active streak (today, yesterday, day before).
      final logs = <String, DailyWorshipLog>{
        for (var i = 0; i < 3; i++)
          WorshipCalculator.dateKey(
            today.subtract(Duration(days: i)),
          ): DailyWorshipLog(
            dateKey: WorshipCalculator.dateKey(
              today.subtract(Duration(days: i)),
            ),
            fajr: FardStatus.congregation,
            dhuhr: FardStatus.onTime,
            asr: FardStatus.onTime,
            maghrib: FardStatus.congregation,
            isha: FardStatus.onTime,
            sunnahRawatib: true,
            quranWird: true,
            voluntaryFasting: i == 0,
          ),
      };
      await repo.saveAll(logs);
      final loaded = repo.loadAll();
      expect(loaded, hasLength(3));

      final stats = WorshipCalculator.computeStats(loaded, today);
      expect(stats.currentStreak, 3);
      expect(stats.fastingDaysThisMonth, 1);
      // Each logged day has 7/11 core items -> 3 * (7/11) / 7 * 100 ≈ 27%.
      expect(stats.weeklyPercent, 27);
      expect(stats.monthlyPercent, greaterThan(0));

      // Future date check via Notifier.
      expect(
        WorshipCalculator.isFutureDate(DateTime(2026, 12, 24), today),
        isTrue,
      );
      expect(WorshipCalculator.isFutureDate(today, today), isFalse);

      final container = ProviderContainer(
        overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
      );
      addTearDown(container.dispose);

      final okFuture = await container
          .read(worshipTrackerProvider.notifier)
          .setFardStatus(
            date: DateTime(2026, 12, 24),
            prayer: TrackedFardPrayer.fajr,
            status: FardStatus.onTime,
            nowOverride: today,
          );
      expect(okFuture, isFalse);
      expect(
        container.read(worshipTrackerProvider).containsKey('2026-12-24'),
        isFalse,
      );

      final okPast = await container
          .read(worshipTrackerProvider.notifier)
          .setFardStatus(
            date: DateTime(2026, 12, 22),
            prayer: TrackedFardPrayer.asr,
            status: FardStatus.qada,
            nowOverride: today,
          );
      expect(okPast, isTrue);
      expect(
        container.read(worshipTrackerProvider)['2026-12-22']?.asr,
        FardStatus.qada,
      );
    });

    test('recovers safely from corrupted worship JSON', () async {
      SharedPreferences.setMockInitialValues(<String, Object>{
        WorshipRepository.storageKey: '{not-json',
      });
      final prefs = await SharedPreferences.getInstance();
      expect(WorshipRepository(prefs).loadAll(), isEmpty);
    });
  });

  group('Backup & Restore full round-trip & strict protection', () {
    test('exports all user data, validates SHA-256, restores completely, and rejects tampering', () async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final prefs = await SharedPreferences.getInstance();
      final db = AppDatabase(NativeDatabase.memory());
      addTearDown(db.close);

      // Seed minimal Surah FK + Adhkar item.
      await db
          .into(db.surahs)
          .insert(
            SurahsCompanion.insert(
              id: const Value(1),
              nameAr: 'الفاتحة',
              nameTranslit: 'Al-Fatihah',
              revelationType: 'meccan',
              ayahCount: 7,
              startPage: 1,
            ),
          );
      await db
          .into(db.adhkarCategories)
          .insert(
            AdhkarCategoriesCompanion.insert(
              id: const Value(1),
              titleAr: 'أذكار الصباح',
              iconKey: 'sun',
              sortOrder: 1,
            ),
          );
      await db
          .into(db.adhkarItems)
          .insert(
            AdhkarItemsCompanion.insert(
              id: const Value(10),
              categoryId: 1,
              contentAr: 'أصبحنا وأصبح الملك لله',
              sortOrder: 1,
              isFavorite: const Value(true),
            ),
          );
      await db
          .into(db.ayahBookmarks)
          .insert(
            AyahBookmarksCompanion.insert(
              riwayah: const Value('warsh'),
              surahId: 1,
              ayahNumber: 1,
              pageNumber: 1,
              note: const Value('علامة ورش'),
            ),
          );
      await db
          .into(db.tasbihCounters)
          .insert(
            TasbihCountersCompanion.insert(
              titleAr: 'سبحان الله وبحمده',
              target: const Value(100),
              totalCount: const Value(250),
              isPreset: const Value(false),
            ),
          );

      await prefs.setString('quran_khatmah_plan_json', '{"totalDays":30}');
      await prefs.setString('pref_calculation_method', 'algeria');
      await HadithRepository(prefs: prefs).saveFavorites(<int>{1, 19});
      await AsmaRepository(prefs: prefs).saveFavorites(<int>{1, 99});
      await WorshipRepository(prefs).saveAll(<String, DailyWorshipLog>{
        '2026-12-23': const DailyWorshipLog(
          dateKey: '2026-12-23',
          fajr: FardStatus.congregation,
          quranWird: true,
        ),
      });

      final service = BackupService(db: db, prefs: prefs);
      final exportRes = await service.exportJson(
        exportedAt: DateTime.utc(2026, 12, 23, 12),
      );
      expect(exportRes.isSuccess, isTrue);
      final backupJson = exportRes.valueOrNull!;

      // Tampered checksum must be rejected without touching data.
      final decodedMap = jsonDecode(backupJson) as Map<String, dynamic>;
      decodedMap['checksum'] = '0000000000000000';
      final tamperedRes = BackupCodec.decodeAndValidate(jsonEncode(decodedMap));
      expect(tamperedRes.isFailure, isTrue);
      expect(tamperedRes.failureOrNull?.code, 'backup_checksum_mismatch');

      // Unsupported schema rejected.
      final badSchema = jsonDecode(backupJson) as Map<String, dynamic>;
      badSchema['schema_version'] = 999;
      expect(
        BackupCodec.decodeAndValidate(jsonEncode(badSchema)).isFailure,
        isTrue,
      );

      // Corrupt JSON rejected.
      expect(BackupCodec.decodeAndValidate('{corrupt').isFailure, isTrue);

      // Wipe all current user data to verify complete round-trip restore.
      await db.delete(db.ayahBookmarks).go();
      await db.delete(db.tasbihCounters).go();
      await db
          .update(db.adhkarItems)
          .write(const AdhkarItemsCompanion(isFavorite: Value(false)));
      await prefs.clear();

      final validEnvelope = BackupCodec.decodeAndValidate(backupJson);
      expect(validEnvelope.isSuccess, isTrue);
      final summary = validEnvelope.valueOrNull!.buildSummary();
      expect(summary.bookmarksCount, 1);
      expect(summary.hasKhatmahPlan, isTrue);
      expect(summary.tasbihCountersCount, 1);
      expect(summary.worshipDaysCount, 1);
      expect(summary.hadithFavoritesCount, 2);
      expect(summary.asmaFavoritesCount, 2);
      expect(summary.adhkarFavoritesCount, 1);

      final restoreRes = await service.restore(validEnvelope.valueOrNull!);
      expect(restoreRes.isSuccess, isTrue);

      final restoredBookmarks = await db.select(db.ayahBookmarks).get();
      expect(restoredBookmarks, hasLength(1));
      expect(restoredBookmarks.first.riwayah, 'warsh');
      expect(restoredBookmarks.first.note, 'علامة ورش');

      final restoredTasbih = await db.select(db.tasbihCounters).get();
      expect(restoredTasbih.single.totalCount, 250);
      expect(restoredTasbih.single.titleAr, 'سبحان الله وبحمده');

      final restoredAdhkar = await db.select(db.adhkarItems).get();
      expect(restoredAdhkar.single.isFavorite, isTrue);

      expect(prefs.getString('quran_khatmah_plan_json'), '{"totalDays":30}');
      expect(prefs.getString('pref_calculation_method'), 'algeria');
      expect(HadithRepository(prefs: prefs).loadFavorites(), <int>{1, 19});
      expect(AsmaRepository(prefs: prefs).loadFavorites(), <int>{1, 99});
      expect(
        WorshipRepository(prefs).loadAll()['2026-12-23']?.fajr,
        FardStatus.congregation,
      );
    });
  });

  group('Warsh an Nafi offline dataset, search fallback, and bookmarks', () {
    test('verifies exact 114 surahs, 6214 ayahs, 604 pages, Basmalah, search fallback, and bookmark isolation', () async {
      final db = AppDatabase(NativeDatabase.memory());
      addTearDown(db.close);
      final repo = DriftQuranRepository(
        db: db,
        assetBundle: _DiskAssetBundle(),
      );

      expect((await repo.ensureWarshSeeded()).isSuccess, isTrue);

      final stats = (await repo.getIntegrityStats(riwayah: QuranRiwayah.warsh))
          .valueOrNull!;
      expect(stats.surahCount, 114);
      expect(stats.ayahCount, 6214);
      expect(stats.pageCount, 604);
      expect(stats.juzCount, 30);
      expect(stats.hizbCount, 60);
      expect(stats.sajdahCount, 15);

      // Al-Baqarah has 285 ayahs in Warsh vs 286 in Hafs.
      final warshSurahs = (await repo.getSurahs(riwayah: QuranRiwayah.warsh))
          .valueOrNull!;
      final hafsSurahs = (await repo.getSurahs()).valueOrNull!;
      expect(warshSurahs.firstWhere((s) => s.id == 2).ayahCount, 285);
      expect(hafsSurahs.firstWhere((s) => s.id == 2).ayahCount, 286);

      // Basmalah rules: standalone in Fatiha for Warsh, never in Tawbah.
      expect(
        QuranConstants.showBasmalahHeader(1, riwayah: QuranRiwayah.warsh),
        isTrue,
      );
      expect(
        QuranConstants.showBasmalahHeader(9, riwayah: QuranRiwayah.warsh),
        isFalse,
      );
      expect(QuranConstants.showBasmalahHeader(1), isFalse);

      // Warsh Fatiha ayah 1 carries exact Hafs reference [1, 2].
      final page1 = (await repo.getPage(
        1,
        riwayah: QuranRiwayah.warsh,
      )).valueOrNull!;
      expect(page1.ayahs.first.riwayah, QuranRiwayah.warsh);
      expect(page1.ayahs.first.hafsRefAyahs, <int>[1, 2]);

      // Search succeeds with FTS and also when degraded to indexed LIKE.
      final ftsHits = (await repo.searchAyahs(
        'الصلاه',
        riwayah: QuranRiwayah.warsh,
      )).valueOrNull!;
      expect(ftsHits, isNotEmpty);

      db.markWarshSearchFallback();
      final likeHits = (await repo.searchAyahs(
        'الحمد لله',
        riwayah: QuranRiwayah.warsh,
      )).valueOrNull!;
      expect(likeHits.any((h) => h.surahId == 1 && h.ayahNumber == 1), isTrue);

      // Hafs and Warsh bookmarks coexist independently at identical (surah, ayah).
      await repo.saveBookmark(
        surahId: 2,
        ayahNumber: 1,
        pageNumber: 2,
        colorHex: 0xFF0F5C4D,
        note: 'حفص',
      );
      await repo.saveBookmark(
        surahId: 2,
        ayahNumber: 1,
        pageNumber: 2,
        colorHex: 0xFFB88F42,
        note: 'ورش',
        riwayah: QuranRiwayah.warsh,
      );
      final allBookmarks = await repo.watchBookmarks().first;
      expect(allBookmarks, hasLength(2));
      expect(allBookmarks.map((b) => b.riwayah).toSet(), <QuranRiwayah>{
        QuranRiwayah.hafs,
        QuranRiwayah.warsh,
      });
    });
  });

  group('Phase 11 UI checks at 360x640 with maximum UI font scale', () {
    Widget wrapScreen(Widget child, SharedPreferences prefs) {
      return ProviderScope(
        overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
        child: MaterialApp(
          theme: WirdTheme.light(),
          builder: (context, appChild) => Directionality(
            textDirection: TextDirection.rtl,
            child: MediaQuery(
              data: MediaQuery.of(context).copyWith(
                textScaler: const TextScaler.linear(
                  AppConstants.maxUiFontScale,
                ),
              ),
              child: appChild!,
            ),
          ),
          home: child,
        ),
      );
    }

    testWidgets('WorshipTrackerScreen renders with zero overflow', (
      tester,
    ) async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final prefs = await SharedPreferences.getInstance();
      tester.view.physicalSize = const Size(360, 640);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(wrapScreen(const WorshipTrackerScreen(), prefs));
      await tester.pumpAndSettle();

      expect(find.text('متتبع العبادات اليومي'), findsOneWidget);
      expect(find.text('الأسبوع'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('BackupScreen renders with zero overflow', (tester) async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final prefs = await SharedPreferences.getInstance();
      tester.view.physicalSize = const Size(360, 640);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(wrapScreen(const BackupScreen(), prefs));
      await tester.pumpAndSettle();

      expect(find.text('النسخ الاحتياطي والاستعادة'), findsOneWidget);
      await tester.scrollUntilVisible(find.text('حفظ الملف على الجهاز'), 300);
      expect(find.text('حفظ الملف على الجهاز'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });
}
