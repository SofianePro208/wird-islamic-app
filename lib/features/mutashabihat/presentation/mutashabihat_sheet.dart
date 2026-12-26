import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/router/app_router.dart';
import '../../../app/theme/wird_theme.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/providers/core_providers.dart';
import '../../../core/utils/arabic_normalizer.dart';
import '../../quran/domain/quran_entities.dart';
import '../../quran/presentation/quran_providers.dart';
import '../domain/mutashabihat_entities.dart';
import 'mutashabihat_providers.dart';

/// Opens the Mutashabihat comparison sheet highlighting differing words.
Future<void> showMutashabihatSheet(BuildContext context, AyahEntry ayah) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    useSafeArea: true,
    builder: (_) => _MutashabihatBottomSheet(ayah: ayah),
  );
}

class _MutashabihatBottomSheet extends ConsumerStatefulWidget {
  const _MutashabihatBottomSheet({required this.ayah});

  final AyahEntry ayah;

  @override
  ConsumerState<_MutashabihatBottomSheet> createState() =>
      _MutashabihatBottomSheetState();
}

class _MutashabihatBottomSheetState
    extends ConsumerState<_MutashabihatBottomSheet> {
  bool _showDiffs = true;
  late final Future<List<AyahEntry>> _matchesFuture;

  @override
  void initState() {
    super.initState();
    _matchesFuture = _loadMatches();
  }

  Future<List<AyahEntry>> _loadMatches() async {
    final index = await ref.read(mutashabihatIndexProvider.future);
    final lookupAyahNumber =
        (widget.ayah.riwayah == QuranRiwayah.warsh &&
            widget.ayah.hafsRefAyahs != null &&
            widget.ayah.hafsRefAyahs!.isNotEmpty)
        ? widget.ayah.hafsRefAyahs!.first
        : widget.ayah.ayahNumber;
    final refs = index.matchesFor(widget.ayah.surahId, lookupAyahNumber);
    if (refs.isEmpty) {
      return const <AyahEntry>[];
    }
    final repo = ref.read(quranRepositoryProvider);
    final cache = <int, List<AyahEntry>>{};
    final result = <AyahEntry>[];
    for (final matchRef in refs.take(15)) {
      var surahAyahs = cache[matchRef.surahId];
      if (surahAyahs == null) {
        final res = await repo.getSurahAyahs(matchRef.surahId);
        final fetched = res.valueOrNull ?? const <AyahEntry>[];
        surahAyahs = fetched;
        cache[matchRef.surahId] = fetched;
      }
      for (final a in surahAyahs) {
        if (a.ayahNumber == matchRef.ayahNumber) {
          result.add(a);
          break;
        }
      }
    }
    return result;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final ext = context.wirdColors;
    final useArabicDigits = ref.watch(
      userPreferencesProvider.select((p) => p.useArabicDigits),
    );
    final srcAyah = widget.ayah;
    final srcNum = ArabicNormalizer.formatNumber(
      srcAyah.ayahNumber,
      useArabicDigits: useArabicDigits,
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
                    child: Text(
                      'متشابهات سورة ${srcAyah.surahNameAr} • آية $srcNum',
                      style: theme.textTheme.titleMedium,
                    ),
                  ),
                  FilterChip(
                    label: const Text('إظهار الفروق'),
                    selected: _showDiffs,
                    onSelected: (v) => setState(() => _showDiffs = v),
                  ),
                ],
              ),
            ),
            const Divider(height: 1),
            Expanded(
              child: FutureBuilder<List<AyahEntry>>(
                future: _matchesFuture,
                builder: (context, snapshot) {
                  if (snapshot.connectionState == ConnectionState.waiting) {
                    return const Center(child: CircularProgressIndicator());
                  }
                  final matches = snapshot.data ?? const <AyahEntry>[];
                  if (matches.isEmpty) {
                    return const Center(
                      child: Padding(
                        padding: EdgeInsets.all(24),
                        child: Text(
                          'لا توجد مواضع متشابهة مسجلة لهذه الآية في الفهرس المعتمد.',
                          textAlign: TextAlign.center,
                        ),
                      ),
                    );
                  }

                  return ListView(
                    controller: scrollController,
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
                    children: [
                      Text(
                        'الكلمات الملوّنة تُبرز مواضع الفرق عن الآية الحالية.',
                        style: theme.textTheme.bodySmall,
                      ),
                      const SizedBox(height: 10),
                      for (final match in matches) ...[
                        _ComparisonCard(
                          source: srcAyah,
                          target: match,
                          showDiffs: _showDiffs,
                          useArabicDigits: useArabicDigits,
                          ext: ext,
                          onJump: () async {
                            if (ref.read(quranRiwayahProvider) !=
                                QuranRiwayah.hafs) {
                              await ref
                                  .read(quranRiwayahProvider.notifier)
                                  .setRiwayah(QuranRiwayah.hafs);
                            }
                            if (!context.mounted) return;
                            Navigator.of(context).pop();
                            unawaited(HapticFeedback.selectionClick());
                            unawaited(
                              context.push(
                                '${AppRoutes.quranRead}?page=${match.pageNumber}&surah=${match.surahId}&ayah=${match.ayahNumber}',
                              ),
                            );
                          },
                        ),
                        const SizedBox(height: 12),
                      ],
                    ],
                  );
                },
              ),
            ),
          ],
        );
      },
    );
  }
}

class _ComparisonCard extends StatelessWidget {
  const _ComparisonCard({
    required this.source,
    required this.target,
    required this.showDiffs,
    required this.useArabicDigits,
    required this.ext,
    required this.onJump,
  });

  final AyahEntry source;
  final AyahEntry target;
  final bool showDiffs;
  final bool useArabicDigits;
  final WirdThemeColors ext;
  final VoidCallback onJump;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final diff = MutashabihatIndex.computeWordDiff(
      source.textSimpleClean,
      target.textSimpleClean,
    );
    final tgtNum = ArabicNormalizer.formatNumber(
      target.ayahNumber,
      useArabicDigits: useArabicDigits,
    );
    final pageNum = ArabicNormalizer.formatNumber(
      target.pageNumber,
      useArabicDigits: useArabicDigits,
    );

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    'سورة ${target.surahNameAr} • آية $tgtNum • ص $pageNum',
                    style: theme.textTheme.titleSmall,
                  ),
                ),
                TextButton.icon(
                  onPressed: onJump,
                  icon: const Icon(Icons.open_in_new_rounded, size: 16),
                  label: const Text('انتقال'),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              'الموضع الحالي:',
              style: theme.textTheme.labelSmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 4),
            _HighlightedWordLine(
              tokens: diff.sourceTokens,
              showDiffs: showDiffs,
              diffColor: theme.colorScheme.primary,
            ),
            const Divider(height: 18),
            Text(
              'الموضع المتشابه:',
              style: theme.textTheme.labelSmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 4),
            _HighlightedWordLine(
              tokens: diff.targetTokens,
              showDiffs: showDiffs,
              diffColor: ext.goldAccent,
            ),
          ],
        ),
      ),
    );
  }
}

class _HighlightedWordLine extends StatelessWidget {
  const _HighlightedWordLine({
    required this.tokens,
    required this.showDiffs,
    required this.diffColor,
  });

  final List<DiffWordToken> tokens;
  final bool showDiffs;
  final Color diffColor;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return RichText(
      textDirection: TextDirection.rtl,
      text: TextSpan(
        style: TextStyle(
          fontFamily: AppConstants.uiFontFamily,
          fontSize: 17,
          height: 1.9,
          color: theme.colorScheme.onSurface,
        ),
        children: [
          for (var i = 0; i < tokens.length; i++) ...[
            TextSpan(
              text: tokens[i].text,
              style: (showDiffs && tokens[i].isDifferent)
                  ? TextStyle(
                      color: diffColor,
                      fontWeight: FontWeight.w700,
                      backgroundColor: diffColor.withValues(alpha: 0.14),
                    )
                  : null,
            ),
            if (i < tokens.length - 1) const TextSpan(text: ' '),
          ],
        ],
      ),
    );
  }
}
