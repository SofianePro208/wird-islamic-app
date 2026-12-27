import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/router/app_router.dart';
import '../../../app/theme/wird_theme.dart';
import '../../../core/utils/arabic_normalizer.dart';
import '../../../core/widgets/state_views.dart';
import '../../audio_library/data/reciters_catalog_repository.dart';
import '../../hadith/domain/hadith_entities.dart';
import '../../hadith/presentation/hadith_providers.dart';
import '../../home/domain/tools_catalog.dart';
import '../../home/presentation/recent_tools_provider.dart';
import '../../kids_corner/domain/kids_entities.dart';
import '../../live_radio/domain/radio_entities.dart';
import '../../quran/data/android_auto_media_tree.dart';
import '../../quran/domain/audio_entities.dart';
import '../../quran/domain/quran_entities.dart';
import '../../quran/presentation/quran_providers.dart';
import '../../quran/presentation/tafsir_audio_providers.dart';

/// Offline Adhkar search snippet loaded once from `assets/data/adhkar_hisn.json`.
@immutable
final class SearchableDhikr {
  const SearchableDhikr({
    required this.categoryId,
    required this.categoryTitleAr,
    required this.textAr,
  });

  final int categoryId;
  final String categoryTitleAr;
  final String textAr;
}

List<SearchableDhikr> _parseSearchableAdhkar(String raw) {
  final decoded = jsonDecode(raw) as Map<String, dynamic>;
  final cats = decoded['categories'] as List<dynamic>? ?? const <dynamic>[];
  final items = <SearchableDhikr>[];
  for (final cat in cats) {
    if (cat is! Map<String, dynamic>) {
      continue;
    }
    final catId = (cat['id'] as num?)?.toInt() ?? 1;
    final title = (cat['titleAr'] as String?)?.trim() ?? 'الأذكار';
    final rawItems = cat['items'] as List<dynamic>? ?? const <dynamic>[];
    for (final it in rawItems) {
      if (it is! Map<String, dynamic>) {
        continue;
      }
      final text = (it['text'] as String?)?.trim() ?? '';
      if (text.isNotEmpty) {
        items.add(
          SearchableDhikr(
            categoryId: catId,
            categoryTitleAr: title,
            textAr: text,
          ),
        );
      }
    }
  }
  return List<SearchableDhikr>.unmodifiable(items);
}

final searchableAdhkarProvider = FutureProvider<List<SearchableDhikr>>((
  ref,
) async {
  try {
    final raw = await rootBundle.loadString('assets/data/adhkar_hisn.json');
    return await compute(_parseSearchableAdhkar, raw);
  } on Object {
    return const <SearchableDhikr>[];
  }
});

/// Instant offline Universal Search across tools, surahs, ayahs, hadiths,
/// adhkar, reciters, and live Quran radio stations.
class UniversalSearchScreen extends ConsumerStatefulWidget {
  const UniversalSearchScreen({super.key, this.initialQuery = ''});

  final String initialQuery;

  @override
  ConsumerState<UniversalSearchScreen> createState() =>
      _UniversalSearchScreenState();
}

class _UniversalSearchScreenState extends ConsumerState<UniversalSearchScreen> {
  late final TextEditingController _controller = TextEditingController(
    text: widget.initialQuery,
  );
  Timer? _debounce;
  String _query = '';
  List<QuranSearchHit> _ayahHits = const <QuranSearchHit>[];

  @override
  void initState() {
    super.initState();
    _query = widget.initialQuery.trim();
    if (_query.isNotEmpty) {
      unawaited(_searchAyahs(_query));
    }
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _controller.dispose();
    super.dispose();
  }

  void _onChanged(String value) {
    setState(() => _query = value.trim());
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 220), () {
      unawaited(_searchAyahs(_query));
    });
  }

  Future<void> _searchAyahs(String query) async {
    if (query.trim().length < 2) {
      if (mounted) {
        setState(() => _ayahHits = const <QuranSearchHit>[]);
      }
      return;
    }
    final riwayah = ref.read(quranRiwayahProvider);
    final result = await ref
        .read(quranRepositoryProvider)
        .searchAyahs(query, riwayah: riwayah);
    if (!mounted) {
      return;
    }
    result.when(
      success: (hits) =>
          setState(() => _ayahHits = hits.take(6).toList(growable: false)),
      failure: (_) => setState(() => _ayahHits = const <QuranSearchHit>[]),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final ext = context.wirdColors;
    final norm = ArabicNormalizer.normalizeForSearch(_query);

    final matchedTools = ToolsCatalog.all
        .where((t) => t.matchesNormalized(norm))
        .take(norm.isEmpty ? 8 : 10)
        .toList(growable: false);

    final matchedSurahs = norm.isEmpty
        ? const <({int id, String name})>[]
        : <({int id, String name})>[
            for (var i = 0; i < AndroidAutoMediaTree.surahNamesAr.length; i++)
              if (ArabicNormalizer.normalizeForSearch(
                'سورة ${AndroidAutoMediaTree.surahNamesAr[i]}',
              ).contains(norm))
                (id: i + 1, name: AndroidAutoMediaTree.surahNamesAr[i]),
          ].take(6).toList(growable: false);

    final hadithList =
        ref.watch(nawawiHadithsProvider).asData?.value ??
        const <NawawiHadith>[];
    final matchedHadiths = norm.isEmpty
        ? const <NawawiHadith>[]
        : hadithList
              .where(
                (h) =>
                    ArabicNormalizer.normalizeForSearch('${h.title} ${h.text}')
                        .contains(norm),
              )
              .take(5)
              .toList(growable: false);

    final adhkarList =
        ref.watch(searchableAdhkarProvider).asData?.value ??
        const <SearchableDhikr>[];
    final matchedAdhkar = norm.isEmpty
        ? const <SearchableDhikr>[]
        : adhkarList
              .where(
                (a) => ArabicNormalizer.normalizeForSearch(
                  '${a.categoryTitleAr} ${a.textAr}',
                ).contains(norm),
              )
              .take(5)
              .toList(growable: false);

    final loadedReciters =
        ref.watch(recitersCatalogProvider).asData?.value ??
        QuranReciter.catalog;
    final allReciters = <QuranReciter>[
      ...loadedReciters,
      ...KidsMuallimCatalog.reciters,
    ];
    final matchedReciters = norm.isEmpty
        ? const <QuranReciter>[]
        : allReciters
              .where(
                (r) => ArabicNormalizer.normalizeForSearch(
                  '${r.nameAr} ${r.styleAr} ${r.countryAr} ${r.effectiveRiwayahGroup.labelAr}',
                ).contains(norm),
              )
              .take(8)
              .toList(growable: false);

    final matchedRadios = norm.isEmpty
        ? const <QuranRadioStation>[]
        : QuranRadioStation.catalog
              .where(
                (s) => ArabicNormalizer.normalizeForSearch(
                  '${s.nameAr} ${s.category.labelAr}',
                ).contains(norm),
              )
              .take(5)
              .toList(growable: false);

    final totalMatches =
        matchedTools.length +
        matchedSurahs.length +
        _ayahHits.length +
        matchedHadiths.length +
        matchedAdhkar.length +
        matchedReciters.length +
        matchedRadios.length;

    return Scaffold(
      appBar: AppBar(title: const Text('البحث الشامل')),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 10),
            child: TextField(
              controller: _controller,
              autofocus: true,
              onChanged: _onChanged,
              decoration: InputDecoration(
                hintText: 'ابحث عن أداة، سورة، آية، حديث، ذكر، قارئ، إذاعة...',
                prefixIcon: const Icon(Icons.search_rounded),
                suffixIcon: _query.isNotEmpty
                    ? IconButton(
                        tooltip: 'مسح البحث',
                        onPressed: () {
                          _controller.clear();
                          _onChanged('');
                        },
                        icon: const Icon(Icons.close_rounded),
                      )
                    : null,
                filled: true,
                fillColor: theme.colorScheme.surfaceContainerLow,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(18),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
          ),
          Expanded(
            child: totalMatches == 0
                ? EmptyStateWidget(
                    icon: Icons.search_off_rounded,
                    title: 'لا توجد نتائج مطابقة',
                    subtitle: 'جرّب كلمة أبسط مثل: الزكاة، الكهف، رمضان، المنشاوي، أو أذكار الصباح.',
                    actionLabel: 'مسح البحث',
                    onAction: () {
                      _controller.clear();
                      _onChanged('');
                    },
                  )
                : ListView(
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
                    children: [
                      if (matchedTools.isNotEmpty) ...[
                        WirdSectionHeader(
                          title: norm.isEmpty
                              ? 'وصول سريع لأدوات وِرد'
                              : 'الأدوات والشاشات (${matchedTools.length})',
                        ),
                        for (final tool in matchedTools)
                          Card(
                            margin: const EdgeInsets.only(bottom: 8),
                            child: ListTile(
                              leading: CircleAvatar(
                                backgroundColor: ext.subtleBadgeSurface,
                                foregroundColor: theme.colorScheme.primary,
                                child: Icon(tool.icon, size: 20),
                              ),
                              title: Text(tool.titleAr),
                              subtitle: Text(
                                tool.subtitleAr,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                              trailing: const Icon(Icons.chevron_right_rounded),
                              onTap: () {
                                unawaited(
                                  ref
                                      .read(recentToolsProvider.notifier)
                                      .recordOpen(tool.id),
                                );
                                if (tool.isTabRoute) {
                                  context.go(tool.route);
                                } else {
                                  unawaited(context.push(tool.route));
                                }
                              },
                            ),
                          ),
                        const SizedBox(height: 12),
                      ],
                      if (matchedSurahs.isNotEmpty) ...[
                        WirdSectionHeader(
                          title: 'السور (${matchedSurahs.length})',
                        ),
                        for (final s in matchedSurahs)
                          Card(
                            margin: const EdgeInsets.only(bottom: 8),
                            child: ListTile(
                              leading: Icon(
                                Icons.menu_book_rounded,
                                color: theme.colorScheme.primary,
                              ),
                              title: Text('سورة ${s.name}'),
                              trailing: const Icon(Icons.chevron_right_rounded),
                              onTap: () => unawaited(
                                context.push(
                                  '${AppRoutes.quranRead}?surah=${s.id}&ayah=1',
                                ),
                              ),
                            ),
                          ),
                        const SizedBox(height: 12),
                      ],
                      if (_ayahHits.isNotEmpty) ...[
                        WirdSectionHeader(
                          title: 'الآيات القرآنية (${_ayahHits.length})',
                        ),
                        for (final hit in _ayahHits)
                          Card(
                            margin: const EdgeInsets.only(bottom: 8),
                            child: ListTile(
                              title: Text(
                                hit.textUthmani,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                              ),
                              subtitle: Text(
                                'سورة ${hit.surahNameAr} • آية ${hit.ayahNumber}',
                              ),
                              trailing: const Icon(Icons.chevron_right_rounded),
                              onTap: () => unawaited(
                                context.push(
                                  '${AppRoutes.quranRead}?page=${hit.pageNumber}&surah=${hit.surahId}&ayah=${hit.ayahNumber}',
                                ),
                              ),
                            ),
                          ),
                        const SizedBox(height: 12),
                      ],
                      if (matchedHadiths.isNotEmpty) ...[
                        WirdSectionHeader(
                          title: 'الأحاديث النبوية (${matchedHadiths.length})',
                        ),
                        for (final h in matchedHadiths)
                          Card(
                            margin: const EdgeInsets.only(bottom: 8),
                            child: ListTile(
                              leading: Icon(
                                Icons.format_quote_rounded,
                                color: ext.goldAccent,
                              ),
                              title: Text(h.title),
                              subtitle: Text(
                                h.text,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                              ),
                              trailing: const Icon(Icons.chevron_right_rounded),
                              onTap: () => unawaited(
                                context.push(
                                  '${AppRoutes.hadithDetail}?id=${h.id}',
                                ),
                              ),
                            ),
                          ),
                        const SizedBox(height: 12),
                      ],
                      if (matchedAdhkar.isNotEmpty) ...[
                        WirdSectionHeader(
                          title: 'الأذكار (${matchedAdhkar.length})',
                        ),
                        for (final d in matchedAdhkar)
                          Card(
                            margin: const EdgeInsets.only(bottom: 8),
                            child: ListTile(
                              leading: Icon(
                                Icons.auto_awesome_rounded,
                                color: theme.colorScheme.primary,
                              ),
                              title: Text(
                                d.textAr,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                              ),
                              subtitle: Text(d.categoryTitleAr),
                              trailing: const Icon(Icons.chevron_right_rounded),
                              onTap: () => unawaited(
                                context.push(
                                  '/adhkar/category/${d.categoryId}?title=${Uri.encodeComponent(d.categoryTitleAr)}',
                                ),
                              ),
                            ),
                          ),
                        const SizedBox(height: 12),
                      ],
                      if (matchedReciters.isNotEmpty) ...[
                        WirdSectionHeader(
                          title: 'القرّاء (${matchedReciters.length})',
                        ),
                        for (final r in matchedReciters)
                          Card(
                            margin: const EdgeInsets.only(bottom: 8),
                            child: ListTile(
                              leading: Icon(
                                Icons.record_voice_over_rounded,
                                color: theme.colorScheme.primary,
                              ),
                              title: Text(r.nameAr),
                              subtitle: Text(r.styleAr),
                              trailing: const Icon(Icons.chevron_right_rounded),
                              onTap: () {
                                if (r.id.endsWith('_muallim')) {
                                  unawaited(context.push(AppRoutes.kidsCorner));
                                } else {
                                  unawaited(
                                    context.push(
                                      '${AppRoutes.audioLibrary}/reciter/${r.id}',
                                    ),
                                  );
                                }
                              },
                            ),
                          ),
                        const SizedBox(height: 12),
                      ],
                      if (matchedRadios.isNotEmpty) ...[
                        WirdSectionHeader(
                          title: 'إذاعات القرآن (${matchedRadios.length})',
                        ),
                        for (final station in matchedRadios)
                          Card(
                            margin: const EdgeInsets.only(bottom: 8),
                            child: ListTile(
                              leading: Icon(
                                Icons.radio_rounded,
                                color: theme.colorScheme.primary,
                              ),
                              title: Text(station.nameAr),
                              subtitle: Text(station.category.labelAr),
                              trailing: const Icon(Icons.play_arrow_rounded),
                              onTap: () {
                                unawaited(
                                  ref
                                      .read(quranAudioHandlerProvider)
                                      .playLiveStream(
                                        id: station.id,
                                        title: station.nameAr,
                                        subtitle: station.category.labelAr,
                                        url: station.streamUrl,
                                      ),
                                );
                                unawaited(context.push(AppRoutes.liveRadio));
                              },
                            ),
                          ),
                      ],
                    ],
                  ),
          ),
        ],
      ),
    );
  }
}
