/// Utilities for normalizing Arabic text (including Uthmani Quran script)
/// for fast, diacritic-insensitive offline search, plus digit localization.
abstract final class ArabicNormalizer {
  // Arabic diacritics (harakat, shadda, sukun, tanwin, superscript alef)
  // and Quranic annotation/pause marks.
  static final RegExp _diacriticsAndQuranMarks = RegExp(
    r'[\u0610-\u061A\u064B-\u065F\u0670\u06D6-\u06ED\u08D4-\u08FF\uFE70-\uFE7F]',
  );

  static final RegExp _tatweel = RegExp(r'\u0640');
  static final RegExp _multipleSpaces = RegExp(r'\s+');

  /// Strips tashkeel, tatweel, and Quranic stop/annotation marks while
  /// preserving base Arabic letters.
  static String removeTashkeel(String input) {
    return input
        .replaceAll(_diacriticsAndQuranMarks, '')
        .replaceAll(_tatweel, '');
  }

  /// Normalizes Arabic & Uthmani text into a canonical searchable form:
  /// - Removes diacritics, tatweel, and Quranic annotation marks.
  /// - Unifies alef variants (`أ`, `إ`, `آ`, `ٱ`) -> `ا`.
  /// - Converts alef maqsura (`ى`) -> `ي`.
  /// - Converts ta marbuta (`ة`) -> `ه`.
  /// - Normalizes hamza carriers (`ؤ` -> `و`, `ئ` -> `ي`).
  /// - Collapses repeated whitespace and trims.
  static String normalizeForSearch(String input) {
    final buffer = StringBuffer();
    final stripped = removeTashkeel(input);

    for (final rune in stripped.runes) {
      switch (rune) {
        case 0x0622: // آ
        case 0x0623: // أ
        case 0x0625: // إ
        case 0x0671: // ٱ (alef wasla)
          buffer.writeCharCode(0x0627); // ا
        case 0x0649: // ى
          buffer.writeCharCode(0x064A); // ي
        case 0x0629: // ة
          buffer.writeCharCode(0x0647); // ه
        case 0x0624: // ؤ
          buffer.writeCharCode(0x0648); // و
        case 0x0626: // ئ
          buffer.writeCharCode(0x064A); // ي
        case 0x0621: // ء (isolated hamza)
          continue;
        default:
          buffer.writeCharCode(rune);
      }
    }

    return buffer.toString().replaceAll(_multipleSpaces, ' ').trim();
  }

  /// Converts ASCII digits (`0-9`) to Eastern Arabic-Indic digits (`٠-٩`).
  static String toArabicDigits(String input) {
    const map = <int, String>{
      0x30: '٠',
      0x31: '١',
      0x32: '٢',
      0x33: '٣',
      0x34: '٤',
      0x35: '٥',
      0x36: '٦',
      0x37: '٧',
      0x38: '٨',
      0x39: '٩',
    };

    final buffer = StringBuffer();
    for (final unit in input.codeUnits) {
      buffer.write(map[unit] ?? String.fromCharCode(unit));
    }
    return buffer.toString();
  }

  /// Converts Eastern Arabic-Indic (`٠-٩`) and Extended Arabic-Indic (`۰-۹`)
  /// digits back to standard ASCII digits (`0-9`).
  static String toWesternDigits(String input) {
    final buffer = StringBuffer();
    for (final rune in input.runes) {
      if (rune >= 0x0660 && rune <= 0x0669) {
        buffer.writeCharCode(0x30 + (rune - 0x0660));
      } else if (rune >= 0x06F0 && rune <= 0x06F9) {
        buffer.writeCharCode(0x30 + (rune - 0x06F0));
      } else {
        buffer.writeCharCode(rune);
      }
    }
    return buffer.toString();
  }

  /// Formats an integer using either Eastern Arabic-Indic or Western digits.
  static String formatNumber(int value, {bool useArabicDigits = false}) {
    final raw = value.toString();
    return useArabicDigits ? toArabicDigits(raw) : raw;
  }
}
