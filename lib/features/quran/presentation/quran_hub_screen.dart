import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/router/app_router.dart';
import '../../../app/theme/wird_theme.dart';
import '../../../core/errors/failures.dart';
import '../../../core/providers/core_providers.dart';
import '../../../core/utils/arabic_normalizer.dart';
import '../../../core/widgets/islamic_pattern_painter.dart';
import '../../../core/widgets/state_views.dart';
import '../domain/quran_entities.dart';
import 'mushaf_index_view.dart';
import 'quran_providers.dart';

/// Main Quran hub featuring prominent Continue Reading banner, quick gateways,
/// bookmarks modal access, and the 5-tab universal navigation index
/// (Surahs, Direct Ayah, Page, Juz, Hizbs & Quarters).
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
  int? _selectedSurahForAyahJump;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 5, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    _surahFilterController.dispose();
    super.dispose();
  }

  void _openReader({
    required int page,
    int? surahId,
    int? ayahNumber,
    bool flash = false,
  }) {
    final params = <String, String>{
      'page': page.clamp(1, QuranConstants.totalPages).toString(),
      if (surahId != null) 'surah': surahId.toString(),
      if (ayahNumber != null) 'ayah': ayahNumber.toString(),
      if (flash) 'flash': '1',
    };
    final uri = Uri(path: AppRoutes.quranRead, queryParameters: params);
    context.push(uri.toString());
  }

  void _openBookmarks() {
    unawaited(
      showQuranBookmarksSheet(
        context,
        onOpenBookmark: (bookmark) async {
          if (ref.read(quranRiwayahProvider) != bookmark.riwayah) {
            await ref
                .read(quranRiwayahProvider.notifier)
                .setRiwayah(bookmark.riwayah);
          }
          if (!mounted) {
            return;
          }
          _openReader(
            page: bookmark.pageNumber,
            surahId: bookmark.surahId,
            ayahNumber: bookmark.ayahNumber,
            flash: true,
          );
        },
      ),
    );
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
            tooltip: 'العلامات المرجعية',
            onPressed: _openBookmarks,
            icon: const Icon(Icons.bookmarks_outlined),
          ),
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
                                Icons.bookmarks_outlined,
                                size: 16,
                              ),
                              label: const Text('العلامات'),
                              onPressed: _openBookmarks,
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
                            const SizedBox(width: 8),
                            ActionChip(
                              avatar: const Icon(
                                Icons.download_for_offline_outlined,
                                size: 16,
                              ),
                              label: const Text('التفاسير والتنزيلات'),
                              onPressed: () =>
                                  context.push(AppRoutes.quranDownloads),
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
                    isScrollable: true,
                    tabAlignment: TabAlignment.start,
                    labelColor: theme.colorScheme.primary,
                    unselectedLabelColor: theme.colorScheme.onSurfaceVariant,
                    indicatorColor: theme.colorScheme.primary,
                    tabs: MushafIndexTabBar.tabs,
                  ),
                  backgroundColor: theme.colorScheme.surface,
                  borderColor: ext.cardBorder,
                ),
              ),
            ],
            body: MushafIndexTabBarView(
              tabController: _tabController,
              surahFilterController: _surahFilterController,
              surahFilter: _surahFilter,
              onSurahFilterChanged: (value) =>
                  setState(() => _surahFilter = value),
              currentPage: prefs.lastQuranPage,
              selectedSurahForAyahJump: _selectedSurahForAyahJump,
              onRequestAyahJumpForSurah: (surahId) {
                setState(() => _selectedSurahForAyahJump = surahId);
                _tabController.animateTo(1);
              },
              onJump: (target) => _openReader(
                page: target.page,
                surahId: target.surahId,
                ayahNumber: target.ayahNumber,
                flash: target.highlightAyah,
              ),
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
                      color: Colors.white.withValues(alpha: 0.04),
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
