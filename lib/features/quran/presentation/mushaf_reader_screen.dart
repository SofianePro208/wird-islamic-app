import 'dart:async';

import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/router/app_router.dart';
import '../../../app/theme/wird_theme.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/platform/wird_platform_bridge.dart';
import '../../../core/providers/core_providers.dart';
import '../../../core/utils/arabic_normalizer.dart';
import '../../../core/widgets/state_views.dart';
import '../../memorization/domain/sm2_entities.dart';
import '../../memorization/presentation/memorization_providers.dart';
import '../../mutashabihat/domain/mutashabihat_entities.dart';
import '../../mutashabihat/presentation/mutashabihat_providers.dart';
import '../../mutashabihat/presentation/mutashabihat_sheet.dart';
import '../../prayer_times/presentation/prayer_providers.dart';
import '../../recitation_recorder/presentation/recitation_recorder_sheet.dart';
import '../../tadabbur/presentation/tadabbur_editor_sheet.dart';
import '../../tadabbur/presentation/tadabbur_providers.dart';
import '../domain/audio_entities.dart';
import '../domain/quran_entities.dart';
import '../domain/quran_navigation_helper.dart';
import '../domain/quran_study_entities.dart';
import 'ayah_quick_action_bar.dart';
import 'mushaf_index_view.dart';
import 'quran_providers.dart';
import 'quran_study_providers.dart';
import 'tafsir_audio_providers.dart';
import 'tafsir_sheet.dart';

/// Full 604-page Arabic RTL Mushaf reader supporting flowing page & list views,
/// Sepia reading mode, lifecycle-scoped Wakelock, Hifz blur/mask mode linked
/// to SM-2 review, universal 5-tab quick navigation, one-handed Ayah Quick
/// Action Bar with hybrid audio playback, color-coded bookmarks, and progress.
class MushafReaderScreen extends ConsumerStatefulWidget {
  const MushafReaderScreen({
    super.key,
    required this.initialPage,
    this.highlightSurahId,
    this.highlightAyahNumber,
    this.flashOnOpen = false,
    this.startInHifzMode = false,
    this.hifzSurahId,
  });

  final int initialPage;
  final int? highlightSurahId;
  final int? highlightAyahNumber;
  final bool flashOnOpen;
  final bool startInHifzMode;
  final int? hifzSurahId;

  @override
  ConsumerState<MushafReaderScreen> createState() => _MushafReaderScreenState();
}

class _MushafReaderScreenState extends ConsumerState<MushafReaderScreen>
    with WidgetsBindingObserver {
  late final PageController _pageController;
  late final UserPreferencesNotifier _prefsNotifier;
  late final WirdPlatformBridge _platformBridge;
  final GlobalKey _targetAyahKey = GlobalKey();
  late int _currentPage;
  int? _highlightSurah;
  int? _highlightAyah;
  AyahEntry? _selectedAyah;
  bool _isFlashingHighlight = false;
  int _lastCachedSurah = 1;
  int _lastCachedAyah = 1;
  Timer? _saveTimer;
  Timer? _flashTimer;
  late bool _memorizationMode;
  HifzMaskMode _hifzMaskMode = HifzMaskMode.firstTwoWords;
  final Set<String> _revealedAyahKeys = <String>{};

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _prefsNotifier = ref.read(userPreferencesProvider.notifier);
    _platformBridge = ref.read(wirdPlatformBridgeProvider);
    _memorizationMode = widget.startInHifzMode;
    _currentPage = QuranNavigationHelper.resolvePage(
      page: widget.initialPage > 1 ? widget.initialPage : null,
      surahId: widget.highlightSurahId,
    );
    _highlightSurah = widget.highlightSurahId;
    _highlightAyah = widget.highlightAyahNumber;
    _lastCachedSurah = widget.highlightSurahId ?? 1;
    _lastCachedAyah = widget.highlightAyahNumber ?? 1;
    _pageController = PageController(initialPage: _currentPage - 1);
    unawaited(
      _platformBridge.setKeepScreenOn(enabled: ref.read(quranWakelockProvider)),
    );
    if (widget.highlightSurahId != null && widget.highlightAyahNumber != null) {
      if (widget.flashOnOpen) {
        _startFlashHighlight();
      }
      _scheduleScrollToTargetAyah();
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final keepOn =
        state == AppLifecycleState.resumed && ref.read(quranWakelockProvider);
    unawaited(_platformBridge.setKeepScreenOn(enabled: keepOn));
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    unawaited(_platformBridge.setKeepScreenOn(enabled: false));
    _saveTimer?.cancel();
    _flashTimer?.cancel();
    unawaited(
      _prefsNotifier.saveLastQuranPosition(
        page: _currentPage,
        surah: _lastCachedSurah,
        ayah: _lastCachedAyah,
      ),
    );
    _pageController.dispose();
    super.dispose();
  }

  void _startFlashHighlight() {
    _flashTimer?.cancel();
    _isFlashingHighlight = true;
    _flashTimer = Timer(const Duration(seconds: 2), () {
      if (mounted) {
        setState(() => _isFlashingHighlight = false);
      }
    });
  }

  void _scheduleScrollToTargetAyah() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) {
        return;
      }
      final ctx = _targetAyahKey.currentContext;
      if (ctx != null) {
        unawaited(
          Scrollable.ensureVisible(
            ctx,
            alignment: 0.35,
            duration: const Duration(milliseconds: 300),
            curve: Curves.easeOutCubic,
          ),
        );
      }
    });
  }

  void _scheduleSaveLastPosition(int page) {
    _saveTimer?.cancel();
    _saveTimer = Timer(const Duration(milliseconds: 250), () {
      if (mounted) {
        _flushLastPosition(page);
      }
    });
  }

  void _flushLastPosition(int page) {
    final pageData = ref.read(mushafPageProvider(page)).asData?.value;
    final first = pageData?.ayahs.firstOrNull;
    if (first != null) {
      _lastCachedSurah = first.surahId;
      _lastCachedAyah = first.ayahNumber;
    }
    unawaited(
      _prefsNotifier.saveLastQuranPosition(
        page: page,
        surah: _lastCachedSurah,
        ayah: _lastCachedAyah,
      ),
    );
  }

  void _jumpToPage(
    int page, {
    int? targetSurah,
    int? targetAyah,
    bool flash = false,
  }) {
    final clamped = page.clamp(1, QuranConstants.totalPages);
    if (_pageController.hasClients) {
      _pageController.jumpToPage(clamped - 1);
    }
    setState(() {
      _currentPage = clamped;
      _highlightSurah = targetSurah;
      _highlightAyah = targetAyah;
      if (targetSurah != null && targetAyah != null) {
        _lastCachedSurah = targetSurah;
        _lastCachedAyah = targetAyah;
      }
      if (targetSurah == null) {
        _selectedAyah = null;
      }
    });
    if (flash && targetSurah != null && targetAyah != null) {
      _startFlashHighlight();
    }
    if (targetSurah != null && targetAyah != null) {
      _scheduleScrollToTargetAyah();
    }
    _scheduleSaveLastPosition(clamped);
  }

  Future<void> _openIndexSheet({int initialTabIndex = 0}) async {
    final target = await showMushafIndexSheet(
      context,
      currentPage: _currentPage,
      initialSurahId: _lastCachedSurah,
      initialTabIndex: initialTabIndex,
    );
    if (target != null && mounted) {
      _jumpToPage(
        target.page,
        targetSurah: target.surahId,
        targetAyah: target.ayahNumber,
        flash: target.highlightAyah,
      );
    }
  }

  Future<void> _showDisplaySettingsSheet() async {
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (_) => _ReaderSettingsSheet(
        currentPage: _currentPage,
        onJumpToPage: (page) {
          Navigator.of(context).pop();
          _jumpToPage(page);
        },
      ),
    );
  }

  Future<void> _syncPageForPlayingAyah(int surahId, int ayahNumber) async {
    final activeRiwayah = ref.read(quranRiwayahProvider);
    final res = await ref
        .read(quranRepositoryProvider)
        .getSurahAyahs(surahId, riwayah: activeRiwayah);
    if (!mounted) {
      return;
    }
    final match = res.valueOrNull
        ?.where((a) => a.ayahNumber == ayahNumber)
        .firstOrNull;
    if (match != null && match.pageNumber != _currentPage) {
      _jumpToPage(
        match.pageNumber,
        targetSurah: surahId,
        targetAyah: ayahNumber,
      );
    } else if (match != null) {
      _scheduleScrollToTargetAyah();
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final ext = context.wirdColors;
    final prefs = ref.watch(userPreferencesProvider);
    final readingMode = ref.watch(quranReadingModeProvider);
    final paperStyle = ref.watch(quranPaperStyleProvider);
    final activeRiwayah = ref.watch(quranRiwayahProvider);
    final showMutashabihatIcon = ref.watch(showMutashabihatIconProvider);
    final mutashabihatIndex = showMutashabihatIcon
        ? ref.watch(mutashabihatIndexProvider).asData?.value
        : null;
    final tadabburKeys = ref.watch(tadabburNoteKeysProvider);
    final showTranslationBelow = ref.watch(showTranslationBelowAyahsProvider);
    final activeTranslationId = ref.watch(activeTranslationIdProvider);
    final bookmarks =
        ref.watch(quranBookmarksProvider).asData?.value ?? const [];
    final bookmarkMap = <String, QuranBookmark>{
      for (final b in bookmarks)
        if (b.riwayah == activeRiwayah) '${b.surahId}:${b.ayahNumber}': b,
    };

    final audioSnapshot = ref.watch(audioSnapshotProvider).asData?.value;
    ref.listen<bool>(quranWakelockProvider, (_, next) {
      unawaited(_platformBridge.setKeepScreenOn(enabled: next));
    });
    ref.listen<AsyncValue<QuranAudioSnapshot>>(audioSnapshotProvider, (
      prev,
      next,
    ) {
      final snap = next.asData?.value;
      final prevSnap = prev?.asData?.value;
      if (snap != null &&
          snap.isActive &&
          snap.isAyahByAyah &&
          (snap.surahId != prevSnap?.surahId ||
              snap.ayahNumber != prevSnap?.ayahNumber)) {
        unawaited(_syncPageForPlayingAyah(snap.surahId, snap.ayahNumber));
      }
    });

    final effectiveHighlightSurah =
        (audioSnapshot != null &&
            audioSnapshot.isActive &&
            audioSnapshot.isAyahByAyah)
        ? audioSnapshot.surahId
        : _highlightSurah;
    final effectiveHighlightAyah =
        (audioSnapshot != null &&
            audioSnapshot.isActive &&
            audioSnapshot.isAyahByAyah)
        ? audioSnapshot.ayahNumber
        : _highlightAyah;

    final pageBg = paperStyle == QuranPaperStyle.themeDefault
        ? ext.mushafSurface
        : Color(paperStyle.bgArgb);
    final pageText = paperStyle == QuranPaperStyle.themeDefault
        ? ext.mushafText
        : Color(paperStyle.textArgb);

    final currentPageData = ref
        .watch(mushafPageProvider(_currentPage))
        .asData
        ?.value;
    final useArabicDigits = prefs.useArabicDigits;
    final pageNumLabel = ArabicNormalizer.formatNumber(
      _currentPage,
      useArabicDigits: useArabicDigits,
    );
    final totalPagesLabel = ArabicNormalizer.formatNumber(
      QuranConstants.totalPages,
      useArabicDigits: useArabicDigits,
    );
    final juzLabel = currentPageData != null
        ? ArabicNormalizer.formatNumber(
            currentPageData.juzNumber,
            useArabicDigits: useArabicDigits,
          )
        : '';
    final hizbLabel = currentPageData != null
        ? ArabicNormalizer.formatNumber(
            currentPageData.hizbNumber,
            useArabicDigits: useArabicDigits,
          )
        : '';

    final singleTapAyah = ref.watch(quranAyahSingleTapProvider);
    final surahs = ref.watch(surahsProvider).asData?.value ?? const [];

    void selectAyah(AyahEntry ayah) {
      unawaited(HapticFeedback.selectionClick());
      setState(() {
        _selectedAyah = ayah;
        _highlightSurah = ayah.surahId;
        _highlightAyah = ayah.ayahNumber;
      });
    }

    void handleAyahTap(AyahEntry ayah) {
      if (_memorizationMode) {
        final key = MemorizationMaskHelper.keyFor(
          ayah.surahId,
          ayah.ayahNumber,
        );
        unawaited(HapticFeedback.selectionClick());
        setState(() {
          if (_revealedAyahKeys.contains(key)) {
            _revealedAyahKeys.remove(key);
          } else {
            _revealedAyahKeys.add(key);
          }
        });
        return;
      }
      if (singleTapAyah) {
        selectAyah(ayah);
      }
    }

    void handleAyahLongPress(AyahEntry ayah) {
      if (!singleTapAyah) {
        selectAyah(ayah);
      } else {
        selectAyah(ayah);
      }
    }

    final selectedAyah = _selectedAyah;
    final selectedTotalAyahs = selectedAyah != null
        ? (surahs
                  .where((s) => s.id == selectedAyah.surahId)
                  .map((s) => s.ayahCount)
                  .firstOrNull ??
              selectedAyah.ayahNumber)
        : 7;

    return Scaffold(
      backgroundColor: pageBg,
      appBar: AppBar(
        backgroundColor: pageBg,
        foregroundColor: pageText,
        title: InkWell(
          borderRadius: BorderRadius.circular(8),
          onTap: () => unawaited(_openIndexSheet()),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 2, horizontal: 4),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  currentPageData != null
                      ? 'سورة ${currentPageData.primarySurahName}'
                      : 'المصحف الشريف',
                  style: theme.textTheme.titleMedium?.copyWith(color: pageText),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                if (currentPageData != null)
                  Text(
                    'الجزء $juzLabel • الحزب $hizbLabel',
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: pageText.withValues(alpha: 0.72),
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
              ],
            ),
          ),
        ),
        actions: [
          IconButton(
            tooltip: 'الفهرس والانتقال السريع',
            onPressed: () => unawaited(_openIndexSheet()),
            icon: const Icon(Icons.menu_open_rounded),
          ),
          IconButton(
            tooltip: _memorizationMode
                ? 'إيقاف وضع اختبار الحفظ'
                : 'وضع اختبار الحفظ (إخفاء الآيات)',
            onPressed: () => setState(() {
              _memorizationMode = !_memorizationMode;
              _revealedAyahKeys.clear();
            }),
            icon: Icon(
              _memorizationMode
                  ? Icons.visibility_off_rounded
                  : Icons.visibility_outlined,
              color: _memorizationMode ? theme.colorScheme.primary : pageText,
            ),
          ),
          IconButton(
            tooltip: 'التبديل إلى المصحف الورقي',
            onPressed: () => context.pushReplacement(
              '${AppRoutes.quranScanned}?page=$_currentPage',
            ),
            icon: const Icon(Icons.auto_stories_outlined),
          ),
          IconButton(
            tooltip: readingMode == QuranReadingMode.mushafPage
                ? 'التبديل إلى قائمة الآيات'
                : 'التبديل إلى صفحات المصحف',
            onPressed: () {
              final next = readingMode == QuranReadingMode.mushafPage
                  ? QuranReadingMode.ayahList
                  : QuranReadingMode.mushafPage;
              unawaited(
                ref.read(quranReadingModeProvider.notifier).setMode(next),
              );
            },
            icon: Icon(
              readingMode == QuranReadingMode.mushafPage
                  ? Icons.view_agenda_outlined
                  : Icons.menu_book_outlined,
            ),
          ),
          IconButton(
            tooltip: 'إعدادات القراءة والخط',
            onPressed: _showDisplaySettingsSheet,
            icon: const Icon(Icons.text_fields_rounded),
          ),
        ],
      ),
      body: Column(
        children: [
          if (_memorizationMode)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(
                color: theme.colorScheme.primaryContainer.withValues(
                  alpha: 0.55,
                ),
                border: Border(
                  bottom: BorderSide(color: pageText.withValues(alpha: 0.12)),
                ),
              ),
              child: Wrap(
                spacing: 6,
                runSpacing: 4,
                crossAxisAlignment: WrapCrossAlignment.center,
                alignment: WrapAlignment.spaceBetween,
                children: [
                  Wrap(
                    spacing: 6,
                    runSpacing: 4,
                    children: [
                      for (final mode in HifzMaskMode.values)
                        ChoiceChip(
                          label: Text(mode.labelAr),
                          selected: _hifzMaskMode == mode,
                          visualDensity: VisualDensity.compact,
                          onSelected: (_) =>
                              setState(() => _hifzMaskMode = mode),
                        ),
                    ],
                  ),
                  Wrap(
                    spacing: 4,
                    runSpacing: 2,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Builder(
                        builder: (context) {
                          final allRevealed =
                              currentPageData != null &&
                              currentPageData.ayahs.isNotEmpty &&
                              currentPageData.ayahs.every(
                                (a) => _revealedAyahKeys.contains(
                                  MemorizationMaskHelper.keyFor(
                                    a.surahId,
                                    a.ayahNumber,
                                  ),
                                ),
                              );
                          return TextButton.icon(
                            onPressed: currentPageData == null
                                ? null
                                : () => setState(() {
                                    for (final a in currentPageData.ayahs) {
                                      final key = MemorizationMaskHelper.keyFor(
                                        a.surahId,
                                        a.ayahNumber,
                                      );
                                      if (allRevealed) {
                                        _revealedAyahKeys.remove(key);
                                      } else {
                                        _revealedAyahKeys.add(key);
                                      }
                                    }
                                  }),
                            icon: Icon(
                              allRevealed
                                  ? Icons.visibility_off_outlined
                                  : Icons.visibility_outlined,
                              size: 16,
                            ),
                            label: Text(
                              allRevealed ? 'إخفاء الكل' : 'إظهار الصفحة كلها',
                            ),
                          );
                        },
                      ),
                      if (widget.hifzSurahId != null)
                        FilledButton.tonal(
                          style: FilledButton.styleFrom(
                            visualDensity: VisualDensity.compact,
                            padding: const EdgeInsets.symmetric(horizontal: 10),
                          ),
                          onPressed: () =>
                              unawaited(_showHifzRatingSheet(context)),
                          child: const Text('تقييم الإتقان'),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          Expanded(
            child: PageView.builder(
              controller: _pageController,
              itemCount: QuranConstants.totalPages,
              onPageChanged: (index) {
                final page = index + 1;
                setState(() {
                  _currentPage = page;
                  _highlightSurah = null;
                  _highlightAyah = null;
                  _selectedAyah = null;
                });
                _scheduleSaveLastPosition(page);
              },
              itemBuilder: (context, index) {
                final pageNumber = index + 1;
                final pageAsync = ref.watch(mushafPageProvider(pageNumber));
                return pageAsync.when(
                  loading: () =>
                      const Center(child: CircularProgressIndicator()),
                  error: (error, stackTrace) => WirdErrorView(
                    message: 'تعذّر تحميل صفحة $pageNumber.',
                    technicalDetails: formatTechnicalDetails(error, stackTrace),
                    onAction: () =>
                        ref.invalidate(mushafPageProvider(pageNumber)),
                  ),
                  data: (data) => readingMode == QuranReadingMode.mushafPage
                      ? _MushafPageContent(
                          data: data,
                          quranFontScale: prefs.quranFontScale,
                          textColor: pageText,
                          bookmarkMap: bookmarkMap,
                          highlightSurah: effectiveHighlightSurah,
                          highlightAyah: effectiveHighlightAyah,
                          isFlashingHighlight: _isFlashingHighlight,
                          targetAyahKey: pageNumber == _currentPage
                              ? _targetAyahKey
                              : null,
                          useArabicDigits: useArabicDigits,
                          memorizationMode: _memorizationMode,
                          hifzMaskMode: _hifzMaskMode,
                          revealedAyahKeys: _revealedAyahKeys,
                          mutashabihatIndex: mutashabihatIndex,
                          tadabburKeys: tadabburKeys,
                          showTranslationBelow: showTranslationBelow,
                          activeTranslationId: activeTranslationId,
                          onAyahTap: handleAyahTap,
                          onAyahLongPress: handleAyahLongPress,
                          singleTapAyah: singleTapAyah,
                          onOpenMutashabihat: (a) =>
                              unawaited(showMutashabihatSheet(context, a)),
                        )
                      : _AyahListContent(
                          data: data,
                          quranFontScale: prefs.quranFontScale,
                          textColor: pageText,
                          bookmarkMap: bookmarkMap,
                          highlightSurah: effectiveHighlightSurah,
                          highlightAyah: effectiveHighlightAyah,
                          isFlashingHighlight: _isFlashingHighlight,
                          targetAyahKey: pageNumber == _currentPage
                              ? _targetAyahKey
                              : null,
                          useArabicDigits: useArabicDigits,
                          memorizationMode: _memorizationMode,
                          hifzMaskMode: _hifzMaskMode,
                          revealedAyahKeys: _revealedAyahKeys,
                          mutashabihatIndex: mutashabihatIndex,
                          tadabburKeys: tadabburKeys,
                          showTranslationBelow: showTranslationBelow,
                          activeTranslationId: activeTranslationId,
                          onAyahTap: handleAyahTap,
                          onAyahLongPress: handleAyahLongPress,
                          onOpenMutashabihat: (a) =>
                              unawaited(showMutashabihatSheet(context, a)),
                          onOpenTadabbur: (a) => unawaited(
                            showTadabburEditorSheet(context, ayah: a),
                          ),
                        ),
                );
              },
            ),
          ),
        ],
      ),
      bottomNavigationBar: SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (selectedAyah != null)
              AyahQuickActionBar(
                ayah: selectedAyah,
                totalAyahsInSurah: selectedTotalAyahs,
                existingBookmark:
                    bookmarkMap['${selectedAyah.surahId}:${selectedAyah.ayahNumber}'],
                onClose: () => setState(() => _selectedAyah = null),
                onOpenTafsir: () =>
                    unawaited(showTafsirSheet(context, selectedAyah)),
              ),
            MushafAudioBar(textRiwayah: activeRiwayah),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(
                color: pageBg,
                border: Border(
                  top: BorderSide(color: pageText.withValues(alpha: 0.1)),
                ),
              ),
              child: Row(
                children: [
                  IconButton(
                    tooltip: 'الصفحة السابقة',
                    onPressed: _currentPage > 1
                        ? () => _jumpToPage(_currentPage - 1)
                        : null,
                    icon: Icon(Icons.chevron_left_rounded, color: pageText),
                  ),
                  Expanded(
                    child: InkWell(
                      borderRadius: BorderRadius.circular(10),
                      onTap: () =>
                          unawaited(_openIndexSheet(initialTabIndex: 2)),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 6),
                        child: Text(
                          'صفحة $pageNumLabel / $totalPagesLabel',
                          textAlign: TextAlign.center,
                          style: theme.textTheme.labelMedium?.copyWith(
                            color: pageText.withValues(alpha: 0.86),
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: 'المسجل الصوتي لتصحيح التلاوة',
                    onPressed: () {
                      final first = currentPageData?.ayahs.firstOrNull;
                      unawaited(
                        showRecitationRecorderSheet(
                          context,
                          surahId: first?.surahId ?? _lastCachedSurah,
                          surahNameAr: first?.surahNameAr ?? '',
                          ayahNumber: first?.ayahNumber ?? _lastCachedAyah,
                          pageNumber: _currentPage,
                          riwayah: activeRiwayah,
                        ),
                      );
                    },
                    icon: Icon(Icons.mic_none_rounded, color: pageText),
                  ),
                  IconButton(
                    tooltip: 'الصفحة التالية',
                    onPressed: _currentPage < QuranConstants.totalPages
                        ? () => _jumpToPage(_currentPage + 1)
                        : null,
                    icon: Icon(Icons.chevron_right_rounded, color: pageText),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _showHifzRatingSheet(BuildContext context) async {
    final surahId = widget.hifzSurahId;
    if (surahId == null) return;
    final useArabicDigits = ref.read(userPreferencesProvider).useArabicDigits;
    final rating = await showModalBottomSheet<MemorizationRating>(
      context: context,
      showDragHandle: true,
      builder: (sheetCtx) {
        final theme = Theme.of(sheetCtx);
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'قيّم إتقانك لهذه السورة',
                  style: theme.textTheme.titleMedium,
                ),
                const SizedBox(height: 6),
                Text(
                  'سيُحسب موعد المراجعة القادم تلقائياً وفق خوارزمية التكرار المتباعد (SM-2).',
                  style: theme.textTheme.bodySmall,
                ),
                const SizedBox(height: 16),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final r in MemorizationRating.values)
                      FilledButton.tonal(
                        onPressed: () => Navigator.of(sheetCtx).pop(r),
                        child: Text(r.labelAr),
                      ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
    if (rating == null || !mounted) return;
    final updated = await ref
        .read(memorizationReviewProvider.notifier)
        .rateSurah(surahId, rating);
    if (!context.mounted) return;
    final daysText = ArabicNormalizer.formatNumber(
      updated.intervalDays,
      useArabicDigits: useArabicDigits,
    );
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          'تم حفظ التقييم (${rating.labelAr}) — المراجعة القادمة بعد $daysText يوم.',
        ),
      ),
    );
  }
}

class _MushafPageContent extends StatefulWidget {
  const _MushafPageContent({
    required this.data,
    required this.quranFontScale,
    required this.textColor,
    required this.bookmarkMap,
    required this.highlightSurah,
    required this.highlightAyah,
    required this.isFlashingHighlight,
    required this.targetAyahKey,
    required this.useArabicDigits,
    required this.memorizationMode,
    required this.hifzMaskMode,
    required this.revealedAyahKeys,
    required this.mutashabihatIndex,
    required this.tadabburKeys,
    required this.showTranslationBelow,
    required this.activeTranslationId,
    required this.onAyahTap,
    required this.onAyahLongPress,
    required this.onOpenMutashabihat,
    this.singleTapAyah = true,
  });

  final MushafPageData data;
  final double quranFontScale;
  final Color textColor;
  final Map<String, QuranBookmark> bookmarkMap;
  final int? highlightSurah;
  final int? highlightAyah;
  final bool isFlashingHighlight;
  final GlobalKey? targetAyahKey;
  final bool useArabicDigits;
  final bool memorizationMode;
  final HifzMaskMode hifzMaskMode;
  final Set<String> revealedAyahKeys;
  final MutashabihatIndex? mutashabihatIndex;
  final Set<String> tadabburKeys;
  final bool showTranslationBelow;
  final String activeTranslationId;
  final ValueChanged<AyahEntry> onAyahTap;
  final ValueChanged<AyahEntry> onAyahLongPress;
  final ValueChanged<AyahEntry> onOpenMutashabihat;
  final bool singleTapAyah;

  @override
  State<_MushafPageContent> createState() => _MushafPageContentState();
}

class _MushafPageContentState extends State<_MushafPageContent> {
  final List<GestureRecognizer> _recognizers = [];

  @override
  void dispose() {
    _disposeRecognizers();
    super.dispose();
  }

  void _disposeRecognizers() {
    for (final r in _recognizers) {
      r.dispose();
    }
    _recognizers.clear();
  }

  @override
  Widget build(BuildContext context) {
    _disposeRecognizers();
    final ext = context.wirdColors;
    final theme = Theme.of(context);
    final segments = _groupBySurah(widget.data.ayahs);

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(18, 10, 18, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final segment in segments) ...[
            if (widget.data.surahHeaders.containsKey(
              segment.first.surahId,
            )) ...[
              _SurahHeaderFrame(
                surah: widget.data.surahHeaders[segment.first.surahId]!,
                textColor: widget.textColor,
                useArabicDigits: widget.useArabicDigits,
              ),
              if (QuranConstants.showBasmalahHeader(
                segment.first.surahId,
                riwayah: segment.first.riwayah,
              ))
                Padding(
                  padding: const EdgeInsets.only(top: 10, bottom: 8),
                  child: Text(
                    segment.first.riwayah == QuranRiwayah.warsh
                        ? QuranConstants.basmalahWarsh
                        : QuranConstants.basmalahUthmani,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontFamily: segment.first.riwayah == QuranRiwayah.warsh
                          ? AppConstants.warshFontFamily
                          : AppConstants.quranFontFamily,
                      fontSize: 21 * widget.quranFontScale.clamp(0.85, 1.35),
                      height: 1.9,
                      color: widget.textColor,
                    ),
                  ),
                ),
            ],
            RichText(
              textAlign: TextAlign.center,
              textDirection: TextDirection.rtl,
              text: TextSpan(
                style: TextStyle(
                  fontFamily: segment.first.riwayah == QuranRiwayah.warsh
                      ? AppConstants.warshFontFamily
                      : AppConstants.quranFontFamily,
                  fontSize: 22 * widget.quranFontScale,
                  height: 2.15,
                  color: widget.textColor,
                ),
                children: [
                  for (final ayah in segment)
                    ..._buildAyahSpans(context, ayah, theme, ext),
                ],
              ),
            ),
            if (widget.showTranslationBelow) ...[
              const SizedBox(height: 8),
              for (final ayah in segment)
                _InlineAyahTranslation(
                  ayah: ayah,
                  editionId: widget.activeTranslationId,
                  textColor: widget.textColor,
                  showAyahPrefix: true,
                ),
            ],
            const SizedBox(height: 14),
          ],
        ],
      ),
    );
  }

  List<List<AyahEntry>> _groupBySurah(List<AyahEntry> ayahs) {
    final result = <List<AyahEntry>>[];
    for (final ayah in ayahs) {
      if (result.isEmpty || result.last.first.surahId != ayah.surahId) {
        result.add(<AyahEntry>[ayah]);
      } else {
        result.last.add(ayah);
      }
    }
    return result;
  }

  List<InlineSpan> _buildAyahSpans(
    BuildContext context,
    AyahEntry ayah,
    ThemeData theme,
    WirdThemeColors ext,
  ) {
    final GestureRecognizer activeRecognizer = widget.singleTapAyah
        ? (TapGestureRecognizer()..onTap = () => widget.onAyahTap(ayah))
        : (LongPressGestureRecognizer()
            ..onLongPress = () => widget.onAyahLongPress(ayah));
    _recognizers.add(activeRecognizer);

    final bookmark = widget.bookmarkMap['${ayah.surahId}:${ayah.ayahNumber}'];
    final hasNote = widget.tadabburKeys.contains(
      '${ayah.riwayah.name}:${ayah.surahId}:${ayah.ayahNumber}',
    );
    final lookupAyahNo =
        (ayah.riwayah == QuranRiwayah.warsh &&
            ayah.hafsRefAyahs != null &&
            ayah.hafsRefAyahs!.isNotEmpty)
        ? ayah.hafsRefAyahs!.first
        : ayah.ayahNumber;
    final hasMutashabihat =
        widget.mutashabihatIndex?.hasMatches(ayah.surahId, lookupAyahNo) ??
        false;
    final isHighlighted =
        widget.highlightSurah == ayah.surahId &&
        widget.highlightAyah == ayah.ayahNumber;
    final bgColor = isHighlighted
        ? ext.goldAccent.withValues(
            alpha: widget.isFlashingHighlight ? 0.42 : 0.25,
          )
        : bookmark != null
        ? Color(bookmark.colorHex).withValues(alpha: 0.14)
        : null;
    final markerDigits = ArabicNormalizer.toArabicDigits(
      ayah.ayahNumber.toString(),
    );
    final sajdahMark = ayah.isSajdah ? ' ۩' : '';
    final isHidden =
        widget.memorizationMode &&
        !widget.revealedAyahKeys.contains(
          MemorizationMaskHelper.keyFor(ayah.surahId, ayah.ayahNumber),
        );
    final displayedText = isHidden
        ? MemorizationMaskHelper.maskedTextForMode(
            ayah.textUthmani,
            mode: widget.hifzMaskMode,
          )
        : '${ayah.textUthmani}$sajdahMark';

    return [
      if (isHighlighted && widget.targetAyahKey != null)
        WidgetSpan(
          child: SizedBox(key: widget.targetAyahKey, width: 0, height: 0),
        ),
      TextSpan(
        text: '$displayedText ',
        recognizer: activeRecognizer,
        style: TextStyle(
          backgroundColor: bgColor,
          color: isHidden ? widget.textColor.withValues(alpha: 0.48) : null,
        ),
      ),
      TextSpan(
        text: '﴿$markerDigits﴾',
        recognizer: activeRecognizer,
        style: TextStyle(
          color: bookmark != null ? Color(bookmark.colorHex) : ext.goldAccent,
          fontSize: 18 * widget.quranFontScale.clamp(0.85, 1.4),
          backgroundColor: bgColor,
        ),
      ),
      if (hasMutashabihat)
        WidgetSpan(
          alignment: PlaceholderAlignment.middle,
          child: GestureDetector(
            onTap: () => widget.onOpenMutashabihat(ayah),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 2),
              child: Icon(
                Icons.compare_arrows_rounded,
                size: 14,
                color: theme.colorScheme.primary.withValues(alpha: 0.72),
              ),
            ),
          ),
        ),
      if (hasNote)
        WidgetSpan(
          alignment: PlaceholderAlignment.middle,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 2),
            child: Icon(
              Icons.edit_note_rounded,
              size: 14,
              color: ext.goldAccent,
            ),
          ),
        ),
      const TextSpan(text: ' '),
    ];
  }
}

class _AyahListContent extends StatelessWidget {
  const _AyahListContent({
    required this.data,
    required this.quranFontScale,
    required this.textColor,
    required this.bookmarkMap,
    required this.highlightSurah,
    required this.highlightAyah,
    required this.isFlashingHighlight,
    required this.targetAyahKey,
    required this.useArabicDigits,
    required this.memorizationMode,
    required this.hifzMaskMode,
    required this.revealedAyahKeys,
    required this.mutashabihatIndex,
    required this.tadabburKeys,
    required this.showTranslationBelow,
    required this.activeTranslationId,
    required this.onAyahTap,
    required this.onAyahLongPress,
    required this.onOpenMutashabihat,
    required this.onOpenTadabbur,
  });

  final MushafPageData data;
  final double quranFontScale;
  final Color textColor;
  final Map<String, QuranBookmark> bookmarkMap;
  final int? highlightSurah;
  final int? highlightAyah;
  final bool isFlashingHighlight;
  final GlobalKey? targetAyahKey;
  final bool useArabicDigits;
  final bool memorizationMode;
  final HifzMaskMode hifzMaskMode;
  final Set<String> revealedAyahKeys;
  final MutashabihatIndex? mutashabihatIndex;
  final Set<String> tadabburKeys;
  final bool showTranslationBelow;
  final String activeTranslationId;
  final ValueChanged<AyahEntry> onAyahTap;
  final ValueChanged<AyahEntry> onAyahLongPress;
  final ValueChanged<AyahEntry> onOpenMutashabihat;
  final ValueChanged<AyahEntry> onOpenTadabbur;

  @override
  Widget build(BuildContext context) {
    final ext = context.wirdColors;
    final theme = Theme.of(context);

    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 24),
      itemCount: data.ayahs.length,
      itemBuilder: (context, index) {
        final ayah = data.ayahs[index];
        final surahHeader = ayah.ayahNumber == 1
            ? data.surahHeaders[ayah.surahId]
            : null;
        final bookmark = bookmarkMap['${ayah.surahId}:${ayah.ayahNumber}'];
        final hasNote = tadabburKeys.contains(
          '${ayah.riwayah.name}:${ayah.surahId}:${ayah.ayahNumber}',
        );
        final lookupAyahNo =
            (ayah.riwayah == QuranRiwayah.warsh &&
                ayah.hafsRefAyahs != null &&
                ayah.hafsRefAyahs!.isNotEmpty)
            ? ayah.hafsRefAyahs!.first
            : ayah.ayahNumber;
        final hasMutashabihat =
            mutashabihatIndex?.hasMatches(ayah.surahId, lookupAyahNo) ?? false;
        final isHighlighted =
            highlightSurah == ayah.surahId && highlightAyah == ayah.ayahNumber;
        final ayahLabel = ArabicNormalizer.formatNumber(
          ayah.ayahNumber,
          useArabicDigits: useArabicDigits,
        );

        return Column(
          key: isHighlighted ? targetAyahKey : null,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (surahHeader != null) ...[
              _SurahHeaderFrame(
                surah: surahHeader,
                textColor: textColor,
                useArabicDigits: useArabicDigits,
              ),
              if (QuranConstants.showBasmalahHeader(
                surahHeader.id,
                riwayah: ayah.riwayah,
              ))
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  child: Text(
                    ayah.riwayah == QuranRiwayah.warsh
                        ? QuranConstants.basmalahWarsh
                        : QuranConstants.basmalahUthmani,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontFamily: ayah.riwayah == QuranRiwayah.warsh
                          ? AppConstants.warshFontFamily
                          : AppConstants.quranFontFamily,
                      fontSize: 21 * quranFontScale.clamp(0.85, 1.35),
                      height: 1.9,
                      color: textColor,
                    ),
                  ),
                ),
            ],
            InkWell(
              borderRadius: BorderRadius.circular(14),
              onTap: () => onAyahTap(ayah),
              onLongPress: () => onAyahLongPress(ayah),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 280),
                margin: const EdgeInsets.symmetric(vertical: 5),
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: isHighlighted
                      ? ext.goldAccent.withValues(
                          alpha: isFlashingHighlight ? 0.36 : 0.2,
                        )
                      : bookmark != null
                      ? Color(bookmark.colorHex).withValues(alpha: 0.1)
                      : textColor.withValues(alpha: 0.03),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: isHighlighted
                        ? ext.goldAccent.withValues(alpha: 0.7)
                        : bookmark != null
                        ? Color(bookmark.colorHex).withValues(alpha: 0.45)
                        : textColor.withValues(alpha: 0.09),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: ext.goldContainer,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            ayahLabel,
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: ext.goldAccent,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        if (ayah.isSajdah) ...[
                          const SizedBox(width: 8),
                          Text(
                            'سجدة تلاوة ۩',
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: theme.colorScheme.primary,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                        const Spacer(),
                        if (hasMutashabihat)
                          IconButton(
                            tooltip: 'المتشابهات',
                            visualDensity: VisualDensity.compact,
                            constraints: const BoxConstraints(),
                            padding: const EdgeInsets.all(4),
                            onPressed: () => onOpenMutashabihat(ayah),
                            icon: Icon(
                              Icons.compare_arrows_rounded,
                              size: 18,
                              color: theme.colorScheme.primary,
                            ),
                          ),
                        if (hasNote)
                          IconButton(
                            tooltip: 'ملاحظة تدبر',
                            visualDensity: VisualDensity.compact,
                            constraints: const BoxConstraints(),
                            padding: const EdgeInsets.all(4),
                            onPressed: () => onOpenTadabbur(ayah),
                            icon: Icon(
                              Icons.edit_note_rounded,
                              size: 18,
                              color: ext.goldAccent,
                            ),
                          ),
                        if (bookmark != null)
                          Icon(
                            Icons.bookmark_rounded,
                            color: Color(bookmark.colorHex),
                            size: 18,
                          ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Builder(
                      builder: (context) {
                        final isHidden =
                            memorizationMode &&
                            !revealedAyahKeys.contains(
                              MemorizationMaskHelper.keyFor(
                                ayah.surahId,
                                ayah.ayahNumber,
                              ),
                            );
                        final displayed = isHidden
                            ? MemorizationMaskHelper.maskedTextForMode(
                                ayah.textUthmani,
                                mode: hifzMaskMode,
                              )
                            : ayah.textUthmani;
                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Text(
                              displayed,
                              style: TextStyle(
                                fontFamily: ayah.riwayah == QuranRiwayah.warsh
                                    ? AppConstants.warshFontFamily
                                    : AppConstants.quranFontFamily,
                                fontSize: 22 * quranFontScale,
                                height: 2.1,
                                color: isHidden
                                    ? textColor.withValues(alpha: 0.48)
                                    : textColor,
                              ),
                            ),
                            if (isHidden)
                              Text(
                                'انقر لكشف الآية ومراجعة الحفظ',
                                style: theme.textTheme.labelSmall?.copyWith(
                                  color: theme.colorScheme.primary,
                                ),
                              ),
                            if (showTranslationBelow && !isHidden) ...[
                              const SizedBox(height: 6),
                              _InlineAyahTranslation(
                                ayah: ayah,
                                editionId: activeTranslationId,
                                textColor: textColor,
                                showAyahPrefix: false,
                              ),
                            ],
                          ],
                        );
                      },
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

class _InlineAyahTranslation extends ConsumerWidget {
  const _InlineAyahTranslation({
    required this.ayah,
    required this.editionId,
    required this.textColor,
    required this.showAyahPrefix,
  });

  final AyahEntry ayah;
  final String editionId;
  final Color textColor;
  final bool showAyahPrefix;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final lookupAyahNo =
        (ayah.riwayah == QuranRiwayah.warsh &&
            ayah.hafsRefAyahs != null &&
            ayah.hafsRefAyahs!.isNotEmpty)
        ? ayah.hafsRefAyahs!.first
        : ayah.ayahNumber;
    final tr = ref
        .watch(
          verseTranslationProvider((
            editionId: editionId,
            surahId: ayah.surahId,
            ayahNumber: lookupAyahNo,
          )),
        )
        .asData
        ?.value;
    if (tr == null || tr.isEmpty) {
      return const SizedBox.shrink();
    }
    final prefix = showAyahPrefix ? '${ayah.ayahNumber}. ' : '';
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Directionality(
        textDirection: TextDirection.ltr,
        child: Text(
          '$prefix$tr',
          style: Theme.of(context).textTheme.bodySmall
              ?.copyWith(color: textColor.withValues(alpha: 0.78), height: 1.5),
        ),
      ),
    );
  }
}

class _SurahHeaderFrame extends StatelessWidget {
  const _SurahHeaderFrame({
    required this.surah,
    required this.textColor,
    required this.useArabicDigits,
  });

  final SurahInfo surah;
  final Color textColor;
  final bool useArabicDigits;

  @override
  Widget build(BuildContext context) {
    final ext = context.wirdColors;
    final theme = Theme.of(context);
    final countLabel = ArabicNormalizer.formatNumber(
      surah.ayahCount,
      useArabicDigits: useArabicDigits,
    );

    return Container(
      margin: const EdgeInsets.symmetric(vertical: 10),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: theme.colorScheme.primaryContainer.withValues(alpha: 0.45),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: ext.goldAccent.withValues(alpha: 0.65),
          width: 1.2,
        ),
      ),
      child: Row(
        children: [
          Text(
            surah.revelationLabelAr,
            style: theme.textTheme.labelSmall?.copyWith(
              color: textColor.withValues(alpha: 0.78),
            ),
          ),
          Expanded(
            child: Text(
              'سُورَةُ ${surah.nameAr}',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontFamily: AppConstants.quranFontFamily,
                fontSize: 22,
                height: 1.4,
                color: textColor,
              ),
            ),
          ),
          Text(
            '$countLabel آية',
            style: theme.textTheme.labelSmall?.copyWith(
              color: textColor.withValues(alpha: 0.78),
            ),
          ),
        ],
      ),
    );
  }
}

class _AyahActionSheet extends ConsumerStatefulWidget {
  const _AyahActionSheet({
    required this.ayah,
    required this.existingBookmark,
    required this.onOpenTafsir,
  });

  final AyahEntry ayah;
  final QuranBookmark? existingBookmark;
  final VoidCallback onOpenTafsir;

  @override
  ConsumerState<_AyahActionSheet> createState() => _AyahActionSheetState();
}

class _AyahActionSheetState extends ConsumerState<_AyahActionSheet> {
  late int _selectedColor;
  late final TextEditingController _noteController;

  @override
  void initState() {
    super.initState();
    _selectedColor =
        widget.existingBookmark?.colorHex ?? BookmarkColorOption.emerald.argb;
    _noteController = TextEditingController(
      text: widget.existingBookmark?.note ?? '',
    );
  }

  @override
  void dispose() {
    _noteController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final ayah = widget.ayah;

    return Padding(
      padding: EdgeInsets.fromLTRB(
        16,
        4,
        16,
        MediaQuery.of(context).viewInsets.bottom + 24,
      ),
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'سورة ${ayah.surahNameAr} • آية ${ayah.ayahNumber} • صفحة ${ayah.pageNumber}',
              style: theme.textTheme.titleMedium,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 10),
            Text(
              ayah.textUthmani,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontFamily: ayah.riwayah == QuranRiwayah.warsh
                    ? AppConstants.warshFontFamily
                    : AppConstants.quranFontFamily,
                fontSize: 21,
                height: 2.0,
              ),
            ),
            const Divider(height: 24),
            Row(
              children: [
                Expanded(
                  child: FilledButton.tonalIcon(
                    onPressed: widget.onOpenTafsir,
                    icon: const Icon(Icons.menu_book_outlined, size: 18),
                    label: const Text('التفسير والغريب'),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () {
                      final selectedReciter = QuranReciter.byId(
                        ref.read(selectedReciterIdProvider),
                      );
                      final useWarshAudio =
                          ayah.riwayah == QuranRiwayah.warsh &&
                          selectedReciter.supportsAyahByAyah;
                      final reciter = useWarshAudio
                          ? QuranReciter.byId('yassen_warsh')
                          : selectedReciter;
                      final surahs =
                          ref.read(surahsProvider).asData?.value ?? const [];
                      final totalAyahs =
                          surahs
                              .where((s) => s.id == ayah.surahId)
                              .map((s) => s.ayahCount)
                              .firstOrNull ??
                          ayah.ayahNumber;
                      unawaited(
                        ref
                            .read(quranAudioHandlerProvider)
                            .playSurah(
                              reciter: reciter,
                              surahId: ayah.surahId,
                              surahNameAr: ayah.surahNameAr,
                              totalAyahs: totalAyahs,
                              startAyah: ayah.riwayah == QuranRiwayah.warsh
                                  ? 1
                                  : ayah.ayahNumber,
                            ),
                      );
                      Navigator.of(context).pop();
                    },
                    icon: const Icon(Icons.play_arrow_rounded, size: 20),
                    label: const Text('استماع'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Wrap(
              alignment: WrapAlignment.center,
              spacing: 8,
              runSpacing: 8,
              children: [
                OutlinedButton.icon(
                  onPressed: () {
                    final existingNote = ref
                        .read(tadabburNotesProvider)
                        .where(
                          (n) =>
                              n.ayahKey ==
                              '${ayah.riwayah.name}:${ayah.surahId}:${ayah.ayahNumber}',
                        )
                        .firstOrNull;
                    Navigator.of(context).pop();
                    unawaited(
                      showTadabburEditorSheet(
                        context,
                        ayah: ayah,
                        existing: existingNote,
                      ),
                    );
                  },
                  icon: const Icon(Icons.edit_note_rounded, size: 18),
                  label: const Text('تدبر / ملاحظة'),
                ),
                OutlinedButton.icon(
                  onPressed: () {
                    Navigator.of(context).pop();
                    unawaited(showMutashabihatSheet(context, ayah));
                  },
                  icon: const Icon(Icons.compare_arrows_rounded, size: 18),
                  label: const Text('المتشابهات'),
                ),
                OutlinedButton.icon(
                  onPressed: () {
                    Navigator.of(context).pop();
                    unawaited(
                      showRecitationRecorderSheet(
                        context,
                        surahId: ayah.surahId,
                        surahNameAr: ayah.surahNameAr,
                        ayahNumber: ayah.ayahNumber,
                        pageNumber: ayah.pageNumber,
                        riwayah: ayah.riwayah,
                      ),
                    );
                  },
                  icon: const Icon(Icons.mic_none_rounded, size: 18),
                  label: const Text('تسجيل تلاوتي'),
                ),
              ],
            ),
            const Divider(height: 24),
            Text('لون العلامة المرجعية', style: theme.textTheme.titleSmall),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              alignment: WrapAlignment.center,
              children: BookmarkColorOption.values.map((option) {
                final isSelected = option.argb == _selectedColor;
                return ChoiceChip(
                  avatar: CircleAvatar(
                    backgroundColor: Color(option.argb),
                    radius: 7,
                  ),
                  label: Text(option.labelAr),
                  selected: isSelected,
                  onSelected: (_) =>
                      setState(() => _selectedColor = option.argb),
                );
              }).toList(),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _noteController,
              maxLines: 2,
              decoration: const InputDecoration(
                labelText: 'ملاحظة شخصية (اختياري)',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: () async {
                final result = await ref
                    .read(quranBookmarkActionsProvider)
                    .save(
                      surahId: ayah.surahId,
                      ayahNumber: ayah.ayahNumber,
                      pageNumber: ayah.pageNumber,
                      colorHex: _selectedColor,
                      note: _noteController.text,
                    );
                if (!context.mounted) {
                  return;
                }
                result.when(
                  success: (_) {
                    Navigator.of(context).pop();
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('تم حفظ العلامة المرجعية.')),
                    );
                  },
                  failure: (f) =>
                      ScaffoldMessenger.of(context)
                          .showSnackBar(SnackBar(content: Text(f.message))),
                );
              },
              icon: const Icon(Icons.bookmark_add_rounded),
              label: Text(
                widget.existingBookmark == null
                    ? 'حفظ علامة مرجعية'
                    : 'تحديث العلامة المرجعية',
              ),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () async {
                      await Clipboard.setData(
                        ClipboardData(
                          text:
                              '﴿ ${ayah.textUthmani} ﴾ [${ayah.surahNameAr}: ${ayah.ayahNumber}]',
                        ),
                      );
                      if (!context.mounted) {
                        return;
                      }
                      Navigator.of(context).pop();
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('تم نسخ الآية الكريمة.')),
                      );
                    },
                    icon: const Icon(Icons.copy_rounded, size: 18),
                    label: const Text('نسخ الآية'),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () {
                      Navigator.of(context).pop();
                      final uri = Uri(
                        path: AppRoutes.quranShareCard,
                        queryParameters: {
                          'surah': '${ayah.surahId}',
                          'ayah': '${ayah.ayahNumber}',
                        },
                      );
                      unawaited(context.push(uri.toString()));
                    },
                    icon: const Icon(Icons.image_outlined, size: 18),
                    label: const Text('مشاركة كصورة'),
                  ),
                ),
              ],
            ),
            if (widget.existingBookmark != null) ...[
              const SizedBox(height: 8),
              OutlinedButton.icon(
                onPressed: () async {
                  final res = await ref
                      .read(quranBookmarkActionsProvider)
                      .deleteByAyah(
                        surahId: ayah.surahId,
                        ayahNumber: ayah.ayahNumber,
                      );
                  if (!context.mounted) {
                    return;
                  }
                  res.when(
                    success: (_) => Navigator.of(context).pop(),
                    failure: (f) =>
                        ScaffoldMessenger.of(context)
                            .showSnackBar(SnackBar(content: Text(f.message))),
                  );
                },
                icon: Icon(
                  Icons.delete_outline_rounded,
                  size: 18,
                  color: theme.colorScheme.error,
                ),
                label: Text(
                  'حذف العلامة',
                  style: TextStyle(color: theme.colorScheme.error),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _ReaderSettingsSheet extends ConsumerStatefulWidget {
  const _ReaderSettingsSheet({
    required this.currentPage,
    required this.onJumpToPage,
  });

  final int currentPage;
  final ValueChanged<int> onJumpToPage;

  @override
  ConsumerState<_ReaderSettingsSheet> createState() =>
      _ReaderSettingsSheetState();
}

class _ReaderSettingsSheetState extends ConsumerState<_ReaderSettingsSheet> {
  late final TextEditingController _pageInputController;

  @override
  void initState() {
    super.initState();
    _pageInputController = TextEditingController(
      text: widget.currentPage.toString(),
    );
  }

  @override
  void dispose() {
    _pageInputController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final prefs = ref.watch(userPreferencesProvider);
    final mode = ref.watch(quranReadingModeProvider);
    final paper = ref.watch(quranPaperStyleProvider);
    final scalePercent = ArabicNormalizer.formatNumber(
      (prefs.quranFontScale * 100).round(),
      useArabicDigits: prefs.useArabicDigits,
    );

    return Padding(
      padding: EdgeInsets.fromLTRB(
        16,
        4,
        16,
        MediaQuery.of(context).viewInsets.bottom + 24,
      ),
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('إعدادات القراءة', style: theme.textTheme.titleLarge),
            const SizedBox(height: 16),
            Text('رواية المصحف', style: theme.textTheme.titleSmall),
            const SizedBox(height: 8),
            SizedBox(
              width: double.infinity,
              child: SegmentedButton<QuranRiwayah>(
                segments: QuranRiwayah.values
                    .map(
                      (r) => ButtonSegment<QuranRiwayah>(
                        value: r,
                        label: Text(r.labelAr),
                      ),
                    )
                    .toList(),
                selected: {ref.watch(quranRiwayahProvider)},
                onSelectionChanged: (sel) => unawaited(
                  ref.read(quranRiwayahProvider.notifier).setRiwayah(sel.first),
                ),
              ),
            ),
            const SizedBox(height: 16),
            Text('طريقة العرض', style: theme.textTheme.titleSmall),
            const SizedBox(height: 8),
            SizedBox(
              width: double.infinity,
              child: SegmentedButton<QuranReadingMode>(
                segments: QuranReadingMode.values
                    .map(
                      (m) => ButtonSegment<QuranReadingMode>(
                        value: m,
                        label: Text(m.labelAr),
                      ),
                    )
                    .toList(),
                selected: {mode},
                onSelectionChanged: (sel) => unawaited(
                  ref
                      .read(quranReadingModeProvider.notifier)
                      .setMode(sel.first),
                ),
              ),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: Text(
                    'حجم الخط القرآني',
                    style: theme.textTheme.titleSmall,
                  ),
                ),
                Text(
                  '$scalePercent%',
                  style: theme.textTheme.titleSmall?.copyWith(
                    color: theme.colorScheme.primary,
                  ),
                ),
              ],
            ),
            Slider(
              value: prefs.quranFontScale,
              min: AppConstants.minQuranFontScale,
              max: AppConstants.maxQuranFontScale,
              divisions: 19,
              onChanged: (value) => unawaited(
                ref
                    .read(userPreferencesProvider.notifier)
                    .setQuranFontScale(value),
              ),
            ),
            const SizedBox(height: 10),
            Text('لون ورق القراءة', style: theme.textTheme.titleSmall),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: QuranPaperStyle.values.map((style) {
                return ChoiceChip(
                  label: Text(style.labelAr),
                  selected: paper == style,
                  onSelected: (_) => unawaited(
                    ref.read(quranPaperStyleProvider.notifier).setStyle(style),
                  ),
                );
              }).toList(),
            ),
            const SizedBox(height: 10),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(
                'إبقاء الشاشة مضاءة أثناء التلاوة',
                style: theme.textTheme.titleSmall,
              ),
              subtitle: const Text(
                'يعمل داخل المصحف فقط ويُطفأ تلقائياً في الخلفية.',
              ),
              value: ref.watch(quranWakelockProvider),
              onChanged: (enabled) => unawaited(
                ref
                    .read(quranWakelockProvider.notifier)
                    .setEnabled(enabled: enabled),
              ),
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(
                'فتح شريط الآية بنقرة واحدة',
                style: theme.textTheme.titleSmall,
              ),
              subtitle: const Text(
                'عند التعطيل يُفتح شريط الاستماع والتفسير بالضغط المطوّل فقط.',
              ),
              value: ref.watch(quranAyahSingleTapProvider),
              onChanged: (enabled) => unawaited(
                ref
                    .read(quranAyahSingleTapProvider.notifier)
                    .setEnabled(enabled: enabled),
              ),
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(
                'إظهار أيقونة المتشابهات',
                style: theme.textTheme.titleSmall,
              ),
              subtitle: const Text(
                'يعرض رمزاً خفيفاً بجانب الآيات التي لها نظائر متشابهة.',
              ),
              value: ref.watch(showMutashabihatIconProvider),
              onChanged: (enabled) => unawaited(
                ref
                    .read(showMutashabihatIconProvider.notifier)
                    .setEnabled(enabled: enabled),
              ),
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(
                'عرض الترجمة أسفل الآيات',
                style: theme.textTheme.titleSmall,
              ),
              subtitle: const Text(
                'يتطلب تحميل الترجمة مرة واحدة من تبويب «الترجمة».',
              ),
              value: ref.watch(showTranslationBelowAyahsProvider),
              onChanged: (enabled) => unawaited(
                ref
                    .read(showTranslationBelowAyahsProvider.notifier)
                    .setEnabled(enabled: enabled),
              ),
            ),
            if (ref.watch(showTranslationBelowAyahsProvider))
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: [
                    for (final ed in TranslationEdition.catalog)
                      ChoiceChip(
                        label: Text(ed.nameAr),
                        selected:
                            ref.watch(activeTranslationIdProvider) == ed.id,
                        onSelected: (_) => unawaited(
                          ref
                              .read(activeTranslationIdProvider.notifier)
                              .select(ed.id),
                        ),
                      ),
                  ],
                ),
              ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _pageInputController,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'الانتقال إلى صفحة (1 - 604)',
                      border: OutlineInputBorder(),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                FilledButton(
                  onPressed: () {
                    final western = ArabicNormalizer.toWesternDigits(
                      _pageInputController.text.trim(),
                    );
                    final parsed = int.tryParse(western);
                    if (parsed != null &&
                        parsed >= 1 &&
                        parsed <= QuranConstants.totalPages) {
                      widget.onJumpToPage(parsed);
                    }
                  },
                  child: const Text('انتقال'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
