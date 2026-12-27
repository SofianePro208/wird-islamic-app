import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/router/app_router.dart';
import '../../../app/theme/wird_theme.dart';
import '../../../core/providers/core_providers.dart';
import '../../../core/utils/arabic_normalizer.dart';
import '../../../core/widgets/state_views.dart';
import '../../quran/domain/quran_entities.dart';
import '../../quran/presentation/quran_providers.dart';
import '../domain/sm2_entities.dart';
import 'memorization_providers.dart';

/// Dedicated SM-2 spaced repetition memorization review tracker.
class MemorizationReviewScreen extends ConsumerStatefulWidget {
  const MemorizationReviewScreen({super.key});

  @override
  ConsumerState<MemorizationReviewScreen> createState() =>
      _MemorizationReviewScreenState();
}

class _MemorizationReviewScreenState
    extends ConsumerState<MemorizationReviewScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  String _formatDate(DateTime date, {required bool useArabicDigits}) {
    final text =
        '${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')}/${date.year}';
    return useArabicDigits ? ArabicNormalizer.toArabicDigits(text) : text;
  }

  Future<void> _pickReminderTime(MemorizationReviewPrefs prefs) async {
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(
        hour: prefs.reminderHour,
        minute: prefs.reminderMinute,
      ),
    );
    if (picked == null || !mounted) return;
    await ref
        .read(memorizationReviewProvider.notifier)
        .updateReminder(
          enabled: true,
          hour: picked.hour,
          minute: picked.minute,
        );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final ext = context.wirdColors;
    final useArabicDigits = ref.watch(
      userPreferencesProvider.select((p) => p.useArabicDigits),
    );
    final reviewState = ref.watch(memorizationReviewProvider);
    final surahsAsync = ref.watch(surahsProvider);
    final juzAsync = ref.watch(juzListProvider);
    final now = DateTime.now();
    final dueItems = reviewState.dueToday(now);

    final memCountLabel = ArabicNormalizer.formatNumber(
      reviewState.items.length,
      useArabicDigits: useArabicDigits,
    );
    final dueCountLabel = ArabicNormalizer.formatNumber(
      dueItems.length,
      useArabicDigits: useArabicDigits,
    );

    return Scaffold(
      appBar: AppBar(
        title: const Text('المراجعة الذكية للحفظ'),
        bottom: TabBar(
          controller: _tabController,
          isScrollable: true,
          tabAlignment: TabAlignment.start,
          tabs: [
            Tab(text: 'مراجعة اليوم ($dueCountLabel)'),
            Tab(text: 'السور ($memCountLabel)'),
            const Tab(text: 'الأجزاء'),
          ],
        ),
      ),
      body: surahsAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (_, _) => WirdErrorView(
          message: 'تعذّر تحميل فهرس السور حالياً.',
          onAction: () => ref.invalidate(surahsProvider),
        ),
        data: (surahs) {
          final surahById = <int, SurahInfo>{for (final s in surahs) s.id: s};
          final reminderTime =
              '${reviewState.prefs.reminderHour.toString().padLeft(2, '0')}:${reviewState.prefs.reminderMinute.toString().padLeft(2, '0')}';

          return Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                child: Card(
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Wrap(
                          spacing: 10,
                          runSpacing: 8,
                          alignment: WrapAlignment.spaceBetween,
                          children: [
                            _StatBadge(
                              label: 'سور محفوظة',
                              value: memCountLabel,
                              color: theme.colorScheme.primary,
                            ),
                            _StatBadge(
                              label: 'مستحقة اليوم',
                              value: dueCountLabel,
                              color: dueItems.isEmpty
                                  ? theme.colorScheme.primary
                                  : ext.goldAccent,
                            ),
                          ],
                        ),
                        const Divider(height: 18),
                        SwitchListTile(
                          contentPadding: EdgeInsets.zero,
                          dense: true,
                          title: Text(
                            'تذكير يومي للمراجعة',
                            style: theme.textTheme.titleSmall,
                          ),
                          subtitle: Text(
                            reviewState.prefs.dailyReminderEnabled
                                ? 'يومياً الساعة ${useArabicDigits ? ArabicNormalizer.toArabicDigits(reminderTime) : reminderTime}'
                                : 'إشعار اختياري بموعد مراجعة الورد المحفوظ',
                          ),
                          value: reviewState.prefs.dailyReminderEnabled,
                          onChanged: (enabled) => unawaited(
                            ref
                                .read(memorizationReviewProvider.notifier)
                                .updateReminder(enabled: enabled),
                          ),
                        ),
                        if (reviewState.prefs.dailyReminderEnabled)
                          Align(
                            alignment: AlignmentDirectional.centerEnd,
                            child: TextButton.icon(
                              onPressed: () =>
                                  _pickReminderTime(reviewState.prefs),
                              icon: const Icon(
                                Icons.schedule_rounded,
                                size: 18,
                              ),
                              label: const Text('تغيير الوقت'),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
              Expanded(
                child: TabBarView(
                  controller: _tabController,
                  children: [
                    _DueTodayTab(
                      dueItems: dueItems,
                      surahById: surahById,
                      useArabicDigits: useArabicDigits,
                      onOpenSurah: (surah) => context.push(
                        '${AppRoutes.quranRead}?page=${surah.startPage}&surah=${surah.id}&ayah=1',
                      ),
                      onRate: (surahId, rating) async {
                        final updated = await ref
                            .read(memorizationReviewProvider.notifier)
                            .rateSurah(surahId, rating);
                        if (!context.mounted) return;
                        final daysText = ArabicNormalizer.formatNumber(
                          updated.intervalDays,
                          useArabicDigits: useArabicDigits,
                        );
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(
                              'المراجعة القادمة بعد $daysText يوم (${_formatDate(updated.nextReviewDate, useArabicDigits: useArabicDigits)}).',
                            ),
                          ),
                        );
                      },
                    ),
                    _SurahSelectTab(
                      surahs: surahs,
                      items: reviewState.items,
                      useArabicDigits: useArabicDigits,
                      formatDate: (d) =>
                          _formatDate(d, useArabicDigits: useArabicDigits),
                      onToggle: (id) => unawaited(
                        ref
                            .read(memorizationReviewProvider.notifier)
                            .toggleSurah(id),
                      ),
                    ),
                    _JuzSelectTab(
                      juzAsync: juzAsync,
                      surahs: surahs,
                      items: reviewState.items,
                      useArabicDigits: useArabicDigits,
                      onMarkRange: (ids, memorized) => unawaited(
                        ref
                            .read(memorizationReviewProvider.notifier)
                            .markSurahs(ids, memorized: memorized),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _StatBadge extends StatelessWidget {
  const _StatBadge({
    required this.label,
    required this.value,
    required this.color,
  });

  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.14),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Text(
            value,
            style: theme.textTheme.titleMedium?.copyWith(
              color: color,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        const SizedBox(width: 8),
        Text(label, style: theme.textTheme.bodyMedium),
      ],
    );
  }
}

class _DueTodayTab extends StatelessWidget {
  const _DueTodayTab({
    required this.dueItems,
    required this.surahById,
    required this.useArabicDigits,
    required this.onOpenSurah,
    required this.onRate,
  });

  final List<SurahReviewItem> dueItems;
  final Map<int, SurahInfo> surahById;
  final bool useArabicDigits;
  final ValueChanged<SurahInfo> onOpenSurah;
  final void Function(int surahId, MemorizationRating rating) onRate;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    if (dueItems.isEmpty) {
      return const WirdEmptyView(
        icon: Icons.verified_rounded,
        title: 'لا توجد مراجعات مستحقة اليوم',
        subtitle: 'حدّد السور أو الأجزاء التي تحفظها من التبويبات المجاورة لبدء جدول التكرار المتباعد.',
      );
    }

    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(16, 6, 16, 24),
      itemCount: dueItems.length,
      separatorBuilder: (_, _) => const SizedBox(height: 10),
      itemBuilder: (context, index) {
        final item = dueItems[index];
        final surah = surahById[item.surahId];
        if (surah == null) return const SizedBox.shrink();
        final repsText = ArabicNormalizer.formatNumber(
          item.repetitions,
          useArabicDigits: useArabicDigits,
        );
        return Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'سورة ${surah.nameAr}',
                      style: theme.textTheme.titleMedium,
                    ),
                    Text(
                      'مراجعات ناجحة: $repsText',
                      style: theme.textTheme.bodySmall,
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 6,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    FilledButton.tonalIcon(
                      onPressed: () => context.push(
                        '${AppRoutes.quranRead}?page=${surah.startPage}&surah=${surah.id}&ayah=1&hifz=1&hifzSurah=${surah.id}',
                      ),
                      icon: const Icon(Icons.visibility_off_outlined, size: 17),
                      label: const Text('اختبار التسميع'),
                    ),
                    TextButton.icon(
                      onPressed: () => onOpenSurah(surah),
                      icon: const Icon(Icons.menu_book_outlined, size: 18),
                      label: const Text('فتح'),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final rating in MemorizationRating.values)
                      _RatingChip(
                        rating: rating,
                        onPressed: () => onRate(surah.id, rating),
                      ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _RatingChip extends StatelessWidget {
  const _RatingChip({required this.rating, required this.onPressed});

  final MemorizationRating rating;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final ext = context.wirdColors;
    final color = switch (rating) {
      MemorizationRating.again => theme.colorScheme.error,
      MemorizationRating.hard => ext.goldAccent,
      MemorizationRating.good => theme.colorScheme.primary,
      MemorizationRating.easy => const Color(0xFF1F7A5C),
    };
    return ActionChip(
      label: Text(
        rating.labelAr,
        style: TextStyle(color: color, fontWeight: FontWeight.w700),
      ),
      side: BorderSide(color: color.withValues(alpha: 0.45)),
      backgroundColor: color.withValues(alpha: 0.08),
      onPressed: onPressed,
    );
  }
}

class _SurahSelectTab extends StatelessWidget {
  const _SurahSelectTab({
    required this.surahs,
    required this.items,
    required this.useArabicDigits,
    required this.formatDate,
    required this.onToggle,
  });

  final List<SurahInfo> surahs;
  final Map<int, SurahReviewItem> items;
  final bool useArabicDigits;
  final String Function(DateTime date) formatDate;
  final ValueChanged<int> onToggle;

  @override
  Widget build(BuildContext context) {
    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
      itemCount: surahs.length,
      separatorBuilder: (_, _) => const Divider(height: 1),
      itemBuilder: (context, index) {
        final surah = surahs[index];
        final review = items[surah.id];
        final idLabel = ArabicNormalizer.formatNumber(
          surah.id,
          useArabicDigits: useArabicDigits,
        );
        final ayahCountLabel = ArabicNormalizer.formatNumber(
          surah.ayahCount,
          useArabicDigits: useArabicDigits,
        );
        return CheckboxListTile(
          value: review != null,
          onChanged: (_) => onToggle(surah.id),
          title: Text('$idLabel. سورة ${surah.nameAr}'),
          subtitle: Text(
            review != null
                ? 'الموعد القادم: ${formatDate(review.nextReviewDate)}'
                : '$ayahCountLabel آية',
          ),
        );
      },
    );
  }
}

class _JuzSelectTab extends StatelessWidget {
  const _JuzSelectTab({
    required this.juzAsync,
    required this.surahs,
    required this.items,
    required this.useArabicDigits,
    required this.onMarkRange,
  });

  final AsyncValue<List<JuzSummary>> juzAsync;
  final List<SurahInfo> surahs;
  final Map<int, SurahReviewItem> items;
  final bool useArabicDigits;
  final void Function(Iterable<int> surahIds, bool memorized) onMarkRange;

  @override
  Widget build(BuildContext context) {
    return juzAsync.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (_, _) => const Center(child: Text('تعذّر تحميل الأجزاء.')),
      data: (juzList) {
        return ListView.separated(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
          itemCount: juzList.length,
          separatorBuilder: (_, _) => const Divider(height: 1),
          itemBuilder: (context, index) {
            final juz = juzList[index];
            final nextStartSurah = index + 1 < juzList.length
                ? juzList[index + 1].startSurahId
                : 115;
            final startSurah = juz.startSurahId;
            final endSurah = nextStartSurah > startSurah
                ? (nextStartSurah -
                      (index + 1 < juzList.length &&
                              juzList[index + 1].startAyahNumber == 1
                          ? 1
                          : 0))
                : startSurah;
            final ids = <int>[
              for (final s in surahs)
                if (s.id >= startSurah &&
                    s.id <= endSurah.clamp(startSurah, 114))
                  s.id,
            ];
            final allDone = ids.isNotEmpty && ids.every(items.containsKey);
            final juzLabel = ArabicNormalizer.formatNumber(
              juz.juzNumber,
              useArabicDigits: useArabicDigits,
            );
            return CheckboxListTile(
              value: allDone,
              onChanged: (v) => onMarkRange(ids, v ?? false),
              title: Text('الجزء $juzLabel'),
              subtitle: Text('يبدأ من سورة ${juz.startSurahNameAr}'),
            );
          },
        );
      },
    );
  }
}
