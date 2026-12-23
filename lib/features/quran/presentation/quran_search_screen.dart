import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/router/app_router.dart';
import '../../../app/theme/wird_theme.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/providers/core_providers.dart';
import '../../../core/utils/arabic_normalizer.dart';
import '../../../core/widgets/state_views.dart';
import '../domain/quran_entities.dart';
import 'quran_providers.dart';

/// Instant offline FTS5 search screen indexing Tanzil Simple Clean normalized text
/// while presenting official Tanzil Uthmani v1.1 verses.
class QuranSearchScreen extends ConsumerStatefulWidget {
  const QuranSearchScreen({super.key});

  @override
  ConsumerState<QuranSearchScreen> createState() => _QuranSearchScreenState();
}

class _QuranSearchScreenState extends ConsumerState<QuranSearchScreen> {
  final TextEditingController _controller = TextEditingController();
  Timer? _debounce;

  static const List<String> _suggestions = [
    'الصلاة',
    'الكتاب',
    'الرحمن',
    'التقوى',
    'الكرسي',
    'الصبر',
  ];

  @override
  void dispose() {
    _debounce?.cancel();
    _controller.dispose();
    super.dispose();
  }

  void _onQueryChanged(String value) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 220), () {
      if (mounted) {
        unawaited(ref.read(quranSearchProvider.notifier).search(value));
      }
    });
  }

  void _applySuggestion(String text) {
    _controller.text = text;
    _controller.selection = TextSelection.collapsed(offset: text.length);
    unawaited(ref.read(quranSearchProvider.notifier).search(text));
  }

  void _openHit(QuranSearchHit hit) {
    final uri = Uri(
      path: AppRoutes.quranRead,
      queryParameters: {
        'page': hit.pageNumber.toString(),
        'surah': hit.surahId.toString(),
        'ayah': hit.ayahNumber.toString(),
      },
    );
    context.push(uri.toString());
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final ext = context.wirdColors;
    final state = ref.watch(quranSearchProvider);
    final useArabicDigits = ref.watch(
      userPreferencesProvider.select((p) => p.useArabicDigits),
    );

    return Scaffold(
      appBar: AppBar(title: const Text('البحث في القرآن الكريم')),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 10),
            child: TextField(
              controller: _controller,
              autofocus: true,
              textInputAction: TextInputAction.search,
              onChanged: _onQueryChanged,
              onSubmitted: (value) {
                _debounce?.cancel();
                unawaited(ref.read(quranSearchProvider.notifier).search(value));
              },
              decoration: InputDecoration(
                hintText: 'ابحث بدون تشكيل: الصلاة، الكتاب، الرحمن...',
                prefixIcon: const Icon(Icons.search_rounded),
                suffixIcon: _controller.text.isEmpty
                    ? null
                    : IconButton(
                        tooltip: 'مسح البحث',
                        onPressed: () {
                          _debounce?.cancel();
                          _controller.clear();
                          ref.read(quranSearchProvider.notifier).clear();
                          setState(() {});
                        },
                        icon: const Icon(Icons.close_rounded),
                      ),
                filled: true,
                fillColor: theme.colorScheme.surfaceContainerLow,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: BorderSide(color: ext.cardBorder),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: BorderSide(color: ext.cardBorder),
                ),
              ),
            ),
          ),
          Expanded(
            child: state.query.isEmpty
                ? ListView(
                    padding: const EdgeInsets.all(16),
                    children: [
                      Text(
                        'بحث فوري دون إنترنت دون الحاجة لتشكيل أو مطابقة الرسم العثماني',
                        style: theme.textTheme.bodyMedium,
                      ),
                      const SizedBox(height: 16),
                      const WirdSectionHeader(title: 'كلمات مقترحة'),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: _suggestions
                            .map(
                              (word) => ActionChip(
                                label: Text(word),
                                onPressed: () => _applySuggestion(word),
                              ),
                            )
                            .toList(),
                      ),
                    ],
                  )
                : state.isLoading
                ? const Center(child: CircularProgressIndicator())
                : state.failure != null
                ? WirdErrorView(
                    message: state.failure!.message,
                    technicalDetails: formatTechnicalDetails(state.failure!),
                    onAction: () => ref
                        .read(quranSearchProvider.notifier)
                        .search(state.query),
                  )
                : state.hits.isEmpty
                ? WirdEmptyView(
                    icon: Icons.search_off_rounded,
                    title: 'لم يُعثر على نتائج',
                    subtitle:
                        'لا توجد آيات مطابقة لـ «${state.query}». جرّب كلمة أقصر أو صيغة مختلفة.',
                  )
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 6,
                        ),
                        child: Text(
                          'النتائج: '
                          '${ArabicNormalizer.formatNumber(state.hits.length, useArabicDigits: useArabicDigits)}'
                          '${state.hits.length == 120 ? '+' : ''}',
                          style: theme.textTheme.labelMedium?.copyWith(
                            color: theme.colorScheme.primary,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      Expanded(
                        child: ListView.separated(
                          padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                          itemCount: state.hits.length,
                          separatorBuilder: (context, index) =>
                              const SizedBox(height: 10),
                          itemBuilder: (context, index) {
                            final hit = state.hits[index];
                            final ayahLabel = ArabicNormalizer.formatNumber(
                              hit.ayahNumber,
                              useArabicDigits: useArabicDigits,
                            );
                            final pageLabel = ArabicNormalizer.formatNumber(
                              hit.pageNumber,
                              useArabicDigits: useArabicDigits,
                            );
                            return Card(
                              clipBehavior: Clip.antiAlias,
                              child: InkWell(
                                onTap: () => _openHit(hit),
                                child: Padding(
                                  padding: const EdgeInsets.all(14),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        children: [
                                          Expanded(
                                            child: Text(
                                              'سورة ${hit.surahNameAr} • آية $ayahLabel',
                                              style: theme.textTheme.titleSmall
                                                  ?.copyWith(
                                                    color: theme
                                                        .colorScheme
                                                        .primary,
                                                  ),
                                            ),
                                          ),
                                          Container(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 8,
                                              vertical: 2,
                                            ),
                                            decoration: BoxDecoration(
                                              color: ext.subtleBadgeSurface,
                                              borderRadius:
                                                  BorderRadius.circular(8),
                                            ),
                                            child: Text(
                                              'ص $pageLabel',
                                              style: theme.textTheme.labelSmall,
                                            ),
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: 8),
                                      Text(
                                        hit.textUthmani,
                                        style: TextStyle(
                                          fontFamily:
                                              hit.riwayah == QuranRiwayah.warsh
                                              ? AppConstants.warshFontFamily
                                              : AppConstants.quranFontFamily,
                                          fontSize: 19,
                                          height: 2.0,
                                          color: theme.colorScheme.onSurface,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            );
                          },
                        ),
                      ),
                    ],
                  ),
          ),
        ],
      ),
    );
  }
}
