import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/theme/wird_theme.dart';
import '../../../core/providers/core_providers.dart';
import '../../../core/utils/arabic_normalizer.dart';
import '../../../core/widgets/state_views.dart';
import '../domain/audio_entities.dart';
import '../domain/quran_entities.dart';
import 'quran_providers.dart';
import 'tafsir_audio_providers.dart';

/// Unified offline storage screen managing downloadable Tafsirs and Surahs.
class QuranDownloadsScreen extends ConsumerStatefulWidget {
  const QuranDownloadsScreen({super.key});

  @override
  ConsumerState<QuranDownloadsScreen> createState() =>
      _QuranDownloadsScreenState();
}

class _QuranDownloadsScreenState extends ConsumerState<QuranDownloadsScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('إدارة التفاسير والتنزيلات'),
        bottom: TabBar(
          controller: _tabController,
          tabs: const [
            Tab(text: 'التفاسير العربية'),
            Tab(text: 'التلاوات المحمّلة'),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabController,
        children: const [_TafsirDownloadsTab(), _AudioDownloadsTab()],
      ),
    );
  }
}

class _TafsirDownloadsTab extends ConsumerWidget {
  const _TafsirDownloadsTab();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final ext = context.wirdColors;
    final statusesAsync = ref.watch(tafsirStatusesProvider);
    final downloads = ref.watch(downloadsControllerProvider);
    final activeSlug = ref.watch(activeTafsirSlugProvider);
    final useArabicDigits = ref.watch(
      userPreferencesProvider.select((p) => p.useArabicDigits),
    );

    return statusesAsync.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (error, _) => WirdErrorView(
        message: 'تعذّر قراءة قائمة التفاسير.',
        onAction: () => ref.invalidate(tafsirStatusesProvider),
      ),
      data: (statuses) => ListView.separated(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
        itemCount: statuses.length,
        separatorBuilder: (context, index) => const SizedBox(height: 12),
        itemBuilder: (context, index) {
          final status = statuses[index];
          final edition = status.edition;
          final progress = downloads.tafsirProgress[edition.slug];
          final isDownloading = progress != null;
          final isSelected = activeSlug == edition.slug;
          final countLabel = ArabicNormalizer.formatNumber(
            status.cachedAyahCount,
            useArabicDigits: useArabicDigits,
          );
          final totalLabel = ArabicNormalizer.formatNumber(
            QuranConstants.totalAyahs,
            useArabicDigits: useArabicDigits,
          );

          return Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              edition.nameAr,
                              style: theme.textTheme.titleMedium,
                            ),
                            Text(
                              edition.authorAr,
                              style: theme.textTheme.labelSmall?.copyWith(
                                color: ext.goldAccent,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: status.isComplete
                              ? ext.subtleBadgeSurface
                              : ext.goldContainer,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text(
                          edition.isBundledOffline
                              ? 'مدمج دون إنترنت'
                              : status.isComplete
                              ? 'محمّل'
                              : 'عند الطلب',
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: status.isComplete
                                ? theme.colorScheme.primary
                                : ext.goldAccent,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(edition.descriptionAr, style: theme.textTheme.bodySmall),
                  if (status.cachedAyahCount > 0) ...[
                    const SizedBox(height: 6),
                    Text(
                      'الآيات المخزّنة محلياً: $countLabel / $totalLabel',
                      style: theme.textTheme.labelSmall,
                    ),
                  ],
                  if (isDownloading) ...[
                    const SizedBox(height: 12),
                    LinearProgressIndicator(value: progress),
                    const SizedBox(height: 6),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'جاري التحميل... ${(progress * 100).round()}%',
                          style: theme.textTheme.labelSmall,
                        ),
                        TextButton(
                          onPressed: () => ref
                              .read(downloadsControllerProvider.notifier)
                              .cancelTafsir(edition.slug),
                          child: const Text('إلغاء'),
                        ),
                      ],
                    ),
                  ] else ...[
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        if (status.isComplete)
                          FilledButton.tonalIcon(
                            onPressed: isSelected
                                ? null
                                : () => unawaited(
                                    ref
                                        .read(activeTafsirSlugProvider.notifier)
                                        .select(edition.slug),
                                  ),
                            icon: Icon(
                              isSelected
                                  ? Icons.check_rounded
                                  : Icons.visibility_outlined,
                              size: 18,
                            ),
                            label: Text(
                              isSelected
                                  ? 'التفسير الافتراضي'
                                  : 'تفعيل للقراءة',
                            ),
                          )
                        else
                          FilledButton.icon(
                            onPressed: () async {
                              final failure = await ref
                                  .read(downloadsControllerProvider.notifier)
                                  .downloadTafsir(edition);
                              if (!context.mounted) {
                                return;
                              }
                              if (failure != null) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(content: Text(failure.message)),
                                );
                              } else {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: Text(
                                      'تم تحميل ${edition.nameAr} بنجاح.',
                                    ),
                                  ),
                                );
                              }
                            },
                            icon: const Icon(Icons.download_rounded, size: 18),
                            label: const Text('تحميل التفسير'),
                          ),
                        if (!edition.isBundledOffline && status.isComplete)
                          OutlinedButton.icon(
                            onPressed: () async {
                              final failure = await ref
                                  .read(downloadsControllerProvider.notifier)
                                  .deleteTafsir(edition.slug);
                              if (!context.mounted) {
                                return;
                              }
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text(
                                    failure?.message ??
                                        'تم حذف ${edition.nameAr} لتحرير المساحة.',
                                  ),
                                ),
                              );
                            },
                            icon: Icon(
                              Icons.delete_outline_rounded,
                              size: 18,
                              color: theme.colorScheme.error,
                            ),
                            label: Text(
                              'حذف',
                              style: TextStyle(color: theme.colorScheme.error),
                            ),
                          ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

class _AudioDownloadsTab extends ConsumerWidget {
  const _AudioDownloadsTab();

  String _formatBytes(int bytes) {
    if (bytes < 1024 * 1024) {
      return '${(bytes / 1024).toStringAsFixed(0)} KB';
    }
    return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final ext = context.wirdColors;
    final downloadsAsync = ref.watch(downloadedSurahsProvider);
    final surahs = ref.watch(surahsProvider).asData?.value ?? const [];
    final surahNames = <int, String>{for (final s in surahs) s.id: s.nameAr};

    return downloadsAsync.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (error, _) => WirdErrorView(
        message: 'تعذّر قراءة التلاوات المحمّلة.',
        onAction: () => ref.invalidate(downloadedSurahsProvider),
      ),
      data: (items) {
        if (items.isEmpty) {
          return const WirdEmptyView(
            icon: Icons.audio_file_outlined,
            title: 'لا توجد سور محمّلة بعد',
            subtitle: 'افتح المشغل الصوتي لتحميل أي سورة بصوت قارئك المفضل والاستماع بدون إنترنت.',
          );
        }

        final totalBytes = items.fold<int>(0, (sum, item) => sum + item.bytes);
        final grouped = <String, List<DownloadedSurahAudio>>{};
        for (final item in items) {
          grouped.putIfAbsent(item.reciterId, () => []).add(item);
        }

        return ListView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
          children: [
            Card(
              color: ext.subtleBadgeSurface,
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Row(
                  children: [
                    Icon(
                      Icons.storage_rounded,
                      color: theme.colorScheme.primary,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'إجمالي المساحة المستخدمة: ${_formatBytes(totalBytes)} '
                        '(${items.length} سورة)',
                        style: theme.textTheme.titleSmall,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
            for (final entry in grouped.entries) ...[
              Builder(
                builder: (context) {
                  final reciter = QuranReciter.byId(entry.key);
                  final reciterBytes = entry.value.fold<int>(
                    0,
                    (sum, item) => sum + item.bytes,
                  );
                  return Card(
                    margin: const EdgeInsets.only(bottom: 12),
                    child: Column(
                      children: [
                        ListTile(
                          title: Text(
                            reciter.nameAr,
                            style: theme.textTheme.titleSmall,
                          ),
                          subtitle: Text(
                            '${reciter.riwayah.labelAr} • ${_formatBytes(reciterBytes)}',
                            style: theme.textTheme.bodySmall,
                          ),
                          trailing: TextButton(
                            onPressed: () async {
                              final failure = await ref
                                  .read(downloadsControllerProvider.notifier)
                                  .deleteReciter(entry.key);
                              if (!context.mounted) {
                                return;
                              }
                              if (failure != null) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(content: Text(failure.message)),
                                );
                              }
                            },
                            child: Text(
                              'حذف الكل',
                              style: TextStyle(color: theme.colorScheme.error),
                            ),
                          ),
                        ),
                        const Divider(),
                        for (final item in entry.value)
                          ListTile(
                            dense: true,
                            leading: Icon(
                              Icons.offline_pin_rounded,
                              size: 18,
                              color: theme.colorScheme.primary,
                            ),
                            title: Text(
                              'سورة ${surahNames[item.surahId] ?? item.surahId}',
                            ),
                            subtitle: Text(_formatBytes(item.bytes)),
                            trailing: IconButton(
                              tooltip: 'حذف السورة',
                              onPressed: () async {
                                final failure = await ref
                                    .read(downloadsControllerProvider.notifier)
                                    .deleteSurah(item.reciterId, item.surahId);
                                if (!context.mounted) {
                                  return;
                                }
                                if (failure != null) {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(content: Text(failure.message)),
                                  );
                                }
                              },
                              icon: const Icon(
                                Icons.delete_outline_rounded,
                                size: 20,
                              ),
                            ),
                          ),
                      ],
                    ),
                  );
                },
              ),
            ],
          ],
        );
      },
    );
  }
}
