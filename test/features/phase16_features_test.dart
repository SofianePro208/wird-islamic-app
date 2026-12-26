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
import 'package:wird/core/errors/result.dart';
import 'package:wird/core/network/dio_client.dart';
import 'package:wird/core/providers/core_providers.dart';
import 'package:wird/features/backup/data/backup_service.dart';
import 'package:wird/features/backup/domain/backup_entities.dart';
import 'package:wird/features/memorization/data/memorization_repository.dart';
import 'package:wird/features/memorization/domain/sm2_entities.dart';
import 'package:wird/features/memorization/presentation/memorization_review_screen.dart';
import 'package:wird/features/mutashabihat/domain/mutashabihat_entities.dart';
import 'package:wird/features/mutashabihat/presentation/mutashabihat_providers.dart';
import 'package:wird/features/mutashabihat/presentation/mutashabihat_sheet.dart';
import 'package:wird/features/quran/data/quran_audio_handler.dart';
import 'package:wird/features/quran/data/quran_study_repository.dart';
import 'package:wird/features/quran/domain/quran_entities.dart';
import 'package:wird/features/quran/domain/quran_repository.dart';
import 'package:wird/features/quran/domain/quran_study_entities.dart';
import 'package:wird/features/quran/domain/tafsir_entities.dart';
import 'package:wird/features/quran/presentation/quran_providers.dart';
import 'package:wird/features/quran/presentation/quran_study_providers.dart';
import 'package:wird/features/quran/presentation/tafsir_audio_providers.dart';
import 'package:wird/features/quran/presentation/tafsir_sheet.dart';
import 'package:wird/features/recitation_recorder/data/recitation_recorder_service.dart';
import 'package:wird/features/recitation_recorder/domain/recorder_entities.dart';
import 'package:wird/features/recitation_recorder/presentation/recitation_recorder_providers.dart';
import 'package:wird/features/recitation_recorder/presentation/recitation_recorder_sheet.dart';
import 'package:wird/features/tadabbur/data/tadabbur_repository.dart';
import 'package:wird/features/tadabbur/domain/tadabbur_entities.dart';
import 'package:wird/features/tadabbur/presentation/tadabbur_screen.dart';

class _MockDioClient extends Mock implements DioClient {}

class _MockDio extends Mock implements Dio {}

class _MockQuranAudioHandler extends Mock implements QuranAudioHandler {}

class _MockQuranRepository extends Mock implements QuranRepository {}

final class _FakeRecorderService implements RecitationRecorderService {
  bool permissionGranted = true;
  bool started = false;
  int deleteCount = 0;
  void Function(String id)? onComplete;
  final List<RecitationRecording> items = [];

  @override
  void setPlaybackCompleteHandler(void Function(String id)? onComplete) {
    this.onComplete = onComplete;
  }

  @override
  Future<bool> hasPermission() async => permissionGranted;

  @override
  Future<bool> requestPermission() async => permissionGranted;

  @override
  Future<bool> startRecording({
    required int surahId,
    required String surahNameAr,
    required int ayahNumber,
    required int pageNumber,
  }) async {
    started = true;
    return true;
  }

  @override
  Future<RecitationRecording?> stopRecording() async {
    started = false;
    final clip = RecitationRecording(
      id: 'rec_test_1',
      path: '/tmp/rec_test_1.m4a',
      surahId: 1,
      surahNameAr: 'الفاتحة',
      ayahNumber: 2,
      pageNumber: 1,
      durationMs: 4200,
      sizeBytes: 32768,
      createdAt: DateTime(2026, 12, 26, 10),
    );
    items.insert(0, clip);
    return clip;
  }

  @override
  Future<void> cancelRecording() async {
    started = false;
  }

  @override
  Future<bool> playRecording(String id) async =>
      items.any((element) => element.id == id);

  @override
  Future<void> stopPlayback() async {}

  @override
  Future<List<RecitationRecording>> listRecordings() async =>
      List<RecitationRecording>.from(items);

  @override
  Future<bool> deleteRecording(String id) async {
    deleteCount++;
    items.removeWhere((r) => r.id == id);
    return true;
  }

  @override
  Future<bool> clearAllRecordings() async {
    items.clear();
    return true;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const sampleAyah = AyahEntry(
    id: 9,
    surahId: 2,
    surahNameAr: 'البقرة',
    ayahNumber: 2,
    pageNumber: 2,
    juzNumber: 1,
    hizbQuarter: 1,
    isSajdah: false,
    textUthmani: 'ذَٰلِكَ ٱلْكِتَٰبُ لَا رَيْبَ فِيهِ هُدًى لِّلْمُتَّقِينَ',
    textSimpleClean: 'ذلك الكتاب لا ريب فيه هدى للمتقين',
  );

  const similarAyah = AyahEntry(
    id: 1000,
    surahId: 31,
    surahNameAr: 'لقمان',
    ayahNumber: 4,
    pageNumber: 411,
    juzNumber: 21,
    hizbQuarter: 164,
    isSajdah: false,
    textUthmani: 'ٱلَّذِينَ يُقِيمُونَ ٱلصَّلَوٰةَ وَيُؤْتُونَ ٱلزَّكَوٰةَ',
    textSimpleClean: 'الذين يقيمون الصلاة ويؤتون الزكاة وهم بالآخرة هم يوقنون',
  );

  group('SM-2 Spaced Repetition', () {
    test('computes deterministic transitions and enforces min ease 1.3', () {
      final now = DateTime(2026, 12, 26, 9);
      var item = SurahReviewItem.initial(67, now);
      expect(item.isDueOn(now), isTrue);

      item = Sm2Scheduler.review(
        item: item,
        rating: MemorizationRating.good,
        now: now,
      );
      expect(item.repetitions, 1);
      expect(item.intervalDays, 1);
      expect(item.isDueOn(now), isFalse);

      item = Sm2Scheduler.review(
        item: item,
        rating: MemorizationRating.good,
        now: now.add(const Duration(days: 1)),
      );
      expect(item.repetitions, 2);
      expect(item.intervalDays, 6);

      item = Sm2Scheduler.review(
        item: item,
        rating: MemorizationRating.easy,
        now: now.add(const Duration(days: 7)),
      );
      expect(item.repetitions, 3);
      expect(item.intervalDays, greaterThan(10));
      expect(item.easeFactor, greaterThan(2.5));

      for (var i = 0; i < 12; i++) {
        item = Sm2Scheduler.review(
          item: item,
          rating: MemorizationRating.again,
          now: now.add(const Duration(days: 10)),
        );
      }
      expect(item.repetitions, 0);
      expect(item.intervalDays, 1);
      expect(item.easeFactor, Sm2Scheduler.minEaseFactor);
    });

    test('dueToday sorts oldest due date first then surahId', () {
      final now = DateTime(2026, 12, 26);
      final items = <SurahReviewItem>[
        SurahReviewItem(
          surahId: 18,
          repetitions: 1,
          intervalDays: 1,
          easeFactor: 2.5,
          nextReviewDate: DateTime(2026, 12, 26),
        ),
        SurahReviewItem(
          surahId: 2,
          repetitions: 1,
          intervalDays: 1,
          easeFactor: 2.5,
          nextReviewDate: DateTime(2026, 12, 24),
        ),
        SurahReviewItem(
          surahId: 36,
          repetitions: 2,
          intervalDays: 6,
          easeFactor: 2.5,
          nextReviewDate: DateTime(2026, 12, 29),
        ),
      ];
      final due = Sm2Scheduler.dueToday(items, now);
      expect(due.map((e) => e.surahId).toList(), <int>[2, 18]);
    });
  });

  group('Mutashabihat Index & Word Diff', () {
    test(
      'bundled mutashabihat_index.json has >= 1500 ayahs & authentic links',
      () {
        final raw = File('assets/data/mutashabihat_index.json')
            .readAsStringSync();
        final decoded = jsonDecode(raw) as Map<String, dynamic>;
        final index = MutashabihatIndex.fromJson(decoded);
        expect(index.indexedAyahCount, greaterThanOrEqualTo(1500));
        expect(index.hasMatches(2, 3), isTrue);
        final matches = index.matchesFor(2, 3);
        expect(matches, isNotEmpty);
        expect(matches.every((m) => m.key != '2:3'), isTrue);
      },
    );

    test('computeWordDiff highlights differing words ignoring tashkeel', () {
      final diff = MutashabihatIndex.computeWordDiff(
        'وَمِمَّا رَزَقْنَاهُمْ يُنْفِقُونَ',
        'ومما رزقناهم ينفقون هم',
      );
      expect(diff.sourceTokens.every((t) => !t.isDifferent), isTrue);
      expect(diff.targetTokens.last.text, 'هم');
      expect(diff.targetTokens.last.isDifferent, isTrue);
    });
  });

  group('Tadabbur Notes & Backup/Restore Integration', () {
    test(
      'CRUD, normalized search, tag filtering, and plain-text export',
      () async {
        SharedPreferences.setMockInitialValues(<String, Object>{});
        final prefs = await SharedPreferences.getInstance();
        final repo = TadabburRepository(prefs);

        final n1 = TadabburNote(
          id: 't1',
          riwayah: QuranRiwayah.hafs,
          surahId: 2,
          surahNameAr: 'البقرة',
          ayahNumber: 2,
          pageNumber: 2,
          content: 'الهدايةُ للمتقينَ الذين يعملون بأوامر الله',
          tags: const ['هداية', 'عمل'],
          createdAt: DateTime(2026, 12, 25),
          updatedAt: DateTime(2026, 12, 25),
        );
        final n2 = TadabburNote(
          id: 't2',
          riwayah: QuranRiwayah.warsh,
          surahId: 18,
          surahNameAr: 'الكهف',
          ayahNumber: 10,
          pageNumber: 294,
          content: 'دعاء الفتية بالرحمة والرشد',
          tags: const ['دعاء'],
          createdAt: DateTime(2026, 12, 26),
          updatedAt: DateTime(2026, 12, 26),
        );
        await repo.saveAll([n1, n2]);
        final loaded = repo.loadAll();
        expect(loaded.length, 2);

        // Search without tashkeel or hamza variations.
        final byQuery = TadabburNote.filter(loaded, query: 'الهدايه');
        expect(byQuery.length, 1);
        expect(byQuery.first.id, 't1');

        final byTag = TadabburNote.filter(loaded, tag: 'دعاء');
        expect(byTag.length, 1);
        expect(byTag.first.id, 't2');

        final exported = TadabburNote.exportAsPlainText(loaded);
        expect(exported, contains('دفتر التدبر'));
        expect(exported, contains('البقرة'));
        expect(exported, contains('الكهف'));
      },
    );

    test('SM-2 state, Tadabbur notes, and translation prefs round-trip via BackupService', () async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final prefs = await SharedPreferences.getInstance();
      final db = AppDatabase(NativeDatabase.memory());
      addTearDown(db.close);

      await MemorizationRepository(prefs)
          .saveItems({1: SurahReviewItem.initial(1, DateTime(2026, 12, 26))});
      await TadabburRepository(prefs).saveAll([
        TadabburNote(
          id: 'td_backup_1',
          riwayah: QuranRiwayah.hafs,
          surahId: 1,
          surahNameAr: 'الفاتحة',
          ayahNumber: 5,
          pageNumber: 1,
          content: 'إخلاص العبادة والاستعانة بالله',
          tags: const ['تدبر'],
          createdAt: DateTime(2026, 12, 26),
          updatedAt: DateTime(2026, 12, 26),
        ),
      ]);
      await prefs.setString('quran_active_translation_id', 'fr_hamidullah');
      await prefs.setBool('quran_show_translation_below', true);

      final service = BackupService(db: db, prefs: prefs);
      final exportRes = await service.exportJson(
        exportedAt: DateTime(2026, 12, 26),
      );
      expect(exportRes.isSuccess, isTrue);
      final envelope = BackupCodec.decodeAndValidate(exportRes.valueOrNull!);
      expect(envelope.isSuccess, isTrue);

      await prefs.clear();
      final restoreRes = await service.restore(envelope.valueOrNull!);
      expect(restoreRes.isSuccess, isTrue);

      expect(MemorizationRepository(prefs).loadItems().containsKey(1), isTrue);
      expect(TadabburRepository(prefs).loadAll().single.id, 'td_backup_1');
      expect(prefs.getString('quran_active_translation_id'), 'fr_hamidullah');
      expect(prefs.getBool('quran_show_translation_below'), isTrue);
    });
  });

  group('Recitation Recorder (mocked bridge & Audio Focus)', () {
    test('handles permission denial gracefully without crashing', () async {
      final fakeService = _FakeRecorderService()..permissionGranted = false;
      final mockAudio = _MockQuranAudioHandler();
      when(mockAudio.pause).thenAnswer((_) async {});
      when(mockAudio.dispose).thenAnswer((_) async {});

      final container = ProviderContainer(
        overrides: [
          recitationRecorderServiceProvider.overrideWithValue(fakeService),
          quranAudioHandlerProvider.overrideWithValue(mockAudio),
        ],
      );
      addTearDown(container.dispose);

      final started = await container
          .read(recitationRecorderProvider.notifier)
          .startRecording(
            surahId: 1,
            surahNameAr: 'الفاتحة',
            ayahNumber: 1,
            pageNumber: 1,
          );
      expect(started, isFalse);
      expect(
        container.read(recitationRecorderProvider).status,
        RecorderStatus.permissionDenied,
      );
      expect(fakeService.started, isFalse);
      verifyNever(mockAudio.pause);
    });

    test(
      'pauses QuranAudioHandler on record & playback, saves & deletes clip',
      () async {
        final fakeService = _FakeRecorderService()..permissionGranted = true;
        final mockAudio = _MockQuranAudioHandler();
        when(mockAudio.pause).thenAnswer((_) async {});
        when(mockAudio.dispose).thenAnswer((_) async {});

        final container = ProviderContainer(
          overrides: [
            recitationRecorderServiceProvider.overrideWithValue(fakeService),
            quranAudioHandlerProvider.overrideWithValue(mockAudio),
          ],
        );
        addTearDown(container.dispose);

        final notifier = container.read(recitationRecorderProvider.notifier);
        final started = await notifier.startRecording(
          surahId: 1,
          surahNameAr: 'الفاتحة',
          ayahNumber: 2,
          pageNumber: 1,
        );
        expect(started, isTrue);
        verify(mockAudio.pause).called(1);

        final saved = await notifier.stopRecording();
        expect(saved, isNotNull);
        expect(container.read(recitationRecorderProvider).recordings.length, 1);

        await notifier.playRecording(saved!.id);
        verify(mockAudio.pause).called(1);
        expect(
          container.read(recitationRecorderProvider).status,
          RecorderStatus.playing,
        );

        fakeService.onComplete?.call(saved.id);
        expect(
          container.read(recitationRecorderProvider).status,
          RecorderStatus.idle,
        );

        await notifier.deleteRecording(saved.id);
        expect(fakeService.deleteCount, 1);
        expect(container.read(recitationRecorderProvider).recordings, isEmpty);
      },
    );
  });

  group('Gharib al-Quran, Asbab al-Nuzul & EN/FR Translation Cache', () {
    test(
      'offline gharib_quran.json & asbab_nuzul.json are clean and non-empty',
      () {
        final gharibRaw = File('assets/data/gharib_quran.json')
            .readAsStringSync();
        final gharibEntries =
            (jsonDecode(gharibRaw) as Map<String, dynamic>)['entries']
                as Map<String, dynamic>;
        expect(gharibEntries.length, greaterThanOrEqualTo(3600));
        final parsed22 = GharibEntry.parseTerms(gharibEntries['2:2'] as String);
        expect(parsed22, isNotEmpty);
        expect(parsed22.first.term, isNotEmpty);
        expect(parsed22.first.meaning, isNotEmpty);

        final asbabRaw = File('assets/data/asbab_nuzul.json')
            .readAsStringSync();
        final asbabEntries =
            (jsonDecode(asbabRaw) as Map<String, dynamic>)['entries']
                as Map<String, dynamic>;
        expect(asbabEntries.length, greaterThanOrEqualTo(490));
        final sample = asbabEntries['2:2'] as String;
        expect(sample, isNotEmpty);
        expect(sample, isNot(contains('<p>')));
        expect(sample, isNot(contains('<br>')));
      },
    );

    test('TranslationCacheManager downloads atomically, handles offline failure, and deletes', () async {
      final tempDir = await Directory.systemTemp.createTemp('wird_tr_test_');
      addTearDown(() async {
        if (tempDir.existsSync()) {
          await tempDir.delete(recursive: true);
        }
      });

      final mockClient = _MockDioClient();
      final mockDio = _MockDio();
      when(() => mockClient.raw).thenReturn(mockDio);

      // Build valid 114-surah / 6236-ayah payload using real quran_seed counts.
      final seed = jsonDecode(
        File('assets/data/quran_seed.json').readAsStringSync(),
      ) as Map<String, dynamic>;
      final seedSurahs = (seed['surahs'] as List<dynamic>)
          .cast<Map<String, dynamic>>();
      final fakeSurahs = [
        for (final s in seedSurahs)
          <String, dynamic>{
            'number': s['id'],
            'ayahs': [
              for (var a = 1; a <= (s['count'] as int); a++)
                <String, dynamic>{
                  'numberInSurah': a,
                  'text': 'Test translation ${s['id']}:$a',
                },
            ],
          },
      ];
      final validPayload = jsonEncode({
        'data': {'surahs': fakeSurahs},
      });

      final manager = TranslationCacheManager(
        dioClient: mockClient,
        baseDirectoryProvider: () async => tempDir,
      );

      // Simulate offline failure first — no stray .part left behind.
      when(
        () => mockDio.get<String>(
          any(),
          cancelToken: any(named: 'cancelToken'),
          options: any(named: 'options'),
          onReceiveProgress: any(named: 'onReceiveProgress'),
        ),
      ).thenThrow(
        DioException(
          requestOptions: RequestOptions(
            path: TranslationEdition.englishSahih.downloadUrl,
          ),
          type: DioExceptionType.connectionError,
        ),
      );
      final failRes = await manager.downloadEdition(
        edition: TranslationEdition.englishSahih,
      );
      expect(failRes.isFailure, isTrue);
      expect(await manager.isDownloaded('en_sahih'), isFalse);
      final partFile = File('${tempDir.path}/wird_translations/en_sahih.part');
      expect(partFile.existsSync(), isFalse);

      // Now simulate valid HTTP 200 payload.
      when(
        () => mockDio.get<String>(
          any(),
          cancelToken: any(named: 'cancelToken'),
          options: any(named: 'options'),
          onReceiveProgress: any(named: 'onReceiveProgress'),
        ),
      ).thenAnswer(
        (_) async => Response<String>(
          data: validPayload,
          statusCode: 200,
          requestOptions: RequestOptions(
            path: TranslationEdition.englishSahih.downloadUrl,
          ),
        ),
      );
      final okRes = await manager.downloadEdition(
        edition: TranslationEdition.englishSahih,
      );
      expect(okRes.isSuccess, isTrue);
      expect(await manager.isDownloaded('en_sahih'), isTrue);
      expect(
        await manager.getVerseTranslation(
          editionId: 'en_sahih',
          surahId: 2,
          ayahNumber: 2,
        ),
        'Test translation 2:2',
      );

      await manager.deleteEdition('en_sahih');
      expect(await manager.isDownloaded('en_sahih'), isFalse);
    });
  });

  group('360x640 max font scale zero-overflow widget tests', () {
    Future<void> pumpCompact(
      WidgetTester tester,
      Widget child, {
      List<dynamic> overrides = const [],
    }) async {
      tester.view.physicalSize = const Size(360, 640);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      SharedPreferences.setMockInitialValues(<String, Object>{});
      final prefs = await SharedPreferences.getInstance();
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            sharedPreferencesProvider.overrideWithValue(prefs),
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

    testWidgets('MemorizationReviewScreen renders without overflow', (
      tester,
    ) async {
      const surahs = <SurahInfo>[
        SurahInfo(
          id: 1,
          nameAr: 'الفاتحة',
          nameTranslit: 'Al-Fatihah',
          revelationType: 'meccan',
          ayahCount: 7,
          startPage: 1,
        ),
      ];
      const juz = <JuzSummary>[
        JuzSummary(
          juzNumber: 1,
          startPage: 1,
          startSurahId: 1,
          startSurahNameAr: 'الفاتحة',
          startAyahNumber: 1,
        ),
      ];
      await pumpCompact(
        tester,
        const MemorizationReviewScreen(),
        overrides: [
          surahsProvider.overrideWith((_) async => surahs),
          juzListProvider.overrideWith((_) async => juz),
        ],
      );
      expect(find.text('المراجعة الذكية للحفظ'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('TadabburScreen renders notes without overflow', (
      tester,
    ) async {
      await pumpCompact(tester, const TadabburScreen());
      expect(find.text('دفتر التدبر'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('RecitationRecorderSheet renders without overflow', (
      tester,
    ) async {
      final fakeService = _FakeRecorderService();
      await pumpCompact(
        tester,
        Builder(
          builder: (context) => Scaffold(
            body: ElevatedButton(
              onPressed: () => showRecitationRecorderSheet(
                context,
                surahId: 2,
                surahNameAr: 'البقرة',
                ayahNumber: 2,
                pageNumber: 2,
              ),
              child: const Text('open'),
            ),
          ),
        ),
        overrides: [
          recitationRecorderServiceProvider.overrideWithValue(fakeService),
        ],
      );
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      expect(find.text('المسجل الصوتي لتصحيح التلاوة'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('MutashabihatSheet renders diff without overflow', (
      tester,
    ) async {
      final mockRepo = _MockQuranRepository();
      when(
        () => mockRepo.getSurahAyahs(31),
      ).thenAnswer((_) async => const Success<List<AyahEntry>>([similarAyah]));
      const fakeIndex = MutashabihatIndex(
        byAyahKey: {
          '2:2': [MutashabihatMatchRef(surahId: 31, ayahNumber: 4, score: 3)],
        },
      );
      await pumpCompact(
        tester,
        Builder(
          builder: (context) => Scaffold(
            body: ElevatedButton(
              onPressed: () => showMutashabihatSheet(context, sampleAyah),
              child: const Text('open'),
            ),
          ),
        ),
        overrides: [
          quranRepositoryProvider.overrideWithValue(mockRepo),
          mutashabihatIndexProvider.overrideWith((_) async => fakeIndex),
        ],
      );
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      expect(find.text('إظهار الفروق'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('4-tab Ayah Detail Sheet renders all tabs without overflow', (
      tester,
    ) async {
      await pumpCompact(
        tester,
        Builder(
          builder: (context) => Scaffold(
            body: ElevatedButton(
              onPressed: () => showTafsirSheet(context, sampleAyah),
              child: const Text('open'),
            ),
          ),
        ),
        overrides: [
          tafsirStatusesProvider.overrideWith((_) async => const []),
          verseTafsirProvider.overrideWith(
            (_, _) async => const TafsirVerse(
              edition: TafsirEdition.muyassar,
              surahId: 2,
              ayahNumber: 2,
              text: 'ذلك القرآن العظيم لا شك فيه.',
            ),
          ),
          verseGharibProvider.overrideWith(
            (_, _) async => const GharibEntry(
              surahId: 2,
              ayahNumber: 2,
              rawText: 'لاريب فيه : لا شك',
              terms: [GharibTerm(term: 'لاريب فيه', meaning: 'لا شك')],
            ),
          ),
          verseAsbabProvider.overrideWith(
            (_, _) async => const AsbabNuzulEntry(
              surahId: 2,
              ayahNumber: 2,
              text: 'نص تجريبي لأسباب النزول.',
              sourceAr: 'أسباب النزول للإمام الواحدي',
            ),
          ),
          translationStatusesProvider.overrideWith((_) async => const []),
        ],
      );
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      expect(find.text('التفسير'), findsOneWidget);
      expect(find.text('غريب القرآن'), findsOneWidget);
      expect(find.text('أسباب النزول'), findsOneWidget);
      expect(find.text('الترجمة'), findsOneWidget);

      await tester.ensureVisible(find.text('غريب القرآن'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('غريب القرآن'));
      await tester.pumpAndSettle();
      expect(find.text('لاريب فيه'), findsOneWidget);

      await tester.ensureVisible(find.text('أسباب النزول'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('أسباب النزول'));
      await tester.pumpAndSettle();
      expect(find.text('أسباب النزول للإمام الواحدي'), findsOneWidget);

      await tester.ensureVisible(find.text('الترجمة'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('الترجمة'));
      await tester.pumpAndSettle();
      expect(find.text('تحميل الترجمة للعمل Offline'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });
}
