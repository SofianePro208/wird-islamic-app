import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:wird/core/database/app_database.dart';
import 'package:wird/core/network/dio_client.dart';
import 'package:wird/features/quran/data/drift_quran_repository.dart';
import 'package:wird/features/quran/data/drift_tafsir_repository.dart';
import 'package:wird/features/quran/domain/quran_entities.dart';
import 'package:wird/features/quran/domain/tafsir_entities.dart';

class _MockDioClient extends Mock implements DioClient {}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late AppDatabase db;
  late _MockDioClient mockDio;
  late DriftTafsirRepository repo;

  setUp(() async {
    db = AppDatabase(NativeDatabase.memory());
    mockDio = _MockDioClient();
    final quranRepo = DriftQuranRepository(db: db);
    final quranSeed = await quranRepo.ensureSeeded();
    expect(quranSeed.isSuccess, isTrue);

    repo = DriftTafsirRepository(db: db, dioClient: mockDio);
    final seedRes = await repo.ensureMuyassarSeeded();
    expect(
      seedRes.isSuccess,
      isTrue,
      reason: '${seedRes.failureOrNull?.cause}',
    );
  });

  tearDown(() async {
    await db.close();
  });

  test('offline Al-Muyassar contains all 6,236 ayahs with zero missing entries', () async {
    final countRes = await repo.getEntryCount(TafsirEdition.muyassar.slug);
    expect(countRes.valueOrNull, QuranConstants.totalAyahs);

    // Join against ayahs table to assert exact 1:1 coverage across every ayah.
    final missing = await db
        .customSelect(
          '''
      SELECT COUNT(*) AS missing_cnt
      FROM ayahs a
      LEFT JOIN tafsir_entries t
        ON t.edition_slug = ? AND t.surah_id = a.surah_id AND t.ayah_number = a.ayah_number
      WHERE t.id IS NULL OR TRIM(t.content) = '';
      ''',
          variables: [const Variable<String>('ar-muyassar-local')],
        )
        .getSingle();
    expect(missing.read<int>('missing_cnt'), 0);

    final fatiha1 = await repo.getVerseTafsir(
      editionSlug: TafsirEdition.muyassar.slug,
      surahId: 1,
      ayahNumber: 1,
    );
    final kursi = await repo.getVerseTafsir(
      editionSlug: TafsirEdition.muyassar.slug,
      surahId: 2,
      ayahNumber: 255,
    );
    final nas6 = await repo.getVerseTafsir(
      editionSlug: TafsirEdition.muyassar.slug,
      surahId: 114,
      ayahNumber: 6,
    );

    expect(fatiha1.valueOrNull?.text, isNotEmpty);
    expect(kursi.valueOrNull?.text, isNotEmpty);
    expect(nas6.valueOrNull?.text, isNotEmpty);
  });

  test('blocks deletion of bundled Al-Muyassar edition', () async {
    final result = await repo.deleteEdition(TafsirEdition.muyassar.slug);
    expect(result.isFailure, isTrue);
    expect(result.failureOrNull?.code, 'validation_error');

    final countRes = await repo.getEntryCount(TafsirEdition.muyassar.slug);
    expect(countRes.valueOrNull, QuranConstants.totalAyahs);
  });

  test(
    'handles offline error gracefully when downloading optional tafsir',
    () async {
      when(() => mockDio.hasNetworkConnection()).thenAnswer((_) async => false);

      final res = await repo.downloadEdition(
        edition: TafsirEdition.saadi,
        onProgress: (_, _) {},
      );
      expect(res.isFailure, isTrue);
      expect(res.failureOrNull?.code, 'network_no_connection');
    },
  );

  test('deletes optional downloaded tafsir entries cleanly', () async {
    await db
        .into(db.tafsirEntries)
        .insert(
          TafsirEntriesCompanion.insert(
            editionSlug: TafsirEdition.saadi.slug,
            surahId: 1,
            ayahNumber: 1,
            content: 'تفسير تجريبي لاختبار الحذف فقط',
          ),
        );
    expect((await repo.getEntryCount(TafsirEdition.saadi.slug)).valueOrNull, 1);

    final del = await repo.deleteEdition(TafsirEdition.saadi.slug);
    expect(del.isSuccess, isTrue);
    expect((await repo.getEntryCount(TafsirEdition.saadi.slug)).valueOrNull, 0);
  });
}
