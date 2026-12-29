import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';

import '../../../app/theme/wird_theme.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/providers/core_providers.dart';
import '../../../core/utils/arabic_normalizer.dart';
import '../../../core/widgets/state_views.dart';
import '../data/asma_repository.dart';
import '../domain/asma_entities.dart';
import 'asma_providers.dart';

/// Offline gallery of the 99 Names of Allah with grid/list toggle,
/// instant normalized search, filters, detail sheet, copy, and share.
class AsmaScreen extends ConsumerStatefulWidget {
  const AsmaScreen({super.key});

  @override
  ConsumerState<AsmaScreen> createState() => _AsmaScreenState();
}

class _AsmaScreenState extends ConsumerState<AsmaScreen> {
  final TextEditingController _searchController = TextEditingController();
  String _query = '';
  AsmaFilterMode _mode = AsmaFilterMode.all;
  bool _gridMode = true;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _showNameDetail(AllahName item, {required bool useArabicDigits}) {
    unawaited(
      showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        showDragHandle: true,
        builder: (sheetCtx) =>
            _AsmaDetailSheet(item: item, useArabicDigits: useArabicDigits),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final ext = context.wirdColors;
    final useArabicDigits = ref.watch(
      userPreferencesProvider.select((p) => p.useArabicDigits),
    );
    final favorites = ref.watch(asmaFavoritesProvider);
    final namesAsync = ref.watch(asmaNamesProvider);
    final textScale = MediaQuery.textScalerOf(context).scale(1.0);

    return Scaffold(
      appBar: AppBar(
        title: const Text('أسماء الله الحسنى'),
        actions: [
          IconButton(
            tooltip: _gridMode ? 'عرض كقائمة' : 'عرض كشبكة',
            onPressed: () => setState(() => _gridMode = !_gridMode),
            icon: Icon(
              _gridMode ? Icons.view_list_rounded : Icons.grid_view_rounded,
            ),
          ),
        ],
      ),
      body: namesAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, _) => WirdErrorView(
          message: 'تعذّر تحميل أسماء الله الحسنى محلياً.',
          technicalDetails: error.toString(),
          onAction: () => ref.invalidate(asmaNamesProvider),
        ),
        data: (names) {
          final filtered = AsmaRepository.filter(
            names: names,
            query: _query,
            favorites: favorites,
            mode: _mode,
          );
          final cardHeight = (132.0 * textScale.clamp(1.0, 1.6))
              .roundToDouble();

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
                        hintText: 'ابحث بالاسم أو المعنى أو الرقم...',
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
                      children: [
                        for (final mode in AsmaFilterMode.values)
                          ChoiceChip(
                            label: Text(
                              mode == AsmaFilterMode.favorites
                                  ? '${mode.labelAr} (${ArabicNormalizer.formatNumber(favorites.length, useArabicDigits: useArabicDigits)})'
                                  : mode.labelAr,
                            ),
                            selected: _mode == mode,
                            onSelected: (_) => setState(() => _mode = mode),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
              Expanded(
                child: filtered.isEmpty
                    ? WirdEmptyView(
                        icon: Icons.search_off_rounded,
                        title: _mode == AsmaFilterMode.favorites
                            ? 'لا توجد أسماء في المفضلة بعد'
                            : 'لا توجد نتائج مطابقة',
                        subtitle: _mode == AsmaFilterMode.favorites
                            ? 'افتح أي اسم واضغط على أيقونة الحفظ لإضافته.'
                            : 'جرّب كلمة بحث أخرى أو رقماً من 1 إلى 99.',
                      )
                    : _gridMode
                    ? GridView.builder(
                        padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
                        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: 2,
                          mainAxisSpacing: 10,
                          crossAxisSpacing: 10,
                          mainAxisExtent: cardHeight,
                        ),
                        itemCount: filtered.length,
                        itemBuilder: (context, index) {
                          final item = filtered[index];
                          final isFav = favorites.contains(item.id);
                          final numStr = ArabicNormalizer.formatNumber(
                            item.id,
                            useArabicDigits: useArabicDigits,
                          );
                          return Card(
                            clipBehavior: Clip.antiAlias,
                            child: InkWell(
                              onTap: () => _showNameDetail(
                                item,
                                useArabicDigits: useArabicDigits,
                              ),
                              child: Padding(
                                padding: const EdgeInsets.all(12),
                                child: Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: [
                                    Row(
                                      children: [
                                        Text(
                                          numStr,
                                          style: theme.textTheme.labelSmall
                                              ?.copyWith(
                                                color: ext.goldAccent,
                                                fontWeight: FontWeight.w700,
                                              ),
                                        ),
                                        const Spacer(),
                                        if (isFav)
                                          Icon(
                                            Icons.favorite_rounded,
                                            size: 15,
                                            color: theme.colorScheme.primary,
                                          ),
                                      ],
                                    ),
                                    Expanded(
                                      child: Center(
                                        child: Text(
                                          item.nameArabic,
                                          textAlign: TextAlign.center,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            fontFamily:
                                                AppConstants.quranFontFamily,
                                            fontSize: 22,
                                            fontWeight: FontWeight.w700,
                                            color: theme.colorScheme.primary,
                                          ),
                                        ),
                                      ),
                                    ),
                                    Text(
                                      item.meaning,
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      textAlign: TextAlign.center,
                                      style: theme.textTheme.bodySmall,
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          );
                        },
                      )
                    : ListView.separated(
                        padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
                        itemCount: filtered.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 8),
                        itemBuilder: (context, index) {
                          final item = filtered[index];
                          final isFav = favorites.contains(item.id);
                          final numStr = ArabicNormalizer.formatNumber(
                            item.id,
                            useArabicDigits: useArabicDigits,
                          );
                          return Card(
                            clipBehavior: Clip.antiAlias,
                            child: InkWell(
                              onTap: () => _showNameDetail(
                                item,
                                useArabicDigits: useArabicDigits,
                              ),
                              child: Padding(
                                padding: const EdgeInsets.all(14),
                                child: Row(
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
                                            item.nameArabic,
                                            style: TextStyle(
                                              fontFamily:
                                                  AppConstants.quranFontFamily,
                                              fontSize: 21,
                                              fontWeight: FontWeight.w700,
                                              color:
                                                  theme.colorScheme.onSurface,
                                            ),
                                          ),
                                          const SizedBox(height: 2),
                                          Text(
                                            item.meaning,
                                            maxLines: 2,
                                            overflow: TextOverflow.ellipsis,
                                            style: theme.textTheme.bodySmall,
                                          ),
                                        ],
                                      ),
                                    ),
                                    if (isFav)
                                      Icon(
                                        Icons.favorite_rounded,
                                        color: theme.colorScheme.primary,
                                        size: 20,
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

class _AsmaDetailSheet extends ConsumerWidget {
  const _AsmaDetailSheet({required this.item, required this.useArabicDigits});

  final AllahName item;
  final bool useArabicDigits;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final ext = context.wirdColors;
    final isFav = ref.watch(
      asmaFavoritesProvider.select((favs) => favs.contains(item.id)),
    );
    final numStr = ArabicNormalizer.formatNumber(
      item.id,
      useArabicDigits: useArabicDigits,
    );

    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.72,
      minChildSize: 0.45,
      maxChildSize: 0.92,
      builder: (context, scrollController) => ListView(
        controller: scrollController,
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 28),
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 22),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: AlignmentDirectional.topStart,
                end: AlignmentDirectional.bottomEnd,
                colors: [ext.heroGradientStart, ext.heroGradientEnd],
              ),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Column(
              children: [
                Text(
                  'الاسم $numStr من أسماء الله الحسنى',
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: ext.goldAccent,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  item.nameArabic,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontFamily: AppConstants.quranFontFamily,
                    fontSize: 36,
                    fontWeight: FontWeight.w700,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  item.meaning,
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: Colors.white.withValues(alpha: 0.92),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            alignment: WrapAlignment.center,
            children: [
              OutlinedButton.icon(
                onPressed: () => unawaited(
                  ref.read(asmaFavoritesProvider.notifier).toggle(item.id),
                ),
                icon: Icon(
                  isFav
                      ? Icons.favorite_rounded
                      : Icons.favorite_border_rounded,
                  size: 18,
                ),
                label: Text(isFav ? 'محفوظ في المفضلة' : 'حفظ'),
              ),
              OutlinedButton.icon(
                onPressed: () async {
                  await Clipboard.setData(
                    ClipboardData(text: item.toShareText()),
                  );
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('تم نسخ الاسم ومعناه.')),
                    );
                  }
                },
                icon: const Icon(Icons.copy_rounded, size: 18),
                label: const Text('نسخ'),
              ),
              FilledButton.icon(
                onPressed: () => unawaited(
                  SharePlus.instance.share(
                    ShareParams(
                      text: item.toShareText(),
                      subject: item.nameArabic,
                    ),
                  ),
                ),
                icon: const Icon(Icons.share_rounded, size: 18),
                label: const Text('مشاركة'),
              ),
            ],
          ),
          const SizedBox(height: 18),
          const WirdSectionHeader(title: 'الدلالة الإيمانية والشرح'),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: SelectableText(
                item.reflection,
                style: theme.textTheme.bodyMedium?.copyWith(height: 1.8),
              ),
            ),
          ),
          if (item.hasQuranEvidence) ...[
            const SizedBox(height: 16),
            const WirdSectionHeader(title: 'من أدلة القرآن الكريم'),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      item.evidenceText,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontFamily: AppConstants.quranFontFamily,
                        fontSize: 19,
                        height: 1.9,
                        color: theme.colorScheme.primary,
                      ),
                    ),
                    if (item.evidenceSource.isNotEmpty) ...[
                      const SizedBox(height: 8),
                      Text(
                        item.evidenceSource,
                        textAlign: TextAlign.center,
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: ext.goldAccent,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ],
          if (item.relatedNames.isNotEmpty) ...[
            const SizedBox(height: 16),
            const WirdSectionHeader(title: 'أسماء مقترنة في الشرح'),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: item.relatedNames
                  .map((r) => Chip(label: Text(r)))
                  .toList(growable: false),
            ),
          ],
        ],
      ),
    );
  }
}
