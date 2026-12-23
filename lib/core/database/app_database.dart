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

  /// Whether this instance is backed by the on-device SQLite file rather than
  /// an injected test executor (such as `NativeDatabase.memory()`).
  bool get usesLocalFile => _usesLocalFile;

  /// Currently active search backend for Quran ayahs.
  QuranSearchIndexMode get searchIndexMode => _searchIndexMode;

  @override
  int get schemaVersion => 2;

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onCreate: (m) async {
      await m.createAll();
      await _ensureStandardIndexes();
      await ensureQuranSearchIndex();
    },
    onUpgrade: (m, from, to) async {
      if (from < 2) {
        await m.addColumn(ayahs, ayahs.textSimpleClean);
      }
      await _ensureStandardIndexes();
      await ensureQuranSearchIndex();
    },
    beforeOpen: (details) async {
      await customStatement('PRAGMA foreign_keys = ON;');
      await _ensureStandardIndexes();
      await _detectExistingSearchIndex();
    },
  );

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
      'CREATE INDEX IF NOT EXISTS idx_tafsir_lookup '
      'ON tafsir_entries(edition_slug, surah_id, ayah_number);',
    );
    await customStatement(
      'CREATE INDEX IF NOT EXISTS idx_adhkar_category '
      'ON adhkar_items(category_id, sort_order);',
    );
  }

  Future<QuranSearchIndexMode?> _inspectExistingFtsTable() async {
    final rows = await customSelect(
      "SELECT sql FROM sqlite_master WHERE type = 'table' AND name = 'ayahs_fts';",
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
          await _inspectExistingFtsTable() ?? QuranSearchIndexMode.likeFallback;
    } on Object {
      _searchIndexMode = QuranSearchIndexMode.likeFallback;
    }
  }

  /// Ensures the best available Quran search index (`FTS5` -> `FTS4` ->
  /// indexed `LIKE`) and optionally rebuilds it after seeding `ayahs`.
  Future<QuranSearchIndexMode> ensureQuranSearchIndex({
    bool rebuild = false,
  }) async {
    await _ensureStandardIndexes();

    final existing = await _inspectExistingFtsTable();
    if (existing != null) {
      if (!rebuild) {
        _searchIndexMode = existing;
        return existing;
      }
      try {
        await customStatement(
          "INSERT INTO ayahs_fts(ayahs_fts) VALUES('rebuild');",
        );
        _searchIndexMode = existing;
        return existing;
      } on Object {
        // Existing virtual table is unreadable/incompatible; recreate below.
        await _safeDropFts();
      }
    }

    // Attempt 1: FTS5 (fastest prefix & phrase ranking).
    try {
      await customStatement(
        'CREATE VIRTUAL TABLE IF NOT EXISTS ayahs_fts '
        'USING fts5(text_normalized, content=ayahs, content_rowid=id);',
      );
      if (rebuild) {
        await customStatement(
          "INSERT INTO ayahs_fts(ayahs_fts) VALUES('rebuild');",
        );
      }
      _searchIndexMode = QuranSearchIndexMode.fts5;
      return _searchIndexMode;
    } on Object {
      await _safeDropFts();
    }

    // Attempt 2: FTS4 (built into virtually all Android SQLite builds).
    try {
      await customStatement(
        'CREATE VIRTUAL TABLE IF NOT EXISTS ayahs_fts '
        'USING fts4(text_normalized, content="ayahs");',
      );
      if (rebuild) {
        await customStatement(
          "INSERT INTO ayahs_fts(ayahs_fts) VALUES('rebuild');",
        );
      }
      _searchIndexMode = QuranSearchIndexMode.fts4;
      return _searchIndexMode;
    } on Object {
      await _safeDropFts();
    }

    // Attempt 3: Guaranteed safe fallback over indexed `text_normalized`.
    _searchIndexMode = QuranSearchIndexMode.likeFallback;
    return _searchIndexMode;
  }

  /// Drops `ayahs_fts` silently if supported and marks fallback mode if needed.
  Future<void> _safeDropFts() async {
    try {
      await customStatement('DROP TABLE IF EXISTS ayahs_fts;');
    } on Object {
      // Ignore drop errors when a virtual-table module is missing.
    }
  }

  /// Updates the cached mode when a runtime `MATCH` query degrades gracefully.
  void markSearchFallback() {
    _searchIndexMode = QuranSearchIndexMode.likeFallback;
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
