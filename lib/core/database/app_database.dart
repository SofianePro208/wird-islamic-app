import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';

import '../constants/app_constants.dart';
import 'tables.dart';

part 'app_database.g.dart';

/// Central offline-first SQLite database for Wird (وِرد).
///
/// Includes normalized FTS5 virtual table (`ayahs_fts`) for instant,
/// diacritic-insensitive Quran search populated from Phase 3 onward.
@DriftDatabase(
  tables: [
    Surahs,
    Ayahs,
    AyahBookmarks,
    TafsirEntries,
    AdhkarCategories,
    AdhkarItems,
    TasbihCounters,
    IslamicEventReminders,
  ],
)
class AppDatabase extends _$AppDatabase {
  AppDatabase([QueryExecutor? executor])
    : super(executor ?? driftDatabase(name: AppConstants.databaseName));

  @override
  int get schemaVersion => 2;

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onCreate: (m) async {
      await m.createAll();
      await customStatement(
        'CREATE VIRTUAL TABLE IF NOT EXISTS ayahs_fts '
        'USING fts5(text_normalized, content=ayahs, content_rowid=id);',
      );
      await customStatement(
        'CREATE INDEX IF NOT EXISTS idx_ayahs_page ON ayahs(page_number);',
      );
      await customStatement(
        'CREATE INDEX IF NOT EXISTS idx_ayahs_juz ON ayahs(juz_number);',
      );
      await customStatement(
        'CREATE INDEX IF NOT EXISTS idx_ayahs_hizb ON ayahs(hizb_quarter);',
      );
      await customStatement(
        'CREATE INDEX IF NOT EXISTS idx_tafsir_lookup '
        'ON tafsir_entries(edition_slug, surah_id, ayah_number);',
      );
      await customStatement(
        'CREATE INDEX IF NOT EXISTS idx_adhkar_category '
        'ON adhkar_items(category_id, sort_order);',
      );
    },
    onUpgrade: (m, from, to) async {
      if (from < 2) {
        await m.addColumn(ayahs, ayahs.textSimpleClean);
        await customStatement(
          'CREATE INDEX IF NOT EXISTS idx_ayahs_hizb ON ayahs(hizb_quarter);',
        );
      }
    },
    beforeOpen: (details) async {
      await customStatement('PRAGMA foreign_keys = ON;');
    },
  );
}
