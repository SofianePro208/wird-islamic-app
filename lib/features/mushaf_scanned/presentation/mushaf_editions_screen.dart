import 'dart:async';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/router/app_router.dart';
import '../../../app/theme/wird_theme.dart';
import '../../../core/providers/core_providers.dart';
import '../../../core/utils/arabic_normalizer.dart';
import '../../quran/presentation/quran_providers.dart';
import '../domain/mushaf_edition_entities.dart';
import 'mushaf_scanned_providers.dart';

/// Manager screen for choosing scanned Mushaf editions (Hafs & Warsh),
/// previewing page thumbnails, downloading full editions offline via a
/// resumable parallel queue, and freeing storage safely.
class MushafEditionsScreen extends ConsumerStatefulWidget {
  const MushafEditionsScreen({super.key});

  @override
  ConsumerState<MushafEditionsScreen> createState() =>
      _MushafEditionsScreenState();
}

class _MushafEditionsScreenState extends ConsumerState<MushafEditionsScreen> {
  MushafEditionFilter _filter = MushafEditionFilter.all;

  Future<void> _selectAndOpen(MushafEdition edition) async {
    final prefs = ref.read(userPreferencesProvider);
    final currentEdition = ref.read(mushafScannedPrefsProvider).selectedEdition;
    final mappedPage = MushafPageSyncHelper.mapPage(
      page: prefs.lastQuranPage,
      fromTotalPages: currentEdition.totalPages,
      toTotalPages: edition.totalPages,
    );
    await ref
        .read(mushafScannedPrefsProvider.notifier)
        .selectEdition(edition.id);
    if ((edition.riwayahGroup == MushafEditionRiwayahGroup.hafs ||
            edition.riwayahGroup == MushafEditionRiwayahGroup.warsh) &&
        ref.read(quranRiwayahProvider) != edition.riwayah) {
      await ref.read(quranRiwayahProvider.notifier).setRiwayah(edition.riwayah);
    }
    if (!mounted) {
      return;
    }
    unawaited(
      context.push(
        '${AppRoutes.quranScanned}?page=$mappedPage&edition=${edition.id}',
      ),
    );
  }

  Future<void> _confirmDelete(MushafEdition edition) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('حذف صفحات الطبعة المحمّلة؟'),
        content: Text(
          'سيتم حذف جميع الصور المخزّنة محلياً لـ «${edition.nameAr}» '
          'لتحرير مساحة الجهاز. يمكنك إعادة تحميلها لاحقاً في أي وقت.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('إلغاء'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('حذف'),
          ),
        ],
      ),
    );
    if (confirmed == true && mounted) {
      await ref
          .read(mushafDownloadQueueProvider.notifier)
          .deleteEdition(edition);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('تم حذف ملفات «${edition.nameAr}» بنجاح.')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final ext = context.wirdColors;
    final scannedPrefs = ref.watch(mushafScannedPrefsProvider);
    final queue = ref.watch(mushafDownloadQueueProvider);
    final useArabicDigits = ref.watch(
      userPreferencesProvider.select((p) => p.useArabicDigits),
    );

    final editions = MushafEditionRegistry.forFilter(_filter);

    return Scaffold(
      appBar: AppBar(
        title: const Text('المصاحف الورقية'),
        actions: [
          IconButton(
            tooltip: 'فتح القارئ الورقي',
            onPressed: () => _selectAndOpen(scannedPrefs.selectedEdition),
            icon: const Icon(Icons.menu_book_rounded),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 32),
        children: [
          Card(
            color: ext.subtleBadgeSurface,
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Text(
                '${MushafEditionRegistry.catalog.length} طبعة موثقة ومفحوصة (HTTP 200) — '
                'تُحمَّل صور الصفحات عند الحاجة فقط دون دمجها داخل التطبيق لإبقاء '
                'حجم الـ APK خفيفاً.',
                style: theme.textTheme.bodySmall,
              ),
            ),
          ),
          const SizedBox(height: 12),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (final f in MushafEditionFilter.values) ...[
                  ChoiceChip(
                    visualDensity: VisualDensity.compact,
                    label: Text(f.labelAr),
                    selected: _filter == f,
                    onSelected: (_) => setState(() => _filter = f),
                  ),
                  const SizedBox(width: 6),
                ],
              ],
            ),
          ),
          if (queue.lastError != null && queue.failedPages > 0) ...[
            const SizedBox(height: 12),
            Card(
              color: theme.colorScheme.error.withValues(alpha: 0.08),
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Text(
                  'تعذّر تحميل ${queue.failedPages} صفحة: ${queue.lastError}',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurface,
                  ),
                ),
              ),
            ),
          ],
          const SizedBox(height: 14),
          for (final edition in editions) ...[
            _EditionCard(
              edition: edition,
              isSelected: scannedPrefs.selectedEditionId == edition.id,
              queue: queue,
              useArabicDigits: useArabicDigits,
              onOpen: () => unawaited(_selectAndOpen(edition)),
              onStartOrResume: () => unawaited(
                ref
                    .read(mushafDownloadQueueProvider.notifier)
                    .startOrResume(edition),
              ),
              onPause: () =>
                  ref.read(mushafDownloadQueueProvider.notifier).pause(),
              onCancel: () =>
                  ref.read(mushafDownloadQueueProvider.notifier).cancel(),
              onDelete: () => unawaited(_confirmDelete(edition)),
            ),
            const SizedBox(height: 12),
          ],
        ],
      ),
    );
  }
}

class _EditionCard extends ConsumerWidget {
  const _EditionCard({
    required this.edition,
    required this.isSelected,
    required this.queue,
    required this.useArabicDigits,
    required this.onOpen,
    required this.onStartOrResume,
    required this.onPause,
    required this.onCancel,
    required this.onDelete,
  });

  final MushafEdition edition;
  final bool isSelected;
  final MushafDownloadQueueState queue;
  final bool useArabicDigits;
  final VoidCallback onOpen;
  final VoidCallback onStartOrResume;
  final VoidCallback onPause;
  final VoidCallback onCancel;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final ext = context.wirdColors;
    final statsAsync = ref.watch(mushafEditionStatsProvider(edition.id));
    final stats = statsAsync.asData?.value;
    final isQueueTarget = queue.activeEditionId == edition.id;
    final isDownloading = isQueueTarget && queue.isRunning;
    final isPaused = isQueueTarget && queue.isPaused;

    final downloaded = isQueueTarget
        ? queue.completedPages
        : (stats?.downloadedPages ?? 0);
    final total = edition.totalPages;
    final statusText = stats == null
        ? 'جاري الفحص...'
        : switch (stats.status) {
            MushafEditionDownloadStatus.complete => 'محمّل بالكامل',
            MushafEditionDownloadStatus.partial =>
              'محمّل جزئياً: ${ArabicNormalizer.formatNumber(downloaded, useArabicDigits: useArabicDigits)} / ${ArabicNormalizer.formatNumber(total, useArabicDigits: useArabicDigits)}',
            MushafEditionDownloadStatus.notDownloaded => 'غير محمّل بعد',
          };
    final pagesLabel = ArabicNormalizer.formatNumber(
      edition.totalPages,
      useArabicDigits: useArabicDigits,
    );
    final sizeLabel = stats != null && stats.bytesUsed > 0
        ? stats.formattedSize
        : '~${ArabicNormalizer.formatNumber(edition.approxSizeMb, useArabicDigits: useArabicDigits)} م.ب كاملاً';

    return Card(
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: isSelected
            ? BorderSide(color: theme.colorScheme.primary, width: 1.6)
            : BorderSide(color: ext.cardBorder),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _EditionThumbnail(edition: edition),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Wrap(
                        spacing: 6,
                        runSpacing: 4,
                        children: [
                          _Badge(
                            label: edition.riwayahGroup.labelAr,
                            bg: ext.subtleBadgeSurface,
                            fg: theme.colorScheme.primary,
                          ),
                          if (edition.isIndoPak)
                            _Badge(
                              label: 'الخط الهندي',
                              bg: theme.colorScheme.secondaryContainer,
                              fg: theme.colorScheme.onSecondaryContainer,
                            ),
                          if (edition.supportsTajweedColors)
                            _Badge(
                              label: 'تجويد ملوّن',
                              bg: ext.goldContainer,
                              fg: ext.goldAccent,
                            ),
                          if (edition.hasAyahCoordinates)
                            _Badge(
                              label: 'تظليل الآيات',
                              bg: theme.colorScheme.primary.withValues(
                                alpha: 0.1,
                              ),
                              fg: theme.colorScheme.primary,
                            ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(edition.nameAr, style: theme.textTheme.titleSmall),
                      const SizedBox(height: 2),
                      Text(
                        edition.subtitleAr,
                        style: theme.textTheme.bodySmall,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '${edition.sourceLabelAr} • $pagesLabel صفحة',
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              spacing: 8,
              runSpacing: 4,
              children: [
                Text(
                  statusText,
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: stats?.status == MushafEditionDownloadStatus.complete
                        ? theme.colorScheme.primary
                        : theme.colorScheme.onSurface,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                Text(sizeLabel, style: theme.textTheme.labelSmall),
              ],
            ),
            if (isDownloading ||
                isPaused ||
                (stats != null &&
                    stats.status == MushafEditionDownloadStatus.partial)) ...[
              const SizedBox(height: 8),
              LinearProgressIndicator(
                value: isQueueTarget ? queue.progress : stats?.progress ?? 0.0,
              ),
            ],
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                FilledButton.icon(
                  onPressed: onOpen,
                  icon: const Icon(Icons.menu_book_rounded, size: 18),
                  label: Text(isSelected ? 'متابعة القراءة' : 'اختيار وقراءة'),
                ),
                if (isDownloading) ...[
                  OutlinedButton.icon(
                    onPressed: onPause,
                    icon: const Icon(Icons.pause_rounded, size: 18),
                    label: const Text('إيقاف مؤقت'),
                  ),
                  TextButton(onPressed: onCancel, child: const Text('إلغاء')),
                ] else if (stats?.status !=
                    MushafEditionDownloadStatus.complete) ...[
                  OutlinedButton.icon(
                    onPressed: onStartOrResume,
                    icon: const Icon(Icons.download_rounded, size: 18),
                    label: Text(
                      isPaused || (stats?.downloadedPages ?? 0) > 0
                          ? 'استئناف التحميل'
                          : 'تحميل المصحف كاملاً',
                    ),
                  ),
                ],
                if ((stats?.downloadedPages ?? 0) > 0 && !isDownloading)
                  TextButton.icon(
                    onPressed: onDelete,
                    icon: Icon(
                      Icons.delete_outline_rounded,
                      size: 18,
                      color: theme.colorScheme.error,
                    ),
                    label: Text(
                      'حذف البيانات',
                      style: TextStyle(color: theme.colorScheme.error),
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _EditionThumbnail extends ConsumerWidget {
  const _EditionThumbnail({required this.edition});

  final MushafEdition edition;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ext = context.wirdColors;
    final theme = Theme.of(context);
    final fileAsync = ref.watch(
      mushafPageFileProvider((
        editionId: edition.id,
        page: edition.thumbnailPage,
      )),
    );

    return ClipRRect(
      borderRadius: BorderRadius.circular(10),
      child: Container(
        width: 70,
        height: 108,
        decoration: BoxDecoration(
          color: ext.goldContainer,
          border: Border.all(color: ext.goldAccent.withValues(alpha: 0.4)),
          borderRadius: BorderRadius.circular(10),
        ),
        child: fileAsync.when(
          loading: () => Center(
            child: Icon(
              Icons.menu_book_outlined,
              color: ext.goldAccent.withValues(alpha: 0.7),
              size: 26,
            ),
          ),
          error: (_, _) => Center(
            child: Padding(
              padding: const EdgeInsets.all(4),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.cloud_off_rounded,
                    color: theme.colorScheme.onSurfaceVariant,
                    size: 20,
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'معاينة',
                    style: theme.textTheme.labelSmall?.copyWith(fontSize: 9),
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
            ),
          ),
          data: (File file) => Image.file(
            file,
            fit: BoxFit.cover,
            gaplessPlayback: true,
            errorBuilder: (_, _, _) =>
                Icon(Icons.menu_book_rounded, color: ext.goldAccent),
          ),
        ),
      ),
    );
  }
}

class _Badge extends StatelessWidget {
  const _Badge({required this.label, required this.bg, required this.fg});

  final String label;
  final Color bg;
  final Color fg;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        label,
        style: Theme.of(context).textTheme.labelSmall
            ?.copyWith(color: fg, fontWeight: FontWeight.w700),
      ),
    );
  }
}
