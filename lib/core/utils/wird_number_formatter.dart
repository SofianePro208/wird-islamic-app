import 'package:intl/intl.dart' show DateFormat;

import 'arabic_normalizer.dart';

/// Centralized number and Arabic date formatter enforcing the user's digit
/// preference (`0123456789` by default; `٠١٢٣٤٥٦٧٨٩` only when enabled).
///
/// Always strips or converts Eastern Arabic-Indic (`٠-٩`) and Persian (`۰-۹`)
/// digits emitted by `intl` locales or literal strings so zero unwanted digits
/// can leak into UI screens, notifications, or home-screen widgets.
abstract final class WirdNumberFormatter {
  /// Converts all digits in [input] strictly to Western (`0-9`) or Eastern
  /// Arabic-Indic (`٠-٩`) numerals according to [useArabicDigits].
  static String normalizeDigits(
    String input, {
    required bool useArabicDigits,
  }) => useArabicDigits
      ? ArabicNormalizer.toArabicDigits(input)
      : ArabicNormalizer.toWesternDigits(input);

  /// Formats an integer respecting [useArabicDigits].
  static String formatInt(int value, {required bool useArabicDigits}) =>
      normalizeDigits(value.toString(), useArabicDigits: useArabicDigits);

  /// Formats a double with [fractionDigits] respecting [useArabicDigits].
  static String formatDouble(
    double value, {
    int fractionDigits = 1,
    required bool useArabicDigits,
  }) => normalizeDigits(
    value.toStringAsFixed(fractionDigits),
    useArabicDigits: useArabicDigits,
  );

  /// Formats a 24-hour clock value (`HH:mm`) respecting [useArabicDigits].
  static String formatClock(
    int hour,
    int minute, {
    required bool useArabicDigits,
  }) {
    final safeH = ((hour % 24) + 24) % 24;
    final safeM = ((minute % 60) + 60) % 60;
    final raw =
        '${safeH.toString().padLeft(2, '0')}:${safeM.toString().padLeft(2, '0')}';
    return normalizeDigits(raw, useArabicDigits: useArabicDigits);
  }

  /// Formats minutes-since-midnight (`0..1439`) as `HH:mm`.
  static String formatMinutesOfDay(
    int minutesOfDay, {
    required bool useArabicDigits,
  }) {
    final safe = ((minutesOfDay % 1440) + 1440) % 1440;
    return formatClock(safe ~/ 60, safe % 60, useArabicDigits: useArabicDigits);
  }

  /// Formats [date] with Arabic month/weekday names (`ar_DZ` when initialized,
  /// safely falling back to `ar`) and normalizes all digits strictly according
  /// to [useArabicDigits].
  static String formatDate(
    DateTime date,
    String pattern, {
    required bool useArabicDigits,
    String locale = 'ar_DZ',
  }) {
    String raw;
    try {
      raw = DateFormat(pattern, locale).format(date);
    } on Object {
      raw = DateFormat(pattern, 'ar').format(date);
    }
    return normalizeDigits(raw, useArabicDigits: useArabicDigits);
  }
}
