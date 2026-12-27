import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:drift/native.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:just_audio/just_audio.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mocktail/mocktail.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:wird/app/theme/wird_theme.dart';
import 'package:wird/core/database/app_database.dart';
import 'package:wird/core/network/dio_client.dart';
import 'package:wird/core/providers/core_providers.dart';
import 'package:wird/features/audio_library/data/reciters_catalog_repository.dart';
import 'package:wird/features/mushaf_scanned/domain/mushaf_edition_entities.dart';
import 'package:wird/features/quran/data/audio_download_manager.dart';
import 'package:wird/features/quran/data/ayah_audio_cache_manager.dart';
import 'package:wird/features/quran/data/ayat_timing_repository.dart';
import 'package:wird/features/quran/data/drift_quran_repository.dart';
import 'package:wird/features/quran/data/quran_audio_handler.dart';
import 'package:wird/features/quran/domain/audio_entities.dart';
import 'package:wird/features/quran/domain/quran_entities.dart';
import 'package:wird/features/quran/presentation/ayah_quick_action_bar.dart';
import 'package:wird/features/quran/presentation/mushaf_index_view.dart';
import 'package:wird/features/quran/presentation/quran_hub_screen.dart';
import 'package:wird/features/quran/presentation/quran_providers.dart';
import 'package:wird/features/quran/presentation/tafsir_audio_providers.dart';

class _MockAudioPlayer extends Mock implements AudioPlayer {}

class _MockDioClient extends Mock implements DioClient {}

class _MockDio extends Mock implements Dio {}

class _FakeAudioSource extends Fake implements AudioSource {}

final class _LocalAssetBundle extends CachingAssetBundle {
  @override
  Future<ByteData> load(String key) async {
    final bytes = File(key).readAsBytesSync();
    return ByteData.view(bytes.buffer);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late List<QuranReciter> fullCatalog;
  late AppDatabase db;
  late DriftQuranRepository quranRepo;

  setUpAll(() async {
    registerFallbackValue(_FakeAudioSource());
    registerFallbackValue(LoopMode.off);

    final catRaw = jsonDecode(
      File('assets/data/reciters_catalog.json').readAsStringSync(),
    ) as Map<String, dynamic>;
    final rawItems = catRaw['items'] as List<dynamic>;
    fullCatalog = <QuranReciter>[
      for (final e in rawItems)
        if (e is Map<String, dynamic>) ?QuranReciter.fromCompactCatalogJson(e),
    ];
    QuranReciter.registerExtendedCatalog(fullCatalog);

    db = AppDatabase(NativeDatabase.memory());
    quranRepo = DriftQuranRepository(db: db, assetBundle: _LocalAssetBundle());
    expect((await quranRepo.ensureSeeded()).isSuccess, isTrue);
    expect((await quranRepo.ensureWarshSeeded()).isSuccess, isTrue);
  });

  tearDownAll(() async {
    await db.close();
  });

  group('Phase 22 — Universal Mushaf index data integrity (Hafs & Warsh)', () {
    test(
      'Hafs has 114 surahs, 30 named juz, 60 hizbs, and 240 quarters',
      () async {
        final surahs = (await quranRepo.getSurahs()).valueOrNull!;
        final juzList = (await quranRepo.getJuzList()).valueOrNull!;
        final hizbs = (await quranRepo.getHizbList()).valueOrNull!;
        final quarters = (await quranRepo.getHizbQuarterList()).valueOrNull!;

        expect(surahs.length, 114);
        expect(juzList.length, 30);
        expect(hizbs.length, 60);
        expect(quarters.length, 240);
        expect(QuranConstants.juzNamesAr.length, 30);
        for (final j in juzList) {
          expect(j.nameAr.trim(), isNotEmpty);
          expect(j.startPage, inInclusiveRange(1, 604));
        }

        final surahCounts = {for (final s in surahs) s.id: s.ayahCount};
        for (var i = 0; i < quarters.length; i++) {
          final q = quarters[i];
          expect(q.quarterNumber, i + 1);
          expect(q.hizbNumber, (i ~/ 4) + 1);
          expect(q.juzNumber, inInclusiveRange(1, 30));
          expect(q.startPage, inInclusiveRange(1, 604));
          expect(q.startSurahId, inInclusiveRange(1, 114));
          expect(
            q.startAyahNumber,
            inInclusiveRange(1, surahCounts[q.startSurahId]!),
          );
        }

        final kursi = (await quranRepo.getAyahLocation(
          surahId: 2,
          ayahNumber: 255,
        )).valueOrNull!;
        expect(kursi.pageNumber, 42);
      },
    );

    test(
      'Warsh has 114 surahs, 30 juz, 60 hizbs, 240 quarters & safe bounds',
      () async {
        final surahs = (await quranRepo.getSurahs(riwayah: QuranRiwayah.warsh))
            .valueOrNull!;
        final juzList = (await quranRepo.getJuzList(
          riwayah: QuranRiwayah.warsh,
        )).valueOrNull!;
        final hizbs = (await quranRepo.getHizbList(riwayah: QuranRiwayah.warsh))
            .valueOrNull!;
        final quarters = (await quranRepo.getHizbQuarterList(
          riwayah: QuranRiwayah.warsh,
        )).valueOrNull!;

        expect(surahs.length, 114);
        expect(juzList.length, 30);
        expect(hizbs.length, 60);
        expect(quarters.length, 240);

        final baqarah = surahs.firstWhere((s) => s.id == 2);
        expect(baqarah.ayahCount, 285);
        expect(
          (await quranRepo.getAyahLocation(
            surahId: 2,
            ayahNumber: 285,
            riwayah: QuranRiwayah.warsh,
          )).isSuccess,
          isTrue,
        );
        expect(
          (await quranRepo.getAyahLocation(
            surahId: 2,
            ayahNumber: 286,
            riwayah: QuranRiwayah.warsh,
          )).isFailure,
          isTrue,
        );
      },
    );

    test(
      'page mapping stays in range for 604, 610 (IndoPak), and 522 pages',
      () {
        for (final total in const [604, 610, 522]) {
          for (final textPage in const [1, 42, 302, 604]) {
            final mapped = MushafPageSyncHelper.mapPage(
              page: textPage,
              fromTotalPages: 604,
              toTotalPages: total,
            );
            expect(mapped, inInclusiveRange(1, total));
          }
        }
      },
    );
  });

  group('Phase 22 — Hybrid Audio Catalog, Timing Parser & Cache', () {
    test(
      'reciters catalog exposes verified Tier 1, Tier 2, and Tier 3 counts',
      () {
        final tier1 = fullCatalog.where((r) => r.supportsAyahByAyah).toList();
        final tier1Warsh = tier1
            .where((r) => r.effectiveRiwayahGroup == ReciterRiwayahGroup.warsh)
            .toList();
        final tier2 = fullCatalog.where((r) => r.supportsAyatTiming).toList();
        final tier2Warsh = tier2
            .where((r) => r.effectiveRiwayahGroup == ReciterRiwayahGroup.warsh)
            .toList();
        final tier3Only = fullCatalog
            .where((r) => !r.supportsAyahByAyah && !r.supportsAyatTiming)
            .toList();

        expect(fullCatalog.length, 303);
        expect(tier1.length, 39);
        expect(tier1Warsh.length, 3);
        expect(tier2.length, 262);
        expect(tier2Warsh.length, 17);
        expect(tier3Only.length, 41);

        final husary = QuranReciter.byId('husary_hafs');
        expect(husary.ayahPlaybackTier, AyahPlaybackTier.verseByVerse);
        expect(
          husary.ayahUrl(2, 255),
          'https://everyayah.com/data/Husary_64kbps/002255.mp3',
        );

        final abdulWarsh = QuranReciter.byId('abdulbasit_warsh');
        expect(abdulWarsh.usesWarshAyahNumbering, isTrue);
        expect(
          abdulWarsh.resolveAudioAyahNumber(
            285,
            isWarshText: true,
            hafsRefAyahs: const [286],
          ),
          285,
        );

        final yassenWarsh = QuranReciter.byId('yassen_warsh');
        expect(yassenWarsh.usesWarshAyahNumbering, isFalse);
        expect(
          yassenWarsh.resolveAudioAyahNumber(
            285,
            isWarshText: true,
            hafsRefAyahs: const [286],
          ),
          286,
        );
      },
    );

    test(
      'AyatTimingRepository parses JSON cleanly, skips ayah 0 & invalid spans',
      () {
        const sample = <Map<String, Object>>[
          {'ayah': 0, 'start_time': 0, 'end_time': 2700},
          {'ayah': 1, 'start_time': 2700, 'end_time': 6000},
          {'ayah': 2, 'start_time': 6500, 'end_time': 12000},
          {
            'ayah': 3,
            'start_time': 15000,
            'end_time': 14000,
          }, // invalid reversed
          {'ayah': 4, 'start_time': 12100, 'end_time': 18000},
        ];
        final timing = AyatTimingRepository.parseTimingJson(
          sample,
          readId: 5,
          surahId: 1,
        )!;
        expect(timing.entries.length, 3);
        expect(timing.entryFor(0), isNull);
        expect(
          timing.entryFor(2)!.startTime,
          const Duration(milliseconds: 6500),
        );
        expect(
          timing.findAyahAt(const Duration(milliseconds: 7000))!.ayahNumber,
          2,
        );
        expect(
          timing.findAyahAt(const Duration(milliseconds: 12500))!.ayahNumber,
          4,
        );
      },
    );

    test(
      'AyahAudioCacheManager stores and clears local MP3 clips atomically',
      () async {
        final tmp = await Directory.systemTemp.createTemp(
          'wird_ayah_cache_test',
        );
        addTearDown(() async {
          if (tmp.existsSync()) {
            await tmp.delete(recursive: true);
          }
        });

        final dioClient = _MockDioClient();
        final dio = _MockDio();
        when(() => dioClient.hasNetworkConnection())
            .thenAnswer((_) async => true);
        when(() => dioClient.raw).thenReturn(dio);
        when(() => dio.download(any<String>(), any<String>()))
            .thenAnswer((inv) async {
              final savePath = inv.positionalArguments[1] as String;
              await File(savePath).writeAsBytes(List<int>.filled(1024, 7));
              return Response<dynamic>(
                requestOptions: RequestOptions(path: savePath),
                statusCode: 200,
              );
            });

        final mgr = AyahAudioCacheManager(
          dioClient: dioClient,
          baseDirectoryProvider: () async => tmp,
        );
        final cached = await mgr.cacheAyah(
          reciterId: 'husary_hafs',
          surahId: 1,
          ayahNumber: 1,
          url: 'https://everyayah.com/data/Husary_64kbps/001001.mp3',
        );
        expect(cached, isNotNull);
        expect(await mgr.getCacheSizeBytes(), 1024);
        final hit = await mgr.getLocalAyahFile('husary_hafs', 1, 1);
        expect(hit?.path, cached!.path);

        await mgr.clearCache();
        expect(await mgr.getCacheSizeBytes(), 0);
      },
    );

    test('QuranAudioHandler executes Tier 1, Tier 2 (seek + repeat), Tier 3 & switch', () async {
      final tmp = await Directory.systemTemp.createTemp('wird_hybrid_test');
      addTearDown(() async {
        if (tmp.existsSync()) {
          await tmp.delete(recursive: true);
        }
      });

      final player = _MockAudioPlayer();
      final posController = StreamController<Duration>.broadcast();
      final dioClient = _MockDioClient();
      final dio = _MockDio();
      when(() => dioClient.hasNetworkConnection())
          .thenAnswer((_) async => true);
      when(() => dioClient.raw).thenReturn(dio);
      when(
        () => dio.get<dynamic>(
          any(),
          queryParameters: any(named: 'queryParameters'),
        ),
      ).thenAnswer(
        (_) async => Response<dynamic>(
          requestOptions: RequestOptions(
            path: AyatTimingRepository.apiEndpoint,
          ),
          statusCode: 200,
          data: <Map<String, Object>>[
            {'ayah': 1, 'start_time': 0, 'end_time': 4000},
            {'ayah': 2, 'start_time': 4100, 'end_time': 9000},
            {'ayah': 3, 'start_time': 9100, 'end_time': 14000},
          ],
        ),
      );
      when(() => dio.download(any<String>(), any<String>()))
          .thenAnswer((inv) async {
            final savePath = inv.positionalArguments[1] as String;
            await File(savePath).writeAsBytes(List<int>.filled(600, 1));
            return Response<dynamic>(
              requestOptions: RequestOptions(path: savePath),
              statusCode: 200,
            );
          });

      when(() => player.playbackEventStream)
          .thenAnswer((_) => const Stream<PlaybackEvent>.empty());
      when(() => player.positionStream).thenAnswer((_) => posController.stream);
      when(() => player.durationStream)
          .thenAnswer((_) => const Stream<Duration?>.empty());
      when(() => player.playingStream)
          .thenAnswer((_) => const Stream<bool>.empty());
      when(() => player.processingStateStream)
          .thenAnswer((_) => const Stream<ProcessingState>.empty());
      when(() => player.currentIndexStream)
          .thenAnswer((_) => const Stream<int?>.empty());
      when(() => player.playing).thenReturn(true);
      when(() => player.processingState).thenReturn(ProcessingState.ready);
      when(() => player.position).thenReturn(Duration.zero);
      when(() => player.bufferedPosition).thenReturn(Duration.zero);
      when(() => player.speed).thenReturn(1.0);
      when(() => player.hasNext).thenReturn(true);
      when(() => player.hasPrevious).thenReturn(true);
      when(() => player.setVolume(any())).thenAnswer((_) async {});
      when(() => player.setSpeed(any())).thenAnswer((_) async {});
      when(() => player.setLoopMode(any())).thenAnswer((_) async {});
      when(() => player.play()).thenAnswer((_) async {});
      when(() => player.pause()).thenAnswer((_) async {});
      when(() => player.stop()).thenAnswer((_) async {});
      when(() => player.dispose()).thenAnswer((_) async {});
      when(
        () => player.setAudioSource(
          any(),
          initialPosition: any(named: 'initialPosition'),
        ),
      ).thenAnswer((_) async => const Duration(seconds: 20));
      when(
        () => player.setAudioSources(
          any(),
          initialIndex: any(named: 'initialIndex'),
          initialPosition: any(named: 'initialPosition'),
        ),
      ).thenAnswer((_) async => const Duration(seconds: 20));
      when(() => player.seek(any(), index: any(named: 'index')))
          .thenAnswer((_) async {});

      final handler = QuranAudioHandler(
        downloadManager: AudioDownloadManager(
          dioClient: dioClient,
          baseDirectoryProvider: () async => tmp,
        ),
        timingRepository: AyatTimingRepository(
          dioClient: dioClient,
          baseDirectoryProvider: () async => tmp,
        ),
        ayahCacheManager: AyahAudioCacheManager(
          dioClient: dioClient,
          baseDirectoryProvider: () async => tmp,
        ),
        player: player,
      );

      // Tier 1: Verse-by-Verse direct
      final husary = QuranReciter.byId('husary_hafs');
      await handler.playFromAyah(
        reciter: husary,
        surahId: 1,
        surahNameAr: 'الفاتحة',
        totalAyahs: 7,
        startAyah: 2,
      );
      expect(handler.snapshot.playbackTier, AyahPlaybackTier.verseByVerse);
      expect(handler.snapshot.ayahNumber, 2);
      expect(handler.snapshot.isAyahByAyah, isTrue);

      // Tier 2: Ayat Timing only reciter (no EveryAyah)
      final timingReciter = fullCatalog.firstWhere(
        (r) => !r.supportsAyahByAyah && r.supportsAyatTiming,
      );
      await handler.switchReciterKeepingAyah(timingReciter);
      expect(handler.snapshot.playbackTier, AyahPlaybackTier.ayatTiming);
      expect(handler.snapshot.ayahNumber, 2);
      verify(
        () => player.setAudioSource(
          any(),
          initialPosition: const Duration(milliseconds: 4100),
        ),
      ).called(1);

      // Live tracking advances ayah from 2 -> 3 when position passes 9.1s
      posController.add(const Duration(milliseconds: 9500));
      await Future<void>.delayed(Duration.zero);
      expect(handler.snapshot.ayahNumber, 3);

      // Single-ayah repeat 3× seeks back to ayah 3 start at endTime
      await handler.setRepeatCount(AyahRepeatCount.three);
      posController.add(const Duration(milliseconds: 14100));
      await Future<void>.delayed(Duration.zero);
      expect(handler.snapshot.currentRepeatIteration, 2);
      verify(() => player.seek(const Duration(milliseconds: 9100))).called(1);

      // Tier 3: Full-surah fallback
      final tier3Reciter = fullCatalog.firstWhere(
        (r) => !r.supportsAyahByAyah && !r.supportsAyatTiming,
      );
      await handler.switchReciterKeepingAyah(tier3Reciter);
      expect(handler.snapshot.playbackTier, AyahPlaybackTier.fullSurah);
      expect(handler.snapshot.isAyahByAyah, isFalse);
      expect(handler.snapshot.timingFallbackNotice, isNotEmpty);

      await handler.dispose();
      await posController.close();
    });
  });

  group('Phase 22 — Narrow 360x640 high-scale layout tests', () {
    testWidgets('QuranHubScreen renders 5 navigation tabs without overflow', (
      tester,
    ) async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final prefs = await SharedPreferences.getInstance();
      tester.view.physicalSize = const Size(360, 640);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            sharedPreferencesProvider.overrideWithValue(prefs),
            quranRepositoryProvider.overrideWithValue(quranRepo),
            recitersCatalogProvider.overrideWith(
              () => _StaticRecitersNotifier(fullCatalog),
            ),
          ],
          child: MaterialApp(
            theme: WirdTheme.light(),
            home: const MediaQuery(
              data: MediaQueryData(
                size: Size(360, 640),
                textScaler: TextScaler.linear(1.35),
              ),
              child: Directionality(
                textDirection: TextDirection.rtl,
                child: QuranHubScreen(),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('السور'), findsOneWidget);
      expect(find.text('آية'), findsOneWidget);
      expect(find.text('الصفحة'), findsOneWidget);
      expect(find.text('الأجزاء'), findsOneWidget);
      expect(find.text('الأحزاب'), findsOneWidget);
      expect(find.text('تابع قراءتك'), findsOneWidget);
      expect(tester.takeException(), isNull);

      // Tap direct ayah jump tab & verify validation
      await tester.tap(find.text('آية'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).first, '999');
      await tester.pump();
      expect(find.textContaining('أدخل رقماً بين'), findsOneWidget);
      await tester.drag(find.byType(TabBarView), const Offset(0, -450));
      await tester.pumpAndSettle();
      expect(find.text('انتقال إلى الآية'), findsOneWidget);

      // Tap Hizbs tab & verify expandable quarters
      final hizbTab = find.text('الأحزاب');
      await tester.ensureVisible(hizbTab);
      await tester.pumpAndSettle();
      await tester.tap(hizbTab);
      await tester.pumpAndSettle();
      expect(find.text('الحزب 1'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('AyahQuickActionBar & MushafAudioBar fit cleanly at 360x640', (
      tester,
    ) async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final prefs = await SharedPreferences.getInstance();
      tester.view.physicalSize = const Size(360, 640);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final player = _MockAudioPlayer();
      when(() => player.playbackEventStream)
          .thenAnswer((_) => const Stream<PlaybackEvent>.empty());
      when(() => player.positionStream)
          .thenAnswer((_) => const Stream<Duration>.empty());
      when(() => player.durationStream)
          .thenAnswer((_) => const Stream<Duration?>.empty());
      when(() => player.playingStream)
          .thenAnswer((_) => const Stream<bool>.empty());
      when(() => player.processingStateStream)
          .thenAnswer((_) => const Stream<ProcessingState>.empty());
      when(() => player.currentIndexStream)
          .thenAnswer((_) => const Stream<int?>.empty());
      when(() => player.dispose()).thenAnswer((_) async {});
      when(() => player.stop()).thenAnswer((_) async {});
      when(() => player.setVolume(any())).thenAnswer((_) async {});

      const sampleAyah = AyahEntry(
        id: 262,
        surahId: 2,
        surahNameAr: 'البقرة',
        ayahNumber: 255,
        pageNumber: 42,
        juzNumber: 3,
        hizbQuarter: 17,
        isSajdah: false,
        textUthmani: 'ٱللَّهُ لَآ إِلَٰهَ إِلَّا هُوَ',
        textSimpleClean: 'الله لا اله الا هو',
      );

      final activeSnap = QuranAudioSnapshot(
        isActive: true,
        isAyahByAyah: true,
        playbackTier: AyahPlaybackTier.ayatTiming,
        reciter: fullCatalog.first,
        surahId: 2,
        surahNameAr: 'البقرة',
        ayahNumber: 255,
        totalAyahs: 286,
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            sharedPreferencesProvider.overrideWithValue(prefs),
            quranRepositoryProvider.overrideWithValue(quranRepo),
            recitersCatalogProvider.overrideWith(
              () => _StaticRecitersNotifier(fullCatalog),
            ),
            audioSnapshotProvider.overrideWith(
              (ref) => Stream<QuranAudioSnapshot>.value(activeSnap),
            ),
          ],
          child: MaterialApp(
            theme: WirdTheme.light(),
            home: MediaQuery(
              data: const MediaQueryData(
                size: Size(360, 640),
                textScaler: TextScaler.linear(1.4),
              ),
              child: Directionality(
                textDirection: TextDirection.rtl,
                child: Scaffold(
                  body: const SizedBox.expand(),
                  bottomNavigationBar: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      AyahQuickActionBar(
                        ayah: sampleAyah,
                        totalAyahsInSurah: 286,
                        existingBookmark: null,
                        onClose: () {},
                        onOpenTafsir: () {},
                      ),
                      const MushafAudioBar(textRiwayah: QuranRiwayah.hafs),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('استماع'), findsOneWidget);
      expect(find.text('التفسير'), findsOneWidget);
      expect(find.text('التكرار'), findsOneWidget);
      expect(find.text('توقيت دقيق'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets(
      'showMushafIndexSheet & showAyahReciterPickerSheet render cleanly',
      (tester) async {
        SharedPreferences.setMockInitialValues(<String, Object>{});
        final prefs = await SharedPreferences.getInstance();
        tester.view.physicalSize = const Size(360, 640);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              sharedPreferencesProvider.overrideWithValue(prefs),
              quranRepositoryProvider.overrideWithValue(quranRepo),
              recitersCatalogProvider.overrideWith(
                () => _StaticRecitersNotifier(fullCatalog),
              ),
            ],
            child: MaterialApp(
              theme: WirdTheme.light(),
              home: MediaQuery(
                data: const MediaQueryData(
                  size: Size(360, 640),
                  textScaler: TextScaler.linear(1.35),
                ),
                child: Directionality(
                  textDirection: TextDirection.rtl,
                  child: Scaffold(
                    body: Builder(
                      builder: (context) => Column(
                        children: [
                          ElevatedButton(
                            onPressed: () => unawaited(
                              showMushafIndexSheet(
                                context,
                                currentPage: 42,
                                maxPages: 610,
                              ),
                            ),
                            child: const Text('افتح الفهرس'),
                          ),
                          ElevatedButton(
                            onPressed: () => unawaited(
                              showAyahReciterPickerSheet(
                                context,
                                textRiwayah: QuranRiwayah.warsh,
                              ),
                            ),
                            child: const Text('اختر القارئ'),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );

        await tester.tap(find.text('افتح الفهرس'));
        await tester.pumpAndSettle();
        expect(find.text('الفهرس والانتقال السريع'), findsOneWidget);
        await tester.tap(find.text('الصفحة'));
        await tester.pumpAndSettle();
        expect(find.textContaining('610'), findsWidgets);
        expect(tester.takeException(), isNull);
        await tester.tap(find.byTooltip('إغلاق'));
        await tester.pumpAndSettle();

        await tester.tap(find.text('اختر القارئ'));
        await tester.pumpAndSettle();
        expect(find.text('اختر القارئ لتلاوة الآية'), findsOneWidget);
        expect(find.text('آية بآية'), findsWidgets);
        expect(tester.takeException(), isNull);
      },
    );
  });
}

class _StaticRecitersNotifier extends RecitersCatalogNotifier {
  _StaticRecitersNotifier(this._items);
  final List<QuranReciter> _items;

  @override
  Future<List<QuranReciter>> build() async => _items;
}
