import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';

import '../../../app/router/app_router.dart';
import '../../../app/theme/wird_theme.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/errors/failures.dart';
import '../../../core/platform/wird_platform_bridge.dart';
import '../../../core/providers/core_providers.dart';
import '../../../core/utils/arabic_normalizer.dart';
import '../../../core/widgets/shimmer_box.dart';
import '../../mutashabihat/presentation/mutashabihat_sheet.dart';
import '../../prayer_times/presentation/prayer_providers.dart';
import '../../quran/domain/audio_entities.dart';
import '../../quran/domain/quran_entities.dart';
import '../../quran/presentation/quran_mini_player.dart';
import '../../quran/presentation/quran_providers.dart';
import '../../quran/presentation/tafsir_audio_providers.dart';
import '../../quran/presentation/tafsir_sheet.dart';
import '../../recitation_recorder/presentation/recitation_recorder_sheet.dart';
import '../../tadabbur/presentation/tadabbur_editor_sheet.dart';
import '../domain/mushaf_edition_entities.dart';
import 'mushaf_scanned_providers.dart';

/// Full-screen immersive scanned Mushaf reader supporting multiple Hafs & Warsh
/// editions, RTL page flipping, non-conflicting pinch-to-zoom, double-page book
/// spreads, smart paper ColorFilters, brightness dimmer, Wakelock, paper
/// bookmark ribbon, ayah coordinate long-press hit-testing, fallback page-ayahs
/// sheet, audio auto-page-turn, and Text↔Scanned/Khatmah sync.
class ScannedMushafReaderScreen extends ConsumerStatefulWidget {
  const ScannedMushafReaderScreen({
    super.key,
    required this.initialPage,
    this.editionId,
  });

  final int initialPage;
  final String? editionId;

  @override
  ConsumerState<ScannedMushafReaderScreen> createState() =>
      _ScannedMushafReaderScreenState();
}

class _ScannedMushafReaderScreenState
    extends ConsumerState<ScannedMushafReaderScreen>
    with WidgetsBindingObserver {
  late PageController _pageController;
  late UserPreferencesNotifier _prefsNotifier;
  late WirdPlatformBridge _platformBridge;
  late MushafEdition _activeEdition;
  late int _currentPage;
  bool _showChrome = true;
  bool _isZoomed = false;
  int _lastSyncedSurah = 1;
  int _lastSyncedAyah = 1;
  AyahPageCoord? _highlightedCoord;
  Timer? _saveTimer;
  bool _lastSpreadMode = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _prefsNotifier = ref.read(userPreferencesProvider.notifier);
    _platformBridge = ref.read(wirdPlatformBridgeProvider);
    final prefs = ref.read(mushafScannedPrefsProvider);
    final edition = widget.editionId != null
        ? MushafEditionRegistry.byId(widget.editionId!)
        : prefs.selectedEdition;
    _activeEdition = edition;
    if (widget.editionId != null &&
        widget.editionId != prefs.selectedEditionId) {
      unawaited(
        Future<void>.microtask(
          () => ref
              .read(mushafScannedPrefsProvider.notifier)
              .selectEdition(edition.id),
        ),
      );
    }
    _currentPage = edition.clampPage(widget.initialPage);
    _pageController = PageController(initialPage: _currentPage - 1);
    unawaited(
      _platformBridge.setKeepScreenOn(enabled: ref.read(quranWakelockProvider)),
    );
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
    unawaited(SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge));
    _saveTimer?.cancel();
    final textPage = MushafPageSyncHelper.mapPage(
      page: _currentPage,
      fromTotalPages: _activeEdition.totalPages,
      toTotalPages: QuranConstants.totalPages,
    );
    unawaited(
      _prefsNotifier.saveLastQuranPosition(
        page: textPage,
        surah: _lastSyncedSurah,
        ayah: _lastSyncedAyah,
      ),
    );
    _pageController.dispose();
    super.dispose();
  }

  void _toggleChrome() {
    final next = !_showChrome;
    setState(() => _showChrome = next);
    unawaited(
      SystemChrome.setEnabledSystemUIMode(
        next ? SystemUiMode.edgeToEdge : SystemUiMode.immersiveSticky,
      ),
    );
  }

  void _scheduleSave(MushafEdition edition, int page) {
    _saveTimer?.cancel();
    _saveTimer = Timer(const Duration(milliseconds: 250), () {
      if (!mounted) {
        return;
      }
      final textPage = MushafPageSyncHelper.mapPage(
        page: page,
        fromTotalPages: edition.totalPages,
        toTotalPages: QuranConstants.totalPages,
      );
      final meta = ref.read(mushafPageProvider(textPage)).asData?.value;
      final first = meta?.ayahs.firstOrNull;
      if (first != null) {
        _lastSyncedSurah = first.surahId;
        _lastSyncedAyah = first.ayahNumber;
      }
      unawaited(
        _prefsNotifier.saveLastQuranPosition(
          page: textPage,
          surah: _lastSyncedSurah,
          ayah: _lastSyncedAyah,
        ),
      );
    });
  }

  int _spreadCount(int totalPages) => (totalPages + 1) ~/ 2;

  int _pageIndexFor(int page, {required bool isSpread}) {
    if (!isSpread) {
      return page - 1;
    }
    if (page <= 1) {
      return 0;
    }
    return ((page - 2) ~/ 2) + 1;
  }

  int _pageFromSpreadIndex(int index, {required int totalPages}) {
    if (index <= 0) {
      return 1;
    }
    return (index * 2).clamp(1, totalPages);
  }

  void _jumpToPage(MushafEdition edition, int page, {required bool isSpread}) {
    final clamped = edition.clampPage(page);
    final idx = _pageIndexFor(clamped, isSpread: isSpread);
    if (_pageController.hasClients) {
      _pageController.jumpToPage(idx);
    }
    setState(() {
      _currentPage = clamped;
      _highlightedCoord = null;
      _isZoomed = false;
    });
    _scheduleSave(edition, clamped);
  }

  Future<void> _syncAudioAyah(
    MushafEdition edition,
    int surahId,
    int ayahNumber, {
    required bool isSpread,
  }) async {
    final res = await ref.read(quranRepositoryProvider).getSurahAyahs(surahId);
    if (!mounted) {
      return;
    }
    final match = res.valueOrNull
        ?.where((a) => a.ayahNumber == ayahNumber)
        .firstOrNull;
    if (match != null) {
      final scannedPage = MushafPageSyncHelper.mapPage(
        page: match.pageNumber,
        fromTotalPages: QuranConstants.totalPages,
        toTotalPages: edition.totalPages,
      );
      if (scannedPage != _currentPage) {
        _jumpToPage(edition, scannedPage, isSpread: isSpread);
      }
    }
  }

  Future<void> _togglePaperBookmark(
    MushafEdition edition,
    MushafPageData? pageData,
  ) async {
    final first = pageData?.ayahs.firstOrNull;
    if (first == null) {
      return;
    }
    final bookmarks =
        ref.read(quranBookmarksProvider).asData?.value ?? const [];
    final existing = bookmarks
        .where(
          (b) =>
              b.riwayah == edition.riwayah &&
              b.pageNumber ==
                  MushafPageSyncHelper.mapPage(
                    page: _currentPage,
                    fromTotalPages: edition.totalPages,
                    toTotalPages: QuranConstants.totalPages,
                  ),
        )
        .firstOrNull;

    final actions = ref.read(quranBookmarkActionsProvider);
    if (existing != null) {
      await actions.deleteById(existing.id);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('تمت إزالة الفاصل الورقي عن هذه الصفحة.'),
          ),
        );
      }
    } else {
      await actions.save(
        surahId: first.surahId,
        ayahNumber: first.ayahNumber,
        pageNumber: first.pageNumber,
        colorHex: BookmarkColorOption.crimson.argb,
        note: 'فاصل ورقي — ${edition.nameAr}',
      );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('تم وضع الفاصل الورقي في هذه الصفحة.')),
        );
      }
    }
  }

  Future<void> _showPageAyahsSheet(
    MushafEdition edition,
    MushafPageData pageData,
  ) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      useSafeArea: true,
      builder: (sheetContext) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.62,
        minChildSize: 0.4,
        maxChildSize: 0.9,
        builder: (context, controller) {
          final theme = Theme.of(context);
          return ListView.separated(
            controller: controller,
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
            itemCount: pageData.ayahs.length + 1,
            separatorBuilder: (_, index) =>
                index == 0 ? const SizedBox(height: 8) : const Divider(),
            itemBuilder: (context, index) {
              if (index == 0) {
                return Text(
                  'آيات الصفحة $_currentPage — سورة ${pageData.primarySurahName}',
                  style: theme.textTheme.titleMedium,
                );
              }
              final ayah = pageData.ayahs[index - 1];
              return ListTile(
                contentPadding: const EdgeInsets.symmetric(vertical: 4),
                title: Text(
                  '${ayah.textUthmani} ﴿${ayah.ayahNumber}﴾',
                  style: TextStyle(
                    fontFamily: ayah.riwayah == QuranRiwayah.warsh
                        ? AppConstants.warshFontFamily
                        : AppConstants.quranFontFamily,
                    fontSize: 19,
                    height: 1.9,
                  ),
                ),
                subtitle: Text(
                  'سورة ${ayah.surahNameAr} • آية ${ayah.ayahNumber}',
                  style: theme.textTheme.labelSmall,
                ),
                onTap: () {
                  Navigator.of(sheetContext).pop();
                  if (mounted) {
                    unawaited(_showAyahQuickMenu(ayah));
                  }
                },
              );
            },
          );
        },
      ),
    );
  }

  Future<void> _showAyahQuickMenu(AyahEntry ayah) async {
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      useSafeArea: true,
      builder: (sheetContext) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'سورة ${ayah.surahNameAr} • آية ${ayah.ayahNumber}',
                style: Theme.of(sheetContext).textTheme.titleMedium,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 8),
              Text(
                ayah.textUthmani,
                textAlign: TextAlign.center,
                maxLines: 4,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontFamily: ayah.riwayah == QuranRiwayah.warsh
                      ? AppConstants.warshFontFamily
                      : AppConstants.quranFontFamily,
                  fontSize: 19,
                  height: 1.9,
                ),
              ),
              const SizedBox(height: 14),
              Wrap(
                alignment: WrapAlignment.center,
                spacing: 8,
                runSpacing: 8,
                children: [
                  FilledButton.tonalIcon(
                    onPressed: () {
                      Navigator.of(sheetContext).pop();
                      if (mounted) {
                        unawaited(showTafsirSheet(context, ayah));
                      }
                    },
                    icon: const Icon(Icons.menu_book_outlined, size: 18),
                    label: const Text('التفسير'),
                  ),
                  FilledButton.tonalIcon(
                    onPressed: () {
                      final selected = QuranReciter.byId(
                        ref.read(selectedReciterIdProvider),
                      );
                      final reciter =
                          ayah.riwayah == QuranRiwayah.warsh &&
                              selected.supportsAyahByAyah
                          ? QuranReciter.byId('yassen_warsh')
                          : selected;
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
                      Navigator.of(sheetContext).pop();
                    },
                    icon: const Icon(Icons.play_arrow_rounded, size: 20),
                    label: const Text('تشغيل التلاوة'),
                  ),
                  OutlinedButton.icon(
                    onPressed: () async {
                      await ref
                          .read(quranBookmarkActionsProvider)
                          .save(
                            surahId: ayah.surahId,
                            ayahNumber: ayah.ayahNumber,
                            pageNumber: ayah.pageNumber,
                            colorHex: BookmarkColorOption.gold.argb,
                          );
                      if (sheetContext.mounted) {
                        Navigator.of(sheetContext).pop();
                      }
                      if (mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text('تم حفظ العلامة المرجعية.'),
                          ),
                        );
                      }
                    },
                    icon: const Icon(Icons.bookmark_add_outlined, size: 18),
                    label: const Text('علامة مرجعية'),
                  ),
                  OutlinedButton.icon(
                    onPressed: () {
                      Navigator.of(sheetContext).pop();
                      if (mounted) {
                        unawaited(showTadabburEditorSheet(context, ayah: ayah));
                      }
                    },
                    icon: const Icon(Icons.edit_note_rounded, size: 18),
                    label: const Text('تدبر / ملاحظة'),
                  ),
                  OutlinedButton.icon(
                    onPressed: () {
                      Navigator.of(sheetContext).pop();
                      if (mounted) {
                        unawaited(showMutashabihatSheet(context, ayah));
                      }
                    },
                    icon: const Icon(Icons.compare_arrows_rounded, size: 18),
                    label: const Text('المتشابهات'),
                  ),
                  OutlinedButton.icon(
                    onPressed: () {
                      Navigator.of(sheetContext).pop();
                      if (mounted) {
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
                      }
                    },
                    icon: const Icon(Icons.mic_none_rounded, size: 18),
                    label: const Text('تسجيل تلاوتي'),
                  ),
                  OutlinedButton.icon(
                    onPressed: () {
                      Navigator.of(sheetContext).pop();
                      context.push(
                        '${AppRoutes.quranShareCard}?surah=${ayah.surahId}&ayah=${ayah.ayahNumber}',
                      );
                    },
                    icon: const Icon(Icons.image_outlined, size: 18),
                    label: const Text('بطاقة صورة'),
                  ),
                  OutlinedButton.icon(
                    onPressed: () {
                      unawaited(
                        SharePlus.instance.share(
                          ShareParams(
                            text:
                                '${ayah.textUthmani}\n[سورة ${ayah.surahNameAr}: ${ayah.ayahNumber}]',
                          ),
                        ),
                      );
                      Navigator.of(sheetContext).pop();
                    },
                    icon: const Icon(Icons.share_rounded, size: 18),
                    label: const Text('مشاركة نص'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _handleCoordLongPress(
    MushafEdition edition,
    int page,
    AyahPageCoord coord,
  ) async {
    unawaited(HapticFeedback.selectionClick());
    setState(() => _highlightedCoord = coord);
    final textPage = MushafPageSyncHelper.mapPage(
      page: page,
      fromTotalPages: edition.totalPages,
      toTotalPages: QuranConstants.totalPages,
    );
    final pageData = await ref.read(mushafPageProvider(textPage).future);
    if (!mounted) {
      return;
    }
    AyahEntry? matched;
    for (final a in pageData.ayahs) {
      if (a.id == coord.ayaId) {
        matched = a;
        break;
      }
    }
    // Safe fallback for Warsh Kufi-numbered coord CSV -> pick closest ayah index on page.
    if (matched == null && pageData.ayahs.isNotEmpty) {
      final pageCoords =
          ref.read(mushafPageCoordsProvider(edition.id)).asData?.value[page] ??
          const <AyahPageCoord>[];
      final idx = pageCoords.indexWhere((c) => c.ayaId == coord.ayaId);
      if (idx >= 0) {
        matched = pageData.ayahs[idx.clamp(0, pageData.ayahs.length - 1)];
      } else {
        matched = pageData.ayahs.first;
      }
    }
    if (matched != null) {
      await _showAyahQuickMenu(matched);
    }
  }

  void _openSettingsSheet(MushafEdition edition, {required bool isSpread}) {
    unawaited(
      showModalBottomSheet<void>(
        context: context,
        showDragHandle: true,
        isScrollControlled: true,
        builder: (_) => _ScannedSettingsSheet(
          edition: edition,
          currentPage: _currentPage,
          onJumpToPage: (p) {
            Navigator.of(context).pop();
            _jumpToPage(edition, p, isSpread: isSpread);
          },
          onOpenEditions: () {
            Navigator.of(context).pop();
            context.push(AppRoutes.mushafEditions);
          },
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final ext = context.wirdColors;
    final scannedPrefs = ref.watch(mushafScannedPrefsProvider);
    final edition = scannedPrefs.selectedEdition;
    _activeEdition = edition;
    final useArabicDigits = ref.watch(
      userPreferencesProvider.select((p) => p.useArabicDigits),
    );
    final bookmarks =
        ref.watch(quranBookmarksProvider).asData?.value ?? const [];
    final media = MediaQuery.of(context);
    final isLandscape = media.orientation == Orientation.landscape;
    final isTablet = media.size.shortestSide >= 600;
    final isSpread = switch (scannedPrefs.spreadMode) {
      MushafSpreadMode.auto => isLandscape || isTablet,
      MushafSpreadMode.single => false,
      MushafSpreadMode.doublePage => true,
    };

    if (isSpread != _lastSpreadMode) {
      _lastSpreadMode = isSpread;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _pageController.hasClients) {
          _pageController.jumpToPage(
            _pageIndexFor(_currentPage, isSpread: isSpread),
          );
        }
      });
    }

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
        unawaited(
          _syncAudioAyah(
            edition,
            snap.surahId,
            snap.ayahNumber,
            isSpread: isSpread,
          ),
        );
      }
    });

    final textPage = MushafPageSyncHelper.mapPage(
      page: _currentPage,
      fromTotalPages: edition.totalPages,
      toTotalPages: QuranConstants.totalPages,
    );
    final pageData = ref.watch(mushafPageProvider(textPage)).asData?.value;
    final coordsMap = edition.hasAyahCoordinates
        ? ref.watch(mushafPageCoordsProvider(edition.id)).asData?.value ??
              const <int, List<AyahPageCoord>>{}
        : const <int, List<AyahPageCoord>>{};

    final bookmarkedPages = <int>{
      for (final b in bookmarks)
        if (b.riwayah == edition.riwayah)
          MushafPageSyncHelper.mapPage(
            page: b.pageNumber,
            fromTotalPages: QuranConstants.totalPages,
            toTotalPages: edition.totalPages,
          ),
    };
    final isCurrentBookmarked = bookmarkedPages.contains(_currentPage);

    final bgColor = switch (scannedPrefs.paperFilter) {
      MushafPaperFilter.original => const Color(0xFFFAF8F3),
      MushafPaperFilter.sepia => const Color(0xFFECDFC4),
      MushafPaperFilter.night => const Color(0xFF141817),
    };
    final chromeBg = scannedPrefs.paperFilter == MushafPaperFilter.night
        ? const Color(0xE6141A19)
        : theme.colorScheme.surface.withValues(alpha: 0.95);
    final chromeFg = scannedPrefs.paperFilter == MushafPaperFilter.night
        ? const Color(0xFFEDE8DC)
        : theme.colorScheme.onSurface;

    final pageNumText = ArabicNormalizer.formatNumber(
      _currentPage,
      useArabicDigits: useArabicDigits,
    );
    final totalText = ArabicNormalizer.formatNumber(
      edition.totalPages,
      useArabicDigits: useArabicDigits,
    );
    final firstAyah = pageData?.ayahs.firstOrNull;
    final metaLine = pageData != null && firstAyah != null
        ? 'الجزء ${ArabicNormalizer.formatNumber(pageData.juzNumber, useArabicDigits: useArabicDigits)}'
              ' • الحزب ${ArabicNormalizer.formatNumber(pageData.hizbNumber, useArabicDigits: useArabicDigits)}'
              ' • ${MushafPageSyncHelper.quarterLabelAr(firstAyah.hizbQuarter)}'
        : edition.nameAr;

    final dimAlpha = (1.0 - scannedPrefs.brightness).clamp(0.0, 0.65);

    return Scaffold(
      backgroundColor: bgColor,
      body: Stack(
        children: [
          Positioned.fill(
            child: Directionality(
              textDirection: TextDirection.rtl,
              child: PageView.builder(
                controller: _pageController,
                physics: _isZoomed
                    ? const NeverScrollableScrollPhysics()
                    : const PageScrollPhysics(),
                itemCount: isSpread
                    ? _spreadCount(edition.totalPages)
                    : edition.totalPages,
                onPageChanged: (index) {
                  final nextPage = isSpread
                      ? _pageFromSpreadIndex(
                          index,
                          totalPages: edition.totalPages,
                        )
                      : index + 1;
                  setState(() {
                    _currentPage = nextPage;
                    _highlightedCoord = null;
                  });
                  _scheduleSave(edition, nextPage);
                },
                itemBuilder: (context, index) {
                  if (isSpread) {
                    final pair = MushafPageSyncHelper.rtlSpreadFor(
                      _pageFromSpreadIndex(
                        index,
                        totalPages: edition.totalPages,
                      ),
                      totalPages: edition.totalPages,
                    );
                    return Row(
                      children: [
                        Expanded(
                          child: _ScannedPageView(
                            edition: edition,
                            page: pair.$1,
                            filter: scannedPrefs.paperFilter,
                            coords: coordsMap[pair.$1] ?? const [],
                            highlightedCoord: _highlightedCoord,
                            isBookmarked: bookmarkedPages.contains(pair.$1),
                            showAyahMarkers: scannedPrefs.showAyahMarkers,
                            onTapCenter: _toggleChrome,
                            onZoomChanged: (z) {
                              if (_isZoomed != z) {
                                setState(() => _isZoomed = z);
                              }
                            },
                            onCoordLongPress: (c) => unawaited(
                              _handleCoordLongPress(edition, pair.$1, c),
                            ),
                          ),
                        ),
                        Container(
                          width: 2,
                          color: Colors.black.withValues(alpha: 0.14),
                        ),
                        Expanded(
                          child: pair.$2 == null
                              ? const SizedBox.shrink()
                              : _ScannedPageView(
                                  edition: edition,
                                  page: pair.$2!,
                                  filter: scannedPrefs.paperFilter,
                                  coords: coordsMap[pair.$2!] ?? const [],
                                  highlightedCoord: _highlightedCoord,
                                  isBookmarked: bookmarkedPages.contains(
                                    pair.$2!,
                                  ),
                                  showAyahMarkers: scannedPrefs.showAyahMarkers,
                                  onTapCenter: _toggleChrome,
                                  onZoomChanged: (z) {
                                    if (_isZoomed != z) {
                                      setState(() => _isZoomed = z);
                                    }
                                  },
                                  onCoordLongPress: (c) => unawaited(
                                    _handleCoordLongPress(edition, pair.$2!, c),
                                  ),
                                ),
                        ),
                      ],
                    );
                  }
                  final page = index + 1;
                  return _ScannedPageView(
                    edition: edition,
                    page: page,
                    filter: scannedPrefs.paperFilter,
                    coords: coordsMap[page] ?? const [],
                    highlightedCoord: _highlightedCoord,
                    isBookmarked: bookmarkedPages.contains(page),
                    showAyahMarkers: scannedPrefs.showAyahMarkers,
                    onTapCenter: _toggleChrome,
                    onZoomChanged: (z) {
                      if (_isZoomed != z) {
                        setState(() => _isZoomed = z);
                      }
                    },
                    onCoordLongPress: (c) =>
                        unawaited(_handleCoordLongPress(edition, page, c)),
                  );
                },
              ),
            ),
          ),

          // Non-interactive brightness dimmer overlay.
          if (dimAlpha > 0.01)
            Positioned.fill(
              child: IgnorePointer(
                child: ColoredBox(
                  color: Colors.black.withValues(alpha: dimAlpha),
                ),
              ),
            ),

          // Top Immersive Overlay Chrome.
          if (_showChrome)
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              child: Material(
                color: chromeBg,
                elevation: 1,
                child: SafeArea(
                  bottom: false,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 4,
                      vertical: 4,
                    ),
                    child: Row(
                      children: [
                        IconButton(
                          tooltip: 'رجوع',
                          onPressed: () => Navigator.of(context).maybePop(),
                          icon: Icon(Icons.arrow_back_rounded, color: chromeFg),
                        ),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                pageData != null
                                    ? 'سورة ${pageData.primarySurahName}'
                                    : 'المصحف الورقي',
                                style: theme.textTheme.titleSmall?.copyWith(
                                  color: chromeFg,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                              Text(
                                metaLine,
                                style: theme.textTheme.labelSmall?.copyWith(
                                  color: chromeFg.withValues(alpha: 0.75),
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          tooltip: 'التبديل إلى المصحف النصي',
                          onPressed: () => context.pushReplacement(
                            '${AppRoutes.quranRead}?page=$textPage',
                          ),
                          icon: Icon(
                            Icons.text_snippet_outlined,
                            color: chromeFg,
                          ),
                        ),
                        IconButton(
                          tooltip: isCurrentBookmarked
                              ? 'إزالة الفاصل الورقي'
                              : 'وضع فاصل ورقي',
                          onPressed: () => unawaited(
                            _togglePaperBookmark(edition, pageData),
                          ),
                          icon: Icon(
                            isCurrentBookmarked
                                ? Icons.bookmark_rounded
                                : Icons.bookmark_border_rounded,
                            color: isCurrentBookmarked
                                ? theme.colorScheme.error
                                : chromeFg,
                          ),
                        ),
                        IconButton(
                          tooltip: 'إعدادات المصحف الورقي',
                          onPressed: () =>
                              _openSettingsSheet(edition, isSpread: isSpread),
                          icon: Icon(Icons.tune_rounded, color: chromeFg),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),

          // Bottom Immersive Overlay Chrome.
          if (_showChrome)
            Positioned(
              bottom: 0,
              left: 0,
              right: 0,
              child: Material(
                color: chromeBg,
                elevation: 2,
                child: SafeArea(
                  top: false,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const QuranMiniPlayer(),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(10, 6, 10, 8),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Wrap(
                              spacing: 6,
                              runSpacing: 6,
                              alignment: WrapAlignment.center,
                              children: [
                                ActionChip(
                                  visualDensity: VisualDensity.compact,
                                  avatar: const Icon(
                                    Icons.format_list_bulleted_rounded,
                                    size: 16,
                                  ),
                                  label: const Text('آيات هذه الصفحة'),
                                  onPressed: pageData == null
                                      ? null
                                      : () => unawaited(
                                          _showPageAyahsSheet(
                                            edition,
                                            pageData,
                                          ),
                                        ),
                                ),
                                ActionChip(
                                  visualDensity: VisualDensity.compact,
                                  avatar: const Icon(
                                    Icons.auto_stories_outlined,
                                    size: 16,
                                  ),
                                  label: const Text('الطبعات'),
                                  onPressed: () =>
                                      context.push(AppRoutes.mushafEditions),
                                ),
                                ActionChip(
                                  visualDensity: VisualDensity.compact,
                                  avatar: const Icon(
                                    Icons.headphones_rounded,
                                    size: 16,
                                  ),
                                  label: const Text('التلاوة'),
                                  onPressed: () =>
                                      context.push(AppRoutes.quranPlayer),
                                ),
                              ],
                            ),
                            const SizedBox(height: 4),
                            Row(
                              children: [
                                IconButton(
                                  tooltip: 'الصفحة السابقة',
                                  onPressed: _currentPage > 1
                                      ? () => _jumpToPage(
                                          edition,
                                          _currentPage - (isSpread ? 2 : 1),
                                          isSpread: isSpread,
                                        )
                                      : null,
                                  icon: Icon(
                                    Icons.chevron_left_rounded,
                                    color: chromeFg,
                                  ),
                                ),
                                Expanded(
                                  child: Text(
                                    'صفحة $pageNumText / $totalText',
                                    textAlign: TextAlign.center,
                                    style: theme.textTheme.labelMedium
                                        ?.copyWith(
                                          color: chromeFg,
                                          fontWeight: FontWeight.w700,
                                        ),
                                  ),
                                ),
                                IconButton(
                                  tooltip: 'الصفحة التالية',
                                  onPressed: _currentPage < edition.totalPages
                                      ? () => _jumpToPage(
                                          edition,
                                          _currentPage + (isSpread ? 2 : 1),
                                          isSpread: isSpread,
                                        )
                                      : null,
                                  icon: Icon(
                                    Icons.chevron_right_rounded,
                                    color: chromeFg,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),

          if (!_showChrome && isCurrentBookmarked)
            Positioned(
              top: 0,
              right: 22,
              child: IgnorePointer(
                child: Icon(
                  Icons.bookmark_rounded,
                  size: 32,
                  color: ext.goldAccent,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _ScannedPageView extends ConsumerStatefulWidget {
  const _ScannedPageView({
    required this.edition,
    required this.page,
    required this.filter,
    required this.coords,
    required this.highlightedCoord,
    required this.isBookmarked,
    required this.showAyahMarkers,
    required this.onTapCenter,
    required this.onZoomChanged,
    required this.onCoordLongPress,
  });

  final MushafEdition edition;
  final int page;
  final MushafPaperFilter filter;
  final List<AyahPageCoord> coords;
  final AyahPageCoord? highlightedCoord;
  final bool isBookmarked;
  final bool showAyahMarkers;
  final VoidCallback onTapCenter;
  final ValueChanged<bool> onZoomChanged;
  final ValueChanged<AyahPageCoord> onCoordLongPress;

  @override
  ConsumerState<_ScannedPageView> createState() => _ScannedPageViewState();
}

class _ScannedPageViewState extends ConsumerState<_ScannedPageView> {
  final TransformationController _transformController =
      TransformationController();
  bool _zoomed = false;

  @override
  void initState() {
    super.initState();
    _transformController.addListener(_handleScaleChange);
  }

  @override
  void dispose() {
    _transformController.removeListener(_handleScaleChange);
    _transformController.dispose();
    super.dispose();
  }

  void _handleScaleChange() {
    final scale = _transformController.value.getMaxScaleOnAxis();
    final nowZoomed = scale > 1.05;
    if (nowZoomed != _zoomed) {
      _zoomed = nowZoomed;
      widget.onZoomChanged(nowZoomed);
    }
  }

  Rect _fittedImageRect(Size boxSize, double aspectRatio) {
    final boxRatio = boxSize.width / boxSize.height;
    if (boxRatio > aspectRatio) {
      final h = boxSize.height;
      final w = h * aspectRatio;
      return Rect.fromLTWH((boxSize.width - w) / 2, 0, w, h);
    } else {
      final w = boxSize.width;
      final h = w / aspectRatio;
      return Rect.fromLTWH(0, (boxSize.height - h) / 2, w, h);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final ext = context.wirdColors;
    final pageAsync = ref.watch(
      mushafPageFileProvider((editionId: widget.edition.id, page: widget.page)),
    );
    final matrix = widget.filter.colorMatrix;

    return pageAsync.when(
      loading: () => Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const AspectRatio(
                aspectRatio: 0.72,
                child: ShimmerBox(borderRadius: 16),
              ),
              const SizedBox(height: 12),
              Text(
                'جاري تحميل صفحة ${widget.page}...',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: widget.filter == MushafPaperFilter.night
                      ? const Color(0xFFEDE8DC)
                      : null,
                ),
              ),
            ],
          ),
        ),
      ),
      error: (err, _) => Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.wifi_off_rounded,
                size: 40,
                color: theme.colorScheme.error,
              ),
              const SizedBox(height: 10),
              Text(
                err is Failure
                    ? err.message
                    : 'تعذّر تحميل صورة الصفحة ${widget.page}.',
                textAlign: TextAlign.center,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: widget.filter == MushafPaperFilter.night
                      ? const Color(0xFFEDE8DC)
                      : null,
                ),
              ),
              const SizedBox(height: 12),
              FilledButton.tonalIcon(
                onPressed: () => ref.invalidate(
                  mushafPageFileProvider((
                    editionId: widget.edition.id,
                    page: widget.page,
                  )),
                ),
                icon: const Icon(Icons.refresh_rounded, size: 18),
                label: const Text('إعادة المحاولة'),
              ),
            ],
          ),
        ),
      ),
      data: (File file) => LayoutBuilder(
        builder: (context, constraints) {
          final rect = _fittedImageRect(
            Size(constraints.maxWidth, constraints.maxHeight),
            widget.edition.aspectRatio,
          );
          final imageWidget = Image.file(
            file,
            fit: BoxFit.contain,
            gaplessPlayback: true,
            width: constraints.maxWidth,
            height: constraints.maxHeight,
          );

          return InteractiveViewer(
            transformationController: _transformController,
            panEnabled: _zoomed,
            minScale: 1.0,
            maxScale: 3.5,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: widget.onTapCenter,
              onLongPressStart: widget.coords.isEmpty
                  ? null
                  : (details) {
                      final local = details.localPosition;
                      if (!rect.contains(local)) {
                        return;
                      }
                      final nx = (local.dx - rect.left) / rect.width;
                      final ny = (local.dy - rect.top) / rect.height;
                      final nearest = AyahPageCoord.findNearest(
                        coords: widget.coords,
                        tapNx: nx,
                        tapNy: ny,
                      );
                      if (nearest != null) {
                        widget.onCoordLongPress(nearest);
                      }
                    },
              child: Stack(
                children: [
                  matrix == null
                      ? imageWidget
                      : ColorFiltered(
                          colorFilter: ColorFilter.matrix(matrix),
                          child: imageWidget,
                        ),
                  if (widget.highlightedCoord != null &&
                      widget.highlightedCoord!.page == widget.page)
                    Positioned(
                      left:
                          rect.left +
                          widget.highlightedCoord!.nx * rect.width -
                          16,
                      top:
                          rect.top +
                          widget.highlightedCoord!.ny * rect.height -
                          16,
                      child: IgnorePointer(
                        child: Container(
                          width: 32,
                          height: 32,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: ext.goldAccent.withValues(alpha: 0.35),
                            border: Border.all(color: ext.goldAccent, width: 2),
                          ),
                        ),
                      ),
                    ),
                  if (widget.isBookmarked)
                    Positioned(
                      top: 0,
                      right: 14,
                      child: IgnorePointer(
                        child: Icon(
                          Icons.bookmark_rounded,
                          size: 30,
                          color: theme.colorScheme.error.withValues(
                            alpha: 0.88,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

class _ScannedSettingsSheet extends ConsumerStatefulWidget {
  const _ScannedSettingsSheet({
    required this.edition,
    required this.currentPage,
    required this.onJumpToPage,
    required this.onOpenEditions,
  });

  final MushafEdition edition;
  final int currentPage;
  final ValueChanged<int> onJumpToPage;
  final VoidCallback onOpenEditions;

  @override
  ConsumerState<_ScannedSettingsSheet> createState() =>
      _ScannedSettingsSheetState();
}

class _ScannedSettingsSheetState extends ConsumerState<_ScannedSettingsSheet> {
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
    final prefs = ref.watch(mushafScannedPrefsProvider);
    final notifier = ref.read(mushafScannedPrefsProvider.notifier);
    final wakelock = ref.watch(quranWakelockProvider);

    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('إعدادات المصحف الورقي', style: theme.textTheme.titleMedium),
            const SizedBox(height: 12),
            Text('فلتر راحة العين', style: theme.textTheme.titleSmall),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final filter in MushafPaperFilter.values)
                  ChoiceChip(
                    label: Text(filter.labelAr),
                    selected: prefs.paperFilter == filter,
                    onSelected: (_) =>
                        unawaited(notifier.setPaperFilter(filter)),
                  ),
              ],
            ),
            const SizedBox(height: 14),
            Text('وضع عرض الصفحات', style: theme.textTheme.titleSmall),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final mode in MushafSpreadMode.values)
                  ChoiceChip(
                    label: Text(mode.labelAr),
                    selected: prefs.spreadMode == mode,
                    onSelected: (_) => unawaited(notifier.setSpreadMode(mode)),
                  ),
              ],
            ),
            const SizedBox(height: 14),
            Text(
              'سطوع القراءة (${(prefs.brightness * 100).round()}%)',
              style: theme.textTheme.titleSmall,
            ),
            Slider(
              value: prefs.brightness,
              min: 0.35,
              onChanged: (v) => unawaited(notifier.setBrightness(v)),
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('إبقاء الشاشة مضاءة أثناء التلاوة'),
              value: wakelock,
              onChanged: (enabled) => unawaited(
                ref
                    .read(quranWakelockProvider.notifier)
                    .setEnabled(enabled: enabled),
              ),
            ),
            const Divider(),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _pageInputController,
                    keyboardType: TextInputType.number,
                    decoration: InputDecoration(
                      labelText:
                          'الانتقال إلى صفحة (1–${widget.edition.totalPages})',
                      border: const OutlineInputBorder(),
                      isDense: true,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                FilledButton(
                  onPressed: () {
                    final parsed = int.tryParse(
                      _pageInputController.text.trim(),
                    );
                    if (parsed != null) {
                      widget.onJumpToPage(parsed);
                    }
                  },
                  child: const Text('انتقال'),
                ),
              ],
            ),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: widget.onOpenEditions,
                icon: const Icon(Icons.auto_stories_outlined),
                label: const Text('تغيير الطبعة أو إدارة التنزيلات'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
