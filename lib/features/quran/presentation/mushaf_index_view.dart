import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/theme/wird_design_tokens.dart';
import '../../../app/theme/wird_theme.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/providers/core_providers.dart';
import '../../../core/utils/arabic_normalizer.dart';
import '../../../core/widgets/state_views.dart';
import '../../mushaf_scanned/domain/mushaf_edition_entities.dart';
import '../domain/quran_entities.dart';
import 'quran_providers.dart';

/// Target destination returned by the universal 5-tab Mushaf navigation index.
@immutable
final class MushafJumpTarget {
  const MushafJumpTarget({
    required this.page,
    this.surahId,
    this.ayahNumber,
    this.highlightAyah = false,
  });

  /// Page index in the active reader (`1..maxPages`, mapped for scanned editions).
  final int page;
  final int? surahId;
  final int? ayahNumber;

  /// When `true`, readers scroll to `(surahId, ayahNumber)` and gently flash it.
  final bool highlightAyah;
}

/// Opens the universal 5-tab Mushaf navigation sheet directly inside either
/// the text Mushaf reader or any scanned Mushaf edition reader.
Future<MushafJumpTarget?> showMushafIndexSheet(
  BuildContext context, {
  required int currentPage,
  int maxPages = QuranConstants.totalPages,
  int? initialSurahId,
  int initialTabIndex = 0,
}) {
  return showModalBottomSheet<MushafJumpTarget>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    builder: (sheetContext) => SizedBox(
      height: MediaQuery.of(sheetContext).size.height * 0.86,
      child: _MushafIndexSheetBody(
        currentPage: currentPage,
        maxPages: maxPages,
        initialSurahId: initialSurahId,
        initialTabIndex: initialTabIndex,
      ),
    ),
  );
}

class _MushafIndexSheetBody extends StatefulWidget {
  const _MushafIndexSheetBody({
    required this.currentPage,
    required this.maxPages,
    this.initialSurahId,
    this.initialTabIndex = 0,
  });

  final int currentPage;
  final int maxPages;
  final int? initialSurahId;
  final int initialTabIndex;

  @override
  State<_MushafIndexSheetBody> createState() => _MushafIndexSheetBodyState();
}

class _MushafIndexSheetBodyState extends State<_MushafIndexSheetBody>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;
  final TextEditingController _surahFilterController = TextEditingController();
  String _surahFilter = '';
  int? _selectedSurahForAyahJump;

  @override
  void initState() {
    super.initState();
    _selectedSurahForAyahJump = widget.initialSurahId;
    _tabController = TabController(
      length: 5,
      vsync: this,
      initialIndex: widget.initialTabIndex.clamp(0, 4),
    );
  }

  @override
  void dispose() {
    _tabController.dispose();
    _surahFilterController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final ext = context.wirdColors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 8, 6),
          child: Row(
            children: [
              Icon(Icons.menu_open_rounded, color: theme.colorScheme.primary),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'الفهرس والانتقال السريع',
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              IconButton(
                tooltip: 'إغلاق',
                onPressed: () => Navigator.of(context).pop(),
                icon: const Icon(Icons.close_rounded),
              ),
            ],
          ),
        ),
        DecoratedBox(
          decoration: BoxDecoration(
            border: Border(bottom: BorderSide(color: ext.cardBorder)),
          ),
          child: TabBar(
            controller: _tabController,
            isScrollable: true,
            tabAlignment: TabAlignment.start,
            labelColor: theme.colorScheme.primary,
            unselectedLabelColor: theme.colorScheme.onSurfaceVariant,
            indicatorColor: theme.colorScheme.primary,
            tabs: MushafIndexTabBar.tabs,
          ),
        ),
        Expanded(
          child: MushafIndexTabBarView(
            tabController: _tabController,
            surahFilterController: _surahFilterController,
            surahFilter: _surahFilter,
            onSurahFilterChanged: (v) => setState(() => _surahFilter = v),
            currentPage: widget.currentPage,
            maxPages: widget.maxPages,
            selectedSurahForAyahJump: _selectedSurahForAyahJump,
            onRequestAyahJumpForSurah: (surahId) {
              setState(() => _selectedSurahForAyahJump = surahId);
              _tabController.animateTo(1);
            },
            onJump: (target) => Navigator.of(context).pop(target),
          ),
        ),
      ],
    );
  }
}

/// Shared 5-tab labels for both [QuranHubScreen] and [showMushafIndexSheet].
abstract final class MushafIndexTabBar {
  static const List<Tab> tabs = <Tab>[
    Tab(text: 'السور'),
    Tab(text: 'آية'),
    Tab(text: 'الصفحة'),
    Tab(text: 'الأجزاء'),
    Tab(text: 'الأحزاب'),
  ];
}

/// Reusable 5-tab Mushaf navigation body (`114` Surahs, direct Ayah jump,
/// Page slider w/ live preview, `30` Juz with names, and `60` Hizbs / `240` Quarters).
class MushafIndexTabBarView extends ConsumerWidget {
  const MushafIndexTabBarView({
    super.key,
    required this.tabController,
    required this.surahFilterController,
    required this.surahFilter,
    required this.onSurahFilterChanged,
    required this.currentPage,
    required this.onJump,
    required this.onRequestAyahJumpForSurah,
    this.maxPages = QuranConstants.totalPages,
    this.selectedSurahForAyahJump,
  });

  final TabController tabController;
  final TextEditingController surahFilterController;
  final String surahFilter;
  final ValueChanged<String> onSurahFilterChanged;
  final int currentPage;
  final int maxPages;
  final int? selectedSurahForAyahJump;
  final ValueChanged<int> onRequestAyahJumpForSurah;
  final ValueChanged<MushafJumpTarget> onJump;

  int _mapToEdition(int textPage) => MushafPageSyncHelper.mapPage(
    page: textPage,
    fromTotalPages: QuranConstants.totalPages,
    toTotalPages: maxPages,
  );

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final useArabicDigits = ref.watch(
      userPreferencesProvider.select((p) => p.useArabicDigits),
    );
    return TabBarView(
      controller: tabController,
      children: [
        _SurahsIndexTab(
          filterController: surahFilterController,
          filter: surahFilter,
          onFilterChanged: onSurahFilterChanged,
          useArabicDigits: useArabicDigits,
          mapPage: _mapToEdition,
          onOpenSurah: (surah) => onJump(
            MushafJumpTarget(
              page: _mapToEdition(surah.startPage),
              surahId: surah.id,
              ayahNumber: 1,
              highlightAyah: true,
            ),
          ),
          onJumpToAyahOfSurah: (surah) => onRequestAyahJumpForSurah(surah.id),
        ),
        _DirectAyahJumpTab(
          initialSurahId: selectedSurahForAyahJump,
          useArabicDigits: useArabicDigits,
          mapPage: _mapToEdition,
          onJump: onJump,
        ),
        _PageJumpTab(
          initialPage: currentPage.clamp(1, maxPages),
          maxPages: maxPages,
          useArabicDigits: useArabicDigits,
          onJump: onJump,
        ),
        _JuzIndexTab(
          useArabicDigits: useArabicDigits,
          mapPage: _mapToEdition,
          onOpenJuz: (juz) => onJump(
            MushafJumpTarget(
              page: _mapToEdition(juz.startPage),
              surahId: juz.startSurahId,
              ayahNumber: juz.startAyahNumber,
              highlightAyah: true,
            ),
          ),
        ),
        _HizbQuartersIndexTab(
          useArabicDigits: useArabicDigits,
          mapPage: _mapToEdition,
          onOpenQuarter: (q) => onJump(
            MushafJumpTarget(
              page: _mapToEdition(q.startPage),
              surahId: q.startSurahId,
              ayahNumber: q.startAyahNumber,
              highlightAyah: true,
            ),
          ),
        ),
      ],
    );
  }
}

class _SurahsIndexTab extends ConsumerWidget {
  const _SurahsIndexTab({
    required this.filterController,
    required this.filter,
    required this.onFilterChanged,
    required this.useArabicDigits,
    required this.mapPage,
    required this.onOpenSurah,
    required this.onJumpToAyahOfSurah,
  });

  final TextEditingController filterController;
  final String filter;
  final ValueChanged<String> onFilterChanged;
  final bool useArabicDigits;
  final int Function(int textPage) mapPage;
  final ValueChanged<SurahInfo> onOpenSurah;
  final ValueChanged<SurahInfo> onJumpToAyahOfSurah;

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
                      separatorBuilder: (_, _) => const Divider(height: 1),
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
                          mapPage(surah.startPage),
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
                                fontFeatures: WirdDesignTokens.tabularFigures,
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
                          trailing: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                'ص $pageLabel',
                                style: theme.textTheme.labelMedium?.copyWith(
                                  color: theme.colorScheme.onSurfaceVariant,
                                  fontFeatures: WirdDesignTokens.tabularFigures,
                                ),
                              ),
                              IconButton(
                                tooltip: 'انتقال لآية في ${surah.nameAr}',
                                visualDensity: VisualDensity.compact,
                                onPressed: () => onJumpToAyahOfSurah(surah),
                                icon: Icon(
                                  Icons.pin_invoke_rounded,
                                  size: 18,
                                  color: theme.colorScheme.primary,
                                ),
                              ),
                            ],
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

class _DirectAyahJumpTab extends ConsumerStatefulWidget {
  const _DirectAyahJumpTab({
    required this.initialSurahId,
    required this.useArabicDigits,
    required this.mapPage,
    required this.onJump,
  });

  final int? initialSurahId;
  final bool useArabicDigits;
  final int Function(int textPage) mapPage;
  final ValueChanged<MushafJumpTarget> onJump;

  @override
  ConsumerState<_DirectAyahJumpTab> createState() => _DirectAyahJumpTabState();
}

class _DirectAyahJumpTabState extends ConsumerState<_DirectAyahJumpTab> {
  final TextEditingController _ayahController = TextEditingController(
    text: '1',
  );
  int _selectedSurahId = 1;
  int _selectedAyah = 1;
  bool _isJumping = false;
  String? _errorText;

  @override
  void initState() {
    super.initState();
    if (widget.initialSurahId != null) {
      _selectedSurahId = widget.initialSurahId!.clamp(1, 114);
    }
  }

  @override
  void didUpdateWidget(covariant _DirectAyahJumpTab oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.initialSurahId != null &&
        widget.initialSurahId != oldWidget.initialSurahId) {
      setState(() {
        _selectedSurahId = widget.initialSurahId!.clamp(1, 114);
        _selectedAyah = 1;
        _ayahController.text = '1';
        _errorText = null;
      });
    }
  }

  @override
  void dispose() {
    _ayahController.dispose();
    super.dispose();
  }

  Future<void> _jumpToSelected(SurahInfo surah) async {
    final safeAyah = _selectedAyah.clamp(1, surah.ayahCount);
    setState(() {
      _isJumping = true;
      _errorText = null;
    });
    final riwayah = ref.read(quranRiwayahProvider);
    final res = await ref
        .read(quranRepositoryProvider)
        .getAyahLocation(
          surahId: surah.id,
          ayahNumber: safeAyah,
          riwayah: riwayah,
        );
    if (!mounted) {
      return;
    }
    setState(() => _isJumping = false);
    res.when(
      success: (entry) => widget.onJump(
        MushafJumpTarget(
          page: widget.mapPage(entry.pageNumber),
          surahId: entry.surahId,
          ayahNumber: entry.ayahNumber,
          highlightAyah: true,
        ),
      ),
      failure: (f) => setState(() => _errorText = f.message),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final ext = context.wirdColors;
    final riwayah = ref.watch(quranRiwayahProvider);
    final surahsAsync = ref.watch(surahsProvider);

    return surahsAsync.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (_, _) => WirdErrorView(
        message: 'تعذّر تحميل بيانات السور.',
        onAction: () => ref.invalidate(surahsProvider),
      ),
      data: (surahs) {
        if (surahs.isEmpty) {
          return const WirdEmptyView(
            icon: Icons.menu_book_outlined,
            title: 'لا توجد سور متاحة',
            subtitle: 'أعد تهيئة بيانات المصحف.',
          );
        }
        final activeSurah =
            surahs.where((s) => s.id == _selectedSurahId).firstOrNull ??
            surahs.first;
        final clampedAyah = _selectedAyah.clamp(1, activeSurah.ayahCount);
        if (clampedAyah != _selectedAyah) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) {
              setState(() {
                _selectedAyah = clampedAyah;
                _ayahController.text = clampedAyah.toString();
              });
            }
          });
        }

        final maxLabel = ArabicNormalizer.formatNumber(
          activeSurah.ayahCount,
          useArabicDigits: widget.useArabicDigits,
        );
        final currentLabel = ArabicNormalizer.formatNumber(
          clampedAyah,
          useArabicDigits: widget.useArabicDigits,
        );

        return ListView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
          children: [
            Text(
              'الانتقال المباشر إلى آية (${riwayah.labelAr})',
              style: theme.textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<int>(
              key: ValueKey<int>(activeSurah.id),
              initialValue: activeSurah.id,
              isExpanded: true,
              decoration: InputDecoration(
                labelText: 'اختر السورة',
                filled: true,
                fillColor: theme.colorScheme.surfaceContainerLow,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              items: [
                for (final s in surahs)
                  DropdownMenuItem<int>(
                    value: s.id,
                    child: Text(
                      '${s.id}. ${s.nameAr} (${s.ayahCount} آية)',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
              ],
              onChanged: (nextId) {
                if (nextId == null) {
                  return;
                }
                setState(() {
                  _selectedSurahId = nextId;
                  _selectedAyah = 1;
                  _ayahController.text = '1';
                  _errorText = null;
                });
              },
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _ayahController,
              keyboardType: TextInputType.number,
              decoration: InputDecoration(
                labelText: 'رقم الآية (1 - $maxLabel)',
                errorText: _errorText,
                filled: true,
                fillColor: theme.colorScheme.surfaceContainerLow,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
                suffixIcon: IconButton(
                  tooltip: 'أول آية',
                  onPressed: () => setState(() {
                    _selectedAyah = 1;
                    _ayahController.text = '1';
                    _errorText = null;
                  }),
                  icon: const Icon(Icons.first_page_rounded),
                ),
              ),
              onChanged: (raw) {
                final western = ArabicNormalizer.toWesternDigits(raw.trim());
                if (western.isEmpty) {
                  setState(() => _errorText = null);
                  return;
                }
                final parsed = int.tryParse(western);
                if (parsed == null ||
                    parsed < 1 ||
                    parsed > activeSurah.ayahCount) {
                  setState(
                    () => _errorText =
                        'أدخل رقماً بين 1 و ${activeSurah.ayahCount}.',
                  );
                  return;
                }
                setState(() {
                  _selectedAyah = parsed;
                  _errorText = null;
                });
              },
            ),
            const SizedBox(height: 12),
            if (activeSurah.ayahCount > 1) ...[
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'المؤشر السريع',
                      style: theme.textTheme.bodySmall,
                    ),
                  ),
                  Text(
                    'آية $currentLabel / $maxLabel',
                    style: theme.textTheme.labelMedium?.copyWith(
                      color: theme.colorScheme.primary,
                      fontWeight: FontWeight.w700,
                      fontFeatures: WirdDesignTokens.tabularFigures,
                    ),
                  ),
                ],
              ),
              Slider(
                value: clampedAyah.toDouble(),
                min: 1,
                max: activeSurah.ayahCount.toDouble(),
                onChanged: (val) {
                  final next = val.round().clamp(1, activeSurah.ayahCount);
                  setState(() {
                    _selectedAyah = next;
                    _ayahController.text = next.toString();
                    _errorText = null;
                  });
                },
              ),
            ],
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: ext.subtleBadgeSurface,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: ext.cardBorder),
              ),
              child: Text(
                'سيتم الانتقال مباشرة إلى سورة ${activeSurah.nameAr} • آية $currentLabel مع تظليلها لمدة ثانيتين.',
                style: theme.textTheme.bodySmall,
                textAlign: TextAlign.center,
              ),
            ),
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: _isJumping || _errorText != null
                  ? null
                  : () => unawaited(_jumpToSelected(activeSurah)),
              icon: _isJumping
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.my_location_rounded),
              label: const Text('انتقال إلى الآية'),
            ),
          ],
        );
      },
    );
  }
}

class _PageJumpTab extends ConsumerStatefulWidget {
  const _PageJumpTab({
    required this.initialPage,
    required this.maxPages,
    required this.useArabicDigits,
    required this.onJump,
  });

  final int initialPage;
  final int maxPages;
  final bool useArabicDigits;
  final ValueChanged<MushafJumpTarget> onJump;

  @override
  ConsumerState<_PageJumpTab> createState() => _PageJumpTabState();
}

class _PageJumpTabState extends ConsumerState<_PageJumpTab> {
  late final TextEditingController _pageController;
  late int _selectedPage;
  String? _errorText;

  @override
  void initState() {
    super.initState();
    _selectedPage = widget.initialPage.clamp(1, widget.maxPages);
    _pageController = TextEditingController(text: _selectedPage.toString());
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final ext = context.wirdColors;
    final textPage = MushafPageSyncHelper.mapPage(
      page: _selectedPage,
      fromTotalPages: widget.maxPages,
      toTotalPages: QuranConstants.totalPages,
    );
    final previewAsync = ref.watch(mushafPageProvider(textPage));
    final maxLabel = ArabicNormalizer.formatNumber(
      widget.maxPages,
      useArabicDigits: widget.useArabicDigits,
    );
    final curLabel = ArabicNormalizer.formatNumber(
      _selectedPage,
      useArabicDigits: widget.useArabicDigits,
    );

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
      children: [
        TextField(
          controller: _pageController,
          keyboardType: TextInputType.number,
          decoration: InputDecoration(
            labelText: 'رقم الصفحة (1 - $maxLabel)',
            errorText: _errorText,
            filled: true,
            fillColor: theme.colorScheme.surfaceContainerLow,
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
          ),
          onChanged: (raw) {
            final western = ArabicNormalizer.toWesternDigits(raw.trim());
            if (western.isEmpty) {
              setState(() => _errorText = null);
              return;
            }
            final parsed = int.tryParse(western);
            if (parsed == null || parsed < 1 || parsed > widget.maxPages) {
              setState(
                () => _errorText = 'أدخل صفحة بين 1 و ${widget.maxPages}.',
              );
              return;
            }
            setState(() {
              _selectedPage = parsed;
              _errorText = null;
            });
          },
        ),
        const SizedBox(height: 16),
        Row(
          children: [
            Expanded(
              child: Text('معاينة الصفحات', style: theme.textTheme.bodySmall),
            ),
            Text(
              'صفحة $curLabel / $maxLabel',
              style: theme.textTheme.labelMedium?.copyWith(
                color: theme.colorScheme.primary,
                fontWeight: FontWeight.w700,
                fontFeatures: WirdDesignTokens.tabularFigures,
              ),
            ),
          ],
        ),
        Slider(
          value: _selectedPage.toDouble(),
          min: 1,
          max: widget.maxPages.toDouble(),
          onChanged: (v) {
            final next = v.round().clamp(1, widget.maxPages);
            setState(() {
              _selectedPage = next;
              _pageController.text = next.toString();
              _errorText = null;
            });
          },
        ),
        const SizedBox(height: 12),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: previewAsync.when(
              loading: () => const Center(
                child: SizedBox(
                  width: 22,
                  height: 22,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
              ),
              error: (_, _) => Text(
                'صفحة $curLabel',
                style: theme.textTheme.titleSmall,
                textAlign: TextAlign.center,
              ),
              data: (data) {
                final first = data.ayahs.firstOrNull;
                final juzText = ArabicNormalizer.formatNumber(
                  data.juzNumber,
                  useArabicDigits: widget.useArabicDigits,
                );
                final hizbText = ArabicNormalizer.formatNumber(
                  data.hizbNumber,
                  useArabicDigits: widget.useArabicDigits,
                );
                final quarterLabel = first != null
                    ? MushafPageSyncHelper.quarterLabelAr(first.hizbQuarter)
                    : '';
                return Column(
                  children: [
                    Text(
                      'سورة ${data.primarySurahName}',
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontFamily: AppConstants.quranFontFamily,
                        fontSize: 22,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'الجزء $juzText (${QuranConstants.juzName(data.juzNumber)}) • الحزب $hizbText',
                      style: theme.textTheme.bodySmall,
                      textAlign: TextAlign.center,
                    ),
                    if (quarterLabel.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(
                        quarterLabel,
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: ext.goldAccent,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ],
                );
              },
            ),
          ),
        ),
        const SizedBox(height: 16),
        FilledButton.icon(
          onPressed: _errorText != null
              ? null
              : () => widget.onJump(MushafJumpTarget(page: _selectedPage)),
          icon: const Icon(Icons.menu_book_rounded),
          label: Text('انتقال إلى صفحة $curLabel'),
        ),
      ],
    );
  }
}

class _JuzIndexTab extends ConsumerWidget {
  const _JuzIndexTab({
    required this.useArabicDigits,
    required this.mapPage,
    required this.onOpenJuz,
  });

  final bool useArabicDigits;
  final int Function(int textPage) mapPage;
  final ValueChanged<JuzSummary> onOpenJuz;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final ext = context.wirdColors;
    final juzAsync = ref.watch(juzListProvider);

    return juzAsync.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (_, _) => WirdErrorView(
        message: 'تعذّر تحميل فهرس الأجزاء.',
        onAction: () => ref.invalidate(juzListProvider),
      ),
      data: (juzList) => ListView.separated(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        itemCount: juzList.length,
        separatorBuilder: (_, _) => const Divider(height: 1),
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
            mapPage(juz.startPage),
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
                color: ext.goldContainer,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                juzLabel,
                style: theme.textTheme.labelLarge?.copyWith(
                  color: ext.goldAccent,
                  fontFeatures: WirdDesignTokens.tabularFigures,
                ),
              ),
            ),
            title: Text(
              'الجزء $juzLabel • ${juz.nameAr}',
              style: theme.textTheme.titleSmall,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            subtitle: Text(
              'سورة ${juz.startSurahNameAr} • آية $ayahLabel',
              style: theme.textTheme.bodySmall,
            ),
            trailing: Text(
              'ص $pageLabel',
              style: theme.textTheme.labelMedium?.copyWith(
                fontFeatures: WirdDesignTokens.tabularFigures,
              ),
            ),
            onTap: () => onOpenJuz(juz),
          );
        },
      ),
    );
  }
}

class _HizbQuartersIndexTab extends ConsumerWidget {
  const _HizbQuartersIndexTab({
    required this.useArabicDigits,
    required this.mapPage,
    required this.onOpenQuarter,
  });

  final bool useArabicDigits;
  final int Function(int textPage) mapPage;
  final ValueChanged<HizbQuarterSummary> onOpenQuarter;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final ext = context.wirdColors;
    final quartersAsync = ref.watch(hizbQuarterListProvider);

    return quartersAsync.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (_, _) => WirdErrorView(
        message: 'تعذّر تحميل فهرس الأحزاب والأرباع.',
        onAction: () => ref.invalidate(hizbQuarterListProvider),
      ),
      data: (quarters) {
        final grouped = <int, List<HizbQuarterSummary>>{};
        for (final q in quarters) {
          grouped
              .putIfAbsent(q.hizbNumber, () => <HizbQuarterSummary>[])
              .add(q);
        }
        final hizbNumbers = grouped.keys.toList()..sort();

        return ListView.separated(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 24),
          itemCount: hizbNumbers.length,
          separatorBuilder: (_, _) => const SizedBox(height: 6),
          itemBuilder: (context, index) {
            final hizbNo = hizbNumbers[index];
            final list = grouped[hizbNo]!;
            final start = list.first;
            final hizbLabel = ArabicNormalizer.formatNumber(
              hizbNo,
              useArabicDigits: useArabicDigits,
            );
            final juzLabel = ArabicNormalizer.formatNumber(
              start.juzNumber,
              useArabicDigits: useArabicDigits,
            );
            final pageLabel = ArabicNormalizer.formatNumber(
              mapPage(start.startPage),
              useArabicDigits: useArabicDigits,
            );

            return Card(
              margin: EdgeInsets.zero,
              clipBehavior: Clip.antiAlias,
              child: ExpansionTile(
                tilePadding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 2,
                ),
                leading: Container(
                  width: 38,
                  height: 38,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: ext.subtleBadgeSurface,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    hizbLabel,
                    style: theme.textTheme.labelLarge?.copyWith(
                      color: theme.colorScheme.primary,
                      fontFeatures: WirdDesignTokens.tabularFigures,
                    ),
                  ),
                ),
                title: Text(
                  'الحزب $hizbLabel',
                  style: theme.textTheme.titleSmall,
                ),
                subtitle: Text(
                  'الجزء $juzLabel • ${start.startSurahNameAr} (${ArabicNormalizer.formatNumber(start.startAyahNumber, useArabicDigits: useArabicDigits)})',
                  style: theme.textTheme.bodySmall,
                ),
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      'ص $pageLabel',
                      style: theme.textTheme.labelMedium?.copyWith(
                        fontFeatures: WirdDesignTokens.tabularFigures,
                      ),
                    ),
                    const SizedBox(width: 4),
                    IconButton(
                      tooltip: 'فتح بداية الحزب $hizbLabel',
                      visualDensity: VisualDensity.compact,
                      onPressed: () => onOpenQuarter(start),
                      icon: Icon(
                        Icons.open_in_new_rounded,
                        size: 18,
                        color: theme.colorScheme.primary,
                      ),
                    ),
                  ],
                ),
                children: [
                  const Divider(height: 1),
                  for (final q in list)
                    ListTile(
                      dense: true,
                      contentPadding: const EdgeInsetsDirectional.fromSTEB(
                        24,
                        0,
                        16,
                        0,
                      ),
                      leading: Icon(
                        q.quarterIndexInHizb == 0
                            ? Icons.play_arrow_rounded
                            : Icons.pie_chart_outline_rounded,
                        size: 18,
                        color: q.quarterIndexInHizb == 0
                            ? theme.colorScheme.primary
                            : ext.goldAccent,
                      ),
                      title: Text(
                        q.quarterLabelAr,
                        style: theme.textTheme.labelLarge,
                      ),
                      subtitle: Text(
                        'سورة ${q.startSurahNameAr} • آية ${ArabicNormalizer.formatNumber(q.startAyahNumber, useArabicDigits: useArabicDigits)}',
                        style: theme.textTheme.bodySmall,
                      ),
                      trailing: Text(
                        'ص ${ArabicNormalizer.formatNumber(mapPage(q.startPage), useArabicDigits: useArabicDigits)}',
                        style: theme.textTheme.labelMedium?.copyWith(
                          fontFeatures: WirdDesignTokens.tabularFigures,
                        ),
                      ),
                      onTap: () => onOpenQuarter(q),
                    ),
                ],
              ),
            );
          },
        );
      },
    );
  }
}

/// Modal bottom sheet showing saved Quran bookmarks across Hafs & Warsh.
Future<void> showQuranBookmarksSheet(
  BuildContext context, {
  required ValueChanged<QuranBookmark> onOpenBookmark,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    builder: (sheetContext) => SizedBox(
      height: MediaQuery.of(sheetContext).size.height * 0.72,
      child: _QuranBookmarksSheetBody(
        onOpenBookmark: (bm) {
          Navigator.of(sheetContext).pop();
          onOpenBookmark(bm);
        },
      ),
    ),
  );
}

class _QuranBookmarksSheetBody extends ConsumerWidget {
  const _QuranBookmarksSheetBody({required this.onOpenBookmark});

  final ValueChanged<QuranBookmark> onOpenBookmark;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final ext = context.wirdColors;
    final useArabicDigits = ref.watch(
      userPreferencesProvider.select((p) => p.useArabicDigits),
    );
    final bookmarksAsync = ref.watch(quranBookmarksProvider);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 8, 8),
          child: Row(
            children: [
              Icon(Icons.bookmarks_rounded, color: theme.colorScheme.primary),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'العلامات المرجعية',
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              IconButton(
                tooltip: 'إغلاق',
                onPressed: () => Navigator.of(context).pop(),
                icon: const Icon(Icons.close_rounded),
              ),
            ],
          ),
        ),
        const Divider(height: 1),
        Expanded(
          child: bookmarksAsync.when(
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (_, _) => WirdErrorView(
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
                separatorBuilder: (_, _) => const SizedBox(height: 10),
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
                                  color: Color(bm.colorHex),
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
                                    bm.riwayah == QuranRiwayah.warsh
                                        ? 'ورش'
                                        : 'حفص',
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
                                    await ref
                                        .read(quranBookmarkActionsProvider)
                                        .deleteById(bm.id);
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
          ),
        ),
      ],
    );
  }
}
