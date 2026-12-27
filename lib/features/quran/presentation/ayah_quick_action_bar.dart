import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';

import '../../../app/router/app_router.dart';
import '../../../app/theme/wird_design_tokens.dart';
import '../../../app/theme/wird_theme.dart';
import '../../../core/providers/core_providers.dart';
import '../../../core/utils/arabic_normalizer.dart';
import '../../../core/widgets/state_views.dart';
import '../../audio_library/data/reciters_catalog_repository.dart';
import '../../audio_library/presentation/audio_library_providers.dart';
import '../../audio_library/presentation/widgets/reciter_avatar.dart';
import '../../mutashabihat/presentation/mutashabihat_sheet.dart';
import '../../recitation_recorder/presentation/recitation_recorder_sheet.dart';
import '../../tadabbur/presentation/tadabbur_editor_sheet.dart';
import '../domain/audio_entities.dart';
import '../domain/quran_entities.dart';
import 'quran_providers.dart';
import 'tafsir_audio_providers.dart';

enum _PickerFilter {
  all('الكل'),
  hafs('حفص'),
  warsh('ورش'),
  verseByVerse('آية بآية'),
  ayatTiming('توقيت دقيق'),
  favorites('المفضلة');

  const _PickerFilter(this.labelAr);
  final String labelAr;
}

/// Opens the searchable hybrid reciter picker inside the Mushaf without leaving
/// reading context. Prioritizes Verse-by-Verse & Ayat Timing reciters at the top
/// and active riwayah (Warsh first in Warsh Mushaf, Hafs first in Hafs Mushaf).
Future<QuranReciter?> showAyahReciterPickerSheet(
  BuildContext context, {
  required QuranRiwayah textRiwayah,
  String? currentReciterId,
}) {
  return showModalBottomSheet<QuranReciter>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    builder: (sheetContext) => SizedBox(
      height: MediaQuery.of(sheetContext).size.height * 0.84,
      child: _AyahReciterPickerBody(
        textRiwayah: textRiwayah,
        currentReciterId: currentReciterId,
      ),
    ),
  );
}

class _AyahReciterPickerBody extends ConsumerStatefulWidget {
  const _AyahReciterPickerBody({
    required this.textRiwayah,
    this.currentReciterId,
  });

  final QuranRiwayah textRiwayah;
  final String? currentReciterId;

  @override
  ConsumerState<_AyahReciterPickerBody> createState() =>
      _AyahReciterPickerBodyState();
}

class _AyahReciterPickerBodyState
    extends ConsumerState<_AyahReciterPickerBody> {
  final TextEditingController _searchController = TextEditingController();
  String _query = '';
  _PickerFilter _filter = _PickerFilter.all;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  List<QuranReciter> _filteredAndSorted(
    List<QuranReciter> catalog,
    Set<String> favorites,
  ) {
    final normQuery = ArabicNormalizer.normalizeForSearch(_query);
    final list = catalog.where((r) {
      if (_filter == _PickerFilter.hafs &&
          r.effectiveRiwayahGroup != ReciterRiwayahGroup.hafs) {
        return false;
      }
      if (_filter == _PickerFilter.warsh &&
          r.effectiveRiwayahGroup != ReciterRiwayahGroup.warsh) {
        return false;
      }
      if (_filter == _PickerFilter.verseByVerse && !r.supportsAyahByAyah) {
        return false;
      }
      if (_filter == _PickerFilter.ayatTiming && !r.supportsAyatTiming) {
        return false;
      }
      if (_filter == _PickerFilter.favorites && !favorites.contains(r.id)) {
        return false;
      }
      if (normQuery.isNotEmpty) {
        final nameNorm = ArabicNormalizer.normalizeForSearch(r.nameAr);
        final styleNorm = ArabicNormalizer.normalizeForSearch(r.styleAr);
        if (!nameNorm.contains(normQuery) && !styleNorm.contains(normQuery)) {
          return false;
        }
      }
      return true;
    }).toList();

    final wantWarsh = widget.textRiwayah == QuranRiwayah.warsh;
    int score(QuranReciter r) {
      var s = 0;
      final isMatchingRiwayah = wantWarsh
          ? r.effectiveRiwayahGroup == ReciterRiwayahGroup.warsh
          : r.effectiveRiwayahGroup == ReciterRiwayahGroup.hafs;
      if (isMatchingRiwayah) {
        s -= 1000;
      }
      if (favorites.contains(r.id)) {
        s -= 200;
      }
      switch (r.ayahPlaybackTier) {
        case AyahPlaybackTier.verseByVerse:
          s -= 100;
        case AyahPlaybackTier.ayatTiming:
          s -= 50;
        case AyahPlaybackTier.fullSurah:
          s += 100;
      }
      return s;
    }

    list.sort((a, b) {
      final cmp = score(a).compareTo(score(b));
      return cmp != 0 ? cmp : a.nameAr.compareTo(b.nameAr);
    });
    return list;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final ext = context.wirdColors;
    final catalogAsync = ref.watch(recitersCatalogProvider);
    final catalog = catalogAsync.asData?.value ?? QuranReciter.activeCatalog;
    final favorites = ref.watch(
      audioLibraryProvider.select((s) => s.favoriteReciterIds),
    );
    final reciters = _filteredAndSorted(catalog, favorites);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 8, 6),
          child: Row(
            children: [
              Icon(
                Icons.record_voice_over_rounded,
                color: theme.colorScheme.primary,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'اختر القارئ لتلاوة الآية',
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
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: TextField(
            controller: _searchController,
            onChanged: (v) => setState(() => _query = v),
            decoration: InputDecoration(
              hintText: 'ابحث باسم القارئ أو الرواية...',
              prefixIcon: const Icon(Icons.search_rounded),
              suffixIcon: _query.isEmpty
                  ? null
                  : IconButton(
                      tooltip: 'مسح',
                      onPressed: () {
                        _searchController.clear();
                        setState(() => _query = '');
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
        const SizedBox(height: 8),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Row(
            children: [
              for (final f in _PickerFilter.values) ...[
                ChoiceChip(
                  label: Text(f.labelAr),
                  selected: _filter == f,
                  visualDensity: VisualDensity.compact,
                  onSelected: (_) => setState(() => _filter = f),
                ),
                const SizedBox(width: 6),
              ],
            ],
          ),
        ),
        const SizedBox(height: 6),
        const Divider(height: 1),
        Expanded(
          child: reciters.isEmpty
              ? const WirdEmptyView(
                  icon: Icons.person_search_rounded,
                  title: 'لا يوجد قارئ مطابق',
                  subtitle: 'جرّب تغيير كلمة البحث أو الفلتر.',
                )
              : ListView.separated(
                  padding: const EdgeInsets.fromLTRB(12, 6, 12, 24),
                  itemCount: reciters.length,
                  separatorBuilder: (_, _) => const Divider(height: 1),
                  itemBuilder: (context, index) {
                    final r = reciters[index];
                    final isSelected = r.id == widget.currentReciterId;
                    final tier = r.ayahPlaybackTier;
                    final badgeColor = switch (tier) {
                      AyahPlaybackTier.verseByVerse =>
                        theme.colorScheme.primary,
                      AyahPlaybackTier.ayatTiming => ext.goldAccent,
                      AyahPlaybackTier.fullSurah =>
                        theme.colorScheme.onSurfaceVariant,
                    };
                    return ListTile(
                      selected: isSelected,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      leading: ReciterAvatar(
                        reciter: r,
                        radius: 20,
                        borderWidth: isSelected ? 2 : 1,
                      ),
                      title: Text(
                        r.nameAr,
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: isSelected
                              ? FontWeight.w700
                              : FontWeight.w600,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      subtitle: Wrap(
                        spacing: 6,
                        runSpacing: 4,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Text(
                            r.effectiveRiwayahGroup.labelAr,
                            style: theme.textTheme.labelSmall,
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 1.5,
                            ),
                            decoration: BoxDecoration(
                              color: badgeColor.withValues(alpha: 0.14),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              tier.labelAr,
                              style: theme.textTheme.labelSmall?.copyWith(
                                color: badgeColor,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ],
                      ),
                      trailing: isSelected
                          ? Icon(
                              Icons.check_circle_rounded,
                              color: theme.colorScheme.primary,
                            )
                          : (favorites.contains(r.id)
                                ? Icon(
                                    Icons.favorite_rounded,
                                    size: 18,
                                    color: theme.colorScheme.error,
                                  )
                                : null),
                      onTap: () => Navigator.of(context).pop(r),
                    );
                  },
                ),
        ),
      ],
    );
  }
}

/// Opens a compact sheet to configure single-ayah repeat count (`1×/3×/5×/∞`)
/// or an ayah range repeat loop (`from..to`) for memorization.
Future<void> showAyahRepeatSheet(
  BuildContext context, {
  required WidgetRef ref,
  required int surahId,
  required String surahNameAr,
  required int currentAyah,
  required int totalAyahs,
  required QuranRiwayah textRiwayah,
}) {
  return showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    useSafeArea: true,
    isScrollControlled: true,
    builder: (sheetContext) => _AyahRepeatSheetBody(
      surahId: surahId,
      surahNameAr: surahNameAr,
      currentAyah: currentAyah,
      totalAyahs: totalAyahs,
      textRiwayah: textRiwayah,
    ),
  );
}

class _AyahRepeatSheetBody extends ConsumerStatefulWidget {
  const _AyahRepeatSheetBody({
    required this.surahId,
    required this.surahNameAr,
    required this.currentAyah,
    required this.totalAyahs,
    required this.textRiwayah,
  });

  final int surahId;
  final String surahNameAr;
  final int currentAyah;
  final int totalAyahs;
  final QuranRiwayah textRiwayah;

  @override
  ConsumerState<_AyahRepeatSheetBody> createState() =>
      _AyahRepeatSheetBodyState();
}

class _AyahRepeatSheetBodyState extends ConsumerState<_AyahRepeatSheetBody> {
  late int _rangeStart;
  late int _rangeEnd;
  AyahRepeatCount _rangeCount = AyahRepeatCount.three;

  @override
  void initState() {
    super.initState();
    _rangeStart = widget.currentAyah.clamp(1, widget.totalAyahs);
    _rangeEnd = (_rangeStart + 2).clamp(_rangeStart, widget.totalAyahs);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final snap = ref.watch(audioSnapshotProvider).asData?.value;
    final handler = ref.read(quranAudioHandlerProvider);
    final selectedReciter = QuranReciter.byId(
      ref.watch(selectedReciterIdProvider),
    );
    final activeCount = snap?.repeatCount ?? AyahRepeatCount.once;
    final activeMode = snap?.repeatMode ?? AudioRepeatMode.off;

    return Padding(
      padding: EdgeInsets.fromLTRB(
        16,
        0,
        16,
        MediaQuery.of(context).viewInsets.bottom + 20,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'تكرار الآية للحفظ',
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 10),
            Text(
              'تكرار الآية الحالية (${widget.currentAyah})',
              style: theme.textTheme.labelLarge,
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final count in AyahRepeatCount.values)
                  ChoiceChip(
                    label: Text(
                      count == AyahRepeatCount.once
                          ? 'مرة واحدة'
                          : 'تكرار ${count.labelAr}',
                    ),
                    selected:
                        (count == AyahRepeatCount.once &&
                            activeMode == AudioRepeatMode.off) ||
                        (activeMode == AudioRepeatMode.ayah &&
                            activeCount == count),
                    onSelected: (_) {
                      unawaited(
                        handler.playFromAyah(
                          reciter: selectedReciter,
                          surahId: widget.surahId,
                          surahNameAr: widget.surahNameAr,
                          totalAyahs: widget.totalAyahs,
                          startAyah: widget.currentAyah,
                          textRiwayah: widget.textRiwayah,
                          repeatMode: count == AyahRepeatCount.once
                              ? AudioRepeatMode.off
                              : AudioRepeatMode.ayah,
                          repeatCount: count,
                        ),
                      );
                      Navigator.of(context).pop();
                    },
                  ),
              ],
            ),
            const SizedBox(height: 16),
            const Divider(),
            const SizedBox(height: 8),
            Text(
              'تكرار نطاق آيات (من $_rangeStart إلى $_rangeEnd)',
              style: theme.textTheme.labelLarge,
            ),
            if (widget.totalAyahs > 1) ...[
              const SizedBox(height: 6),
              RangeSlider(
                values: RangeValues(
                  _rangeStart.toDouble(),
                  _rangeEnd.toDouble(),
                ),
                min: 1,
                max: widget.totalAyahs.toDouble(),
                onChanged: (values) => setState(() {
                  _rangeStart = values.start.round().clamp(
                    1,
                    widget.totalAyahs,
                  );
                  _rangeEnd = values.end.round().clamp(
                    _rangeStart,
                    widget.totalAyahs,
                  );
                }),
              ),
            ],
            const SizedBox(height: 6),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                for (final c in const [
                  AyahRepeatCount.three,
                  AyahRepeatCount.five,
                  AyahRepeatCount.infinite,
                ])
                  ChoiceChip(
                    label: Text(c.labelAr),
                    selected: _rangeCount == c,
                    visualDensity: VisualDensity.compact,
                    onSelected: (_) => setState(() => _rangeCount = c),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            FilledButton.icon(
              onPressed: () {
                unawaited(
                  handler.playFromAyah(
                    reciter: selectedReciter,
                    surahId: widget.surahId,
                    surahNameAr: widget.surahNameAr,
                    totalAyahs: widget.totalAyahs,
                    startAyah: _rangeStart,
                    textRiwayah: widget.textRiwayah,
                    repeatMode: AudioRepeatMode.range,
                    repeatCount: _rangeCount,
                    rangeStartAyah: _rangeStart,
                    rangeEndAyah: _rangeEnd,
                  ),
                );
                Navigator.of(context).pop();
              },
              icon: const Icon(Icons.repeat_rounded),
              label: const Text('تشغيل النطاق المحدد'),
            ),
          ],
        ),
      ),
    );
  }
}

/// Sleek one-handed bottom action bar displayed immediately when an ayah is
/// tapped inside the text or scanned Mushaf reader.
class AyahQuickActionBar extends ConsumerWidget {
  const AyahQuickActionBar({
    super.key,
    required this.ayah,
    required this.totalAyahsInSurah,
    required this.existingBookmark,
    required this.onClose,
    required this.onOpenTafsir,
  });

  final AyahEntry ayah;
  final int totalAyahsInSurah;
  final QuranBookmark? existingBookmark;
  final VoidCallback onClose;
  final VoidCallback onOpenTafsir;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final ext = context.wirdColors;
    final selectedReciterId = ref.watch(selectedReciterIdProvider);
    final reciter = QuranReciter.byId(selectedReciterId);
    final useArabicDigits = ref.watch(
      userPreferencesProvider.select((p) => p.useArabicDigits),
    );
    final ayahLabel = ArabicNormalizer.formatNumber(
      ayah.ayahNumber,
      useArabicDigits: useArabicDigits,
    );
    final tier = reciter.ayahPlaybackTier;

    Future<void> playWithReciter(QuranReciter r) async {
      await ref.read(selectedReciterIdProvider.notifier).select(r.id);
      await ref
          .read(quranAudioHandlerProvider)
          .playFromAyah(
            reciter: r,
            surahId: ayah.surahId,
            surahNameAr: ayah.surahNameAr,
            totalAyahs: totalAyahsInSurah,
            startAyah: ayah.ayahNumber,
            textRiwayah: ayah.riwayah,
            warshHafsRefs: ayah.hafsRefAyahs,
          );
    }

    return Material(
      color: theme.colorScheme.surfaceContainerHigh,
      elevation: 4,
      borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
      child: Container(
        decoration: BoxDecoration(
          borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
          border: Border(
            top: BorderSide(color: ext.goldAccent.withValues(alpha: 0.4)),
          ),
        ),
        padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Icon(
                  Icons.auto_awesome_rounded,
                  size: 16,
                  color: ext.goldAccent,
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    'سورة ${ayah.surahNameAr} • آية $ayahLabel',
                    style: theme.textTheme.labelLarge?.copyWith(
                      fontWeight: FontWeight.w700,
                      fontFeatures: WirdDesignTokens.tabularFigures,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                IconButton(
                  tooltip: 'إغلاق شريط الآية',
                  visualDensity: VisualDensity.compact,
                  onPressed: onClose,
                  icon: const Icon(Icons.close_rounded, size: 18),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                FilledButton.icon(
                  style: FilledButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                  ),
                  onPressed: () => unawaited(playWithReciter(reciter)),
                  icon: const Icon(Icons.play_arrow_rounded, size: 20),
                  label: const Text('استماع'),
                ),
                ActionChip(
                  visualDensity: VisualDensity.compact,
                  avatar: ReciterAvatar(
                    reciter: reciter,
                    radius: 11,
                    borderWidth: 1,
                  ),
                  label: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 165),
                    child: Text(
                      '${reciter.nameAr} • ${tier == AyahPlaybackTier.fullSurah ? 'سورة كاملة' : tier.labelAr}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  onPressed: () async {
                    final picked = await showAyahReciterPickerSheet(
                      context,
                      textRiwayah: ayah.riwayah,
                      currentReciterId: reciter.id,
                    );
                    if (picked != null && context.mounted) {
                      await playWithReciter(picked);
                    }
                  },
                ),
              ],
            ),
            const SizedBox(height: 6),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  _QuickActionChip(
                    icon: Icons.menu_book_outlined,
                    label: 'التفسير',
                    onPressed: onOpenTafsir,
                  ),
                  _QuickActionChip(
                    icon: Icons.repeat_rounded,
                    label: 'التكرار',
                    onPressed: () => unawaited(
                      showAyahRepeatSheet(
                        context,
                        ref: ref,
                        surahId: ayah.surahId,
                        surahNameAr: ayah.surahNameAr,
                        currentAyah: ayah.ayahNumber,
                        totalAyahs: totalAyahsInSurah,
                        textRiwayah: ayah.riwayah,
                      ),
                    ),
                  ),
                  _QuickActionChip(
                    icon: existingBookmark == null
                        ? Icons.bookmark_add_outlined
                        : Icons.bookmark_rounded,
                    label: existingBookmark == null ? 'علامة' : 'إزالة العلامة',
                    onPressed: () async {
                      final actions = ref.read(quranBookmarkActionsProvider);
                      if (existingBookmark != null) {
                        await actions.deleteById(existingBookmark!.id);
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text('تم حذف العلامة المرجعية.'),
                            ),
                          );
                        }
                      } else {
                        await actions.save(
                          surahId: ayah.surahId,
                          ayahNumber: ayah.ayahNumber,
                          pageNumber: ayah.pageNumber,
                          colorHex: BookmarkColorOption.gold.argb,
                        );
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text('تم حفظ العلامة المرجعية.'),
                            ),
                          );
                        }
                      }
                    },
                  ),
                  _QuickActionChip(
                    icon: Icons.edit_note_rounded,
                    label: 'تدبر',
                    onPressed: () =>
                        unawaited(showTadabburEditorSheet(context, ayah: ayah)),
                  ),
                  _QuickActionChip(
                    icon: Icons.compare_arrows_rounded,
                    label: 'المتشابهات',
                    onPressed: () =>
                        unawaited(showMutashabihatSheet(context, ayah)),
                  ),
                  _QuickActionChip(
                    icon: Icons.copy_rounded,
                    label: 'نسخ',
                    onPressed: () async {
                      await Clipboard.setData(
                        ClipboardData(
                          text:
                              '﴿ ${ayah.textUthmani} ﴾ [${ayah.surahNameAr}: ${ayah.ayahNumber}]',
                        ),
                      );
                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text('تم نسخ الآية الكريمة.'),
                          ),
                        );
                      }
                    },
                  ),
                  _QuickActionChip(
                    icon: Icons.share_rounded,
                    label: 'مشاركة',
                    onPressed: () => unawaited(
                      SharePlus.instance.share(
                        ShareParams(
                          text:
                              '﴿ ${ayah.textUthmani} ﴾\n[سورة ${ayah.surahNameAr}: ${ayah.ayahNumber}]',
                        ),
                      ),
                    ),
                  ),
                  _QuickActionChip(
                    icon: Icons.image_outlined,
                    label: 'بطاقة صورة',
                    onPressed: () => context.push(
                      '${AppRoutes.quranShareCard}?surah=${ayah.surahId}&ayah=${ayah.ayahNumber}',
                    ),
                  ),
                  _QuickActionChip(
                    icon: Icons.mic_none_rounded,
                    label: 'تسجيل',
                    onPressed: () => unawaited(
                      showRecitationRecorderSheet(
                        context,
                        surahId: ayah.surahId,
                        surahNameAr: ayah.surahNameAr,
                        ayahNumber: ayah.ayahNumber,
                        pageNumber: ayah.pageNumber,
                        riwayah: ayah.riwayah,
                      ),
                    ),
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

class _QuickActionChip extends StatelessWidget {
  const _QuickActionChip({
    required this.icon,
    required this.label,
    required this.onPressed,
  });

  final IconData icon;
  final String label;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsetsDirectional.only(end: 6),
      child: ActionChip(
        visualDensity: VisualDensity.compact,
        avatar: Icon(icon, size: 16),
        label: Text(label),
        onPressed: onPressed,
      ),
    );
  }
}

/// Compact audio control bar docked inside the Mushaf readers during active
/// recitation playback with live ayah tracking, reciter switch, repeat, & speed.
class MushafAudioBar extends ConsumerWidget {
  const MushafAudioBar({
    super.key,
    required this.textRiwayah,
    this.compact = false,
  });

  final QuranRiwayah textRiwayah;
  final bool compact;

  static const List<double> _speeds = <double>[0.75, 1.0, 1.25, 1.5, 2.0];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final snap = ref.watch(audioSnapshotProvider).asData?.value;
    if (snap == null || !snap.isPlayingQuranAudio) {
      return const SizedBox.shrink();
    }

    final theme = Theme.of(context);
    final ext = context.wirdColors;
    final handler = ref.read(quranAudioHandlerProvider);
    final useArabicDigits = ref.watch(
      userPreferencesProvider.select((p) => p.useArabicDigits),
    );
    final ayahText = ArabicNormalizer.formatNumber(
      snap.ayahNumber,
      useArabicDigits: useArabicDigits,
    );
    final tier = snap.playbackTier;
    final tierColor = switch (tier) {
      AyahPlaybackTier.verseByVerse => theme.colorScheme.primary,
      AyahPlaybackTier.ayatTiming => ext.goldAccent,
      AyahPlaybackTier.fullSurah => theme.colorScheme.onSurfaceVariant,
    };

    final nextSpeed = () {
      final idx = _speeds.indexWhere((s) => (s - snap.speed).abs() < 0.05);
      return _speeds[(idx + 1) % _speeds.length];
    }();

    final repeatLabel = snap.repeatMode == AudioRepeatMode.range
        ? '${snap.rangeStartAyah}-${snap.rangeEndAyah}'
        : (snap.repeatMode == AudioRepeatMode.ayah
              ? snap.repeatCount.labelAr
              : 'تكرار');

    return Material(
      color: theme.colorScheme.surfaceContainerHigh,
      elevation: 3,
      child: Container(
        decoration: BoxDecoration(
          border: Border(
            top: BorderSide(color: ext.goldAccent.withValues(alpha: 0.35)),
          ),
        ),
        padding: const EdgeInsets.fromLTRB(10, 6, 6, 4),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                GestureDetector(
                  onTap: () async {
                    final picked = await showAyahReciterPickerSheet(
                      context,
                      textRiwayah: textRiwayah,
                      currentReciterId: snap.reciter.id,
                    );
                    if (picked != null) {
                      await ref
                          .read(selectedReciterIdProvider.notifier)
                          .select(picked.id);
                      await handler.switchReciterKeepingAyah(
                        picked,
                        textRiwayah: textRiwayah,
                      );
                    }
                  },
                  child: ReciterAvatar(
                    reciter: snap.reciter,
                    radius: 17,
                    borderWidth: 1.4,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        snap.isAyahByAyah
                            ? 'سورة ${snap.surahNameAr} • آية $ayahText'
                            : 'سورة ${snap.surahNameAr}',
                        style: theme.textTheme.labelLarge?.copyWith(
                          fontWeight: FontWeight.w700,
                          fontFeatures: WirdDesignTokens.tabularFigures,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      Wrap(
                        spacing: 6,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Text(
                            snap.reciter.nameAr,
                            style: theme.textTheme.labelSmall,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 5,
                              vertical: 1,
                            ),
                            decoration: BoxDecoration(
                              color: tierColor.withValues(alpha: 0.14),
                              borderRadius: BorderRadius.circular(5),
                            ),
                            child: Text(
                              snap.isPlayingOffline
                                  ? '${tier.labelAr} • محلي'
                                  : tier.labelAr,
                              style: theme.textTheme.labelSmall?.copyWith(
                                color: tierColor,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: 'إغلاق التلاوة',
                  visualDensity: VisualDensity.compact,
                  onPressed: () => unawaited(handler.stop()),
                  icon: const Icon(Icons.close_rounded, size: 18),
                ),
              ],
            ),
            if (snap.timingFallbackNotice != null)
              Padding(
                padding: const EdgeInsets.only(top: 2, bottom: 2),
                child: Text(
                  snap.timingFallbackNotice!,
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: ext.goldAccent,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            if (snap.errorMessage != null)
              Padding(
                padding: const EdgeInsets.only(top: 2, bottom: 2),
                child: Text(
                  snap.errorMessage!,
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: theme.colorScheme.error,
                  ),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  IconButton(
                    tooltip: 'الآية السابقة',
                    visualDensity: VisualDensity.compact,
                    onPressed: snap.isAyahByAyah && snap.ayahNumber > 1
                        ? () => unawaited(handler.skipToPrevious())
                        : null,
                    icon: const Icon(Icons.skip_previous_rounded, size: 22),
                  ),
                  if (snap.isBuffering)
                    const Padding(
                      padding: EdgeInsets.symmetric(horizontal: 10),
                      child: SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      ),
                    )
                  else
                    IconButton(
                      tooltip: snap.isPlaying ? 'إيقاف مؤقت' : 'تشغيل',
                      visualDensity: VisualDensity.compact,
                      onPressed: () => unawaited(
                        snap.isPlaying ? handler.pause() : handler.play(),
                      ),
                      icon: Icon(
                        snap.isPlaying
                            ? Icons.pause_circle_filled_rounded
                            : Icons.play_circle_filled_rounded,
                        size: 30,
                        color: theme.colorScheme.primary,
                      ),
                    ),
                  IconButton(
                    tooltip: 'الآية التالية',
                    visualDensity: VisualDensity.compact,
                    onPressed:
                        snap.isAyahByAyah && snap.ayahNumber < snap.totalAyahs
                        ? () => unawaited(handler.skipToNext())
                        : null,
                    icon: const Icon(Icons.skip_next_rounded, size: 22),
                  ),
                  const SizedBox(width: 4),
                  ActionChip(
                    visualDensity: VisualDensity.compact,
                    avatar: const Icon(Icons.repeat_rounded, size: 15),
                    label: Text(repeatLabel),
                    onPressed: () => unawaited(
                      showAyahRepeatSheet(
                        context,
                        ref: ref,
                        surahId: snap.surahId,
                        surahNameAr: snap.surahNameAr,
                        currentAyah: snap.ayahNumber,
                        totalAyahs: snap.totalAyahs,
                        textRiwayah: textRiwayah,
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  ActionChip(
                    visualDensity: VisualDensity.compact,
                    label: Text(
                      '${snap.speed.toStringAsFixed(snap.speed == snap.speed.roundToDouble() ? 0 : 2)}×',
                      style: const TextStyle(
                        fontFeatures: WirdDesignTokens.tabularFigures,
                      ),
                    ),
                    onPressed: () =>
                        unawaited(handler.setPlaybackSpeed(nextSpeed)),
                  ),
                  const SizedBox(width: 6),
                  ActionChip(
                    visualDensity: VisualDensity.compact,
                    avatar: const Icon(Icons.swap_horiz_rounded, size: 15),
                    label: const Text('تغيير القارئ'),
                    onPressed: () async {
                      final picked = await showAyahReciterPickerSheet(
                        context,
                        textRiwayah: textRiwayah,
                        currentReciterId: snap.reciter.id,
                      );
                      if (picked != null) {
                        await ref
                            .read(selectedReciterIdProvider.notifier)
                            .select(picked.id);
                        await handler.switchReciterKeepingAyah(
                          picked,
                          textRiwayah: textRiwayah,
                        );
                      }
                    },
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
