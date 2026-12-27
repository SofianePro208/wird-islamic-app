import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/router/app_router.dart';
import '../../../app/theme/wird_theme.dart';
import '../../../core/providers/core_providers.dart';
import '../../../core/utils/arabic_normalizer.dart';
import '../../../core/widgets/islamic_pattern_painter.dart';
import '../../quran/domain/audio_entities.dart';
import '../../quran/domain/quran_entities.dart';
import '../../quran/presentation/quran_providers.dart';
import '../../quran/presentation/tafsir_audio_providers.dart';
import '../domain/audio_library_entities.dart';
import 'audio_library_providers.dart';
import 'widgets/reciter_avatar.dart';

/// Reciter detail page featuring full-Mushaf play/shuffle/download actions,
/// multi-select batch enqueueing, resume indicators, and playlist actions.
class ReciterDetailScreen extends ConsumerStatefulWidget {
  const ReciterDetailScreen({super.key, required this.reciterId});

  final String reciterId;

  @override
  ConsumerState<ReciterDetailScreen> createState() =>
      _ReciterDetailScreenState();
}

class _ReciterDetailScreenState extends ConsumerState<ReciterDetailScreen> {
  final TextEditingController _filterController = TextEditingController();
  String _query = '';
  bool _multiSelectMode = false;
  final Set<int> _selectedSurahs = <int>{};

  @override
  void dispose() {
    _filterController.dispose();
    super.dispose();
  }

  String _fmtDuration(int ms) {
    final d = Duration(milliseconds: ms.clamp(0, 1 << 30));
    final h = d.inHours;
    final m = (d.inMinutes % 60).toString().padLeft(2, '0');
    final s = (d.inSeconds % 60).toString().padLeft(2, '0');
    return h > 0 ? '$h:$m:$s' : '$m:$s';
  }

  Future<void> _showAddToPlaylistSheet(
    BuildContext context,
    AudioTrackRef track,
  ) async {
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (sheetContext) => Consumer(
        builder: (context, ref, _) {
          final playlists = ref.watch(audioLibraryProvider).playlists;
          return SafeArea(
            child: ListView(
              shrinkWrap: true,
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
              children: [
                Text(
                  'إضافة سورة ${track.surahNameAr} إلى قائمة',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 8),
                for (final pl in playlists)
                  Builder(
                    builder: (context) {
                      final included = pl.tracks.contains(track);
                      return ListTile(
                        leading: Icon(
                          included
                              ? Icons.check_circle_rounded
                              : Icons.playlist_add_rounded,
                          color: included
                              ? Theme.of(context).colorScheme.primary
                              : null,
                        ),
                        title: Text(pl.nameAr),
                        subtitle: Text('${pl.tracks.length} تلاوة'),
                        onTap: () async {
                          final added = await ref
                              .read(audioLibraryProvider.notifier)
                              .toggleTrackInPlaylist(
                                playlistId: pl.id,
                                track: track,
                              );
                          if (sheetContext.mounted) {
                            Navigator.of(sheetContext).pop();
                          }
                          if (context.mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text(
                                  added
                                      ? 'أُضيفت إلى «${pl.nameAr}».'
                                      : 'أُزيلت من «${pl.nameAr}».',
                                ),
                              ),
                            );
                          }
                        },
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

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final ext = context.wirdColors;
    final reciter = QuranReciter.byId(widget.reciterId);
    final surahs =
        ref.watch(surahsProvider).asData?.value ?? const <SurahInfo>[];
    final libState = ref.watch(audioLibraryProvider);
    final isFav = libState.favoriteReciterIds.contains(reciter.id);
    final downloadedSet =
        (ref.watch(downloadedSurahsProvider).asData?.value ??
                const <DownloadedSurahAudio>[])
            .where((item) => item.reciterId == reciter.id)
            .map((item) => item.surahId)
            .toSet();
    final queue = ref.watch(mp3DownloadQueueProvider);
    final useArabicDigits = ref.watch(
      userPreferencesProvider.select((p) => p.useArabicDigits),
    );

    final availableList = surahs
        .where((s) => reciter.hasSurah(s.id))
        .toList(growable: false);
    final normQuery = ArabicNormalizer.normalizeForSearch(_query);
    final displayed = normQuery.isEmpty
        ? availableList
        : availableList
              .where(
                (s) =>
                    ArabicNormalizer.normalizeForSearch(s.nameAr)
                        .contains(normQuery) ||
                    s.id.toString() == normQuery,
              )
              .toList(growable: false);

    final handler = ref.read(quranAudioHandlerProvider);
    final queueNotifier = ref.read(mp3DownloadQueueProvider.notifier);

    void playAll({bool shuffle = false, int startIndex = 0}) {
      if (availableList.isEmpty) {
        return;
      }
      final tracks = availableList
          .map(
            (s) => (
              reciterId: reciter.id,
              surahId: s.id,
              surahNameAr: s.nameAr,
              totalAyahs: s.ayahCount,
            ),
          )
          .toList(growable: false);
      unawaited(
        handler.playSurahQueue(
          tracks: tracks,
          initialIndex: startIndex,
          shuffle: shuffle,
        ),
      );
      unawaited(
        ref.read(selectedReciterIdProvider.notifier).select(reciter.id),
      );
      context.push(AppRoutes.quranPlayer);
    }

    return Scaffold(
      appBar: AppBar(
        title: Text(reciter.nameAr),
        actions: [
          IconButton(
            tooltip: _multiSelectMode
                ? 'إنهاء التحديد'
                : 'تحديد عدة سور للتحميل',
            onPressed: () => setState(() {
              _multiSelectMode = !_multiSelectMode;
              _selectedSurahs.clear();
            }),
            icon: Icon(
              _multiSelectMode
                  ? Icons.check_box_rounded
                  : Icons.library_add_check_outlined,
            ),
          ),
          IconButton(
            tooltip: isFav ? 'إزالة من المفضلة' : 'إضافة للمفضلة',
            onPressed: () => unawaited(
              ref
                  .read(audioLibraryProvider.notifier)
                  .toggleFavoriteReciter(reciter.id),
            ),
            icon: Icon(
              isFav ? Icons.favorite_rounded : Icons.favorite_border_rounded,
              color: isFav ? theme.colorScheme.error : null,
            ),
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 8),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(20),
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [ext.heroGradientStart, ext.heroGradientEnd],
                    begin: Alignment.topRight,
                    end: Alignment.bottomLeft,
                  ),
                ),
                child: Stack(
                  children: [
                    Positioned.fill(
                      child: CustomPaint(
                        painter: IslamicPatternPainter(
                          color: Colors.white.withValues(alpha: 0.04),
                          cellSize: 52,
                        ),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        children: [
                          Row(
                            children: [
                              ReciterAvatar(reciter: reciter, radius: 34),
                              const SizedBox(width: 14),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      reciter.nameAr,
                                      style: theme.textTheme.titleMedium
                                          ?.copyWith(
                                            color: Colors.white,
                                            fontWeight: FontWeight.w700,
                                          ),
                                    ),
                                    const SizedBox(height: 3),
                                    Text(
                                      '${reciter.styleAr}${reciter.countryAr.isNotEmpty ? ' • ${reciter.countryAr}' : ''}',
                                      style: theme.textTheme.bodySmall
                                          ?.copyWith(color: Colors.white70),
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      '${ArabicNormalizer.formatNumber(reciter.availableSurahCount, useArabicDigits: useArabicDigits)} سورة متاحة • محمّل ${ArabicNormalizer.formatNumber(downloadedSet.length, useArabicDigits: useArabicDigits)}',
                                      style: theme.textTheme.labelSmall
                                          ?.copyWith(
                                            color: const Color(0xFFF3D58D),
                                          ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            alignment: WrapAlignment.center,
                            children: [
                              FilledButton.icon(
                                style: FilledButton.styleFrom(
                                  backgroundColor: Colors.white,
                                  foregroundColor: ext.heroGradientStart,
                                ),
                                onPressed: () => playAll(),
                                icon: const Icon(Icons.play_arrow_rounded),
                                label: const Text('تشغيل الكل'),
                              ),
                              OutlinedButton.icon(
                                style: OutlinedButton.styleFrom(
                                  foregroundColor: Colors.white,
                                  side: const BorderSide(color: Colors.white54),
                                ),
                                onPressed: () => playAll(shuffle: true),
                                icon: const Icon(Icons.shuffle_rounded),
                                label: const Text('عشوائي'),
                              ),
                              OutlinedButton.icon(
                                style: OutlinedButton.styleFrom(
                                  foregroundColor: Colors.white,
                                  side: const BorderSide(color: Colors.white54),
                                ),
                                onPressed: () {
                                  final batch = availableList
                                      .where(
                                        (s) => !downloadedSet.contains(s.id),
                                      )
                                      .map((s) => (id: s.id, nameAr: s.nameAr))
                                      .toList(growable: false);
                                  queueNotifier.enqueueSurahs(
                                    reciter: reciter,
                                    surahs: batch,
                                  );
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(
                                      content: Text(
                                        batch.isEmpty
                                            ? 'جميع السور محمّلة مسبقاً!'
                                            : 'أُضيفت ${batch.length} سورة إلى طابور التحميل.',
                                      ),
                                    ),
                                  );
                                },
                                icon: const Icon(Icons.download_rounded),
                                label: const Text('تحميل المصحف'),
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
          if (_multiSelectMode && _selectedSurahs.isNotEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
              child: SizedBox(
                width: double.infinity,
                child: FilledButton.tonalIcon(
                  onPressed: () {
                    final batch = availableList
                        .where((s) => _selectedSurahs.contains(s.id))
                        .map((s) => (id: s.id, nameAr: s.nameAr))
                        .toList(growable: false);
                    queueNotifier.enqueueSurahs(
                      reciter: reciter,
                      surahs: batch,
                    );
                    setState(() {
                      _multiSelectMode = false;
                      _selectedSurahs.clear();
                    });
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(
                          'تمت إضافة ${batch.length} سورة إلى طابور التحميل.',
                        ),
                      ),
                    );
                  },
                  icon: const Icon(Icons.download_for_offline_rounded),
                  label: Text('تحميل المحدد (${_selectedSurahs.length})'),
                ),
              ),
            ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 6),
            child: TextField(
              controller: _filterController,
              onChanged: (q) => setState(() => _query = q),
              decoration: InputDecoration(
                hintText: 'ابحث باسم السورة أو رقمها...',
                prefixIcon: const Icon(Icons.search_rounded),
                isDense: true,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
            ),
          ),
          Expanded(
            child: ListView.separated(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
              itemCount: displayed.length,
              separatorBuilder: (context, index) => const SizedBox(height: 6),
              itemBuilder: (context, index) {
                final surah = displayed[index];
                final isDownloaded = downloadedSet.contains(surah.id);
                final qItem = queue.itemFor(reciter.id, surah.id);
                final resume = libState.resumeFor(reciter.id, surah.id);
                final trackRef = AudioTrackRef(
                  reciterId: reciter.id,
                  surahId: surah.id,
                  surahNameAr: surah.nameAr,
                  totalAyahs: surah.ayahCount,
                );
                final selected = _selectedSurahs.contains(surah.id);

                return Card(
                  child: ListTile(
                    leading: _multiSelectMode
                        ? Checkbox(
                            value: selected,
                            onChanged: (val) => setState(() {
                              if (val == true) {
                                _selectedSurahs.add(surah.id);
                              } else {
                                _selectedSurahs.remove(surah.id);
                              }
                            }),
                          )
                        : CircleAvatar(
                            radius: 18,
                            backgroundColor: ext.subtleBadgeSurface,
                            child: Text(
                              ArabicNormalizer.formatNumber(
                                surah.id,
                                useArabicDigits: useArabicDigits,
                              ),
                              style: theme.textTheme.labelMedium?.copyWith(
                                color: theme.colorScheme.primary,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                    title: Text('سورة ${surah.nameAr}'),
                    subtitle: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          resume != null
                              ? 'استكمال من ${_fmtDuration(resume.positionMs)}'
                              : '${ArabicNormalizer.formatNumber(surah.ayahCount, useArabicDigits: useArabicDigits)} آية',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: resume != null
                                ? theme.colorScheme.primary
                                : null,
                          ),
                        ),
                        if (qItem?.status == Mp3QueueItemStatus.downloading)
                          Padding(
                            padding: const EdgeInsets.only(top: 4),
                            child: LinearProgressIndicator(
                              value: qItem!.progress,
                            ),
                          ),
                      ],
                    ),
                    onTap: () {
                      if (_multiSelectMode) {
                        setState(() {
                          if (!selected) {
                            _selectedSurahs.add(surah.id);
                          } else {
                            _selectedSurahs.remove(surah.id);
                          }
                        });
                        return;
                      }
                      unawaited(
                        ref
                            .read(selectedReciterIdProvider.notifier)
                            .select(reciter.id),
                      );
                      unawaited(
                        handler.playSurah(
                          reciter: reciter,
                          surahId: surah.id,
                          surahNameAr: surah.nameAr,
                          totalAyahs: surah.ayahCount,
                          forceFullSurah: true,
                          initialPosition: resume != null
                              ? Duration(milliseconds: resume.positionMs)
                              : Duration.zero,
                        ),
                      );
                      context.push(AppRoutes.quranPlayer);
                    },
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton(
                          tooltip: 'إضافة إلى قائمة تشغيل',
                          onPressed: () => unawaited(
                            _showAddToPlaylistSheet(context, trackRef),
                          ),
                          icon: const Icon(
                            Icons.playlist_add_rounded,
                            size: 20,
                          ),
                        ),
                        if (isDownloaded)
                          Icon(
                            Icons.offline_pin_rounded,
                            color: theme.colorScheme.primary,
                            size: 22,
                          )
                        else if (qItem?.status == Mp3QueueItemStatus.queued ||
                            qItem?.status == Mp3QueueItemStatus.downloading)
                          const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        else
                          IconButton(
                            tooltip: 'تحميل السورة',
                            onPressed: () {
                              queueNotifier.enqueueSurahs(
                                reciter: reciter,
                                surahs: [(id: surah.id, nameAr: surah.nameAr)],
                              );
                            },
                            icon: const Icon(Icons.download_rounded, size: 20),
                          ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
