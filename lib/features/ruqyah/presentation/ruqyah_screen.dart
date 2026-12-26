import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';

import '../../../app/theme/wird_theme.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/providers/core_providers.dart';
import '../../../core/utils/arabic_normalizer.dart';
import '../../quran/presentation/tafsir_audio_providers.dart';
import '../domain/ruqyah_entities.dart';
import 'ruqyah_providers.dart';

/// Comprehensive offline Ruqyah Shariah screen with:
/// - Tab 1: Verbatim Tanzil Quranic verses & Sahih Sunnah duas w/ interactive
///   repetition counters, haptics, category filter, copy & share.
/// - Tab 2: Verified downloadable audio Ruqyah tracks integrated with
///   `QuranAudioHandler`.
class RuqyahScreen extends ConsumerStatefulWidget {
  const RuqyahScreen({super.key, this.initialTab = 0});

  final int initialTab;

  @override
  ConsumerState<RuqyahScreen> createState() => _RuqyahScreenState();
}

class _RuqyahScreenState extends ConsumerState<RuqyahScreen> {
  final Map<String, int> _remainingById = <String, int>{};
  String _selectedCategory = 'all';

  int _remainingFor(RuqyahItem item) => _remainingById[item.id] ?? item.repeat;

  void _decrement(RuqyahItem item) {
    final current = _remainingFor(item);
    if (current <= 0) {
      return;
    }
    final next = current - 1;
    setState(() => _remainingById[item.id] = next);
    if (next == 0) {
      unawaited(HapticFeedback.mediumImpact());
    } else {
      unawaited(HapticFeedback.selectionClick());
    }
  }

  void _resetAll(List<RuqyahItem> items) {
    setState(() {
      for (final item in items) {
        _remainingById[item.id] = item.repeat;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final itemsAsync = ref.watch(ruqyahItemsProvider);

    return DefaultTabController(
      length: 2,
      initialIndex: widget.initialTab.clamp(0, 1),
      child: Scaffold(
        appBar: AppBar(
          title: const Text('الرقية الشرعية'),
          actions: [
            if (itemsAsync.hasValue)
              IconButton(
                tooltip: 'إعادة ضبط العدادات',
                onPressed: () => _resetAll(itemsAsync.value!),
                icon: const Icon(Icons.refresh_rounded),
              ),
          ],
          bottom: const TabBar(
            tabs: [
              Tab(text: 'النص والأدعية'),
              Tab(text: 'الاستماع والتحميل'),
            ],
          ),
        ),
        body: TabBarView(
          children: [
            _RuqyahTextTab(
              itemsAsync: itemsAsync,
              selectedCategory: _selectedCategory,
              onSelectCategory: (cat) =>
                  setState(() => _selectedCategory = cat),
              remainingFor: _remainingFor,
              onDecrement: _decrement,
              onResetItem: (item) =>
                  setState(() => _remainingById[item.id] = item.repeat),
            ),
            const _RuqyahAudioTab(),
          ],
        ),
      ),
    );
  }
}

class _RuqyahTextTab extends ConsumerWidget {
  const _RuqyahTextTab({
    required this.itemsAsync,
    required this.selectedCategory,
    required this.onSelectCategory,
    required this.remainingFor,
    required this.onDecrement,
    required this.onResetItem,
  });

  final AsyncValue<List<RuqyahItem>> itemsAsync;
  final String selectedCategory;
  final ValueChanged<String> onSelectCategory;
  final int Function(RuqyahItem) remainingFor;
  final ValueChanged<RuqyahItem> onDecrement;
  final ValueChanged<RuqyahItem> onResetItem;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final ext = context.wirdColors;
    final prefs = ref.watch(userPreferencesProvider);

    return itemsAsync.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (err, _) => Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(
            'تعذّر تحميل نصوص الرقية الشرعية محلياً.',
            style: theme.textTheme.bodyMedium,
            textAlign: TextAlign.center,
          ),
        ),
      ),
      data: (items) {
        final categories = <String, String>{'all': 'الكل'};
        for (final item in items) {
          categories[item.category] = item.categoryAr;
        }
        final filtered = selectedCategory == 'all'
            ? items
            : items
                  .where((item) => item.category == selectedCategory)
                  .toList(growable: false);
        final completedCount = items.where((i) => remainingFor(i) == 0).length;
        final progress = items.isEmpty ? 0.0 : completedCount / items.length;

        return ListView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
          children: [
            Card(
              color: ext.subtleBadgeSurface,
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            'تقدّم قراءة الرقية',
                            style: theme.textTheme.titleSmall,
                          ),
                        ),
                        Text(
                          '${ArabicNormalizer.formatNumber(completedCount, useArabicDigits: prefs.useArabicDigits)}'
                          ' / '
                          '${ArabicNormalizer.formatNumber(items.length, useArabicDigits: prefs.useArabicDigits)}',
                          style: theme.textTheme.titleSmall?.copyWith(
                            color: theme.colorScheme.primary,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    LinearProgressIndicator(value: progress),
                    const SizedBox(height: 6),
                    Text(
                      'انقر على البطاقة للعد التنازلي. جميع النصوص القرآنية مطابقة للرسم العثماني دون إنترنت.',
                      style: theme.textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                for (final entry in categories.entries)
                  ChoiceChip(
                    label: Text(entry.value),
                    selected: selectedCategory == entry.key,
                    onSelected: (_) => onSelectCategory(entry.key),
                  ),
              ],
            ),
            const SizedBox(height: 14),
            for (final item in filtered) ...[
              _RuqyahItemCard(
                item: item,
                remaining: remainingFor(item),
                quranFontScale: prefs.quranFontScale,
                useArabicDigits: prefs.useArabicDigits,
                onTapCount: () => onDecrement(item),
                onReset: () => onResetItem(item),
              ),
              const SizedBox(height: 12),
            ],
          ],
        );
      },
    );
  }
}

class _RuqyahItemCard extends StatelessWidget {
  const _RuqyahItemCard({
    required this.item,
    required this.remaining,
    required this.quranFontScale,
    required this.useArabicDigits,
    required this.onTapCount,
    required this.onReset,
  });

  final RuqyahItem item;
  final int remaining;
  final double quranFontScale;
  final bool useArabicDigits;
  final VoidCallback onTapCount;
  final VoidCallback onReset;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final ext = context.wirdColors;
    final done = remaining == 0;
    final remLabel = ArabicNormalizer.formatNumber(
      remaining,
      useArabicDigits: useArabicDigits,
    );
    final totalLabel = ArabicNormalizer.formatNumber(
      item.repeat,
      useArabicDigits: useArabicDigits,
    );

    return Card(
      clipBehavior: Clip.antiAlias,
      color: done ? theme.colorScheme.primary.withValues(alpha: 0.08) : null,
      child: InkWell(
        onTap: done ? null : onTapCount,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(item.title, style: theme.textTheme.titleSmall),
                        const SizedBox(height: 2),
                        Text(
                          item.reference,
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: ext.goldAccent,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: done
                          ? theme.colorScheme.primary
                          : ext.subtleBadgeSurface,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Text(
                      done ? 'تمّت ✓' : '$remLabel / $totalLabel',
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: done ? Colors.white : theme.colorScheme.primary,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Text(
                item.text,
                style: item.isQuran
                    ? TextStyle(
                        fontFamily: AppConstants.quranFontFamily,
                        fontSize: 21 * quranFontScale.clamp(0.85, 1.35),
                        height: 2.0,
                        color: theme.colorScheme.onSurface,
                      )
                    : theme.textTheme.bodyLarge?.copyWith(height: 1.8),
              ),
              const SizedBox(height: 10),
              Text(
                'المصدر: ${item.source}',
                style: theme.textTheme.labelSmall?.copyWith(
                  color: theme.colorScheme.primary,
                ),
              ),
              if (item.note.isNotEmpty) ...[
                const SizedBox(height: 4),
                Text(item.note, style: theme.textTheme.bodySmall),
              ],
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 4,
                children: [
                  TextButton.icon(
                    onPressed: () {
                      unawaited(
                        Clipboard.setData(
                          ClipboardData(
                            text:
                                '${item.title}\n${item.text}\n(${item.reference} — ${item.source})',
                          ),
                        ),
                      );
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('تم نسخ النص بنجاح.')),
                      );
                    },
                    icon: const Icon(Icons.copy_rounded, size: 16),
                    label: const Text('نسخ'),
                  ),
                  TextButton.icon(
                    onPressed: () => unawaited(
                      SharePlus.instance.share(
                        ShareParams(
                          text:
                              '${item.title}\n\n${item.text}\n\n(${item.reference} — ${item.source})\nمن تطبيق وِرد',
                        ),
                      ),
                    ),
                    icon: const Icon(Icons.share_rounded, size: 16),
                    label: const Text('مشاركة'),
                  ),
                  if (remaining < item.repeat)
                    TextButton.icon(
                      onPressed: onReset,
                      icon: const Icon(Icons.replay_rounded, size: 16),
                      label: const Text('إعادة'),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _RuqyahAudioTab extends ConsumerWidget {
  const _RuqyahAudioTab();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final ext = context.wirdColors;
    final downloads = ref.watch(ruqyahDownloadsProvider);
    final handler = ref.read(quranAudioHandlerProvider);
    final snapshot =
        ref.watch(audioSnapshotProvider).asData?.value ?? handler.snapshot;

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
      children: [
        Card(
          color: ext.subtleBadgeSurface,
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Text(
              'استمع للرقية الشرعية مباشرة عبر الإنترنت أو حمّلها محلياً '
              'للاستماع في أي وقت دون إنترنت. يتم حفظ الملفات بطريقة آمنة '
              '(ملف مؤقت ثم التثبيت بعد اكتمال التحميل).',
              style: theme.textTheme.bodySmall,
            ),
          ),
        ),
        const SizedBox(height: 14),
        for (final track in RuqyahAudioTrack.catalog) ...[
          Builder(
            builder: (context) {
              final isDownloaded = downloads.downloadedIds.contains(track.id);
              final progress = downloads.progressById[track.id];
              final isActive =
                  snapshot.isActive &&
                  snapshot.isDirectAudio &&
                  snapshot.customTitleAr == track.titleAr &&
                  snapshot.customSubtitleAr == track.reciterNameAr;

              return Card(
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            width: 44,
                            height: 44,
                            decoration: BoxDecoration(
                              color: ext.subtleBadgeSurface,
                              borderRadius: BorderRadius.circular(14),
                            ),
                            child: Icon(
                              isActive && snapshot.isPlaying
                                  ? Icons.graphic_eq_rounded
                                  : Icons.health_and_safety_rounded,
                              color: theme.colorScheme.primary,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  track.reciterNameAr,
                                  style: theme.textTheme.titleSmall,
                                ),
                                Text(
                                  '${track.titleAr} • ${track.approxSizeLabel}'
                                  '${isDownloaded ? ' • محمّل محلياً' : ''}',
                                  style: theme.textTheme.bodySmall,
                                ),
                              ],
                            ),
                          ),
                          IconButton(
                            tooltip: isActive && snapshot.isPlaying
                                ? 'إيقاف مؤقت'
                                : 'تشغيل',
                            onPressed: () async {
                              if (isActive) {
                                await (snapshot.isPlaying
                                    ? handler.pause()
                                    : handler.play());
                                return;
                              }
                              final local = await ref
                                  .read(ruqyahRepositoryProvider)
                                  .getLocalTrackFile(track.id);
                              await handler.playDirectAudio(
                                id: track.id,
                                title: track.titleAr,
                                subtitle: track.reciterNameAr,
                                url: track.url,
                                localFilePath: local?.path,
                              );
                            },
                            icon: Icon(
                              isActive && snapshot.isPlaying
                                  ? Icons.pause_circle_filled_rounded
                                  : Icons.play_circle_filled_rounded,
                              color: theme.colorScheme.primary,
                              size: 36,
                            ),
                          ),
                        ],
                      ),
                      if (progress != null) ...[
                        const SizedBox(height: 10),
                        LinearProgressIndicator(value: progress),
                        const SizedBox(height: 4),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              'جاري التحميل... ${(progress * 100).round()}%',
                              style: theme.textTheme.labelSmall,
                            ),
                            TextButton(
                              onPressed: () => ref
                                  .read(ruqyahDownloadsProvider.notifier)
                                  .cancel(track.id),
                              child: const Text('إلغاء'),
                            ),
                          ],
                        ),
                      ] else ...[
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 8,
                          children: [
                            if (isDownloaded)
                              OutlinedButton.icon(
                                onPressed: () => unawaited(
                                  ref
                                      .read(ruqyahDownloadsProvider.notifier)
                                      .delete(track.id),
                                ),
                                icon: const Icon(
                                  Icons.delete_outline_rounded,
                                  size: 18,
                                ),
                                label: const Text('حذف الملف المحلي'),
                              )
                            else
                              OutlinedButton.icon(
                                onPressed: () async {
                                  final failure = await ref
                                      .read(ruqyahDownloadsProvider.notifier)
                                      .download(track);
                                  if (!context.mounted) {
                                    return;
                                  }
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(
                                      content: Text(
                                        failure?.message ??
                                            'تم تحميل رقية ${track.reciterNameAr} للاستماع بدون إنترنت.',
                                      ),
                                    ),
                                  );
                                },
                                icon: const Icon(
                                  Icons.download_rounded,
                                  size: 18,
                                ),
                                label: const Text('تحميل دون إنترنت'),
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
          const SizedBox(height: 10),
        ],
      ],
    );
  }
}
