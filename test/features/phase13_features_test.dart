import 'dart:io';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mocktail/mocktail.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:wird/app/theme/wird_theme.dart';
import 'package:wird/core/constants/app_constants.dart';
import 'package:wird/core/database/app_database.dart';
import 'package:wird/core/network/dio_client.dart';
import 'package:wird/core/providers/core_providers.dart';
import 'package:wird/core/storage/user_preferences.dart';
import 'package:wird/features/audio_library/data/audio_library_repository.dart';
import 'package:wird/features/audio_library/domain/audio_library_entities.dart';
import 'package:wird/features/audio_library/presentation/audio_library_providers.dart';
import 'package:wird/features/audio_library/presentation/audio_library_screen.dart';
import 'package:wird/features/audio_library/presentation/reciter_detail_screen.dart';
import 'package:wird/features/backup/data/backup_service.dart';
import 'package:wird/features/backup/domain/backup_entities.dart';
import 'package:wird/features/quran/data/audio_download_manager.dart';
import 'package:wird/features/quran/data/quran_audio_handler.dart';
import 'package:wird/features/quran/domain/audio_entities.dart';
import 'package:wird/features/quran/domain/quran_entities.dart';
import 'package:wird/features/quran/presentation/quran_mini_player.dart';
import 'package:wird/features/quran/presentation/quran_player_screen.dart';
import 'package:wird/features/quran/presentation/quran_providers.dart';
import 'package:wird/features/quran/presentation/tafsir_audio_providers.dart';

class _MockQuranAudioHandler extends Mock implements QuranAudioHandler {}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() => registerFallbackValue(Duration.zero));

  group('MP3Quran 34-reciter catalog & URL integrity', () {
    test('contains 34 unique verified reciters (22 Hafs + 12 Warsh)', () {
      expect(QuranReciter.catalog.length, 34);
      final ids = QuranReciter.catalog.map((r) => r.id).toSet();
      expect(ids.length, 34);

      final hafs = QuranReciter.forRiwayah(AudioRiwayahPreference.hafs);
      final warsh = QuranReciter.forRiwayah(AudioRiwayahPreference.warsh);
      expect(hafs.length, 22);
      expect(warsh.length, 12);
    });

    test('builds valid padded 001.mp3..114.mp3 URLs for every reciter', () {
      final urlPattern = RegExp(
        r'^https://cdn\.mp3quran\.net/audio/[^/]+/r\d+/\d{3}\.mp3$',
      );
      for (final reciter in QuranReciter.catalog) {
        expect(reciter.initialLetter, isNotEmpty);
        expect(reciter.surahServerBaseUrl, startsWith('https://'));
        expect(reciter.surahServerBaseUrl, endsWith('/'));
        expect(reciter.surahUrl(1), endsWith('/001.mp3'));
        expect(reciter.surahUrl(114), endsWith('/114.mp3'));
        for (var surah = 1; surah <= 114; surah++) {
          final url = reciter.surahUrl(surah);
          expect(
            urlPattern.hasMatch(url),
            isTrue,
            reason: '${reciter.id}:$url',
          );
        }
        if (reciter.portraitUrl != null) {
          expect(reciter.portraitUrl, startsWith('https://'));
          expect(reciter.portraitUrl, contains('wikimedia.org'));
        }
      }
    });

    test('protects partial reciters against unavailable 404 surahs', () {
      final hazza = QuranReciter.byId('hazza_balushi_hafs');
      expect(hazza.hasFullMushaf, isFalse);
      expect(hazza.availableSurahCount, 91);
      expect(hazza.hasSurah(1), isTrue);
      expect(hazza.hasSurah(2), isFalse);

      final sobhi = QuranReciter.byId('islam_sobhi_hafs');
      expect(sobhi.hasFullMushaf, isFalse);
      expect(sobhi.availableSurahCount, 109);
      expect(sobhi.hasSurah(1), isTrue);
      expect(sobhi.hasSurah(37), isFalse);

      for (final reciter in QuranReciter.catalog) {
        if (reciter.id != 'hazza_balushi_hafs' &&
            reciter.id != 'islam_sobhi_hafs') {
          expect(reciter.hasFullMushaf, isTrue, reason: reciter.id);
          expect(reciter.availableSurahCount, 114, reason: reciter.id);
        }
      }
    });
  });

  group('Reciter filtering, playlists, resume & backup round-trip', () {
    test(
      'filters by riwayah, style, favorites, and normalized Arabic query',
      () {
        final warshOnly = filterReciters(
          reciters: QuranReciter.catalog,
          riwayahFilter: ReciterRiwayahFilter.warsh,
        );
        expect(warshOnly.length, 12);

        final mujawwad = filterReciters(
          reciters: QuranReciter.catalog,
          styleFilter: ReciterStyleFilter.mujawwad,
        );
        expect(mujawwad.length, greaterThanOrEqualTo(3));

        final searchNormalized = filterReciters(
          reciters: QuranReciter.catalog,
          query: 'ابراهيم الدوسري',
        );
        expect(
          searchNormalized.any((r) => r.id == 'ibrahim_dosari_warsh'),
          isTrue,
        );

        final favs = filterReciters(
          reciters: QuranReciter.catalog,
          favoritesOnly: true,
          favoriteIds: const <String>{'yassen_warsh', 'kazabri_warsh'},
        );
        expect(favs.length, 2);
      },
    );

    test(
      'persists playlists, favorites, and resume playback across BackupService',
      () async {
        SharedPreferences.setMockInitialValues(<String, Object>{});
        final prefs = await SharedPreferences.getInstance();
        final db = AppDatabase(NativeDatabase.memory());
        addTearDown(db.close);

        final container = ProviderContainer(
          overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
        );
        addTearDown(container.dispose);

        final ctrl = container.read(audioLibraryProvider.notifier);
        await ctrl.toggleFavoriteReciter('yassen_warsh');
        final custom = await ctrl.createPlaylist('مراجعة جزء عم');
        expect(custom, isNotNull);
        await ctrl.toggleTrackInPlaylist(
          playlistId: custom!.id,
          track: const AudioTrackRef(
            reciterId: 'yassen_warsh',
            surahId: 78,
            surahNameAr: 'النبأ',
            totalAyahs: 40,
          ),
        );
        await ctrl.saveResumePosition(
          reciterId: 'yassen_warsh',
          surahId: 18,
          position: const Duration(minutes: 4, seconds: 25),
          duration: const Duration(minutes: 25),
        );

        // Completed surah near end should clear resume entry.
        await ctrl.saveResumePosition(
          reciterId: 'husary_hafs',
          surahId: 1,
          position: const Duration(seconds: 59),
          duration: const Duration(seconds: 60),
        );
        expect(
          container.read(audioLibraryProvider).resumeFor('husary_hafs', 1),
          isNull,
        );

        // System playlist cannot be deleted.
        await ctrl.deletePlaylist(AudioPlaylist.sleepPlaylistId);
        expect(
          container
              .read(audioLibraryProvider)
              .playlistById(AudioPlaylist.sleepPlaylistId),
          isNotNull,
        );

        final exported = await BackupService(
          db: db,
          prefs: prefs,
        ).exportJson(exportedAt: DateTime.utc(2026, 12, 23, 19));
        expect(exported.isSuccess, isTrue);

        await prefs.clear();
        final envelope = BackupCodec.decodeAndValidate(exported.valueOrNull!);
        expect(envelope.isSuccess, isTrue);
        final restored = await BackupService(
          db: db,
          prefs: prefs,
        ).restore(envelope.valueOrNull!);
        expect(restored.isSuccess, isTrue);

        final reloadedRepo = AudioLibraryRepository(prefs);
        expect(reloadedRepo.loadFavoriteReciters(), contains('yassen_warsh'));
        expect(
          reloadedRepo.loadPlaylists().any((p) => p.nameAr == 'مراجعة جزء عم'),
          isTrue,
        );
        expect(
          reloadedRepo.loadResumePositions()['yassen_warsh:18']?.positionMs,
          const Duration(minutes: 4, seconds: 25).inMilliseconds,
        );
      },
    );
  });

  group('MP3 Download Queue & atomic file corruption protection', () {
    test('cleans leftover .part and zero-byte .mp3 files safely', () async {
      final tempDir = await Directory.systemTemp.createTemp('wird_mp3_test_');
      addTearDown(() async {
        if (tempDir.existsSync()) {
          await tempDir.delete(recursive: true);
        }
      });

      final reciterDir = Directory('${tempDir.path}/wird_audio/husary_hafs');
      await reciterDir.create(recursive: true);
      final validFile = File('${reciterDir.path}/001.mp3');
      await validFile.writeAsBytes(List<int>.filled(2048, 7));
      final corruptPart = File('${reciterDir.path}/002.mp3.part');
      await corruptPart.writeAsBytes(List<int>.filled(512, 1));
      final zeroByte = File('${reciterDir.path}/003.mp3');
      await zeroByte.writeAsBytes(const <int>[]);

      final manager = AudioDownloadManager(
        dioClient: DioClient(connectivity: Connectivity()),
        baseDirectoryProvider: () async => tempDir,
      );
      final res = await manager.listDownloads();
      expect(res.isSuccess, isTrue);
      final items = res.valueOrNull!;
      expect(items.length, 1);
      expect(items.first.surahId, 1);
      expect(corruptPart.existsSync(), isFalse);
      expect(zeroByte.existsSync(), isFalse);
      expect(validFile.existsSync(), isTrue);
    });

    test(
      'enqueues only available surahs and handles pause/resume/cancel',
      () async {
        SharedPreferences.setMockInitialValues(<String, Object>{});
        final prefs = await SharedPreferences.getInstance();
        final container = ProviderContainer(
          overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
        );
        addTearDown(container.dispose);

        final hazza = QuranReciter.byId('hazza_balushi_hafs');
        final queue = container.read(mp3DownloadQueueProvider.notifier);
        queue.pauseQueue();
        queue.enqueueSurahs(
          reciter: hazza,
          surahs: const [
            (id: 1, nameAr: 'الفاتحة'),
            (id: 2, nameAr: 'البقرة'), // unavailable for hazza (91 surahs)
            (id: 18, nameAr: 'الكهف'),
          ],
        );

        final state = container.read(mp3DownloadQueueProvider);
        expect(state.items.length, 2);
        expect(state.isPaused, isTrue);
        expect(state.itemFor(hazza.id, 2), isNull);
        expect(state.itemFor(hazza.id, 1)?.status, Mp3QueueItemStatus.paused);

        queue.cancelItem(hazza.id, 1);
        expect(
          container.read(mp3DownloadQueueProvider).itemFor(hazza.id, 1)?.status,
          Mp3QueueItemStatus.cancelled,
        );

        queue.cancelAllAndClear();
        expect(container.read(mp3DownloadQueueProvider).items, isEmpty);
      },
    );
  });

  group('Phase 13 UI checks at 360×640 max UI font scale', () {
    Future<void> pumpNarrow(WidgetTester tester, Widget home) async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final prefs = await SharedPreferences.getInstance();
      final mockHandler = _MockQuranAudioHandler();
      const activeSnap = QuranAudioSnapshot(
        isActive: true,
        isPlaying: true,
        surahId: 67,
        surahNameAr: 'الملك',
        totalAyahs: 30,
        position: Duration(seconds: 42),
        duration: Duration(minutes: 6),
      );
      when(() => mockHandler.snapshot).thenReturn(activeSnap);
      when(() => mockHandler.snapshotStream)
          .thenAnswer((_) => Stream<QuranAudioSnapshot>.value(activeSnap));
      when(() => mockHandler.play()).thenAnswer((_) async {});
      when(() => mockHandler.pause()).thenAnswer((_) async {});
      when(() => mockHandler.stop()).thenAnswer((_) async {});
      when(() => mockHandler.seekBy(any())).thenAnswer((_) async {});
      when(() => mockHandler.setShuffleEnabled(enabled: any(named: 'enabled')))
          .thenAnswer((_) async {});

      final errors = <FlutterErrorDetails>[];
      final previousOnError = FlutterError.onError;
      FlutterError.onError = errors.add;
      addTearDown(() => FlutterError.onError = previousOnError);

      tester.view.physicalSize = const Size(360, 640);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      const fakeSurahs = <SurahInfo>[
        SurahInfo(
          id: 1,
          nameAr: 'الفاتحة',
          nameTranslit: 'Al-Fatiha',
          revelationType: 'meccan',
          ayahCount: 7,
          startPage: 1,
        ),
        SurahInfo(
          id: 67,
          nameAr: 'الملك',
          nameTranslit: 'Al-Mulk',
          revelationType: 'meccan',
          ayahCount: 30,
          startPage: 562,
        ),
      ];

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            sharedPreferencesProvider.overrideWithValue(prefs),
            quranAudioHandlerProvider.overrideWithValue(mockHandler),
            surahsProvider.overrideWith((ref) async => fakeSurahs),
            downloadedSurahsProvider.overrideWith(
              (ref) async => const <DownloadedSurahAudio>[],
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
            home: home,
          ),
        ),
      );
      await tester.pumpAndSettle();
      FlutterError.onError = previousOnError;
      expect(
        errors,
        isEmpty,
        reason: errors.map((e) => e.toString()).join('\n'),
      );
    }

    testWidgets('AudioLibraryScreen renders all 3 tabs with zero overflow', (
      tester,
    ) async {
      await pumpNarrow(tester, const AudioLibraryScreen());
      expect(find.text('مكتبة القرآن الصوتي'), findsOneWidget);
      await tester.tap(find.text('القوائم'));
      await tester.pumpAndSettle();
      expect(find.text('سور النوم'), findsOneWidget);
      await tester.tap(find.text('التنزيلات'));
      await tester.pumpAndSettle();
      expect(find.text('الملفات المحمّلة حسب القارئ'), findsOneWidget);
    });

    testWidgets('ReciterDetailScreen renders cleanly with zero overflow', (
      tester,
    ) async {
      await pumpNarrow(
        tester,
        const ReciterDetailScreen(reciterId: 'yassen_warsh'),
      );
      expect(find.text('القارئ ياسين الجزائري'), findsWidgets);
      expect(find.text('تشغيل الكل'), findsOneWidget);
    });

    testWidgets('QuranPlayerScreen and QuranMiniPlayer render cleanly', (
      tester,
    ) async {
      await pumpNarrow(
        tester,
        const Scaffold(
          body: QuranPlayerScreen(),
          bottomNavigationBar: QuranMiniPlayer(),
        ),
      );
      expect(find.text('مشغل التلاوة'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.text('تشغيل عشوائي'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('تشغيل عشوائي'), findsOneWidget);
    });
  });
}
