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
import '../domain/tafsir_entities.dart';
import 'tafsir_audio_providers.dart';

/// Opens the styled Tafsir Bottom Sheet for any Quran ayah.
Future<void> showTafsirSheet(BuildContext context, AyahEntry ayah) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    useSafeArea: true,
    builder: (_) => _TafsirBottomSheet(ayah: ayah),
  );
}

class _TafsirBottomSheet extends ConsumerWidget {
  const _TafsirBottomSheet({required this.ayah});

  final AyahEntry ayah;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final ext = context.wirdColors;
    final prefs = ref.watch(userPreferencesProvider);
    final activeSlug = ref.watch(activeTafsirSlugProvider);
    final tafsirAyahNumber =
        (ayah.riwayah == QuranRiwayah.warsh &&
            ayah.hafsRefAyahs != null &&
            ayah.hafsRefAyahs!.isNotEmpty)
        ? ayah.hafsRefAyahs!.first
        : ayah.ayahNumber;
    final verseAsync = ref.watch(
      verseTafsirProvider((
        editionSlug: activeSlug,
        surahId: ayah.surahId,
        ayahNumber: tafsirAyahNumber,
      )),
    );
    final statuses =
        ref.watch(tafsirStatusesProvider).asData?.value ?? const [];
    final statusMap = <String, TafsirEditionStatus>{
      for (final s in statuses) s.edition.slug: s,
    };

    final ayahLabel = ArabicNormalizer.formatNumber(
      ayah.ayahNumber,
      useArabicDigits: prefs.useArabicDigits,
    );
    final hafsAyahLabel = ArabicNormalizer.formatNumber(
      tafsirAyahNumber,
      useArabicDigits: prefs.useArabicDigits,
    );

    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.72,
      minChildSize: 0.45,
      maxChildSize: 0.94,
      builder: (context, scrollController) {
        return Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'تفسير سورة ${ayah.surahNameAr} • آية $ayahLabel',
                          style: theme.textTheme.titleMedium,
                        ),
                        if (ayah.riwayah == QuranRiwayah.warsh &&
                            tafsirAyahNumber != ayah.ayahNumber)
                          Text(
                            'الموافق لترقيم التفسير (حفص): آية $hafsAyahLabel',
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
                      context.push(AppRoutes.quranDownloads);
                    },
                    icon: const Icon(Icons.download_outlined, size: 18),
                    label: const Text('التفاسير'),
                  ),
                ],
              ),
            ),
            SizedBox(
              height: 44,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                itemCount: TafsirEdition.catalog.length,
                separatorBuilder: (context, index) => const SizedBox(width: 8),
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
            const Divider(height: 16),
            Expanded(
              child: ListView(
                controller: scrollController,
                padding: const EdgeInsets.fromLTRB(16, 6, 16, 24),
                children: [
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
                        fontSize: 20 * prefs.quranFontScale.clamp(0.85, 1.35),
                        height: 2.0,
                        color: ext.mushafText,
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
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
                        technicalDetails: formatTechnicalDetails(
                          error,
                          stackTrace,
                        ),
                        actionLabel: 'فتح إدارة التفاسير',
                        onAction: () {
                          Navigator.of(context).pop();
                          context.push(AppRoutes.quranDownloads);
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
                          style: theme.textTheme.bodyLarge?.copyWith(
                            height: 1.8,
                          ),
                        ),
                        const SizedBox(height: 20),
                        Row(
                          children: [
                            Expanded(
                              child: OutlinedButton.icon(
                                onPressed: () async {
                                  final text = _formatShareText(ayah, verse);
                                  await Clipboard.setData(
                                    ClipboardData(text: text),
                                  );
                                  if (!context.mounted) {
                                    return;
                                  }
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    const SnackBar(
                                      content: Text('تم نسخ الآية والتفسير.'),
                                    ),
                                  );
                                },
                                icon: const Icon(Icons.copy_rounded, size: 18),
                                label: const Text('نسخ'),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: FilledButton.tonalIcon(
                                onPressed: () async {
                                  await SharePlus.instance.share(
                                    ShareParams(
                                      text: _formatShareText(ayah, verse),
                                    ),
                                  );
                                },
                                icon: const Icon(Icons.share_rounded, size: 18),
                                label: const Text('مشاركة'),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }

  String _formatShareText(AyahEntry ayah, TafsirVerse verse) {
    return '﴿ ${ayah.textUthmani} ﴾ [${ayah.surahNameAr}: ${ayah.ayahNumber}]\n\n'
        '${verse.edition.nameAr}:\n${verse.text}\n\n— تطبيق وِرد';
  }
}
