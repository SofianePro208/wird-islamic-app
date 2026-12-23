import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

/// Compact record parsed off the main thread from `tafsir_muyassar.json.gz`.
final class ParsedTafsirRow {
  const ParsedTafsirRow({
    required this.surahId,
    required this.ayahNumber,
    required this.content,
  });

  final int surahId;
  final int ayahNumber;
  final String content;
}

/// Top-level pure function executed inside `Isolate.run`.
List<ParsedTafsirRow> parseTafsirSeedGzipBytes(Uint8List gzipBytes) {
  final jsonBytes = gzip.decode(gzipBytes);
  final decoded = jsonDecode(utf8.decode(jsonBytes)) as Map<String, dynamic>;
  final rawEntries = decoded['entries'] as List<dynamic>;

  return List<ParsedTafsirRow>.generate(rawEntries.length, (i) {
    final row = rawEntries[i] as Map<String, dynamic>;
    return ParsedTafsirRow(
      surahId: (row['s'] as num).toInt(),
      ayahNumber: (row['a'] as num).toInt(),
      content: row['t'] as String,
    );
  }, growable: false);
}
