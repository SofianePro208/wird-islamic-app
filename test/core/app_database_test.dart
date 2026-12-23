import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wird/core/database/app_database.dart';
import 'package:wird/core/utils/arabic_normalizer.dart';

void main() {
  late AppDatabase db;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
  });

  tearDown(() async {
    await db.close();
  });

  test(
    'creates schema with foreign keys and supports FTS5 Quran search',
    () async {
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

      const text = 'ٱلْحَمْدُ لِلَّهِ رَبِّ ٱلْعَٰلَمِينَ';
      final normalized = ArabicNormalizer.normalizeForSearch(text);
      final rowId = await db
          .into(db.ayahs)
          .insert(
            AyahsCompanion.insert(
              surahId: 1,
              ayahNumber: 2,
              pageNumber: 1,
              juzNumber: 1,
              hizbQuarter: 1,
              textUthmani: text,
              textNormalized: normalized,
            ),
          );

      await db.customStatement(
        'INSERT INTO ayahs_fts(rowid, text_normalized) VALUES (?, ?);',
        [rowId, normalized],
      );

      final matches = await db
          .customSelect(
            'SELECT a.text_uthmani FROM ayahs_fts f '
            'JOIN ayahs a ON a.id = f.rowid '
            'WHERE ayahs_fts MATCH ?;',
            variables: [const Variable<String>('الحمد')],
          )
          .get();

      expect(matches, hasLength(1));
      expect(matches.first.read<String>('text_uthmani'), text);
    },
  );
}
