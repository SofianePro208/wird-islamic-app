import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:intl/intl.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/errors/failures.dart';
import '../../../core/errors/result.dart';
import 'backup_service.dart';

/// User-selected cadence for local, atomic, on-device auto-backups.
enum AutoBackupFrequency {
  off('off', 'معطّل', null),
  daily('daily', 'يومي', Duration(days: 1)),
  weekly('weekly', 'أسبوعي', Duration(days: 7));

  const AutoBackupFrequency(this.storageValue, this.labelAr, this.interval);

  final String storageValue;
  final String labelAr;
  final Duration? interval;

  static AutoBackupFrequency fromStorage(String? raw) {
    return switch (raw) {
      'daily' => AutoBackupFrequency.daily,
      'weekly' => AutoBackupFrequency.weekly,
      _ => AutoBackupFrequency.off,
    };
  }
}

/// Metadata describing a single retained local auto-backup file.
@immutable
final class AutoBackupEntry {
  const AutoBackupEntry({
    required this.fileName,
    required this.path,
    required this.createdAt,
    required this.sizeBytes,
  });

  final String fileName;
  final String path;
  final DateTime createdAt;
  final int sizeBytes;
}

/// Manages opportunistic, atomic, rotated local backups inside app-internal
/// storage (`wird_auto_backups/`), strictly keeping only the latest 5 files.
final class AutoBackupService {
  AutoBackupService({
    required this._backupService,
    required this._prefs,
    Future<Directory> Function()? baseDirectoryProvider,
  }) : _baseDirectoryProvider =
           baseDirectoryProvider ?? getApplicationDocumentsDirectory;

  static const String frequencyKey = 'auto_backup_frequency_v1';
  static const String lastSuccessMsKey = 'auto_backup_last_success_ms_v1';
  static const int maxRetainedBackups = 5;
  static const String folderName = 'wird_auto_backups';
  static const String filePrefix = 'wird_auto_';

  final BackupService _backupService;
  final SharedPreferences _prefs;
  final Future<Directory> Function() _baseDirectoryProvider;

  AutoBackupFrequency get frequency =>
      AutoBackupFrequency.fromStorage(_prefs.getString(frequencyKey));

  Future<void> setFrequency(AutoBackupFrequency next) async {
    await _prefs.setString(frequencyKey, next.storageValue);
  }

  DateTime? get lastSuccessfulAt {
    final ms = _prefs.getInt(lastSuccessMsKey);
    if (ms == null || ms <= 0) {
      return null;
    }
    return DateTime.fromMillisecondsSinceEpoch(ms);
  }

  bool isBackupDue({DateTime? now}) {
    final interval = frequency.interval;
    if (interval == null) {
      return false;
    }
    final last = lastSuccessfulAt;
    if (last == null) {
      return true;
    }
    return (now ?? DateTime.now()).difference(last) >= interval;
  }

  Future<Directory> _dir() async {
    final base = await _baseDirectoryProvider();
    final dir = Directory(p.join(base.path, folderName));
    if (!dir.existsSync()) {
      await dir.create(recursive: true);
    }
    return dir;
  }

  /// Creates an atomic `.part` -> `.json` backup snapshot, rotates older files
  /// beyond [maxRetainedBackups], and records the timestamp on success.
  Future<Result<AutoBackupEntry>> runBackupNow({DateTime? now}) async {
    final ts = now ?? DateTime.now();
    try {
      final exported = await _backupService.exportJson(exportedAt: ts);
      final json = exported.valueOrNull;
      if (json == null) {
        return Err<AutoBackupEntry>(
          exported.failureOrNull ??
              const StorageFailure(
                code: 'auto_backup_export_failed',
                message: 'تعذّر تجهيز النسخة الاحتياطية التلقائية.',
              ),
        );
      }

      final dir = await _dir();
      final stamp = DateFormat('yyyyMMdd_HHmmss').format(ts);
      var target = File(p.join(dir.path, '$filePrefix$stamp.json'));
      if (target.existsSync()) {
        target = File(
          p.join(dir.path, '$filePrefix${stamp}_${ts.millisecond}.json'),
        );
      }
      final partFile = File('${target.path}.part');
      if (partFile.existsSync()) {
        await partFile.delete();
      }
      await partFile.writeAsString(json, flush: true);
      final saved = await partFile.rename(target.path);
      final stat = saved.statSync();

      await _prefs.setInt(lastSuccessMsKey, ts.millisecondsSinceEpoch);
      await _rotateOldBackups(dir);

      return Success<AutoBackupEntry>(
        AutoBackupEntry(
          fileName: p.basename(saved.path),
          path: saved.path,
          createdAt: ts,
          sizeBytes: stat.size,
        ),
      );
    } on Object catch (error) {
      return Err<AutoBackupEntry>(
        StorageFailure(
          code: 'auto_backup_failed',
          message: 'تعذّر حفظ النسخة الاحتياطية التلقائية محلياً.',
          cause: error,
        ),
      );
    }
  }

  /// Silently runs a backup when the configured interval has elapsed.
  Future<bool> runIfDue({DateTime? now}) async {
    if (!isBackupDue(now: now)) {
      return false;
    }
    final res = await runBackupNow(now: now);
    return res.isSuccess;
  }

  /// Lists retained auto-backup files sorted newest-first, removing stale `.part` files.
  Future<List<AutoBackupEntry>> listBackups() async {
    try {
      final dir = await _dir();
      final entries = <AutoBackupEntry>[];
      await for (final entity in dir.list(followLinks: false)) {
        if (entity is! File) {
          continue;
        }
        final name = p.basename(entity.path);
        if (name.endsWith('.part')) {
          try {
            await entity.delete();
          } on Object {
            // Best-effort cleanup.
          }
          continue;
        }
        if (!name.startsWith(filePrefix) || !name.endsWith('.json')) {
          continue;
        }
        final stat = entity.statSync();
        entries.add(
          AutoBackupEntry(
            fileName: name,
            path: entity.path,
            createdAt: stat.modified,
            sizeBytes: stat.size,
          ),
        );
      }
      entries.sort((a, b) {
        final byTime = b.createdAt.compareTo(a.createdAt);
        if (byTime != 0) {
          return byTime;
        }
        return b.fileName.compareTo(a.fileName);
      });
      return List<AutoBackupEntry>.unmodifiable(entries);
    } on Object {
      return const <AutoBackupEntry>[];
    }
  }

  Future<Result<String>> readBackupJson(AutoBackupEntry entry) async {
    try {
      final file = File(entry.path);
      if (!file.existsSync()) {
        return const Err<String>(
          StorageFailure(
            code: 'auto_backup_missing',
            message: 'لم يُعثر على ملف النسخة الاحتياطية.',
          ),
        );
      }
      final raw = await file.readAsString();
      return Success<String>(raw);
    } on Object catch (error) {
      return Err<String>(
        StorageFailure(
          code: 'auto_backup_read_failed',
          message: 'تعذّر قراءة ملف النسخة الاحتياطية.',
          cause: error,
        ),
      );
    }
  }

  Future<void> deleteBackup(AutoBackupEntry entry) async {
    try {
      final file = File(entry.path);
      if (file.existsSync()) {
        await file.delete();
      }
    } on Object {
      // Safe best-effort delete.
    }
  }

  Future<void> _rotateOldBackups(Directory dir) async {
    final files = <({File file, DateTime modified, String name})>[];
    await for (final entity in dir.list(followLinks: false)) {
      if (entity is! File) continue;
      final name = p.basename(entity.path);
      if (!name.startsWith(filePrefix) || !name.endsWith('.json')) continue;
      final stat = entity.statSync();
      files.add((file: entity, modified: stat.modified, name: name));
    }
    files.sort((a, b) {
      final byName = b.name.compareTo(a.name);
      if (byName != 0) return byName;
      return b.modified.compareTo(a.modified);
    });
    if (files.length <= maxRetainedBackups) {
      return;
    }
    for (var i = maxRetainedBackups; i < files.length; i++) {
      try {
        await files[i].file.delete();
      } on Object {
        // Ignore cleanup failure for individual expired files.
      }
    }
  }
}
