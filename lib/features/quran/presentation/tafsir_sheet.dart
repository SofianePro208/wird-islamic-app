import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';

import '../../../app/router/app_router.dart';
import '../../../app/theme/wird_theme.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/errors/failures.dart';
import '../../../core/providers/core_providers.dart';
import '../../../core/utils/arabic_normalizer.dart';
import '../../../core/widgets/state_views.dart';
import '../domain/quran_entities.dart';
import '../domain/quran_study_entities.dart';
import '../domain/tafsir_entities.dart';
import 'quran_study_providers.dart';
import 'tafsir_audio_providers.dart';

/// Opens the 4-tab Ayah Detail Bottom Sheet:
/// التفسير | غريب القرآن | أسباب النزول | الترجمة
Future<void> showTafsirSheet(
  BuildContext context,
  AyahEntry ayah, {
  int initialTab = 0,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    useSafeArea: true,
    builder: (_) => _TafsirBottomSheet(ayah: ayah, initialTab: initialTab),
  );
}

class _TafsirBottomSheet extends ConsumerStatefulWidget {
  const _TafsirBottomSheet({required this.ayah, this.initialTab = 0});

  final AyahEntry ayah;
  final int initialTab;

  @override
  ConsumerState<_TafsirBottomSheet> createState() => _TafsirBottomSheetState();
}

class _TafsirBottomSheetState extends ConsumerState<_TafsirBottomSheet>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(
      length: 4,
      initialIndex: widget.initialTab.clamp(0, 3),
      vsync: this,
    );
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final ext = context.wirdColors;
    final prefs = ref.watch(userPreferencesProvider);
    final ayah = widget.ayah;
    final hafsAyahNumber =
        (ayah.riwayah == QuranRiwayah.warsh &&
            ayah.hafsRefAyahs != null &&
            ayah.hafsRefAyahs!.isNotEmpty)
        ? ayah.hafsRefAyahs!.first
        : ayah.ayahNumber;

    final ayahLabel = ArabicNormalizer.formatNumber(
      ayah.ayahNumber,
      useArabicDigits: prefs.useArabicDigits,
    );
    final hafsAyahLabel = ArabicNormalizer.formatNumber(
      hafsAyahNumber,
      useArabicDigits: prefs.useArabicDigits,
    );

    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.78,
      minChildSize: 0.48,
      maxChildSize: 0.95,
      builder: (context, scrollController) {
        return Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'سورة ${ayah.surahNameAr} • آية $ayahLabel',
                          style: theme.textTheme.titleMedium,
                        ),
                        if (ayah.riwayah == QuranRiwayah.warsh &&
                            hafsAyahNumber != ayah.ayahNumber)
                          Text(
                            'الموافق لترقيم حفص: آية $hafsAyahLabel',
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: ext.goldAccent,
                            ),
                          ),
                      ],
                    ),
                  ),
                  TextButton.icon(
                    onPressed: () {
                      Navigator.of(context).pop();
                      unawaited(context.push(AppRoutes.quranDownloads));
                    },
                    icon: const Icon(Icons.download_outlined, size: 18),
                    label: const Text('التفاسير'),
                  ),
                ],
              ),
            ),
            TabBar(
              controller: _tabController,
              isScrollable: true,
              tabAlignment: TabAlignment.start,
              tabs: const [
                Tab(text: 'التفسير'),
                Tab(text: 'غريب القرآن'),
                Tab(text: 'أسباب النزول'),
                Tab(text: 'الترجمة'),
              ],
            ),
            Expanded(
              child: TabBarView(
                controller: _tabController,
                children: [
                  _TafsirTab(
                    ayah: ayah,
                    hafsAyahNumber: hafsAyahNumber,
                    scrollController: scrollController,
                    quranFontScale: prefs.quranFontScale,
                  ),
                  _GharibTab(
                    surahId: ayah.surahId,
                    ayahNumber: hafsAyahNumber,
                    scrollController: scrollController,
                  ),
                  _AsbabTab(
                    surahId: ayah.surahId,
                    ayahNumber: hafsAyahNumber,
                    scrollController: scrollController,
                  ),
                  _TranslationTab(
                    ayah: ayah,
                    hafsAyahNumber: hafsAyahNumber,
                    scrollController: scrollController,
                  ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }
}

class _TafsirTab extends ConsumerWidget {
  const _TafsirTab({
    required this.ayah,
    required this.hafsAyahNumber,
    required this.scrollController,
    required this.quranFontScale,
  });

  final AyahEntry ayah;
  final int hafsAyahNumber;
  final ScrollController scrollController;
  final double quranFontScale;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final ext = context.wirdColors;
    final activeSlug = ref.watch(activeTafsirSlugProvider);
    final verseAsync = ref.watch(
      verseTafsirProvider((
        editionSlug: activeSlug,
        surahId: ayah.surahId,
        ayahNumber: hafsAyahNumber,
      )),
    );
    final statuses =
        ref.watch(tafsirStatusesProvider).asData?.value ?? const [];
    final statusMap = <String, TafsirEditionStatus>{
      for (final s in statuses) s.edition.slug: s,
    };

    return ListView(
      controller: scrollController,
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 24),
      children: [
        SizedBox(
          height: 40,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: TafsirEdition.catalog.length,
            separatorBuilder: (_, _) => const SizedBox(width: 8),
            itemBuilder: (context, index) {
              final edition = TafsirEdition.catalog[index];
              final isSelected = edition.slug == activeSlug;
              final isReady =
                  edition.isBundledOffline ||
                  (statusMap[edition.slug]?.isComplete ?? false);
              return ChoiceChip(
                avatar: isReady
                    ? null
                    : const Icon(Icons.cloud_download_outlined, size: 16),
                label: Text(edition.nameAr),
                selected: isSelected,
                onSelected: (_) => unawaited(
                  ref
                      .read(activeTafsirSlugProvider.notifier)
                      .select(edition.slug),
                ),
              );
            },
          ),
        ),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: ext.mushafSurface,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: ext.cardBorder),
          ),
          child: Text(
            ayah.textUthmani,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontFamily: ayah.riwayah == QuranRiwayah.warsh
                  ? AppConstants.warshFontFamily
                  : AppConstants.quranFontFamily,
              fontSize: 20 * quranFontScale.clamp(0.85, 1.35),
              height: 2.0,
              color: ext.mushafText,
            ),
          ),
        ),
        const SizedBox(height: 14),
        verseAsync.when(
          loading: () => const Padding(
            padding: EdgeInsets.symmetric(vertical: 32),
            child: Center(child: CircularProgressIndicator()),
          ),
          error: (error, stackTrace) {
            final message = error is Failure
                ? error.message
                : 'تعذّر تحميل التفسير حالياً.';
            return WirdErrorView(
              icon: Icons.menu_book_outlined,
              title: 'التفسير غير متوفر محلياً',
              message: message,
              technicalDetails: formatTechnicalDetails(error, stackTrace),
              actionLabel: 'فتح إدارة التفاسير',
              onAction: () {
                Navigator.of(context).pop();
                unawaited(context.push(AppRoutes.quranDownloads));
              },
            );
          },
          data: (verse) => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                verse.edition.authorAr,
                style: theme.textTheme.labelMedium?.copyWith(
                  color: ext.goldAccent,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 8),
              SelectableText(
                verse.text,
                style: theme.textTheme.bodyLarge?.copyWith(height: 1.8),
              ),
              const SizedBox(height: 18),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  OutlinedButton.icon(
                    onPressed: () async {
                      final text = _formatShareText(ayah, verse);
                      await Clipboard.setData(ClipboardData(text: text));
                      if (!context.mounted) return;
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('تم نسخ الآية والتفسير.')),
                      );
                    },
                    icon: const Icon(Icons.copy_rounded, size: 18),
                    label: const Text('نسخ'),
                  ),
                  FilledButton.tonalIcon(
                    onPressed: () async {
                      await SharePlus.instance.share(
                        ShareParams(text: _formatShareText(ayah, verse)),
                      );
                    },
                    icon: const Icon(Icons.share_rounded, size: 18),
                    label: const Text('مشاركة'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }

  String _formatShareText(AyahEntry ayah, TafsirVerse verse) {
    return '﴿ ${ayah.textUthmani} ﴾ [${ayah.surahNameAr}: ${ayah.ayahNumber}]\n\n'
        '${verse.edition.nameAr}:\n${verse.text}\n\n— تطبيق وِرد';
  }
}

class _GharibTab extends ConsumerWidget {
  const _GharibTab({
    required this.surahId,
    required this.ayahNumber,
    required this.scrollController,
  });

  final int surahId;
  final int ayahNumber;
  final ScrollController scrollController;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final ext = context.wirdColors;
    final async = ref.watch(
      verseGharibProvider((surahId: surahId, ayahNumber: ayahNumber)),
    );

    return async.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (_, _) => const Center(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Text('تعذّر تحميل معاني الكلمات لهذه الآية.'),
        ),
      ),
      data: (entry) {
        if (entry == null || entry.terms.isEmpty) {
          return const WirdEmptyView(
            icon: Icons.translate_rounded,
            title: 'لا توجد كلمات غريبة مسجلة',
            subtitle: 'معاني هذه الآية واضحة ومبسّطة ويمكنك الرجوع إلى تبويب التفسير الميسّر.',
          );
        }
        return ListView(
          controller: scrollController,
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
          children: [
            Text(
              'معاني الكلمات والمفردات القرآنية',
              style: theme.textTheme.labelMedium?.copyWith(
                color: ext.goldAccent,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 10),
            for (final item in entry.terms)
              Card(
                margin: const EdgeInsets.only(bottom: 8),
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (item.term.isNotEmpty) ...[
                        Text(
                          item.term,
                          style: theme.textTheme.titleSmall?.copyWith(
                            color: theme.colorScheme.primary,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 4),
                      ],
                      SelectableText(
                        item.meaning,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          height: 1.7,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}

class _AsbabTab extends ConsumerWidget {
  const _AsbabTab({
    required this.surahId,
    required this.ayahNumber,
    required this.scrollController,
  });

  final int surahId;
  final int ayahNumber;
  final ScrollController scrollController;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final ext = context.wirdColors;
    final async = ref.watch(
      verseAsbabProvider((surahId: surahId, ayahNumber: ayahNumber)),
    );

    return async.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (_, _) => const Center(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Text('تعذّر تحميل أسباب النزول حالياً.'),
        ),
      ),
      data: (entry) {
        if (entry == null) {
          return const WirdEmptyView(
            icon: Icons.history_edu_rounded,
            title: 'لا يوجد سبب نزول خاص مسجّل',
            subtitle: 'هذه الآية من الآيات التي لم يُنقل لها سبب نزول خاص في كتاب «أسباب النزول» للواحدي.',
          );
        }
        return ListView(
          controller: scrollController,
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
          children: [
            Text(
              entry.sourceAr,
              style: theme.textTheme.labelMedium?.copyWith(
                color: ext.goldAccent,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 10),
            SelectableText(
              entry.text,
              style: theme.textTheme.bodyLarge?.copyWith(height: 1.85),
            ),
          ],
        );
      },
    );
  }
}

class _TranslationTab extends ConsumerWidget {
  const _TranslationTab({
    required this.ayah,
    required this.hafsAyahNumber,
    required this.scrollController,
  });

  final AyahEntry ayah;
  final int hafsAyahNumber;
  final ScrollController scrollController;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final activeId = ref.watch(activeTranslationIdProvider);
    final activeEdition = TranslationEdition.byId(activeId);
    final statusesAsync = ref.watch(translationStatusesProvider);
    final downloadState = ref.watch(translationDownloadProvider);
    final activeProgress = downloadState.progress[activeEdition.id];
    final statusMap = <String, TranslationEditionStatus>{
      for (final s
          in statusesAsync.asData?.value ?? const <TranslationEditionStatus>[])
        s.edition.id: s,
    };
    final isDownloaded = statusMap[activeEdition.id]?.isDownloaded ?? false;
    final verseAsync = isDownloaded
        ? ref.watch(
            verseTranslationProvider((
              editionId: activeEdition.id,
              surahId: ayah.surahId,
              ayahNumber: hafsAyahNumber,
            )),
          )
        : null;

    return ListView(
      controller: scrollController,
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 6,
          children: [
            for (final ed in TranslationEdition.catalog)
              ChoiceChip(
                label: Text(ed.nameAr),
                selected: ed.id == activeEdition.id,
                onSelected: (_) => unawaited(
                  ref.read(activeTranslationIdProvider.notifier).select(ed.id),
                ),
              ),
          ],
        ),
        const SizedBox(height: 12),
        if (!isDownloaded) ...[
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    activeEdition.nativeName,
                    style: theme.textTheme.titleSmall,
                    textDirection: TextDirection.ltr,
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'تُحمّل هذه الترجمة عند الطلب (حوالي ${activeEdition.estimatedSizeMb} م.ب) لتعمل بدون إنترنت دون زيادة حجم التطبيق.',
                    style: theme.textTheme.bodySmall,
                  ),
                  if (downloadState.errorMessage != null) ...[
                    const SizedBox(height: 8),
                    Text(
                      downloadState.errorMessage!,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.error,
                      ),
                    ),
                  ],
                  const SizedBox(height: 12),
                  if (activeProgress != null) ...[
                    LinearProgressIndicator(value: activeProgress),
                    const SizedBox(height: 8),
                    OutlinedButton(
                      onPressed: () => ref
                          .read(translationDownloadProvider.notifier)
                          .cancel(activeEdition.id),
                      child: const Text('إلغاء التحميل'),
                    ),
                  ] else
                    FilledButton.icon(
                      onPressed: () => unawaited(
                        ref
                            .read(translationDownloadProvider.notifier)
                            .download(activeEdition),
                      ),
                      icon: const Icon(Icons.cloud_download_outlined),
                      label: const Text('تحميل الترجمة للعمل Offline'),
                    ),
                ],
              ),
            ),
          ),
        ] else ...[
          verseAsync!.when(
            loading: () => const Padding(
              padding: EdgeInsets.symmetric(vertical: 24),
              child: Center(child: CircularProgressIndicator()),
            ),
            error: (_, _) => const Text('تعذّر قراءة الترجمة المخزنة.'),
            data: (text) => Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  activeEdition.authorLabel,
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: theme.colorScheme.primary,
                    fontWeight: FontWeight.w700,
                  ),
                  textDirection: TextDirection.ltr,
                ),
                const SizedBox(height: 8),
                Directionality(
                  textDirection: TextDirection.ltr,
                  child: SelectableText(
                    text ?? 'Translation unavailable for this ayah.',
                    style: theme.textTheme.bodyLarge?.copyWith(height: 1.7),
                  ),
                ),
                const SizedBox(height: 16),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    OutlinedButton.icon(
                      onPressed: text == null
                          ? null
                          : () async {
                              await Clipboard.setData(
                                ClipboardData(text: text),
                              );
                              if (!context.mounted) return;
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                  content: Text('تم نسخ الترجمة.'),
                                ),
                              );
                            },
                      icon: const Icon(Icons.copy_rounded, size: 18),
                      label: const Text('نسخ'),
                    ),
                    OutlinedButton.icon(
                      onPressed: () => unawaited(
                        ref
                            .read(translationDownloadProvider.notifier)
                            .delete(activeEdition.id),
                      ),
                      icon: Icon(
                        Icons.delete_outline_rounded,
                        size: 18,
                        color: theme.colorScheme.error,
                      ),
                      label: Text(
                        'حذف الترجمة',
                        style: TextStyle(color: theme.colorScheme.error),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}
