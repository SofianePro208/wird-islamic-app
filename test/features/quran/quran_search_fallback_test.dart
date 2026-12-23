import 'package:drift/drift.dart' hide isNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wird/core/database/app_database.dart';
import 'package:wird/core/errors/failures.dart';
import 'package:wird/core/widgets/state_views.dart';
import 'package:wird/features/quran/data/drift_quran_repository.dart';
import 'package:wird/features/quran/domain/quran_entities.dart';
import 'package:wird/features/quran/presentation/quran_providers.dart';

/// Simulates Android SQLite builds that omit optional virtual-table modules
/// such as `fts5` (and optionally `fts4`) or fail `MATCH` queries at runtime.
class _MissingFtsInterceptor extends QueryInterceptor {
  _MissingFtsInterceptor({this.blockFts5 = false, this.blockFts4 = false});

  final bool blockFts5;
  final bool blockFts4;
  bool blockMatch = false;
  final List<String> executedStatements = <String>[];

  void _check(String statement) {
    executedStatements.add(statement);
    final lower = statement.toLowerCase();
    if (blockFts5 && lower.contains('using fts5')) {
      throw Exception('SqliteException(1): no such module: fts5');
    }
    if (blockFts4 && lower.contains('using fts4')) {
      throw Exception('SqliteException(1): no such module: fts4');
    }
    if (blockMatch && lower.contains(' match ')) {
      throw Exception('SqliteException(1): fts match unavailable');
    }
  }

  @override
  Future<bool> ensureOpen(QueryExecutor executor, QueryExecutorUser user) {
    return executor.ensureOpen(_InterceptingUser(user, this));
  }

  @override
  Future<void> runCustom(
    QueryExecutor executor,
    String statement,
    List<Object?> args,
  ) {
    _check(statement);
    return executor.runCustom(statement, args);
  }

  @override
  Future<List<Map<String, Object?>>> runSelect(
    QueryExecutor executor,
    String statement,
    List<Object?> args,
  ) {
    _check(statement);
    return executor.runSelect(statement, args);
  }
}

class _InterceptingUser extends QueryExecutorUser {
  _InterceptingUser(this._inner, this._interceptor);

  final QueryExecutorUser _inner;
  final QueryInterceptor _interceptor;

  @override
  int get schemaVersion => _inner.schemaVersion;

  @override
  Future<void> beforeOpen(QueryExecutor executor, OpeningDetails details) {
    return _inner.beforeOpen(executor.interceptWith(_interceptor), details);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('attempts FTS5 then FTS4 then indexed LIKE when FTS5 is unavailable and searches Arabic accurately', () async {
    final interceptor = _MissingFtsInterceptor(blockFts5: true);
    final db = AppDatabase(NativeDatabase.memory().interceptWith(interceptor));
    addTearDown(db.close);

    final repo = DriftQuranRepository(db: db);
    final seedResult = await repo.ensureSeeded();
    expect(
      seedResult.isSuccess,
      isTrue,
      reason: '${seedResult.failureOrNull?.cause}',
    );

    final compileOptions = await db
        .customSelect('PRAGMA compile_options;')
        .get();
    final hasFts4 = compileOptions.any(
      (row) => row.read<String>('compile_options').contains('ENABLE_FTS4'),
    );

    // Verify exact fallback order: FTS5 attempted first, then FTS4.
    final fts5Idx = interceptor.executedStatements.indexWhere(
      (s) => s.toLowerCase().contains('using fts5'),
    );
    final fts4Idx = interceptor.executedStatements.indexWhere(
      (s) => s.toLowerCase().contains('using fts4'),
    );
    expect(fts5Idx, greaterThanOrEqualTo(0));
    expect(fts4Idx, greaterThan(fts5Idx));

    // Bundled sqlite3 native hook compiles FTS5 only (no FTS4), so when FTS5
    // is blocked it degrades cleanly to likeFallback; on FTS4-enabled builds
    // it selects fts4 automatically.
    expect(
      db.searchIndexMode,
      hasFts4 ? QuranSearchIndexMode.fts4 : QuranSearchIndexMode.likeFallback,
    );

    final stats = (await repo.getIntegrityStats()).valueOrNull!;
    expect(stats.surahCount, QuranConstants.totalSurahs);
    expect(stats.ayahCount, QuranConstants.totalAyahs);

    final salahHits = (await repo.searchAyahs('الصلاة')).valueOrNull!;
    final salahHaHits = (await repo.searchAyahs('الصلاه')).valueOrNull!;
    expect(salahHits, isNotEmpty);
    expect(salahHits.length, salahHaHits.length);

    final kitabHits = (await repo.searchAyahs('الكتاب')).valueOrNull!;
    expect(kitabHits.any((h) => h.surahId == 2 && h.ayahNumber == 2), isTrue);

    final rahmanHits = (await repo.searchAyahs('الرحمن')).valueOrNull!;
    expect(rahmanHits.any((h) => h.surahId == 1 && h.ayahNumber == 1), isTrue);
    expect(rahmanHits.any((h) => h.surahId == 55 && h.ayahNumber == 1), isTrue);

    final multiWord = (await repo.searchAyahs('أقيموا الصَّلَاةَ'))
        .valueOrNull!;
    expect(multiWord, isNotEmpty);

    final weird = await repo.searchAyahs('"()***:;');
    expect(weird.isSuccess, isTrue);
    expect(weird.valueOrNull, isEmpty);
  });

  test('formats normalized FTS5 and FTS4 prefix queries safely', () {
    expect(
      DriftQuranRepository.buildFtsQuery('أقيموا الصَّلَاةَ"'),
      '"اقيموا"* "الصلاه"*',
    );
    expect(
      DriftQuranRepository.buildFts4Query('أقيموا الصَّلَاةَ"'),
      'اقيموا* الصلاه*',
    );
  });

  test('falls back cleanly to indexed LIKE search when both FTS5 and FTS4 are unavailable', () async {
    final db = AppDatabase(
      NativeDatabase.memory().interceptWith(
        _MissingFtsInterceptor(blockFts5: true, blockFts4: true),
      ),
    );
    addTearDown(db.close);

    final repo = DriftQuranRepository(db: db);
    final seedResult = await repo.ensureSeeded();
    expect(
      seedResult.isSuccess,
      isTrue,
      reason: '${seedResult.failureOrNull?.cause}',
    );
    expect(db.searchIndexMode, QuranSearchIndexMode.likeFallback);

    final stats = (await repo.getIntegrityStats()).valueOrNull!;
    expect(stats.surahCount, QuranConstants.totalSurahs);
    expect(stats.ayahCount, QuranConstants.totalAyahs);

    final salahHits = (await repo.searchAyahs('الصلاة')).valueOrNull!;
    final salahHaHits = (await repo.searchAyahs('الصلاه')).valueOrNull!;
    expect(salahHits, isNotEmpty);
    expect(salahHits.length, salahHaHits.length);

    final kitabHits = (await repo.searchAyahs('الكتاب')).valueOrNull!;
    expect(kitabHits.any((h) => h.surahId == 2 && h.ayahNumber == 2), isTrue);

    final rahmanHits = (await repo.searchAyahs('الرحمن')).valueOrNull!;
    expect(rahmanHits.any((h) => h.surahId == 55 && h.ayahNumber == 1), isTrue);

    final multiWord = (await repo.searchAyahs('أقيموا الصَّلَاةَ'))
        .valueOrNull!;
    expect(multiWord, isNotEmpty);
  });

  test(
    'degrades transparently to LIKE fallback if runtime FTS MATCH fails',
    () async {
      final interceptor = _MissingFtsInterceptor();
      final db = AppDatabase(
        NativeDatabase.memory().interceptWith(interceptor),
      );
      addTearDown(db.close);

      final repo = DriftQuranRepository(db: db);
      final seedResult = await repo.ensureSeeded();
      expect(seedResult.isSuccess, isTrue);
      expect(db.searchIndexMode, QuranSearchIndexMode.fts5);

      interceptor.blockMatch = true;
      final hitsRes = await repo.searchAyahs('الكتاب');
      expect(hitsRes.isSuccess, isTrue);
      expect(
        hitsRes.valueOrNull!.any((h) => h.surahId == 2 && h.ayahNumber == 2),
        isTrue,
      );
      expect(db.searchIndexMode, QuranSearchIndexMode.likeFallback);
    },
  );

  test('isRecoverableDatabaseError identifies SQLite errors without wiping DB on asset errors', () {
    expect(
      isRecoverableDatabaseError('SqliteException(1): no such module: fts5'),
      isTrue,
    );
    expect(
      isRecoverableDatabaseError('database disk image is malformed'),
      isTrue,
    );
    expect(
      isRecoverableDatabaseError(
        'Unable to load asset: "assets/data/quran_seed.json"',
      ),
      isFalse,
    );
  });

  testWidgets(
    'WirdErrorView collapses technical details until tapped and avoids overflow on 360x640',
    (tester) async {
      tester.view.physicalSize = const Size(360, 640);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      const failure = StorageFailure(
        code: 'quran_seed_failed',
        message: 'تعذّر تهيئة بيانات القرآن الكريم محلياً.',
        cause: 'SqliteException(1): no such module: fts5',
      );

      await tester.pumpWidget(
        MaterialApp(
          home: Directionality(
            textDirection: TextDirection.rtl,
            child: Scaffold(
              body: WirdErrorView(
                message: failure.message,
                technicalDetails: formatTechnicalDetails(failure),
                onAction: () {},
              ),
            ),
          ),
        ),
      );

      expect(find.text('عرض التفاصيل التقنية'), findsOneWidget);
      expect(find.textContaining('no such module: fts5'), findsNothing);

      await tester.tap(find.text('عرض التفاصيل التقنية'));
      await tester.pumpAndSettle();

      expect(find.text('إخفاء التفاصيل التقنية'), findsOneWidget);
      expect(find.text('نسخ'), findsOneWidget);
      expect(
        find.textContaining('SqliteException(1): no such module: fts5'),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    },
  );
}
