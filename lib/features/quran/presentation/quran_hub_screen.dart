import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/router/app_router.dart';
import '../../../app/theme/wird_theme.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/errors/failures.dart';
import '../../../core/providers/core_providers.dart';
import '../../../core/utils/arabic_normalizer.dart';
import '../../../core/widgets/islamic_pattern_painter.dart';
import '../../../core/widgets/state_views.dart';
import '../domain/quran_entities.dart';
import 'quran_providers.dart';

/// Main Quran hub featuring Continue Reading banner, FTS5 search entry,
/// and 4 offline index tabs (Surahs, Juz, Hizbs, Bookmarks).
class QuranHubScreen extends ConsumerStatefulWidget {
  const QuranHubScreen({super.key});

  @override
  ConsumerState<QuranHubScreen> createState() => _QuranHubScreenState();
}

class _QuranHubScreenState extends ConsumerState<QuranHubScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;
  final TextEditingController _surahFilterController = TextEditingController();
  String _surahFilter = '';

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 4, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    _surahFilterController.dispose();
    super.dispose();
  }

  void _openReader({required int page, int? surahId, int? ayahNumber}) {
    final params = <String, String>{
      'page': page.clamp(1, QuranConstants.totalPages).toString(),
      if (surahId != null) 'surah': surahId.toString(),
      if (ayahNumber != null) 'ayah': ayahNumber.toString(),
    };
    final uri = Uri(path: AppRoutes.quranRead, queryParameters: params);
    context.push(uri.toString());
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final ext = context.wirdColors;
    final seedAsync = ref.watch(quranSeedProvider);
    final prefs = ref.watch(userPreferencesProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('القرآن الكريم'),
        actions: [
          IconButton(
            visualDensity: VisualDensity.compact,
            tooltip: 'مُخطّط الختمة',
            onPressed: () => context.push(AppRoutes.quranKhatmah),
            icon: const Icon(Icons.flag_outlined),
          ),
          IconButton(
            visualDensity: VisualDensity.compact,
            tooltip: 'مكتبة القراء MP3',
            onPressed: () => context.push(AppRoutes.audioLibrary),
            icon: const Icon(Icons.library_music_outlined),
          ),
          IconButton(
            visualDensity: VisualDensity.compact,
            tooltip: 'مشغل التلاوة',
            onPressed: () => context.push(AppRoutes.quranPlayer),
            icon: const Icon(Icons.headphones_rounded),
          ),
          IconButton(
            visualDensity: VisualDensity.compact,
            tooltip: 'التفاسير والتنزيلات',
            onPressed: () => context.push(AppRoutes.quranDownloads),
            icon: const Icon(Icons.download_for_offline_outlined),
          ),
          IconButton(
            visualDensity: VisualDensity.compact,
            tooltip: 'البحث في الآيات',
            onPressed: () => context.push(AppRoutes.quranSearch),
            icon: const Icon(Icons.search_rounded),
          ),
        ],
      ),
      body: seedAsync.when(
        loading: () => Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const CircularProgressIndicator(),
                const SizedBox(height: 16),
                Text(
                  'جاري تهيئة المصحف العثماني وفهرس البحث الفوري...',
                  style: theme.textTheme.titleSmall,
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 6),
                Text(
                  'تتم هذه الخطوة لمرة واحدة فقط دون اتصال بالإنترنت.',
                  style: theme.textTheme.bodySmall,
                  textAlign: TextAlign.center,
                ),
              ],
            ),
          ),
        ),
        error: (error, stackTrace) => WirdErrorView(
          message: error is Failure
              ? error.message
              : 'تعذّر تهيئة المصحف محلياً. يرجى إعادة المحاولة.',
          technicalDetails: formatTechnicalDetails(error, stackTrace),
          onAction: () => ref.read(quranSeedProvider.notifier).retry(),
        ),
        data: (_) {
          final surahsAsync = ref.watch(surahsProvider);
          final lastSurahName =
              surahsAsync.asData?.value
                  .where((s) => s.id == prefs.lastQuranSurah)
                  .map((s) => s.nameAr)
                  .firstOrNull ??
              'الفاتحة';

          return NestedScrollView(
            headerSliverBuilder: (context, innerBoxIsScrolled) => [
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _ContinueReadingCard(
                        surahName: lastSurahName,
                        pageNumber: prefs.lastQuranPage,
                        ayahNumber: prefs.lastQuranAyah,
                        useArabicDigits: prefs.useArabicDigits,
                        ext: ext,
                        onTap: () => _openReader(
                          page: prefs.lastQuranPage,
                          surahId: prefs.lastQuranSurah,
                          ayahNumber: prefs.lastQuranAyah,
                        ),
                      ),
                      const SizedBox(height: 10),
                      SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(
                          children: [
                            ActionChip(
                              avatar: Icon(
                                Icons.auto_stories_rounded,
                                size: 16,
                                color: theme.colorScheme.primary,
                              ),
                              label: const Text('المصحف الورقي'),
                              onPressed: () => context.push(
                                '${AppRoutes.quranScanned}?page=${prefs.lastQuranPage}',
                              ),
                            ),
                            const SizedBox(width: 8),
                            ActionChip(
                              avatar: const Icon(
                                Icons.collections_bookmark_outlined,
                                size: 16,
                              ),
                              label: const Text('طبعات المصحف'),
                              onPressed: () =>
                                  context.push(AppRoutes.mushafEditions),
                            ),
                            const SizedBox(width: 8),
                            ActionChip(
                              avatar: const Icon(
                                Icons.psychology_outlined,
                                size: 16,
                              ),
                              label: const Text('مراجعة الحفظ'),
                              onPressed: () =>
                                  context.push(AppRoutes.quranMemorization),
                            ),
                            const SizedBox(width: 8),
                            ActionChip(
                              avatar: const Icon(
                                Icons.edit_note_rounded,
                                size: 16,
                              ),
                              label: const Text('دفتر التدبر'),
                              onPressed: () =>
                                  context.push(AppRoutes.quranTadabbur),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              SliverPersistentHeader(
                pinned: true,
                delegate: _TabBarHeaderDelegate(
                  tabBar: TabBar(
                    controller: _tabController,
                    labelColor: theme.colorScheme.primary,
                    unselectedLabelColor: theme.colorScheme.onSurfaceVariant,
                    indicatorColor: theme.colorScheme.primary,
                    tabs: const [
                      Tab(text: 'السور'),
                      Tab(text: 'الأجزاء'),
                      Tab(text: 'الأحزاب'),
                      Tab(text: 'العلامات'),
                    ],
                  ),
                  backgroundColor: theme.colorScheme.surface,
                  borderColor: ext.cardBorder,
                ),
              ),
            ],
            body: TabBarView(
              controller: _tabController,
              children: [
                _SurahsTab(
                  filterController: _surahFilterController,
                  filter: _surahFilter,
                  onFilterChanged: (value) =>
                      setState(() => _surahFilter = value),
                  useArabicDigits: prefs.useArabicDigits,
                  onOpenSurah: (surah) => _openReader(
                    page: surah.startPage,
                    surahId: surah.id,
                    ayahNumber: 1,
                  ),
                ),
                _JuzTab(
                  useArabicDigits: prefs.useArabicDigits,
                  onOpenJuz: (juz) => _openReader(
                    page: juz.startPage,
                    surahId: juz.startSurahId,
                    ayahNumber: juz.startAyahNumber,
                  ),
                ),
                _HizbTab(
                  useArabicDigits: prefs.useArabicDigits,
                  onOpenHizb: (hizb) => _openReader(
                    page: hizb.startPage,
                    surahId: hizb.startSurahId,
                    ayahNumber: hizb.startAyahNumber,
                  ),
                ),
                _BookmarksTab(
                  useArabicDigits: prefs.useArabicDigits,
                  onOpenBookmark: (bookmark) async {
                    if (ref.read(quranRiwayahProvider) != bookmark.riwayah) {
                      await ref
                          .read(quranRiwayahProvider.notifier)
                          .setRiwayah(bookmark.riwayah);
                    }
                    if (!context.mounted) return;
                    _openReader(
                      page: bookmark.pageNumber,
                      surahId: bookmark.surahId,
                      ayahNumber: bookmark.ayahNumber,
                    );
                  },
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _ContinueReadingCard extends StatelessWidget {
  const _ContinueReadingCard({
    required this.surahName,
    required this.pageNumber,
    required this.ayahNumber,
    required this.useArabicDigits,
    required this.ext,
    required this.onTap,
  });

  final String surahName;
  final int pageNumber;
  final int ayahNumber;
  final bool useArabicDigits;
  final WirdThemeColors ext;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final pageText = ArabicNormalizer.formatNumber(
      pageNumber,
      useArabicDigits: useArabicDigits,
    );
    final ayahText = ArabicNormalizer.formatNumber(
      ayahNumber,
      useArabicDigits: useArabicDigits,
    );

    return ClipRRect(
      borderRadius: BorderRadius.circular(20),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          child: Ink(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: AlignmentDirectional.topStart,
                end: AlignmentDirectional.bottomEnd,
                colors: [ext.heroGradientStart, ext.heroGradientEnd],
              ),
            ),
            child: Stack(
              children: [
                Positioned.fill(
                  child: CustomPaint(
                    painter: IslamicPatternPainter(
                      color: Colors.white.withValues(alpha: 0.06),
                      cellSize: 56,
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.all(18),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'تابع قراءتك',
                              style: theme.textTheme.labelMedium?.copyWith(
                                color: ext.goldAccent,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'سورة $surahName',
                              style: theme.textTheme.headlineSmall?.copyWith(
                                color: Colors.white,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              'صفحة $pageText • آية $ayahText',
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: Colors.white.withValues(alpha: 0.86),
                              ),
                            ),
                          ],
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.16),
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: const Icon(
                          Icons.menu_book_rounded,
                          color: Colors.white,
                          size: 26,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _TabBarHeaderDelegate extends SliverPersistentHeaderDelegate {
  const _TabBarHeaderDelegate({
    required this.tabBar,
    required this.backgroundColor,
    required this.borderColor,
  });

  final TabBar tabBar;
  final Color backgroundColor;
  final Color borderColor;

  @override
  double get minExtent => tabBar.preferredSize.height;

  @override
  double get maxExtent => tabBar.preferredSize.height;

  @override
  Widget build(
    BuildContext context,
    double shrinkOffset,
    bool overlapsContent,
  ) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: backgroundColor,
        border: Border(bottom: BorderSide(color: borderColor)),
      ),
      child: tabBar,
    );
  }

  @override
  bool shouldRebuild(covariant _TabBarHeaderDelegate oldDelegate) =>
      oldDelegate.backgroundColor != backgroundColor ||
      oldDelegate.borderColor != borderColor;
}

class _SurahsTab extends ConsumerWidget {
  const _SurahsTab({
    required this.filterController,
    required this.filter,
    required this.onFilterChanged,
    required this.useArabicDigits,
    required this.onOpenSurah,
  });

  final TextEditingController filterController;
  final String filter;
  final ValueChanged<String> onFilterChanged;
  final bool useArabicDigits;
  final ValueChanged<SurahInfo> onOpenSurah;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final ext = context.wirdColors;
    final surahsAsync = ref.watch(surahsProvider);

    return surahsAsync.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (error, _) => WirdErrorView(
        message: 'تعذّر تحميل فهرس السور.',
        onAction: () => ref.invalidate(surahsProvider),
      ),
      data: (surahs) {
        final normFilter = ArabicNormalizer.normalizeForSearch(filter);
        final westernFilter = ArabicNormalizer.toWesternDigits(filter.trim());
        final filtered = normFilter.isEmpty
            ? surahs
            : surahs
                  .where((s) {
                    final nameNorm = ArabicNormalizer.normalizeForSearch(
                      s.nameAr,
                    );
                    return nameNorm.contains(normFilter) ||
                        s.id.toString() == westernFilter;
                  })
                  .toList(growable: false);

        return Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 6),
              child: TextField(
                controller: filterController,
                onChanged: onFilterChanged,
                decoration: InputDecoration(
                  hintText: 'ابحث باسم السورة أو رقمها...',
                  prefixIcon: const Icon(Icons.filter_list_rounded),
                  suffixIcon: filter.isEmpty
                      ? null
                      : IconButton(
                          tooltip: 'مسح',
                          onPressed: () {
                            filterController.clear();
                            onFilterChanged('');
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
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 10,
                  ),
                ),
              ),
            ),
            Expanded(
              child: filtered.isEmpty
                  ? const WirdEmptyView(
                      icon: Icons.search_off_rounded,
                      title: 'لا توجد سورة مطابقة',
                      subtitle: 'جرّب اسم سورة آخر مثل البقرة أو الكهف أو يس.',
                    )
                  : ListView.separated(
                      padding: const EdgeInsets.fromLTRB(16, 6, 16, 24),
                      itemCount: filtered.length,
                      separatorBuilder: (context, index) => const Divider(),
                      itemBuilder: (context, index) {
                        final surah = filtered[index];
                        final idLabel = ArabicNormalizer.formatNumber(
                          surah.id,
                          useArabicDigits: useArabicDigits,
                        );
                        final ayahLabel = ArabicNormalizer.formatNumber(
                          surah.ayahCount,
                          useArabicDigits: useArabicDigits,
                        );
                        final pageLabel = ArabicNormalizer.formatNumber(
                          surah.startPage,
                          useArabicDigits: useArabicDigits,
                        );
                        return ListTile(
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 4,
                            vertical: 2,
                          ),
                          leading: Container(
                            width: 40,
                            height: 40,
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: ext.subtleBadgeSurface,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: ext.goldAccent.withValues(alpha: 0.35),
                              ),
                            ),
                            child: Text(
                              idLabel,
                              style: theme.textTheme.labelLarge?.copyWith(
                                color: theme.colorScheme.primary,
                              ),
                            ),
                          ),
                          title: Text(
                            surah.nameAr,
                            style: const TextStyle(
                              fontFamily: AppConstants.quranFontFamily,
                              fontSize: 19,
                              height: 1.5,
                            ),
                          ),
                          subtitle: Text(
                            '${surah.revelationLabelAr} • $ayahLabel آية',
                            style: theme.textTheme.bodySmall,
                          ),
                          trailing: Text(
                            'ص $pageLabel',
                            style: theme.textTheme.labelMedium?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                          onTap: () => onOpenSurah(surah),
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

class _JuzTab extends ConsumerWidget {
  const _JuzTab({required this.useArabicDigits, required this.onOpenJuz});

  final bool useArabicDigits;
  final ValueChanged<JuzSummary> onOpenJuz;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final ext = context.wirdColors;
    final juzAsync = ref.watch(juzListProvider);

    return juzAsync.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (error, _) => WirdErrorView(
        message: 'تعذّر تحميل فهرس الأجزاء.',
        onAction: () => ref.invalidate(juzListProvider),
      ),
      data: (juzList) => ListView.separated(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        itemCount: juzList.length,
        separatorBuilder: (context, index) => const Divider(),
        itemBuilder: (context, index) {
          final juz = juzList[index];
          final juzLabel = ArabicNormalizer.formatNumber(
            juz.juzNumber,
            useArabicDigits: useArabicDigits,
          );
          final ayahLabel = ArabicNormalizer.formatNumber(
            juz.startAyahNumber,
            useArabicDigits: useArabicDigits,
          );
          final pageLabel = ArabicNormalizer.formatNumber(
            juz.startPage,
            useArabicDigits: useArabicDigits,
          );
          return ListTile(
            contentPadding: const EdgeInsets.symmetric(horizontal: 4),
            leading: Container(
              width: 40,
              height: 40,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: ext.goldContainer,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                juzLabel,
                style: theme.textTheme.labelLarge?.copyWith(
                  color: ext.goldAccent,
                ),
              ),
            ),
            title: Text('الجزء $juzLabel', style: theme.textTheme.titleSmall),
            subtitle: Text(
              'يبدأ من سورة ${juz.startSurahNameAr} • آية $ayahLabel',
              style: theme.textTheme.bodySmall,
            ),
            trailing: Text('ص $pageLabel', style: theme.textTheme.labelMedium),
            onTap: () => onOpenJuz(juz),
          );
        },
      ),
    );
  }
}

class _HizbTab extends ConsumerWidget {
  const _HizbTab({required this.useArabicDigits, required this.onOpenHizb});

  final bool useArabicDigits;
  final ValueChanged<HizbSummary> onOpenHizb;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final ext = context.wirdColors;
    final hizbAsync = ref.watch(hizbListProvider);

    return hizbAsync.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (error, _) => WirdErrorView(
        message: 'تعذّر تحميل فهرس الأحزاب.',
        onAction: () => ref.invalidate(hizbListProvider),
      ),
      data: (hizbs) => ListView.separated(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        itemCount: hizbs.length,
        separatorBuilder: (context, index) => const Divider(),
        itemBuilder: (context, index) {
          final hizb = hizbs[index];
          final hizbLabel = ArabicNormalizer.formatNumber(
            hizb.hizbNumber,
            useArabicDigits: useArabicDigits,
          );
          final juzLabel = ArabicNormalizer.formatNumber(
            hizb.juzNumber,
            useArabicDigits: useArabicDigits,
          );
          final pageLabel = ArabicNormalizer.formatNumber(
            hizb.startPage,
            useArabicDigits: useArabicDigits,
          );
          return ListTile(
            contentPadding: const EdgeInsets.symmetric(horizontal: 4),
            leading: Container(
              width: 40,
              height: 40,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: ext.subtleBadgeSurface,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                hizbLabel,
                style: theme.textTheme.labelLarge?.copyWith(
                  color: theme.colorScheme.primary,
                ),
              ),
            ),
            title: Text('الحزب $hizbLabel', style: theme.textTheme.titleSmall),
            subtitle: Text(
              'الجزء $juzLabel • سورة ${hizb.startSurahNameAr}',
              style: theme.textTheme.bodySmall,
            ),
            trailing: Text('ص $pageLabel', style: theme.textTheme.labelMedium),
            onTap: () => onOpenHizb(hizb),
          );
        },
      ),
    );
  }
}

class _BookmarksTab extends ConsumerWidget {
  const _BookmarksTab({
    required this.useArabicDigits,
    required this.onOpenBookmark,
  });

  final bool useArabicDigits;
  final ValueChanged<QuranBookmark> onOpenBookmark;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final ext = context.wirdColors;
    final bookmarksAsync = ref.watch(quranBookmarksProvider);

    return bookmarksAsync.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (error, _) => WirdErrorView(
        message: 'تعذّر قراءة العلامات المرجعية.',
        onAction: () => ref.invalidate(quranBookmarksProvider),
      ),
      data: (bookmarks) {
        if (bookmarks.isEmpty) {
          return const WirdEmptyView(
            icon: Icons.bookmark_border_rounded,
            title: 'لا توجد علامات مرجعية بعد',
            subtitle: 'اضغط على أي آية أثناء القراءة لحفظها كعلامة مرجعية ملوّنة مع ملاحظة.',
          );
        }

        return ListView.separated(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 24),
          itemCount: bookmarks.length,
          separatorBuilder: (context, index) => const SizedBox(height: 10),
          itemBuilder: (context, index) {
            final bm = bookmarks[index];
            final ayahLabel = ArabicNormalizer.formatNumber(
              bm.ayahNumber,
              useArabicDigits: useArabicDigits,
            );
            final pageLabel = ArabicNormalizer.formatNumber(
              bm.pageNumber,
              useArabicDigits: useArabicDigits,
            );
            final tagColor = Color(bm.colorHex);

            return Card(
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: () => onOpenBookmark(bm),
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(
                            Icons.bookmark_rounded,
                            color: tagColor,
                            size: 20,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'سورة ${bm.surahNameAr} • آية $ayahLabel • ص $pageLabel',
                              style: theme.textTheme.titleSmall,
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 7,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: ext.subtleBadgeSurface,
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              bm.riwayah == QuranRiwayah.warsh ? 'ورش' : 'حفص',
                              style: theme.textTheme.labelSmall?.copyWith(
                                color: theme.colorScheme.primary,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          IconButton(
                            tooltip: 'حذف العلامة',
                            visualDensity: VisualDensity.compact,
                            onPressed: () async {
                              final res = await ref
                                  .read(quranBookmarkActionsProvider)
                                  .deleteById(bm.id);
                              res.when(
                                success: (_) {},
                                failure: (f) {
                                  if (context.mounted) {
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      SnackBar(content: Text(f.message)),
                                    );
                                  }
                                },
                              );
                            },
                            icon: Icon(
                              Icons.delete_outline_rounded,
                              size: 20,
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        bm.textUthmani,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontFamily: bm.riwayah == QuranRiwayah.warsh
                              ? AppConstants.warshFontFamily
                              : AppConstants.quranFontFamily,
                          fontSize: 17,
                          height: 1.9,
                          color: theme.colorScheme.onSurface,
                        ),
                      ),
                      if (bm.note.isNotEmpty) ...[
                        const SizedBox(height: 6),
                        Text(
                          bm.note,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.colorScheme.primary,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }
}
