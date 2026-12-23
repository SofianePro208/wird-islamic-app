import 'dart:io';

import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../constants/app_constants.dart';
import 'tables.dart';

part 'app_database.g.dart';

/// Active full-text search backend chosen dynamically based on the device's
/// compiled SQLite modules (`FTS5` -> `FTS4` -> indexed `LIKE` fallback).
enum QuranSearchIndexMode { fts5, fts4, likeFallback }

/// Central offline-first SQLite database for Wird (وِرد).
///
/// Automatically detects whether SQLite supports `FTS5`, degrades cleanly to
/// `FTS4`, or falls back to indexed `LIKE` search so Quran initialization never
/// fails on devices lacking optional virtual-table modules.
@DriftDatabase(
  tables: [
    Surahs,
    Ayahs,
    WarshAyahs,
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
    : _usesLocalFile = executor == null,
      super(executor ?? driftDatabase(name: AppConstants.databaseName));

  final bool _usesLocalFile;
  QuranSearchIndexMode _searchIndexMode = QuranSearchIndexMode.likeFallback;
  QuranSearchIndexMode _warshSearchIndexMode =
      QuranSearchIndexMode.likeFallback;

  /// Whether this instance is backed by the on-device SQLite file rather than
  /// an injected test executor (such as `NativeDatabase.memory()`).
  bool get usesLocalFile => _usesLocalFile;

  /// Currently active search backend for Hafs Quran ayahs.
  QuranSearchIndexMode get searchIndexMode => _searchIndexMode;

  /// Currently active search backend for Warsh Quran ayahs.
  QuranSearchIndexMode get warshSearchIndexMode => _warshSearchIndexMode;

  @override
  int get schemaVersion => 3;

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onCreate: (m) async {
      await m.createAll();
      await _ensureStandardIndexes();
      await ensureQuranSearchIndex();
      await ensureWarshSearchIndex();
    },
    onUpgrade: (m, from, to) async {
      if (from < 2) {
        await m.addColumn(ayahs, ayahs.textSimpleClean);
      }
      if (from < 3) {
        await m.createTable(warshAyahs);
        await _migrateBookmarksToRiwayah();
      }
      await _ensureStandardIndexes();
      await ensureQuranSearchIndex();
      await ensureWarshSearchIndex();
    },
    beforeOpen: (details) async {
      await customStatement('PRAGMA foreign_keys = ON;');
      await _ensureStandardIndexes();
      await _detectExistingSearchIndex();
    },
  );

  /// Safely rebuilds `ayah_bookmarks` preserving every v2 bookmark as `'hafs'`
  /// under the new `UNIQUE(riwayah, surah_id, ayah_number)` constraint.
  Future<void> _migrateBookmarksToRiwayah() async {
    await customStatement(
      'ALTER TABLE ayah_bookmarks RENAME TO _ayah_bookmarks_old;',
    );
    await customStatement('''
      CREATE TABLE ayah_bookmarks (
        id INTEGER NOT NULL PRIMARY KEY AUTOINCREMENT,
        riwayah TEXT NOT NULL DEFAULT 'hafs',
        surah_id INTEGER NOT NULL REFERENCES surahs (id),
        ayah_number INTEGER NOT NULL,
        page_number INTEGER NOT NULL,
        color_hex INTEGER NOT NULL DEFAULT 4279196749,
        note TEXT NOT NULL DEFAULT '',
        created_at INTEGER NOT NULL DEFAULT (CAST(strftime('%s', CURRENT_TIMESTAMP) AS INTEGER)),
        UNIQUE (riwayah, surah_id, ayah_number)
      );
    ''');
    await customStatement('''
      INSERT INTO ayah_bookmarks (id, riwayah, surah_id, ayah_number, page_number, color_hex, note, created_at)
      SELECT id, 'hafs', surah_id, ayah_number, page_number, color_hex, note, created_at
      FROM _ayah_bookmarks_old;
    ''');
    await customStatement('DROP TABLE _ayah_bookmarks_old;');
  }

  Future<void> _ensureStandardIndexes() async {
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
      'CREATE INDEX IF NOT EXISTS idx_ayahs_normalized ON ayahs(text_normalized);',
    );
    await customStatement(
      'CREATE INDEX IF NOT EXISTS idx_warsh_page ON warsh_ayahs(page_number);',
    );
    await customStatement(
      'CREATE INDEX IF NOT EXISTS idx_warsh_juz ON warsh_ayahs(juz_number);',
    );
    await customStatement(
      'CREATE INDEX IF NOT EXISTS idx_warsh_hizb ON warsh_ayahs(hizb_quarter);',
    );
    await customStatement(
      'CREATE INDEX IF NOT EXISTS idx_warsh_normalized ON warsh_ayahs(text_normalized);',
    );
    await customStatement(
      'CREATE INDEX IF NOT EXISTS idx_tafsir_lookup '
      'ON tafsir_entries(edition_slug, surah_id, ayah_number);',
    );
    await customStatement(
      'CREATE INDEX IF NOT EXISTS idx_adhkar_category '
      'ON adhkar_items(category_id, sort_order);',
    );
  }

  Future<QuranSearchIndexMode?> _inspectFtsTable(String tableName) async {
    final rows = await customSelect(
      "SELECT sql FROM sqlite_master WHERE type = 'table' AND name = '$tableName';",
    ).get();
    if (rows.isEmpty) {
      return null;
    }
    final ddl = (rows.first.readNullable<String>('sql') ?? '').toLowerCase();
    if (ddl.contains('fts5')) {
      return QuranSearchIndexMode.fts5;
    }
    if (ddl.contains('fts4')) {
      return QuranSearchIndexMode.fts4;
    }
    return null;
  }

  Future<void> _detectExistingSearchIndex() async {
    try {
      _searchIndexMode =
          await _inspectFtsTable('ayahs_fts') ??
          QuranSearchIndexMode.likeFallback;
      _warshSearchIndexMode =
          await _inspectFtsTable('warsh_ayahs_fts') ??
          QuranSearchIndexMode.likeFallback;
    } on Object {
      _searchIndexMode = QuranSearchIndexMode.likeFallback;
      _warshSearchIndexMode = QuranSearchIndexMode.likeFallback;
    }
  }

  Future<QuranSearchIndexMode> _ensureFtsIndex({
    required String ftsTable,
    required String contentTable,
    required bool rebuild,
  }) async {
    await _ensureStandardIndexes();

    final existing = await _inspectFtsTable(ftsTable);
    if (existing != null) {
      if (!rebuild) {
        return existing;
      }
      try {
        await customStatement(
          "INSERT INTO $ftsTable($ftsTable) VALUES('rebuild');",
        );
        return existing;
      } on Object {
        await _safeDropFts(ftsTable);
      }
    }

    // Attempt 1: FTS5 (fastest prefix & phrase ranking).
    try {
      await customStatement(
        'CREATE VIRTUAL TABLE IF NOT EXISTS $ftsTable '
        'USING fts5(text_normalized, content=$contentTable, content_rowid=id);',
      );
      if (rebuild) {
        await customStatement(
          "INSERT INTO $ftsTable($ftsTable) VALUES('rebuild');",
        );
      }
      return QuranSearchIndexMode.fts5;
    } on Object {
      await _safeDropFts(ftsTable);
    }

    // Attempt 2: FTS4 (built into virtually all Android SQLite builds).
    try {
      await customStatement(
        'CREATE VIRTUAL TABLE IF NOT EXISTS $ftsTable '
        'USING fts4(text_normalized, content="$contentTable");',
      );
      if (rebuild) {
        await customStatement(
          "INSERT INTO $ftsTable($ftsTable) VALUES('rebuild');",
        );
      }
      return QuranSearchIndexMode.fts4;
    } on Object {
      await _safeDropFts(ftsTable);
    }

    // Attempt 3: Guaranteed safe fallback over indexed `text_normalized`.
    return QuranSearchIndexMode.likeFallback;
  }

  /// Ensures the best available Hafs Quran search index (`FTS5` -> `FTS4` ->
  /// indexed `LIKE`) and optionally rebuilds it after seeding `ayahs`.
  Future<QuranSearchIndexMode> ensureQuranSearchIndex({
    bool rebuild = false,
  }) async {
    _searchIndexMode = await _ensureFtsIndex(
      ftsTable: 'ayahs_fts',
      contentTable: 'ayahs',
      rebuild: rebuild,
    );
    return _searchIndexMode;
  }

  /// Ensures the best available Warsh Quran search index (`FTS5` -> `FTS4` ->
  /// indexed `LIKE`) independently from Hafs.
  Future<QuranSearchIndexMode> ensureWarshSearchIndex({
    bool rebuild = false,
  }) async {
    _warshSearchIndexMode = await _ensureFtsIndex(
      ftsTable: 'warsh_ayahs_fts',
      contentTable: 'warsh_ayahs',
      rebuild: rebuild,
    );
    return _warshSearchIndexMode;
  }

  Future<void> _safeDropFts(String tableName) async {
    try {
      await customStatement('DROP TABLE IF EXISTS $tableName;');
    } on Object {
      // Ignore drop errors when a virtual-table module is missing.
    }
  }

  /// Updates the cached mode when a runtime `MATCH` query degrades gracefully.
  void markSearchFallback() {
    _searchIndexMode = QuranSearchIndexMode.likeFallback;
  }

  /// Updates the cached Warsh search mode on runtime `MATCH` fallback.
  void markWarshSearchFallback() {
    _warshSearchIndexMode = QuranSearchIndexMode.likeFallback;
  }

  /// Deletes the local SQLite database file and WAL/SHM sidecars so a retry
  /// after corruption or a locked/incomplete file starts cleanly.
  static Future<void> deleteLocalDatabaseFiles() async {
    final dir = await getApplicationDocumentsDirectory();
    final basePath = p.join(dir.path, '${AppConstants.databaseName}.sqlite');
    for (final suffix in const ['', '-wal', '-shm', '-journal']) {
      final file = File('$basePath$suffix');
      if (file.existsSync()) {
        await file.delete();
      }
    }
  }
}
