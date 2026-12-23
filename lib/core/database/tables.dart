import 'package:drift/drift.dart';

/// Quran surah metadata (114 rows populated in Phase 3 from Tanzil v1.1).
class Surahs extends Table {
  IntColumn get id => integer()();
  TextColumn get nameAr => text()();
  TextColumn get nameTranslit => text()();
  TextColumn get revelationType => text()(); // 'meccan' or 'medinan'
  IntColumn get ayahCount => integer()();
  IntColumn get startPage => integer()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

/// Quran ayahs in verbatim Tanzil Uthmani script + normalized column for FTS5.
class Ayahs extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get surahId => integer().references(Surahs, #id)();
  IntColumn get ayahNumber => integer()();
  IntColumn get pageNumber => integer()();
  IntColumn get juzNumber => integer()();
  IntColumn get hizbQuarter => integer()();
  BoolColumn get isSajdah => boolean().withDefault(const Constant(false))();
  TextColumn get textUthmani => text()();
  TextColumn get textSimpleClean => text().withDefault(const Constant(''))();
  TextColumn get textNormalized => text()();

  @override
  List<Set<Column<Object>>> get uniqueKeys => [
    {surahId, ayahNumber},
  ];
}

/// Quran ayahs in official KFGQPC Warsh (Madani II, 6,214 ayahs) text plus
/// Hafs reference mapping (`hafsRefJson`) for safe Tafsir lookup.
class WarshAyahs extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get surahId => integer().references(Surahs, #id)();
  IntColumn get ayahNumber => integer()();
  IntColumn get pageNumber => integer()();
  IntColumn get juzNumber => integer()();
  IntColumn get hizbQuarter => integer()();
  BoolColumn get isSajdah => boolean().withDefault(const Constant(false))();
  TextColumn get textUthmani => text()();
  TextColumn get textSimpleClean => text().withDefault(const Constant(''))();
  TextColumn get textNormalized => text()();
  TextColumn get hafsRefJson => text().withDefault(const Constant('[]'))();

  @override
  List<Set<Column<Object>>> get uniqueKeys => [
    {surahId, ayahNumber},
  ];
}

/// Color-coded user bookmarks with optional personal notes, scoped per riwayah
/// so differing Hafs (6,236) and Warsh (6,214) ayah numbers never collide.
class AyahBookmarks extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get riwayah => text().withDefault(const Constant('hafs'))();
  IntColumn get surahId => integer().references(Surahs, #id)();
  IntColumn get ayahNumber => integer()();
  IntColumn get pageNumber => integer()();
  IntColumn get colorHex => integer().withDefault(const Constant(0xFF0F5C4D))();
  TextColumn get note => text().withDefault(const Constant(''))();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();

  @override
  List<Set<Column<Object>>> get uniqueKeys => [
    {riwayah, surahId, ayahNumber},
  ];
}

/// Offline-bundled (Al-Muyassar) and on-demand cached tafsir entries.
class TafsirEntries extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get editionSlug => text()();
  IntColumn get surahId => integer().references(Surahs, #id)();
  IntColumn get ayahNumber => integer()();
  TextColumn get content => text()();
  DateTimeColumn get cachedAt => dateTime().withDefault(currentDateAndTime)();

  @override
  List<Set<Column<Object>>> get uniqueKeys => [
    {editionSlug, surahId, ayahNumber},
  ];
}

/// Adhkar categories from Hisn Al-Muslim (bundled offline in Phase 6).
class AdhkarCategories extends Table {
  IntColumn get id => integer()();
  TextColumn get titleAr => text()();
  TextColumn get iconKey => text()();
  IntColumn get sortOrder => integer()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

/// Individual adhkar items with repeat targets and daily completion tracking.
class AdhkarItems extends Table {
  IntColumn get id => integer()();
  IntColumn get categoryId => integer().references(AdhkarCategories, #id)();
  TextColumn get contentAr => text()();
  TextColumn get referenceAr => text().withDefault(const Constant(''))();
  TextColumn get virtueAr => text().withDefault(const Constant(''))();
  IntColumn get targetCount => integer().withDefault(const Constant(1))();
  IntColumn get currentCount => integer().withDefault(const Constant(0))();
  TextColumn get lastUpdatedDate => text().nullable()(); // yyyy-MM-dd
  BoolColumn get isFavorite => boolean().withDefault(const Constant(false))();
  IntColumn get sortOrder => integer()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

/// Electronic Tasbih presets and persisted counts.
class TasbihCounters extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get titleAr => text()();
  IntColumn get target => integer().withDefault(const Constant(33))();
  IntColumn get currentCount => integer().withDefault(const Constant(0))();
  IntColumn get laps => integer().withDefault(const Constant(0))();
  IntColumn get todayCount => integer().withDefault(const Constant(0))();
  IntColumn get totalCount => integer().withDefault(const Constant(0))();
  TextColumn get lastUpdatedDate => text().nullable()(); // yyyy-MM-dd
  BoolColumn get isPreset => boolean().withDefault(const Constant(false))();
  IntColumn get sortOrder => integer().withDefault(const Constant(0))();
}

/// Saved notification preferences for Hijri occasions (Phase 6).
class IslamicEventReminders extends Table {
  TextColumn get eventKey => text()();
  BoolColumn get isEnabled => boolean().withDefault(const Constant(false))();
  IntColumn get notifyDaysBefore => integer().withDefault(const Constant(0))();

  @override
  Set<Column<Object>> get primaryKey => {eventKey};
}
