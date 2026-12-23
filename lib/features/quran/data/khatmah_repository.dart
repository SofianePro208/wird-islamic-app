import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/database/app_database.dart';
import '../domain/khatmah_entities.dart';
import '../domain/quran_entities.dart';

/// Persists the active [KhatmahPlan] offline in [SharedPreferences] and
/// resolves exact Surah/Ayah page boundaries from the seeded SQLite database.
final class KhatmahRepository {
  const KhatmahRepository(this._prefs);

  final SharedPreferences _prefs;
  static const String _kPlanKey = 'quran_khatmah_plan_json';

  KhatmahPlan? loadPlan() {
    final raw = _prefs.getString(_kPlanKey);
    if (raw == null || raw.isEmpty) {
      return null;
    }
    try {
      final decoded = jsonDecode(raw) as Map<String, dynamic>;
      return KhatmahPlan.fromJson(decoded);
    } on Object {
      return null;
    }
  }

  Future<void> savePlan(KhatmahPlan plan) async {
    await _prefs.setString(_kPlanKey, jsonEncode(plan.toJson()));
  }

  Future<void> clearPlan() async {
    await _prefs.remove(_kPlanKey);
  }

  /// Queries the opening ayah of [startPage] and closing ayah of [endPage].
  Future<KhatmahRangeBounds?> resolveRangeBounds({
    required AppDatabase db,
    required int startPage,
    required int endPage,
  }) async {
    final safeStart = startPage.clamp(1, QuranConstants.totalPages);
    final safeEnd = endPage.clamp(safeStart, QuranConstants.totalPages);

    final startRow = await db
        .customSelect(
          '''
      SELECT a.page_number, s.name_ar, a.ayah_number
      FROM ayahs a
      JOIN surahs s ON s.id = a.surah_id
      WHERE a.page_number = ?
      ORDER BY a.surah_id ASC, a.ayah_number ASC
      LIMIT 1;
      ''',
          variables: [Variable<int>(safeStart)],
        )
        .getSingleOrNull();

    final endRow = await db
        .customSelect(
          '''
      SELECT a.page_number, s.name_ar, a.ayah_number
      FROM ayahs a
      JOIN surahs s ON s.id = a.surah_id
      WHERE a.page_number = ?
      ORDER BY a.surah_id DESC, a.ayah_number DESC
      LIMIT 1;
      ''',
          variables: [Variable<int>(safeEnd)],
        )
        .getSingleOrNull();

    if (startRow == null || endRow == null) {
      return null;
    }

    return KhatmahRangeBounds(
      startPage: startRow.read<int>('page_number'),
      startSurahNameAr: startRow.read<String>('name_ar'),
      startAyahNumber: startRow.read<int>('ayah_number'),
      endPage: endRow.read<int>('page_number'),
      endSurahNameAr: endRow.read<String>('name_ar'),
      endAyahNumber: endRow.read<int>('ayah_number'),
    );
  }
}
