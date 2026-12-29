import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/router/app_router.dart';
import '../../../app/theme/wird_theme.dart';
import '../../../core/providers/core_providers.dart';
import '../../../core/utils/arabic_normalizer.dart';
import '../../../core/widgets/state_views.dart';
import '../data/hadith_repository.dart';
import 'hadith_providers.dart';

/// Browse and search all 42 authentic hadiths of Imam al-Nawawi offline,
/// with instant Arabic-normalized filtering and local favorites.
class HadithListScreen extends ConsumerStatefulWidget {
  const HadithListScreen({super.key});

  @override
  ConsumerState<HadithListScreen> createState() => _HadithListScreenState();
}

class _HadithListScreenState extends ConsumerState<HadithListScreen> {
  final TextEditingController _searchController = TextEditingController();
  String _query = '';
  bool _favoritesOnly = false;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final ext = context.wirdColors;
    final useArabicDigits = ref.watch(
      userPreferencesProvider.select((p) => p.useArabicDigits),
    );
    final favorites = ref.watch(hadithFavoritesProvider);
    final hadithsAsync = ref.watch(nawawiHadithsProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('الأربعون النووية')),
      body: hadithsAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, _) => WirdErrorView(
          message: 'تعذّر تحميل أحاديث الأربعين النووية محلياً.',
          technicalDetails: error.toString(),
          onAction: () => ref.invalidate(nawawiHadithsProvider),
        ),
        data: (hadiths) {
          final filtered = HadithRepository.filter(
            hadiths: hadiths,
            query: _query,
            favorites: favorites,
            favoritesOnly: _favoritesOnly,
          );
          return Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    TextField(
                      controller: _searchController,
                      onChanged: (v) => setState(() => _query = v),
                      decoration: InputDecoration(
                        hintText: 'ابحث في نص الحديث أو العنوان أو الرقم...',
                        prefixIcon: const Icon(Icons.search_rounded),
                        suffixIcon: _query.isEmpty
                            ? null
                            : IconButton(
                                tooltip: 'مسح البحث',
                                onPressed: () {
                                  _searchController.clear();
                                  setState(() => _query = '');
                                },
                                icon: const Icon(Icons.clear_rounded),
                              ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        ChoiceChip(
                          label: Text(
                            'الكل (${ArabicNormalizer.formatNumber(hadiths.length, useArabicDigits: useArabicDigits)})',
                          ),
                          selected: !_favoritesOnly,
                          onSelected: (_) =>
                              setState(() => _favoritesOnly = false),
                        ),
                        ChoiceChip(
                          label: Text(
                            'المفضلة (${ArabicNormalizer.formatNumber(favorites.length, useArabicDigits: useArabicDigits)})',
                          ),
                          selected: _favoritesOnly,
                          onSelected: (_) =>
                              setState(() => _favoritesOnly = true),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              Expanded(
                child: filtered.isEmpty
                    ? WirdEmptyView(
                        icon: _favoritesOnly
                            ? Icons.bookmark_border_rounded
                            : Icons.search_off_rounded,
                        title: _favoritesOnly
                            ? 'لا توجد أحاديث في المفضلة بعد'
                            : 'لا توجد نتائج مطابقة',
                        subtitle: _favoritesOnly
                            ? 'اضغط على أيقونة الحفظ لإضافة الحديث إلى مفضلتك.'
                            : 'جرّب البحث بكلمة أخرى أو برقم الحديث من 1 إلى 42.',
                      )
                    : ListView.separated(
                        padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
                        itemCount: filtered.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 10),
                        itemBuilder: (context, index) {
                          final h = filtered[index];
                          final isFav = favorites.contains(h.id);
                          final numStr = ArabicNormalizer.formatNumber(
                            h.id,
                            useArabicDigits: useArabicDigits,
                          );
                          return Card(
                            clipBehavior: Clip.antiAlias,
                            child: InkWell(
                              onTap: () => unawaited(
                                context.push(
                                  '${AppRoutes.hadithDetail}?id=${h.id}',
                                ),
                              ),
                              child: Padding(
                                padding: const EdgeInsets.all(14),
                                child: Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Container(
                                      width: 40,
                                      height: 40,
                                      alignment: Alignment.center,
                                      decoration: BoxDecoration(
                                        color: ext.subtleBadgeSurface,
                                        borderRadius: BorderRadius.circular(12),
                                      ),
                                      child: Text(
                                        numStr,
                                        style: theme.textTheme.titleSmall
                                            ?.copyWith(
                                              color: theme.colorScheme.primary,
                                              fontWeight: FontWeight.w700,
                                            ),
                                      ),
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            h.title,
                                            style: theme.textTheme.titleSmall,
                                          ),
                                          const SizedBox(height: 4),
                                          Text(
                                            h.text,
                                            maxLines: 2,
                                            overflow: TextOverflow.ellipsis,
                                            style: theme.textTheme.bodySmall,
                                          ),
                                          const SizedBox(height: 6),
                                          Text(
                                            '${h.narrator} • ${h.source}',
                                            style: theme.textTheme.labelSmall
                                                ?.copyWith(
                                                  color: ext.goldAccent,
                                                  fontWeight: FontWeight.w600,
                                                ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    IconButton(
                                      tooltip: isFav
                                          ? 'إزالة من المفضلة'
                                          : 'إضافة إلى المفضلة',
                                      onPressed: () => unawaited(
                                        ref
                                            .read(
                                              hadithFavoritesProvider.notifier,
                                            )
                                            .toggle(h.id),
                                      ),
                                      icon: Icon(
                                        isFav
                                            ? Icons.favorite_rounded
                                            : Icons.favorite_border_rounded,
                                        color: isFav
                                            ? theme.colorScheme.primary
                                            : theme
                                                  .colorScheme
                                                  .onSurfaceVariant,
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
          );
        },
      ),
    );
  }
}
