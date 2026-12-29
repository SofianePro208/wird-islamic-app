import 'dart:async';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../../app/theme/wird_theme.dart';
import '../../../core/providers/core_providers.dart';
import '../../../core/utils/arabic_normalizer.dart';
import '../../../core/widgets/state_views.dart';
import '../../asma_allah/presentation/asma_providers.dart';
import '../../hadith/presentation/hadith_providers.dart';
import '../../prayer_times/presentation/prayer_providers.dart';
import '../../quran/presentation/khatmah_providers.dart';
import '../../quran/presentation/quran_providers.dart';
import '../../worship_tracker/presentation/worship_providers.dart';
import '../../zakat/presentation/zakat_providers.dart';
import '../data/auto_backup_service.dart';
import '../data/backup_service.dart';
import '../domain/backup_entities.dart';

/// Full offline Backup & Restore screen using Android SAF save/open dialogs,
/// Share Sheet export, strict SHA-256 verification, confirmation summary,
/// scheduled local auto-backups (last 5 retained), and post-restore refresh.
class BackupScreen extends ConsumerStatefulWidget {
  const BackupScreen({super.key});

  @override
  ConsumerState<BackupScreen> createState() => _BackupScreenState();
}

class _BackupScreenState extends ConsumerState<BackupScreen> {
  bool _busy = false;
  String? _statusMessage;
  bool _isError = false;
  AutoBackupFrequency _autoFrequency = AutoBackupFrequency.off;
  DateTime? _lastAutoBackupAt;
  List<AutoBackupEntry> _autoBackups = const <AutoBackupEntry>[];

  BackupService get _service => BackupService(
    db: ref.read(appDatabaseProvider),
    prefs: ref.read(sharedPreferencesProvider),
  );

  AutoBackupService get _autoService => AutoBackupService(
    backupService: _service,
    prefs: ref.read(sharedPreferencesProvider),
  );

  @override
  void initState() {
    super.initState();
    unawaited(_loadAutoBackupState());
  }

  Future<void> _loadAutoBackupState() async {
    final auto = _autoService;
    final list = await auto.listBackups();
    if (!mounted) return;
    setState(() {
      _autoFrequency = auto.frequency;
      _lastAutoBackupAt = auto.lastSuccessfulAt;
      _autoBackups = list;
    });
  }

  Future<void> _changeAutoFrequency(AutoBackupFrequency next) async {
    final auto = _autoService;
    await auto.setFrequency(next);
    if (!mounted) return;
    setState(() => _autoFrequency = next);
    if (next != AutoBackupFrequency.off && auto.isBackupDue()) {
      await _runAutoBackupNow();
    }
  }

  Future<void> _runAutoBackupNow() async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _statusMessage = null;
      _isError = false;
    });
    try {
      final res = await _autoService.runBackupNow();
      await _loadAutoBackupState();
      if (!mounted) return;
      if (res.isSuccess) {
        _setStatus(
          'تم إنشاء نسخة احتياطية تلقائية محلياً بنجاح.',
          isError: false,
        );
      } else {
        _setStatus(
          res.failureOrNull?.message ?? 'تعذّر إنشاء النسخة التلقائية.',
          isError: true,
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _restoreFromAutoBackup(AutoBackupEntry entry) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _statusMessage = null;
      _isError = false;
    });
    try {
      final readRes = await _autoService.readBackupJson(entry);
      final raw = readRes.valueOrNull;
      if (raw == null) {
        _setStatus(
          readRes.failureOrNull?.message ?? 'تعذّر قراءة النسخة التلقائية.',
          isError: true,
        );
        return;
      }
      final validated = BackupCodec.decodeAndValidate(raw);
      final envelope = validated.valueOrNull;
      if (envelope == null) {
        _setStatus(
          validated.failureOrNull?.message ?? 'ملف النسخة غير صالح.',
          isError: true,
        );
        return;
      }
      final confirmed = await _confirmRestoreDialog(envelope.buildSummary());
      if (confirmed != true || !mounted) {
        setState(() => _busy = false);
        return;
      }
      final restored = await _service.restore(envelope);
      if (!mounted) return;
      if (restored.isFailure) {
        _setStatus(
          restored.failureOrNull?.message ?? 'تعذّر إتمام الاستعادة.',
          isError: true,
        );
        return;
      }
      await _refreshAllAfterRestore();
      await _loadAutoBackupState();
      _setStatus(
        'تمت استعادة النسخة الاحتياطية التلقائية وتحديث التطبيق بنجاح.',
        isError: false,
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _shareAutoBackup(AutoBackupEntry entry) async {
    try {
      await SharePlus.instance.share(
        ShareParams(
          files: <XFile>[XFile(entry.path, mimeType: 'application/json')],
          text: 'نسخة احتياطية من تطبيق وِرد',
        ),
      );
    } on Object {
      _setStatus('تعذّر مشاركة النسخة الاحتياطية.', isError: true);
    }
  }

  Future<void> _deleteAutoBackup(AutoBackupEntry entry) async {
    await _autoService.deleteBackup(entry);
    await _loadAutoBackupState();
  }

  String _backupFileName() {
    final stamp = DateFormat('yyyy-MM-dd').format(DateTime.now());
    return 'wird_backup_$stamp.json';
  }

  Future<void> _saveWithSaf() async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _statusMessage = null;
      _isError = false;
    });
    try {
      final exported = await _service.exportJson();
      final json = exported.valueOrNull;
      if (json == null) {
        _setStatus(
          exported.failureOrNull?.message ?? 'تعذّر تصدير البيانات.',
          isError: true,
        );
        return;
      }
      final saved = await ref
          .read(wirdPlatformBridgeProvider)
          .saveBackupFile(fileName: _backupFileName(), content: json);
      if (!mounted) return;
      _setStatus(
        saved
            ? 'تم حفظ النسخة الاحتياطية بنجاح على جهازك.'
            : 'تم إلغاء عملية الحفظ أو تعذّر فتح مستعرض الملفات.',
        isError: false,
      );
    } on Object {
      _setStatus('تعذّر حفظ ملف النسخة الاحتياطية.', isError: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _shareBackup() async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _statusMessage = null;
      _isError = false;
    });
    try {
      final exported = await _service.exportJson();
      final json = exported.valueOrNull;
      if (json == null) {
        _setStatus(
          exported.failureOrNull?.message ?? 'تعذّر تصدير البيانات.',
          isError: true,
        );
        return;
      }
      final tempDir = await getTemporaryDirectory();
      try {
        await for (final entity in tempDir.list()) {
          if (entity is File &&
              p.basename(entity.path).startsWith('wird_backup_')) {
            await entity.delete();
          }
        }
      } on Object {
        // Best-effort cleanup of stale export files.
      }
      final file = File(p.join(tempDir.path, _backupFileName()));
      await file.writeAsString(json, flush: true);
      await SharePlus.instance.share(
        ShareParams(
          files: <XFile>[XFile(file.path, mimeType: 'application/json')],
          text: 'نسخة احتياطية من بيانات تطبيق وِرد',
        ),
      );
      _setStatus('تم تجهيز النسخة الاحتياطية للمشاركة.', isError: false);
    } on Object {
      _setStatus('تعذّر مشاركة ملف النسخة الاحتياطية.', isError: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _pickAndRestore() async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _statusMessage = null;
      _isError = false;
    });
    try {
      final raw = await ref.read(wirdPlatformBridgeProvider).pickBackupFile();
      if (!mounted) return;
      if (raw == null) {
        setState(() => _busy = false);
        return;
      }

      final validated = BackupCodec.decodeAndValidate(raw);
      final envelope = validated.valueOrNull;
      if (envelope == null) {
        _setStatus(
          validated.failureOrNull?.message ?? 'ملف النسخة غير صالح.',
          isError: true,
        );
        return;
      }

      final summary = envelope.buildSummary();
      final confirmed = await _confirmRestoreDialog(summary);
      if (confirmed != true || !mounted) {
        setState(() => _busy = false);
        return;
      }

      final restored = await _service.restore(envelope);
      if (!mounted) return;
      if (restored.isFailure) {
        _setStatus(
          restored.failureOrNull?.message ?? 'تعذّر إتمام الاستعادة.',
          isError: true,
        );
        return;
      }

      await _refreshAllAfterRestore();
      _setStatus(
        'تمت استعادة النسخة الاحتياطية وتحديث التنبيهات والويدجت بنجاح.',
        isError: false,
      );
    } on Object {
      _setStatus(
        'تعذّر قراءة ملف النسخة الاحتياطية. لم تتغير بياناتك الحالية.',
        isError: true,
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _refreshAllAfterRestore() async {
    ref.invalidate(userPreferencesProvider);
    ref.invalidate(prayerTimesProvider);
    ref.invalidate(quranBookmarksProvider);
    ref.invalidate(khatmahProvider);
    ref.invalidate(worshipTrackerProvider);
    ref.invalidate(hadithFavoritesProvider);
    ref.invalidate(asmaFavoritesProvider);
    ref.invalidate(zakatSettingsProvider);
    ref.invalidate(quranReadingModeProvider);
    ref.invalidate(quranPaperStyleProvider);
    ref.invalidate(quranWakelockProvider);
    ref.invalidate(quranRiwayahProvider);
    await ref.read(prayerTimesProvider.notifier).rescheduleNotifications();
  }

  Future<bool?> _confirmRestoreDialog(BackupSummary summary) {
    final useArabicDigits = ref.read(userPreferencesProvider).useArabicDigits;
    String fmt(int v) =>
        ArabicNormalizer.formatNumber(v, useArabicDigits: useArabicDigits);
    final dateStr = DateFormat('yyyy/MM/dd – HH:mm').format(summary.exportedAt);

    return showDialog<bool>(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        title: const Text('تأكيد استعادة النسخة الاحتياطية'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'تم التحقق من سلامة الملف (Checksum مطابق). سيتم استبدال البيانات الحالية بمحتوى هذه النسخة:',
              ),
              const SizedBox(height: 12),
              Text('• تاريخ التصدير: $dateStr'),
              Text('• إصدار التطبيق: ${summary.appVersion}'),
              Text('• العلامات المرجعية: ${fmt(summary.bookmarksCount)}'),
              Text(
                '• خطة الختمة: ${summary.hasKhatmahPlan ? 'موجودة' : 'لا توجد'}',
              ),
              Text('• عدّادات المسبحة: ${fmt(summary.tasbihCountersCount)}'),
              Text('• أيام متتبع العبادات: ${fmt(summary.worshipDaysCount)}'),
              Text('• مفضلة الأحاديث: ${fmt(summary.hadithFavoritesCount)}'),
              Text(
                '• مفضلة الأسماء الحسنى: ${fmt(summary.asmaFavoritesCount)}',
              ),
              Text('• مفضلة الأذكار: ${fmt(summary.adhkarFavoritesCount)}'),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogCtx).pop(false),
            child: const Text('إلغاء'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogCtx).pop(true),
            child: const Text('استبدال واستعادة'),
          ),
        ],
      ),
    );
  }

  void _setStatus(String message, {required bool isError}) {
    if (!mounted) return;
    setState(() {
      _statusMessage = message;
      _isError = isError;
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final ext = context.wirdColors;

    return Scaffold(
      appBar: AppBar(title: const Text('النسخ الاحتياطي والاستعادة')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 36),
        children: [
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: AlignmentDirectional.topStart,
                end: AlignmentDirectional.bottomEnd,
                colors: [ext.heroGradientStart, ext.heroGradientEnd],
              ),
              borderRadius: BorderRadius.circular(22),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  Icons.verified_user_rounded,
                  color: ext.goldAccent,
                  size: 32,
                ),
                const SizedBox(height: 10),
                Text(
                  'حفظ خاص ومحلي بالكامل',
                  style: theme.textTheme.titleMedium?.copyWith(
                    color: Colors.white,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'تُصدَّر بياناتك في ملف JSON موثّق ببصمة SHA-256، ولا تُرفع إلى أي خادم خارجي. على iOS يمكنك حفظ الملف أو استيراده عبر تطبيق «الملفات» (Files) وميزة المشاركة.',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: Colors.white.withValues(alpha: 0.9),
                    height: 1.6,
                  ),
                ),
              ],
            ),
          ),
          if (_statusMessage != null) ...[
            const SizedBox(height: 14),
            Card(
              color: _isError
                  ? theme.colorScheme.errorContainer
                  : ext.subtleBadgeSurface,
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Row(
                  children: [
                    Icon(
                      _isError
                          ? Icons.error_outline_rounded
                          : Icons.check_circle_outline_rounded,
                      color: _isError
                          ? theme.colorScheme.error
                          : theme.colorScheme.primary,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        _statusMessage!,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: _isError
                              ? theme.colorScheme.onErrorContainer
                              : theme.colorScheme.onSurface,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
          const SizedBox(height: 20),
          const WirdSectionHeader(title: 'ما تشمله النسخة الاحتياطية'),
          const Card(
            child: Padding(
              padding: EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('• العلامات المرجعية (مع تمييز رواية حفص وورش)'),
                  SizedBox(height: 6),
                  Text('• خطة وتقدّم الختمة اليومية'),
                  SizedBox(height: 6),
                  Text('• عدّادات المسبحة والأذكار المخصصة'),
                  SizedBox(height: 6),
                  Text('• سجل متتبع العبادات اليومي'),
                  SizedBox(height: 6),
                  Text('• مفضلة الأحاديث، الأسماء الحسنى، والأذكار'),
                  SizedBox(height: 6),
                  Text('• جميع إعدادات التطبيق والصلاة والتنبيهات والزكاة'),
                ],
              ),
            ),
          ),
          const SizedBox(height: 20),
          const WirdSectionHeader(title: 'تصدير نسخة احتياطية'),
          FilledButton.icon(
            onPressed: _busy ? null : () => unawaited(_saveWithSaf()),
            icon: _busy
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.save_alt_rounded),
            label: const Text('حفظ الملف على الجهاز'),
          ),
          const SizedBox(height: 10),
          OutlinedButton.icon(
            onPressed: _busy ? null : () => unawaited(_shareBackup()),
            icon: const Icon(Icons.share_rounded),
            label: const Text('مشاركة النسخة الاحتياطية'),
          ),
          const SizedBox(height: 22),
          const WirdSectionHeader(title: 'استعادة من نسخة محفوظة'),
          OutlinedButton.icon(
            onPressed: _busy ? null : () => unawaited(_pickAndRestore()),
            icon: const Icon(Icons.restore_rounded),
            label: const Text('اختيار ملف نسخة احتياطية للاستعادة'),
          ),
          const SizedBox(height: 24),
          const WirdSectionHeader(
            title: 'النسخ الاحتياطي التلقائي (آخر 5 نسخ محلياً)',
          ),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(
                    width: double.infinity,
                    child: SegmentedButton<AutoBackupFrequency>(
                      segments: [
                        for (final f in AutoBackupFrequency.values)
                          ButtonSegment<AutoBackupFrequency>(
                            value: f,
                            label: Text(f.labelAr),
                          ),
                      ],
                      selected: <AutoBackupFrequency>{_autoFrequency},
                      onSelectionChanged: _busy
                          ? null
                          : (sel) => unawaited(_changeAutoFrequency(sel.first)),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    _lastAutoBackupAt == null
                        ? 'آخر نسخة تلقائية: لم تُنشأ بعد'
                        : 'آخر نسخة تلقائية: ${DateFormat('yyyy/MM/dd – HH:mm').format(_lastAutoBackupAt!)}',
                    style: theme.textTheme.bodySmall,
                  ),
                  const SizedBox(height: 10),
                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton.icon(
                      onPressed: _busy
                          ? null
                          : () => unawaited(_runAutoBackupNow()),
                      icon: const Icon(Icons.backup_rounded),
                      label: const Text('إنشاء نسخة تلقائية الآن'),
                    ),
                  ),
                ],
              ),
            ),
          ),
          if (_autoBackups.isNotEmpty) ...[
            const SizedBox(height: 12),
            Card(
              child: Column(
                children: [
                  for (var i = 0; i < _autoBackups.length; i++) ...[
                    Builder(
                      builder: (context) {
                        final entry = _autoBackups[i];
                        final kb = (entry.sizeBytes / 1024.0).toStringAsFixed(
                          1,
                        );
                        final stamp = DateFormat('yyyy/MM/dd – HH:mm')
                            .format(entry.createdAt);
                        return ListTile(
                          leading: Icon(
                            Icons.history_rounded,
                            color: theme.colorScheme.primary,
                          ),
                          title: Text(stamp, style: theme.textTheme.titleSmall),
                          subtitle: Text('$kb كيلوبايت • ${entry.fileName}'),
                          trailing: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              IconButton(
                                tooltip: 'استعادة',
                                onPressed: _busy
                                    ? null
                                    : () => unawaited(
                                        _restoreFromAutoBackup(entry),
                                      ),
                                icon: const Icon(Icons.restore_rounded),
                              ),
                              IconButton(
                                tooltip: 'مشاركة',
                                onPressed: _busy
                                    ? null
                                    : () => unawaited(_shareAutoBackup(entry)),
                                icon: const Icon(Icons.share_outlined),
                              ),
                              IconButton(
                                tooltip: 'حذف',
                                onPressed: _busy
                                    ? null
                                    : () => unawaited(_deleteAutoBackup(entry)),
                                icon: Icon(
                                  Icons.delete_outline_rounded,
                                  color: theme.colorScheme.error,
                                ),
                              ),
                            ],
                          ),
                        );
                      },
                    ),
                    if (i < _autoBackups.length - 1) const Divider(),
                  ],
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}
