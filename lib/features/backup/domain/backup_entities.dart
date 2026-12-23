import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/errors/failures.dart';
import '../../../core/errors/result.dart';

/// Current JSON schema version for Wird full backups.
const int kBackupSchemaVersion = 1;

/// Summary counts displayed to the user prior to confirming a restore.
@immutable
final class BackupSummary {
  const BackupSummary({
    required this.appVersion,
    required this.exportedAt,
    required this.bookmarksCount,
    required this.hasKhatmahPlan,
    required this.tasbihCountersCount,
    required this.worshipDaysCount,
    required this.hadithFavoritesCount,
    required this.asmaFavoritesCount,
    required this.adhkarFavoritesCount,
    required this.settingsKeysCount,
  });

  final String appVersion;
  final DateTime exportedAt;
  final int bookmarksCount;
  final bool hasKhatmahPlan;
  final int tasbihCountersCount;
  final int worshipDaysCount;
  final int hadithFavoritesCount;
  final int asmaFavoritesCount;
  final int adhkarFavoritesCount;
  final int settingsKeysCount;
}

/// Validated backup envelope ready for atomic restore.
@immutable
final class BackupEnvelope {
  const BackupEnvelope({
    required this.schemaVersion,
    required this.appVersion,
    required this.exportedAt,
    required this.checksum,
    required this.payload,
  });

  final int schemaVersion;
  final String appVersion;
  final DateTime exportedAt;
  final String checksum;
  final Map<String, dynamic> payload;

  BackupSummary buildSummary() {
    final bookmarks = payload['bookmarks'];
    final tasbih = payload['tasbih_counters'];
    final worship = payload['worship_logs'];
    final hadithFavs = payload['hadith_favorites'];
    final asmaFavs = payload['asma_favorites'];
    final adhkarFavs = payload['adhkar_favorites'];
    final prefs = payload['shared_preferences'];
    final khatmah = payload['khatmah_plan_json'];

    return BackupSummary(
      appVersion: appVersion,
      exportedAt: exportedAt,
      bookmarksCount: bookmarks is List ? bookmarks.length : 0,
      hasKhatmahPlan: khatmah is String && khatmah.trim().isNotEmpty,
      tasbihCountersCount: tasbih is List ? tasbih.length : 0,
      worshipDaysCount: worship is Map ? worship.length : 0,
      hadithFavoritesCount: hadithFavs is List ? hadithFavs.length : 0,
      asmaFavoritesCount: asmaFavs is List ? asmaFavs.length : 0,
      adhkarFavoritesCount: adhkarFavs is List ? adhkarFavs.length : 0,
      settingsKeysCount: prefs is Map ? prefs.length : 0,
    );
  }
}

/// Pure encoder and strict validator computing SHA-256 checksums over
/// canonicalized JSON payload objects.
abstract final class BackupCodec {
  static const List<String> requiredPayloadKeys = <String>[
    'bookmarks',
    'tasbih_counters',
    'worship_logs',
    'hadith_favorites',
    'asma_favorites',
    'adhkar_favorites',
    'shared_preferences',
  ];

  static Object? _canonicalize(Object? value) {
    if (value is Map) {
      final sortedKeys = value.keys.map((k) => k.toString()).toList()..sort();
      return <String, Object?>{
        for (final key in sortedKeys) key: _canonicalize(value[key]),
      };
    }
    if (value is List) {
      return value.map(_canonicalize).toList(growable: false);
    }
    return value;
  }

  /// Computes lowercase SHA-256 hex digest over the canonical payload JSON.
  static String computeChecksum(Map<String, dynamic> payload) {
    final canonical = jsonEncode(_canonicalize(payload));
    return sha256.convert(utf8.encode(canonical)).toString();
  }

  /// Encodes [payload] into a pretty, versioned backup JSON document.
  static String encode({
    required Map<String, dynamic> payload,
    required DateTime exportedAt,
    String appVersion = AppConstants.appVersion,
  }) {
    final normalizedPayload = _canonicalize(payload)! as Map<String, dynamic>;
    final checksum = computeChecksum(normalizedPayload);
    final envelope = <String, dynamic>{
      'schema_version': kBackupSchemaVersion,
      'app_version': appVersion,
      'exported_at': exportedAt.toUtc().toIso8601String(),
      'checksum': checksum,
      'payload': normalizedPayload,
    };
    return const JsonEncoder.withIndent('  ').convert(envelope);
  }

  /// Strictly parses and verifies schema version, required sections, and
  /// SHA-256 checksum before allowing any restore mutations.
  static Result<BackupEnvelope> decodeAndValidate(String rawJson) {
    final trimmed = rawJson.trim();
    if (trimmed.isEmpty) {
      return const Err(
        ValidationFailure(
          code: 'backup_empty',
          message: 'ملف النسخة الاحتياطية فارغ.',
        ),
      );
    }

    final Object? decoded;
    try {
      decoded = jsonDecode(trimmed);
    } on FormatException catch (error) {
      return Err(
        ValidationFailure(
          code: 'backup_invalid_json',
          message: 'ملف النسخة الاحتياطية تالف أو ليس بصيغة JSON صالحة.',
          cause: error,
        ),
      );
    }

    if (decoded is! Map<String, dynamic>) {
      return const Err(
        ValidationFailure(
          code: 'backup_invalid_root',
          message: 'بنية ملف النسخة الاحتياطية غير صالحة.',
        ),
      );
    }

    final schemaVersion = decoded['schema_version'];
    if (schemaVersion is! int || schemaVersion != kBackupSchemaVersion) {
      return const Err(
        ValidationFailure(
          code: 'backup_unsupported_schema',
          message: 'إصدار النسخة الاحتياطية غير مدعوم في هذا الإصدار من وِرد.',
        ),
      );
    }

    final appVersion = decoded['app_version'];
    final exportedAtRaw = decoded['exported_at'];
    final checksum = decoded['checksum'];
    final payload = decoded['payload'];

    if (appVersion is! String ||
        appVersion.trim().isEmpty ||
        exportedAtRaw is! String ||
        checksum is! String ||
        checksum.trim().isEmpty ||
        payload is! Map<String, dynamic>) {
      return const Err(
        ValidationFailure(
          code: 'backup_missing_header',
          message: 'ترويسة ملف النسخة الاحتياطية ناقصة أو غير صالحة.',
        ),
      );
    }

    final exportedAt = DateTime.tryParse(exportedAtRaw);
    if (exportedAt == null) {
      return const Err(
        ValidationFailure(
          code: 'backup_invalid_date',
          message: 'تاريخ تصدير النسخة الاحتياطية غير صالح.',
        ),
      );
    }

    for (final key in requiredPayloadKeys) {
      if (!payload.containsKey(key)) {
        return Err(
          ValidationFailure(
            code: 'backup_missing_section',
            message: 'ملف النسخة الاحتياطية يفتقد قسماً أساسياً ($key).',
          ),
        );
      }
    }

    if (payload['bookmarks'] is! List ||
        payload['tasbih_counters'] is! List ||
        payload['worship_logs'] is! Map ||
        payload['hadith_favorites'] is! List ||
        payload['asma_favorites'] is! List ||
        payload['adhkar_favorites'] is! List ||
        payload['shared_preferences'] is! Map) {
      return const Err(
        ValidationFailure(
          code: 'backup_invalid_types',
          message: 'أنواع البيانات داخل النسخة الاحتياطية غير متطابقة.',
        ),
      );
    }

    final computedChecksum = computeChecksum(payload);
    if (computedChecksum.toLowerCase() != checksum.trim().toLowerCase()) {
      return const Err(
        ValidationFailure(
          code: 'backup_checksum_mismatch',
          message: 'فشل التحقق من سلامة النسخة الاحتياطية (Checksum غير مطابق). لم يتم تعديل بياناتك الحالية.',
        ),
      );
    }

    return Success(
      BackupEnvelope(
        schemaVersion: schemaVersion,
        appVersion: appVersion.trim(),
        exportedAt: exportedAt.toLocal(),
        checksum: computedChecksum,
        payload: payload,
      ),
    );
  }
}
