import 'dart:async';

import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/router/app_router.dart';
import '../../../app/theme/wird_theme.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/providers/core_providers.dart';
import '../../../core/utils/arabic_normalizer.dart';
import '../../../core/widgets/state_views.dart';
import '../domain/audio_entities.dart';
import '../domain/quran_entities.dart';
import 'quran_mini_player.dart';
import 'quran_providers.dart';
import 'tafsir_audio_providers.dart';
import 'tafsir_sheet.dart';

/// Full 604-page Arabic RTL Mushaf reader supporting both flowing page view
/// and zoomed scrollable ayah list, color-coded bookmarks, and auto-saved progress.
class MushafReaderScreen extends ConsumerStatefulWidget {
  const MushafReaderScreen({
    super.key,
    required this.initialPage,
    this.highlightSurahId,
    this.highlightAyahNumber,
  });

  final int initialPage;
  final int? highlightSurahId;
  final int? highlightAyahNumber;

  @override
  ConsumerState<MushafReaderScreen> createState() => _MushafReaderScreenState();
}

class _MushafReaderScreenState extends ConsumerState<MushafReaderScreen> {
  late final PageController _pageController;
  late final UserPreferencesNotifier _prefsNotifier;
  late int _currentPage;
  int? _highlightSurah;
  int? _highlightAyah;
  int _lastCachedSurah = 1;
  int _lastCachedAyah = 1;
  Timer? _saveTimer;

  @override
  void initState() {
    super.initState();
    _prefsNotifier = ref.read(userPreferencesProvider.notifier);
    _currentPage = widget.initialPage.clamp(1, QuranConstants.totalPages);
    _highlightSurah = widget.highlightSurahId;
    _highlightAyah = widget.highlightAyahNumber;
    _lastCachedSurah = widget.highlightSurahId ?? 1;
    _lastCachedAyah = widget.highlightAyahNumber ?? 1;
    _pageController = PageController(initialPage: _currentPage - 1);
  }

  @override
  void dispose() {
    _saveTimer?.cancel();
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

  void _jumpToPage(int page) {
    final clamped = page.clamp(1, QuranConstants.totalPages);
    if (_pageController.hasClients) {
      _pageController.jumpToPage(clamped - 1);
    }
    setState(() {
      _currentPage = clamped;
      _highlightSurah = null;
      _highlightAyah = null;
    });
    _scheduleSaveLastPosition(clamped);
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

  Future<void> _showAyahActions(
    AyahEntry ayah,
    QuranBookmark? existingBookmark,
  ) async {
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => _AyahActionSheet(
        ayah: ayah,
        existingBookmark: existingBookmark,
        onOpenTafsir: () {
          Navigator.of(context).pop();
          if (mounted) {
            unawaited(showTafsirSheet(context, ayah));
          }
        },
      ),
    );
  }

  Future<void> _syncPageForPlayingAyah(int surahId, int ayahNumber) async {
    final res = await ref.read(quranRepositoryProvider).getSurahAyahs(surahId);
    if (!mounted) {
      return;
    }
    final match = res.valueOrNull
        ?.where((a) => a.ayahNumber == ayahNumber)
        .firstOrNull;
    if (match != null && match.pageNumber != _currentPage) {
      _jumpToPage(match.pageNumber);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final ext = context.wirdColors;
    final prefs = ref.watch(userPreferencesProvider);
    final readingMode = ref.watch(quranReadingModeProvider);
    final paperStyle = ref.watch(quranPaperStyleProvider);
    final bookmarks =
        ref.watch(quranBookmarksProvider).asData?.value ?? const [];
    final bookmarkMap = <String, QuranBookmark>{
      for (final b in bookmarks) '${b.surahId}:${b.ayahNumber}': b,
    };

    final audioSnapshot = ref.watch(audioSnapshotProvider).asData?.value;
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

    return Scaffold(
      backgroundColor: pageBg,
      appBar: AppBar(
        backgroundColor: pageBg,
        foregroundColor: pageText,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              currentPageData != null
                  ? 'سورة ${currentPageData.primarySurahName}'
                  : 'المصحف الشريف',
              style: theme.textTheme.titleMedium?.copyWith(color: pageText),
            ),
            if (currentPageData != null)
              Text(
                'الجزء $juzLabel • الحزب $hizbLabel',
                style: theme.textTheme.labelSmall?.copyWith(
                  color: pageText.withValues(alpha: 0.72),
                ),
              ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'مشغل التلاوة الصوتية',
            onPressed: () => context.push(AppRoutes.quranPlayer),
            icon: const Icon(Icons.headphones_rounded),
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
      body: PageView.builder(
        controller: _pageController,
        itemCount: QuranConstants.totalPages,
        onPageChanged: (index) {
          final page = index + 1;
          setState(() {
            _currentPage = page;
            _highlightSurah = null;
            _highlightAyah = null;
          });
          _scheduleSaveLastPosition(page);
        },
        itemBuilder: (context, index) {
          final pageNumber = index + 1;
          final pageAsync = ref.watch(mushafPageProvider(pageNumber));
          return pageAsync.when(
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (error, stackTrace) => WirdErrorView(
              message: 'تعذّر تحميل صفحة $pageNumber.',
              technicalDetails: formatTechnicalDetails(error, stackTrace),
              onAction: () => ref.invalidate(mushafPageProvider(pageNumber)),
            ),
            data: (data) => readingMode == QuranReadingMode.mushafPage
                ? _MushafPageContent(
                    data: data,
                    quranFontScale: prefs.quranFontScale,
                    textColor: pageText,
                    bookmarkMap: bookmarkMap,
                    highlightSurah: effectiveHighlightSurah,
                    highlightAyah: effectiveHighlightAyah,
                    useArabicDigits: useArabicDigits,
                    onAyahTap: (ayah) => _showAyahActions(
                      ayah,
                      bookmarkMap['${ayah.surahId}:${ayah.ayahNumber}'],
                    ),
                  )
                : _AyahListContent(
                    data: data,
                    quranFontScale: prefs.quranFontScale,
                    textColor: pageText,
                    bookmarkMap: bookmarkMap,
                    highlightSurah: effectiveHighlightSurah,
                    highlightAyah: effectiveHighlightAyah,
                    useArabicDigits: useArabicDigits,
                    onAyahTap: (ayah) => _showAyahActions(
                      ayah,
                      bookmarkMap['${ayah.surahId}:${ayah.ayahNumber}'],
                    ),
                  ),
          );
        },
      ),
      bottomNavigationBar: SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const QuranMiniPlayer(),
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
                    child: Text(
                      'صفحة $pageNumLabel / $totalPagesLabel',
                      textAlign: TextAlign.center,
                      style: theme.textTheme.labelMedium?.copyWith(
                        color: pageText.withValues(alpha: 0.8),
                        fontWeight: FontWeight.w600,
                      ),
                    ),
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
}

class _MushafPageContent extends StatefulWidget {
  const _MushafPageContent({
    required this.data,
    required this.quranFontScale,
    required this.textColor,
    required this.bookmarkMap,
    required this.highlightSurah,
    required this.highlightAyah,
    required this.useArabicDigits,
    required this.onAyahTap,
  });

  final MushafPageData data;
  final double quranFontScale;
  final Color textColor;
  final Map<String, QuranBookmark> bookmarkMap;
  final int? highlightSurah;
  final int? highlightAyah;
  final bool useArabicDigits;
  final ValueChanged<AyahEntry> onAyahTap;

  @override
  State<_MushafPageContent> createState() => _MushafPageContentState();
}

class _MushafPageContentState extends State<_MushafPageContent> {
  final List<TapGestureRecognizer> _recognizers = [];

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
              if (QuranConstants.showBasmalahHeader(segment.first.surahId))
                Padding(
                  padding: const EdgeInsets.only(top: 10, bottom: 8),
                  child: Text(
                    QuranConstants.basmalahUthmani,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontFamily: AppConstants.quranFontFamily,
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
                  fontFamily: AppConstants.quranFontFamily,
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
    final recognizer = TapGestureRecognizer()
      ..onTap = () => widget.onAyahTap(ayah);
    _recognizers.add(recognizer);

    final bookmark = widget.bookmarkMap['${ayah.surahId}:${ayah.ayahNumber}'];
    final isHighlighted =
        widget.highlightSurah == ayah.surahId &&
        widget.highlightAyah == ayah.ayahNumber;
    final bgColor = isHighlighted
        ? ext.goldAccent.withValues(alpha: 0.25)
        : bookmark != null
        ? Color(bookmark.colorHex).withValues(alpha: 0.14)
        : null;
    final markerDigits = ArabicNormalizer.toArabicDigits(
      ayah.ayahNumber.toString(),
    );
    final sajdahMark = ayah.isSajdah ? ' ۩' : '';

    return [
      TextSpan(
        text: '${ayah.textUthmani}$sajdahMark ',
        recognizer: recognizer,
        style: bgColor != null ? TextStyle(backgroundColor: bgColor) : null,
      ),
      TextSpan(
        text: '﴿$markerDigits﴾ ',
        recognizer: recognizer,
        style: TextStyle(
          color: bookmark != null ? Color(bookmark.colorHex) : ext.goldAccent,
          fontSize: 18 * widget.quranFontScale.clamp(0.85, 1.4),
          backgroundColor: bgColor,
        ),
      ),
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
    required this.useArabicDigits,
    required this.onAyahTap,
  });

  final MushafPageData data;
  final double quranFontScale;
  final Color textColor;
  final Map<String, QuranBookmark> bookmarkMap;
  final int? highlightSurah;
  final int? highlightAyah;
  final bool useArabicDigits;
  final ValueChanged<AyahEntry> onAyahTap;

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
        final isHighlighted =
            highlightSurah == ayah.surahId && highlightAyah == ayah.ayahNumber;
        final ayahLabel = ArabicNormalizer.formatNumber(
          ayah.ayahNumber,
          useArabicDigits: useArabicDigits,
        );

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (surahHeader != null) ...[
              _SurahHeaderFrame(
                surah: surahHeader,
                textColor: textColor,
                useArabicDigits: useArabicDigits,
              ),
              if (QuranConstants.showBasmalahHeader(surahHeader.id))
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  child: Text(
                    QuranConstants.basmalahUthmani,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontFamily: AppConstants.quranFontFamily,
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
              child: Container(
                margin: const EdgeInsets.symmetric(vertical: 5),
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: isHighlighted
                      ? ext.goldAccent.withValues(alpha: 0.2)
                      : bookmark != null
                      ? Color(bookmark.colorHex).withValues(alpha: 0.1)
                      : textColor.withValues(alpha: 0.03),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: bookmark != null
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
                        if (bookmark != null)
                          Icon(
                            Icons.bookmark_rounded,
                            color: Color(bookmark.colorHex),
                            size: 18,
                          ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Text(
                      ayah.textUthmani,
                      style: TextStyle(
                        fontFamily: AppConstants.quranFontFamily,
                        fontSize: 22 * quranFontScale,
                        height: 2.1,
                        color: textColor,
                      ),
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
              style: const TextStyle(
                fontFamily: AppConstants.quranFontFamily,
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
                    label: const Text('عرض التفسير'),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () {
                      final reciter = QuranReciter.byId(
                        ref.read(selectedReciterIdProvider),
                      );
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
                              startAyah: ayah.ayahNumber,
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
                if (widget.existingBookmark != null) ...[
                  const SizedBox(width: 8),
                  Expanded(
                    child: OutlinedButton.icon(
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
                          failure: (f) => ScaffoldMessenger.of(context)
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
                  ),
                ],
              ],
            ),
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
            const SizedBox(height: 16),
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
