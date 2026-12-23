import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wird/core/database/app_database.dart';
import 'package:wird/features/quran/data/drift_quran_repository.dart';
import 'package:wird/features/quran/domain/quran_entities.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late AppDatabase db;
  late DriftQuranRepository repo;

  setUp(() async {
    db = AppDatabase(NativeDatabase.memory());
    repo = DriftQuranRepository(db: db);
    final seedResult = await repo.ensureSeeded();
    expect(
      seedResult.isSuccess,
      isTrue,
      reason:
          '${seedResult.failureOrNull} | cause: ${seedResult.failureOrNull?.cause}',
    );
  });

  tearDown(() async {
    await db.close();
  });

  test('verifies exact Tanzil v1.1 counts: 114 surahs, 6236 ayahs, 604 pages, 30 juz, 60 hizbs, 15 sajdahs', () async {
    final statsResult = await repo.getIntegrityStats();
    expect(statsResult.isSuccess, isTrue);
    final stats = statsResult.valueOrNull!;

    expect(stats.surahCount, 114);
    expect(stats.ayahCount, 6236);
    expect(stats.pageCount, 604);
    expect(stats.juzCount, 30);
    expect(stats.hizbCount, 60);
    expect(stats.sajdahCount, 15);

    final surahs = (await repo.getSurahs()).valueOrNull!;
    expect(surahs, hasLength(114));

    final juzList = (await repo.getJuzList()).valueOrNull!;
    expect(juzList, hasLength(30));

    final hizbList = (await repo.getHizbList()).valueOrNull!;
    expect(hizbList, hasLength(60));
  });

  test('verifies exact Basmalah rules across Fatiha (1), Tawbah (9), and Surahs 2..114 incl. 95 & 97', () async {
    expect(QuranConstants.showBasmalahHeader(1), isFalse);
    expect(QuranConstants.showBasmalahHeader(9), isFalse);
    for (var sid = 2; sid <= 114; sid++) {
      if (sid == 9) {
        continue;
      }
      expect(QuranConstants.showBasmalahHeader(sid), isTrue);
    }

    // Surah 1 Ayah 1 IS Basmalah verbatim.
    final fatiha = (await repo.getSurahAyahs(1)).valueOrNull!;
    expect(fatiha, hasLength(7));
    expect(fatiha.first.textUthmani, QuranConstants.basmalahUthmani);
    expect(fatiha.first.textSimpleClean, 'بسم الله الرحمن الرحيم');

    // Surah 9 (At-Tawbah) has NO Basmalah anywhere in Ayah 1.
    final tawbah = (await repo.getSurahAyahs(9)).valueOrNull!;
    expect(tawbah.first.textSimpleClean.startsWith('بسم الله'), isFalse);

    // Every other surah has Basmalah stripped cleanly from Ayah 1 (no duplicates),
    // including Surahs 95 and 97 where Tanzil v1.1 uses a shadda on the initial Ba.
    for (var sid = 2; sid <= 114; sid++) {
      if (sid == 9) {
        continue;
      }
      final ayahs = (await repo.getSurahAyahs(sid)).valueOrNull!;
      final first = ayahs.first;
      expect(
        first.textSimpleClean.startsWith('بسم الله الرحمن الرحيم'),
        isFalse,
        reason: 'Duplicate Simple Basmalah found in Surah $sid:1',
      );
      expect(
        first.textUthmani.startsWith('بِسْمِ ٱللَّهِ ٱلرَّحْمَٰنِ ٱلرَّحِيمِ'),
        isFalse,
        reason: 'Duplicate Uthmani Basmalah found in Surah $sid:1',
      );
      expect(
        first.textUthmani.startsWith('بِّسْمِ ٱللَّهِ ٱلرَّحْمَٰنِ ٱلرَّحِيمِ'),
        isFalse,
        reason: 'Duplicate shadda Uthmani Basmalah found in Surah $sid:1',
      );
    }
  });

  test('FTS5 search finds الصلاة, الكتاب, الرحمن, and multi-word queries regardless of Uthmani spelling', () async {
    final salahWithTaMarbuta = (await repo.searchAyahs('الصلاة')).valueOrNull!;
    final salahWithHa = (await repo.searchAyahs('الصلاه')).valueOrNull!;
    expect(salahWithTaMarbuta, isNotEmpty);
    expect(salahWithTaMarbuta.length, salahWithHa.length);

    final kitabHits = (await repo.searchAyahs('الكتاب')).valueOrNull!;
    expect(kitabHits, isNotEmpty);
    expect(kitabHits.any((h) => h.surahId == 2 && h.ayahNumber == 2), isTrue);

    final rahmanHits = (await repo.searchAyahs('الرحمن')).valueOrNull!;
    expect(rahmanHits, isNotEmpty);
    expect(rahmanHits.any((h) => h.surahId == 1 && h.ayahNumber == 1), isTrue);
    expect(rahmanHits.any((h) => h.surahId == 55 && h.ayahNumber == 1), isTrue);

    final multiWord = (await repo.searchAyahs('أقيموا الصَّلَاةَ'))
        .valueOrNull!;
    expect(multiWord, isNotEmpty);

    // Malformed FTS5 syntax characters never throw or crash.
    final weird = await repo.searchAyahs('"()***:;');
    expect(weird.isSuccess, isTrue);
    expect(weird.valueOrNull, isEmpty);
  });

  test('supports bookmark save, update, watch stream, delete, and idempotent re-seeding', () async {
    final saveRes = await repo.saveBookmark(
      surahId: 2,
      ayahNumber: 255,
      pageNumber: 42,
      colorHex: BookmarkColorOption.gold.argb,
      note: 'آية الكرسي',
    );
    expect(saveRes.isSuccess, isTrue);

    var list = await repo.watchBookmarks().first;
    expect(list, hasLength(1));
    expect(list.first.note, 'آية الكرسي');
    expect(list.first.pageNumber, 42);

    // Update existing bookmark.
    await repo.saveBookmark(
      surahId: 2,
      ayahNumber: 255,
      pageNumber: 42,
      colorHex: BookmarkColorOption.emerald.argb,
      note: 'للمراجعة اليومية',
    );
    list = await repo.watchBookmarks().first;
    expect(list, hasLength(1));
    expect(list.first.note, 'للمراجعة اليومية');
    expect(list.first.colorHex, BookmarkColorOption.emerald.argb);

    // Re-seeding is idempotent and preserves user bookmarks.
    final reseed = await repo.ensureSeeded();
    expect(reseed.isSuccess, isTrue);
    list = await repo.watchBookmarks().first;
    expect(list, hasLength(1));

    await repo.deleteBookmark(list.first.id);
    list = await repo.watchBookmarks().first;
    expect(list, isEmpty);
  });

  test('page 187 starts Surah At-Tawbah without Basmalah header and page 604 ends with An-Nas', () async {
    final page187 = (await repo.getPage(187)).valueOrNull!;
    expect(page187.surahHeaders.containsKey(9), isTrue);
    expect(QuranConstants.showBasmalahHeader(9), isFalse);

    final page604 = (await repo.getPage(604)).valueOrNull!;
    expect(page604.ayahs.last.surahId, 114);
    expect(page604.ayahs.last.ayahNumber, 6);
  });
}
