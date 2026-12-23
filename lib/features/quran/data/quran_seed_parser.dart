import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import '../../../core/utils/arabic_normalizer.dart';

/// Parsed raw surah record returned from background isolate decoding.
final class ParsedSurahRow {
  const ParsedSurahRow({
    required this.id,
    required this.nameAr,
    required this.nameTranslit,
    required this.revelationType,
    required this.ayahCount,
    required this.startPage,
  });

  final int id;
  final String nameAr;
  final String nameTranslit;
  final String revelationType;
  final int ayahCount;
  final int startPage;
}

/// Parsed raw ayah record with precomputed normalized Simple Clean search text.
final class ParsedAyahRow {
  const ParsedAyahRow({
    required this.surahId,
    required this.ayahNumber,
    required this.pageNumber,
    required this.juzNumber,
    required this.hizbQuarter,
    required this.isSajdah,
    required this.textUthmani,
    required this.textSimpleClean,
    required this.textNormalized,
    this.hafsRefJson = '[]',
  });

  final int surahId;
  final int ayahNumber;
  final int pageNumber;
  final int juzNumber;
  final int hizbQuarter;
  final bool isSajdah;
  final String textUthmani;
  final String textSimpleClean;
  final String textNormalized;
  final String hafsRefJson;
}

/// Complete seed bundle produced inside a background [Isolate].
final class ParsedQuranSeed {
  const ParsedQuranSeed({required this.surahs, required this.ayahs});

  final List<ParsedSurahRow> surahs;
  final List<ParsedAyahRow> ayahs;
}

/// Top-level pure function executed via `Isolate.run` so JSON decoding and
/// Arabic normalization never block the UI thread.
///
/// Accepts plain UTF-8 JSON bytes (preferred, immune to Android AAPT2 `.gz`
/// stripping) and transparently detects gzip magic bytes (`0x1F 0x8B`) if ever
/// given compressed bytes.
ParsedQuranSeed parseQuranSeedBytes(Uint8List rawBytes) {
  final isGzip =
      rawBytes.length >= 2 && rawBytes[0] == 0x1F && rawBytes[1] == 0x8B;
  final jsonBytes = isGzip ? gzip.decode(rawBytes) : rawBytes;
  final decoded = jsonDecode(utf8.decode(jsonBytes)) as Map<String, dynamic>;

  final rawSurahs = decoded['surahs'] as List<dynamic>;
  final surahs = List<ParsedSurahRow>.generate(rawSurahs.length, (i) {
    final m = rawSurahs[i] as Map<String, dynamic>;
    return ParsedSurahRow(
      id: (m['id'] as num).toInt(),
      nameAr: m['nameAr'] as String,
      nameTranslit: m['nameTranslit'] as String,
      revelationType: m['rev'] as String,
      ayahCount: (m['count'] as num).toInt(),
      startPage: (m['startPage'] as num).toInt(),
    );
  }, growable: false);

  final rawAyahs = decoded['ayahs'] as List<dynamic>;
  final ayahs = List<ParsedAyahRow>.generate(rawAyahs.length, (i) {
    final m = rawAyahs[i] as Map<String, dynamic>;
    final simpleClean = m['c'] as String;
    final rawHr = m['hr'];
    final hafsRefJson = rawHr is List
        ? jsonEncode(rawHr)
        : rawHr is num
        ? jsonEncode(<int>[rawHr.toInt()])
        : '[]';
    return ParsedAyahRow(
      surahId: (m['s'] as num).toInt(),
      ayahNumber: (m['a'] as num).toInt(),
      pageNumber: (m['p'] as num).toInt(),
      juzNumber: (m['j'] as num).toInt(),
      hizbQuarter: (m['h'] as num).toInt(),
      isSajdah: (m['sj'] as num).toInt() == 1,
      textUthmani: m['u'] as String,
      textSimpleClean: simpleClean,
      textNormalized: ArabicNormalizer.normalizeForSearch(simpleClean),
      hafsRefJson: hafsRefJson,
    );
  }, growable: false);

  return ParsedQuranSeed(surahs: surahs, ayahs: ayahs);
}
