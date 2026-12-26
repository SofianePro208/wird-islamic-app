import 'package:flutter/foundation.dart';

import '../../../core/utils/arabic_normalizer.dart';

/// Reference to a similar ayah counterpart from the offline scholarly index.
@immutable
final class MutashabihatMatchRef {
  const MutashabihatMatchRef({
    required this.surahId,
    required this.ayahNumber,
    required this.score,
  });

  final int surahId;
  final int ayahNumber;
  final int score;

  String get key => '$surahId:$ayahNumber';
}

/// One displayed word token tagged whether it differs from the comparison ayah.
@immutable
final class DiffWordToken {
  const DiffWordToken({required this.text, required this.isDifferent});

  final String text;
  final bool isDifferent;
}

/// Result of comparing two Arabic ayahs at word level.
@immutable
final class WordDiffResult {
  const WordDiffResult({
    required this.sourceTokens,
    required this.targetTokens,
  });

  final List<DiffWordToken> sourceTokens;
  final List<DiffWordToken> targetTokens;

  int get differingWordCount =>
      sourceTokens.where((t) => t.isDifferent).length +
      targetTokens.where((t) => t.isDifferent).length;
}

/// Offline lookup index built from the authentic Qari Idrees Al Asim /
/// Waqar144 `Quran_Mutashabihat_Data` index.
@immutable
final class MutashabihatIndex {
  const MutashabihatIndex({
    required this.byAyahKey,
    this.sourceName = 'Quran_Mutashabihat_Data',
  });

  factory MutashabihatIndex.fromJson(Map<String, dynamic> json) {
    final sourceMap = json['source'];
    final sourceName = sourceMap is Map && sourceMap['basis'] is String
        ? sourceMap['basis'] as String
        : 'Quran_Mutashabihat_Data';
    final ayatMap = json['ayat'];
    final result = <String, List<MutashabihatMatchRef>>{};
    if (ayatMap is Map) {
      for (final entry in ayatMap.entries) {
        final key = entry.key.toString();
        final list = entry.value;
        if (list is! List) continue;
        final refs = <MutashabihatMatchRef>[];
        for (final item in list) {
          if (item is List && item.isNotEmpty) {
            final refStr = item[0].toString();
            final parts = refStr.split(':');
            if (parts.length != 2) continue;
            final sId = int.tryParse(parts[0]);
            final aNo = int.tryParse(parts[1].split('-').first);
            if (sId == null || aNo == null || '$sId:$aNo' == key) continue;
            final score = item.length > 1 && item[1] is num
                ? (item[1] as num).toInt()
                : 1;
            refs.add(
              MutashabihatMatchRef(surahId: sId, ayahNumber: aNo, score: score),
            );
          }
        }
        if (refs.isNotEmpty) {
          refs.sort((a, b) {
            final sCmp = b.score.compareTo(a.score);
            if (sCmp != 0) return sCmp;
            final surCmp = a.surahId.compareTo(b.surahId);
            if (surCmp != 0) return surCmp;
            return a.ayahNumber.compareTo(b.ayahNumber);
          });
          result[key] = List.unmodifiable(refs);
        }
      }
    }
    return MutashabihatIndex(byAyahKey: result, sourceName: sourceName);
  }

  final Map<String, List<MutashabihatMatchRef>> byAyahKey;
  final String sourceName;

  int get indexedAyahCount => byAyahKey.length;

  bool hasMatches(int surahId, int ayahNumber) =>
      byAyahKey.containsKey('$surahId:$ayahNumber');

  List<MutashabihatMatchRef> matchesFor(int surahId, int ayahNumber) =>
      byAyahKey['$surahId:$ayahNumber'] ?? const <MutashabihatMatchRef>[];

  /// Computes a deterministic word-level LCS diff using normalized Arabic tokens
  /// while preserving original display text (Uthmani or Simple Clean).
  static WordDiffResult computeWordDiff(String sourceText, String targetText) {
    final srcRaw = sourceText
        .trim()
        .split(RegExp(r'\s+'))
        .where((w) => w.isNotEmpty)
        .toList(growable: false);
    final tgtRaw = targetText
        .trim()
        .split(RegExp(r'\s+'))
        .where((w) => w.isNotEmpty)
        .toList(growable: false);

    final srcNorm = srcRaw
        .map(ArabicNormalizer.normalizeForSearch)
        .toList(growable: false);
    final tgtNorm = tgtRaw
        .map(ArabicNormalizer.normalizeForSearch)
        .toList(growable: false);

    final m = srcNorm.length;
    final n = tgtNorm.length;
    if (m == 0 || n == 0) {
      return WordDiffResult(
        sourceTokens: [
          for (final w in srcRaw) DiffWordToken(text: w, isDifferent: true),
        ],
        targetTokens: [
          for (final w in tgtRaw) DiffWordToken(text: w, isDifferent: true),
        ],
      );
    }

    // Standard LCS DP matrix (ayahs rarely exceed 130 words, so memory is tiny).
    final dp = List.generate(m + 1, (_) => List<int>.filled(n + 1, 0));
    for (var i = m - 1; i >= 0; i--) {
      for (var j = n - 1; j >= 0; j--) {
        if (srcNorm[i].isNotEmpty && srcNorm[i] == tgtNorm[j]) {
          dp[i][j] = dp[i + 1][j + 1] + 1;
        } else {
          final a = dp[i + 1][j];
          final b = dp[i][j + 1];
          dp[i][j] = a >= b ? a : b;
        }
      }
    }

    final srcCommon = List<bool>.filled(m, false);
    final tgtCommon = List<bool>.filled(n, false);
    var i = 0;
    var j = 0;
    while (i < m && j < n) {
      if (srcNorm[i].isNotEmpty && srcNorm[i] == tgtNorm[j]) {
        srcCommon[i] = true;
        tgtCommon[j] = true;
        i++;
        j++;
      } else if (dp[i + 1][j] >= dp[i][j + 1]) {
        i++;
      } else {
        j++;
      }
    }

    return WordDiffResult(
      sourceTokens: [
        for (var k = 0; k < m; k++)
          DiffWordToken(text: srcRaw[k], isDifferent: !srcCommon[k]),
      ],
      targetTokens: [
        for (var k = 0; k < n; k++)
          DiffWordToken(text: tgtRaw[k], isDifferent: !tgtCommon[k]),
      ],
    );
  }
}
