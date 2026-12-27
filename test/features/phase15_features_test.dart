import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mocktail/mocktail.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:wird/app/theme/wird_theme.dart';
import 'package:wird/core/database/app_database.dart';
import 'package:wird/core/network/dio_client.dart';
import 'package:wird/core/providers/core_providers.dart';
import 'package:wird/features/backup/data/backup_service.dart';
import 'package:wird/features/backup/domain/backup_entities.dart';
import 'package:wird/features/mushaf_scanned/data/mushaf_page_cache_manager.dart';
import 'package:wird/features/mushaf_scanned/domain/mushaf_edition_entities.dart';
import 'package:wird/features/mushaf_scanned/presentation/mushaf_editions_screen.dart';
import 'package:wird/features/mushaf_scanned/presentation/mushaf_scanned_providers.dart';
import 'package:wird/features/mushaf_scanned/presentation/scanned_mushaf_reader_screen.dart';
import 'package:wird/features/quran/domain/quran_entities.dart';
import 'package:wird/features/quran/presentation/quran_providers.dart';

class _MockDioClient extends Mock implements DioClient {}

class _MockDio extends Mock implements Dio {}

/// Minimal valid 1x1 transparent PNG bytes (`89 50 4E 47 ...`).
const List<int> _kValidTinyPng = <int>[
  0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, // signature
  0x00, 0x00, 0x00, 0x0D, 0x49, 0x48, 0x44, 0x52, // IHDR length + type
  0x00, 0x00, 0x00, 0x01, 0x00, 0x00, 0x00, 0x01, // 1x1
  0x08, 0x06, 0x00, 0x00, 0x00, 0x1F, 0x15, 0xC4, 0x89,
  0x00, 0x00, 0x00, 0x0A, 0x49, 0x44, 0x41, 0x54, // IDAT
  0x78, 0x9C, 0x63, 0x00, 0x01, 0x00, 0x00, 0x05, 0x00, 0x01,
  0x0D, 0x0A, 0x2D, 0xB4,
  0x00, 0x00, 0x00, 0x00, 0x49, 0x45, 0x4E, 0x44, // IEND
  0xAE, 0x42, 0x60, 0x82,
];

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('MushafEditionRegistry & variable page counts', () {
    test('contains 15 unique verified editions across Hafs, Warsh, Qalun, Shubah, Duri, Susi & IndoPak', () {
      expect(MushafEditionRegistry.catalog.length, 15);
      expect(MushafEditionRegistry.catalog.map((e) => e.id).toSet().length, 15);
      expect(
        MushafEditionRegistry.forFilter(MushafEditionFilter.hafs).length,
        6,
      );
      expect(
        MushafEditionRegistry.forFilter(MushafEditionFilter.warsh).length,
        4,
      );
      expect(
        MushafEditionRegistry.forFilter(MushafEditionFilter.qalun).length,
        2,
      );
      expect(
        MushafEditionRegistry.forFilter(MushafEditionFilter.duri).length,
        1,
      );
      expect(
        MushafEditionRegistry.forFilter(MushafEditionFilter.indopak).length,
        1,
      );

      for (final edition in MushafEditionRegistry.catalog) {
        expect(edition.baseUrl, startsWith('https://'));
        expect(edition.baseUrl, endsWith('/'));
        expect(edition.totalPages, greaterThan(100));
        expect(edition.pageUrl(1), startsWith('https://'));
        expect(edition.thumbnailUrl, startsWith('https://'));
        expect(edition.referenceWidth, greaterThan(0));
        expect(edition.referenceHeight, greaterThan(0));
        if (edition.hasAyahCoordinates) {
          expect(edition.coordsCsvUrl, startsWith('https://'));
          expect(edition.coordsCsvUrl, endsWith('.csv'));
        }
      }

      expect(
        MushafEditionRegistry.byId('madinah_classic_hafs').pageUrl(1),
        'https://android.quran.com/data/width_1024/page001.png',
      );
      expect(
        MushafEditionRegistry.byId('tajweed_hafs').pageUrl(604),
        'https://cdn.jsdelivr.net/gh/QuranHub/quran-pages-images@main/ayat/tajweed/604.png',
      );
      expect(
        MushafEditionRegistry.byId('kfgqpc_hafs_wasat').hasAyahCoordinates,
        isTrue,
      );
      expect(
        MushafEditionRegistry.byId('ayat_warsh').hasAyahCoordinates,
        isTrue,
      );
    });

    test('supports non-604 editions (522 & 559 pages) cleanly', () {
      const shamarly522 = MushafEdition(
        id: 'shamarly_test_522',
        nameAr: 'طبعة الشمرلي',
        subtitleAr: '٥٢٢ صفحة',
        sourceLabelAr: 'اختبار',
        riwayah: QuranRiwayah.hafs,
        totalPages: 522,
        baseUrl: 'https://example.com/shamarly/',
        filePrefix: '',
        pagePadding: 3,
        extension: 'png',
        referenceWidth: 800,
        referenceHeight: 1200,
        approxSizeMb: 55,
      );
      expect(shamarly522.clampPage(604), 522);
      expect(shamarly522.pageUrl(522), 'https://example.com/shamarly/522.png');

      expect(
        MushafPageSyncHelper.mapPage(
          page: 1,
          fromTotalPages: 604,
          toTotalPages: 522,
        ),
        1,
      );
      expect(
        MushafPageSyncHelper.mapPage(
          page: 604,
          fromTotalPages: 604,
          toTotalPages: 522,
        ),
        522,
      );
      final mid = MushafPageSyncHelper.mapPage(
        page: 303,
        fromTotalPages: 604,
        toTotalPages: 559,
      );
      expect(mid, inInclusiveRange(275, 285));
    });

    test('computes RTL book spreads and hizb quarter labels accurately', () {
      expect(MushafPageSyncHelper.rtlSpreadFor(1, totalPages: 604), (1, 2));
      expect(MushafPageSyncHelper.rtlSpreadFor(2, totalPages: 604), (2, 3));
      expect(MushafPageSyncHelper.rtlSpreadFor(3, totalPages: 604), (2, 3));
      expect(MushafPageSyncHelper.rtlSpreadFor(559, totalPages: 559), (
        558,
        559,
      ));
      expect(MushafPageSyncHelper.rtlSpreadFor(558, totalPages: 559), (
        558,
        559,
      ));
      expect(MushafPageSyncHelper.rtlSpreadFor(521, totalPages: 521), (
        520,
        521,
      ));

      expect(MushafPageSyncHelper.quarterLabelAr(1), 'بداية الحزب');
      expect(MushafPageSyncHelper.quarterLabelAr(2), 'ربع الحزب');
      expect(MushafPageSyncHelper.quarterLabelAr(3), 'نصف الحزب');
      expect(MushafPageSyncHelper.quarterLabelAr(4), 'ثلاثة أرباع الحزب');
    });

    test('parses ayah coordinates CSV and hit-tests nearest anchor', () {
      const csv = '''
aya_id,page,x,y
1,1,308,394
2,1,266,447
7,1,333,713
8,2,518,448
''';
      final parsed = AyahPageCoord.parseCsv(
        csv,
        referenceWidth: 807,
        referenceHeight: 1205,
      );
      expect(parsed[1]?.length, 3);
      expect(parsed[2]?.length, 1);

      final hit = AyahPageCoord.findNearest(
        coords: parsed[1]!,
        tapNx: 310 / 807,
        tapNy: 396 / 1205,
      );
      expect(hit?.ayaId, 1);

      final miss = AyahPageCoord.findNearest(
        coords: parsed[1]!,
        tapNx: 0.01,
        tapNy: 0.01,
        maxDistance: 0.05,
      );
      expect(miss, isNull);
    });
  });

  group('MushafPaperFilter & BackupService round-trip', () {
    test('defines valid 20-element ColorFilter matrices for sepia & night', () {
      expect(MushafPaperFilter.original.colorMatrix, isNull);
      expect(MushafPaperFilter.sepia.colorMatrix?.length, 20);
      expect(MushafPaperFilter.night.colorMatrix?.length, 20);
    });

    test('BackupService preserves scanned Mushaf prefs cleanly', () async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final sourcePrefs = await SharedPreferences.getInstance();
      final sourceDb = AppDatabase(NativeDatabase.memory());
      addTearDown(sourceDb.close);

      const scanned = MushafScannedPreferences(
        selectedEditionId: 'ayat_warsh',
        paperFilter: MushafPaperFilter.night,
        spreadMode: MushafSpreadMode.doublePage,
        brightness: 0.72,
      );
      await sourcePrefs.setString(
        MushafScannedPreferences.storageKey,
        scanned.toJsonString(),
      );

      final exported = await BackupService(
        db: sourceDb,
        prefs: sourcePrefs,
      ).exportJson(exportedAt: DateTime.utc(2026, 12, 26));
      expect(exported.isSuccess, isTrue);
      final parsed = BackupCodec.decodeAndValidate(exported.valueOrNull!);
      expect(parsed.isSuccess, isTrue);

      SharedPreferences.setMockInitialValues(<String, Object>{});
      final targetPrefs = await SharedPreferences.getInstance();
      final targetDb = AppDatabase(NativeDatabase.memory());
      addTearDown(targetDb.close);

      final restored = await BackupService(
        db: targetDb,
        prefs: targetPrefs,
      ).restore(parsed.valueOrNull!);
      expect(restored.isSuccess, isTrue);

      final raw = targetPrefs.getString(MushafScannedPreferences.storageKey);
      expect(raw, isNotNull);
      final restoredPrefs = MushafScannedPreferences.fromJson(
        jsonDecode(raw!) as Map<String, dynamic>,
      );
      expect(restoredPrefs.selectedEditionId, 'ayat_warsh');
      expect(restoredPrefs.paperFilter, MushafPaperFilter.night);
      expect(restoredPrefs.spreadMode, MushafSpreadMode.doublePage);
      expect(restoredPrefs.brightness, closeTo(0.72, 0.001));
    });
  });

  group('MushafPageCacheManager atomic writes, offline & resumability', () {
    late Directory tempDir;
    late _MockDioClient mockClient;
    late _MockDio mockDio;
    late MushafPageCacheManager manager;

    const testEdition = MushafEdition(
      id: 'unit_test_ed',
      nameAr: 'طبعة اختبار',
      subtitleAr: '3 صفحات',
      sourceLabelAr: 'اختبار',
      riwayah: QuranRiwayah.hafs,
      totalPages: 3,
      baseUrl: 'https://example.com/p/',
      filePrefix: 'page',
      pagePadding: 3,
      extension: 'png',
      referenceWidth: 100,
      referenceHeight: 100,
      approxSizeMb: 1,
    );

    setUp(() async {
      tempDir = await Directory.systemTemp.createTemp('wird_mushaf_test_');
      mockClient = _MockDioClient();
      mockDio = _MockDio();
      when(() => mockClient.raw).thenReturn(mockDio);
      manager = MushafPageCacheManager(
        dioClient: mockClient,
        baseDirectoryProvider: () async => tempDir,
      );
    });

    tearDown(() async {
      if (tempDir.existsSync()) {
        await tempDir.delete(recursive: true);
      }
    });

    test('validates magic bytes, rejects corrupt HTML, handles offline, tracks stats & deletes', () async {
      expect(
        MushafPageCacheManager.hasValidImageMagicBytes(_kValidTinyPng, 'png'),
        isTrue,
      );
      expect(
        MushafPageCacheManager.hasValidImageMagicBytes(<int>[
          0xFF,
          0xD8,
          0xFF,
          0xE0,
        ], 'jpg'),
        isTrue,
      );
      expect(
        MushafPageCacheManager.hasValidImageMagicBytes(<int>[
          0x3C,
          0x21,
          0x44,
          0x4F,
        ], 'png'),
        isFalse,
      );

      // Offline fails cleanly with zero leftover files.
      when(() => mockClient.hasNetworkConnection())
          .thenAnswer((_) async => false);
      final offlineRes = await manager.fetchPage(testEdition, 1);
      expect(offlineRes.isFailure, isTrue);
      expect((await manager.getEditionStats(testEdition)).downloadedPages, 0);

      // Corrupt HTML payload gets deleted atomically without renaming to .png.
      when(() => mockClient.hasNetworkConnection())
          .thenAnswer((_) async => true);
      when(
        () => mockDio.download(
          any<String>(),
          any<String>(),
          cancelToken: any(named: 'cancelToken'),
        ),
      ).thenAnswer((inv) async {
        final savePath = inv.positionalArguments[1] as String;
        await File(savePath)
            .writeAsBytes('<!DOCTYPE html><html>error</html>'.codeUnits);
        return Response<dynamic>(
          requestOptions: RequestOptions(),
          statusCode: 200,
        );
      });
      final badRes = await manager.fetchPage(testEdition, 1);
      expect(badRes.isFailure, isTrue);
      expect(await manager.getLocalPageFile(testEdition, 1), isNull);

      // Valid PNG download succeeds atomically & updates resumable missingPages.
      when(
        () => mockDio.download(
          any<String>(),
          any<String>(),
          cancelToken: any(named: 'cancelToken'),
        ),
      ).thenAnswer((inv) async {
        final savePath = inv.positionalArguments[1] as String;
        await File(savePath).writeAsBytes(_kValidTinyPng);
        return Response<dynamic>(
          requestOptions: RequestOptions(),
          statusCode: 200,
        );
      });
      final ok1 = await manager.fetchPage(testEdition, 1);
      expect(ok1.isSuccess, isTrue);
      final partialStats = await manager.getEditionStats(testEdition);
      expect(partialStats.status, MushafEditionDownloadStatus.partial);
      expect(partialStats.downloadedPages, 1);
      expect(await manager.missingPages(testEdition), <int>[2, 3]);

      await manager.fetchPage(testEdition, 2);
      await manager.fetchPage(testEdition, 3);
      final fullStats = await manager.getEditionStats(testEdition);
      expect(fullStats.status, MushafEditionDownloadStatus.complete);
      expect(await manager.missingPages(testEdition), isEmpty);

      await manager.deleteEdition(testEdition);
      final cleared = await manager.getEditionStats(testEdition);
      expect(cleared.status, MushafEditionDownloadStatus.notDownloaded);
      expect(cleared.bytesUsed, 0);
    });
  });

  group('Phase 15 narrow 360x640 max UI font scale overflow tests', () {
    late Directory tempDir;
    late File samplePng;

    setUp(() async {
      tempDir = await Directory.systemTemp.createTemp('wird_mushaf_ui_');
      samplePng = File('${tempDir.path}/sample.png');
      await samplePng.writeAsBytes(_kValidTinyPng);
    });

    tearDown(() async {
      if (tempDir.existsSync()) {
        await tempDir.delete(recursive: true);
      }
    });

    Future<void> pumpNarrow(
      WidgetTester tester, {
      required Widget child,
      required List<dynamic> overrides,
    }) async {
      tester.view.physicalSize = const Size(360, 640);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        ProviderScope(
          overrides: overrides.cast(),
          child: MaterialApp(
            theme: WirdTheme.light(),
            builder: (context, widget) => Directionality(
              textDirection: TextDirection.rtl,
              child: MediaQuery(
                data: MediaQuery.of(context)
                    .copyWith(textScaler: const TextScaler.linear(1.4)),
                child: widget!,
              ),
            ),
            home: child,
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    testWidgets('MushafEditionsScreen renders cleanly at 360x640 max scale', (
      tester,
    ) async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final prefs = await SharedPreferences.getInstance();

      await pumpNarrow(
        tester,
        child: const MushafEditionsScreen(),
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          mushafPageFileProvider.overrideWith((_, _) async => samplePng),
          mushafEditionStatsProvider.overrideWith(
            (_, id) async => MushafEditionStats(
              editionId: id,
              downloadedPages: id == 'madinah_classic_hafs' ? 120 : 0,
              totalPages: 604,
              bytesUsed: id == 'madinah_classic_hafs' ? 8 * 1024 * 1024 : 0,
            ),
          ),
        ],
      );

      expect(find.text('المصاحف الورقية'), findsOneWidget);
      expect(find.textContaining('مصحف المدينة الكلاسيكي'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets(
      'ScannedMushafReaderScreen renders cleanly at 360x640 max scale',
      (tester) async {
        SharedPreferences.setMockInitialValues(<String, Object>{});
        final prefs = await SharedPreferences.getInstance();
        const samplePageData = MushafPageData(
          pageNumber: 1,
          juzNumber: 1,
          hizbNumber: 1,
          surahHeaders: <int, SurahInfo>{},
          ayahs: <AyahEntry>[
            AyahEntry(
              id: 1,
              surahId: 1,
              surahNameAr: 'الفاتحة',
              ayahNumber: 1,
              pageNumber: 1,
              juzNumber: 1,
              hizbQuarter: 1,
              isSajdah: false,
              textUthmani: 'بِسْمِ ٱللَّهِ ٱلرَّحْمَٰنِ ٱلرَّحِيمِ',
              textSimpleClean: 'بسم الله الرحمن الرحيم',
            ),
          ],
        );

        await pumpNarrow(
          tester,
          child: const ScannedMushafReaderScreen(initialPage: 1),
          overrides: [
            sharedPreferencesProvider.overrideWithValue(prefs),
            mushafPageFileProvider.overrideWith((_, _) async => samplePng),
            mushafPageProvider.overrideWith((_, _) async => samplePageData),
            quranBookmarksProvider.overrideWith(
              (_) => Stream<List<QuranBookmark>>.value(const []),
            ),
          ],
        );

        expect(find.text('سورة الفاتحة'), findsOneWidget);
        expect(find.text('آيات هذه الصفحة'), findsOneWidget);
        expect(find.text('صفحة 1 / 604'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );
  });
}
