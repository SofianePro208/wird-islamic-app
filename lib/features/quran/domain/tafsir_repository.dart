import 'package:dio/dio.dart';

import '../../../core/errors/result.dart';
import 'tafsir_entities.dart';

/// Repository contract for offline-bundled Al-Muyassar and downloadable tafsirs.
abstract interface class TafsirRepository {
  Future<Result<void>> ensureMuyassarSeeded();
  Future<Result<int>> getEntryCount(String editionSlug);
  Future<Result<List<TafsirEditionStatus>>> getEditionStatuses();
  Future<Result<TafsirVerse>> getVerseTafsir({
    required String editionSlug,
    required int surahId,
    required int ayahNumber,
  });
  Future<Result<void>> downloadEdition({
    required TafsirEdition edition,
    required void Function(double progress, int completedSurahs) onProgress,
    CancelToken? cancelToken,
  });
  Future<Result<void>> deleteEdition(String editionSlug);
}
