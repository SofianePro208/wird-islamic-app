import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/router/app_router.dart';
import '../../../app/theme/wird_design_tokens.dart';
import '../../../app/theme/wird_theme.dart';
import '../../../core/providers/core_providers.dart';
import '../../../core/utils/arabic_normalizer.dart';
import '../../../core/widgets/state_views.dart';
import '../../quran/domain/audio_entities.dart';
import '../../quran/presentation/quran_mini_player.dart';
import '../../quran/presentation/tafsir_audio_providers.dart';
import '../data/reciters_catalog_repository.dart';
import '../domain/audio_library_entities.dart';
import 'audio_library_providers.dart';
import 'widgets/reciter_avatar.dart';

/// Comprehensive MP3 Quran Audio Library powered offline-first by the full
/// MP3Quran API v3 catalog (303+ moshafs across Hafs, Warsh, Qalun, Duri,
/// Shu'bah, Khalaf, Susi, etc.) with live atomic refresh, instant search,
/// custom playlists, and sequential download queue.
class AudioLibraryScreen extends ConsumerStatefulWidget {
  const AudioLibraryScreen({super.key, this.initialTab = 0});

  final int initialTab;

  @override
  ConsumerState<AudioLibraryScreen> createState() => _AudioLibraryScreenState();
}

class _AudioLibraryScreenState extends ConsumerState<AudioLibraryScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';
  ReciterRiwayahFilter _riwayahFilter = ReciterRiwayahFilter.all;
  ReciterStyleFilter _styleFilter = ReciterStyleFilter.all;
  bool _completeOnly = false;
  bool _favoritesOnly = false;
  bool _isRefreshing = false;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(
      length: 3,
      vsync: this,
      initialIndex: widget.initialTab.clamp(0, 2),
    );
  }

  @override
  void dispose() {
    _tabController.dispose();
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _refreshReciters() async {
    if (_isRefreshing) {
      return;
    }
    setState(() => _isRefreshing = true);
    final res = await ref
        .read(recitersCatalogProvider.notifier)
        .refreshFromApi();
    if (!mounted) {
      return;
    }
    setState(() => _isRefreshing = false);
    res.when(
      success: (count) => ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'تم تحديث قائمة القراء بنجاح ($count مصحفاً متاحاً دون المساس بالمفضلة أو التحميلات).',
          ),
        ),
      ),
      failure: (f) =>
          ScaffoldMessenger.of(context)
              .showSnackBar(SnackBar(content: Text(f.message))),
    );
  }

  @override
  Widget build(BuildContext context) {
    final queue = ref.watch(mp3DownloadQueueProvider);
    final pendingBadge = queue.pendingCount;
    final reciters =
        ref.watch(recitersCatalogProvider).asData?.value ??
        QuranReciter.activeCatalog;

    return Scaffold(
      appBar: AppBar(
        title: const Text('مكتبة القرآن الصوتي'),
        actions: [
          IconButton(
            tooltip: 'تحديث قائمة القراء',
            onPressed: _isRefreshing
                ? null
                : () => unawaited(_refreshReciters()),
            icon: _isRefreshing
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.refresh_rounded),
          ),
          IconButton(
            tooltip: 'مشغل التلاوة',
            onPressed: () => context.push(AppRoutes.quranPlayer),
            icon: const Icon(Icons.headphones_rounded),
          ),
        ],
        bottom: TabBar(
          controller: _tabController,
          tabs: [
            Tab(text: 'القراء (${reciters.length})'),
            const Tab(text: 'القوائم'),
            Tab(
              text: pendingBadge > 0
                  ? 'التنزيلات ($pendingBadge)'
                  : 'التنزيلات',
            ),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabController,
        children: [
          _RecitersTab(
            reciters: reciters,
            searchController: _searchController,
            query: _searchQuery,
            riwayahFilter: _riwayahFilter,
            styleFilter: _styleFilter,
            completeOnly: _completeOnly,
            favoritesOnly: _favoritesOnly,
            onQueryChanged: (q) => setState(() => _searchQuery = q),
            onRiwayahChanged: (f) => setState(() => _riwayahFilter = f),
            onStyleChanged: (f) => setState(() => _styleFilter = f),
            onCompleteToggled: (v) => setState(() => _completeOnly = v),
            onFavoritesToggled: (v) => setState(() => _favoritesOnly = v),
          ),
          const _PlaylistsTab(),
          const _DownloadQueueTab(),
        ],
      ),
    );
  }
}

class _RecitersTab extends ConsumerWidget {
  const _RecitersTab({
    required this.reciters,
    required this.searchController,
    required this.query,
    required this.riwayahFilter,
    required this.styleFilter,
    required this.completeOnly,
    required this.favoritesOnly,
    required this.onQueryChanged,
    required this.onRiwayahChanged,
    required this.onStyleChanged,
    required this.onCompleteToggled,
    required this.onFavoritesToggled,
  });

  final List<QuranReciter> reciters;
  final TextEditingController searchController;
  final String query;
  final ReciterRiwayahFilter riwayahFilter;
  final ReciterStyleFilter styleFilter;
  final bool completeOnly;
  final bool favoritesOnly;
  final ValueChanged<String> onQueryChanged;
  final ValueChanged<ReciterRiwayahFilter> onRiwayahChanged;
  final ValueChanged<ReciterStyleFilter> onStyleChanged;
  final ValueChanged<bool> onCompleteToggled;
  final ValueChanged<bool> onFavoritesToggled;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final ext = context.wirdColors;
    final libState = ref.watch(audioLibraryProvider);
    final downloads =
        ref.watch(downloadedSurahsProvider).asData?.value ??
        const <DownloadedSurahAudio>[];
    final useArabicDigits = ref.watch(
      userPreferencesProvider.select((p) => p.useArabicDigits),
    );

    final offlineCounts = <String, int>{};
    for (final item in downloads) {
      offlineCounts[item.reciterId] = (offlineCounts[item.reciterId] ?? 0) + 1;
    }

    final filtered = filterReciters(
      reciters: reciters,
      riwayahFilter: riwayahFilter,
      styleFilter: styleFilter,
      completeOnly: completeOnly,
      favoritesOnly: favoritesOnly,
      favoriteIds: libState.favoriteReciterIds,
      query: query,
    );

    final activeFilterCount =
        (riwayahFilter != ReciterRiwayahFilter.all ? 1 : 0) +
        (styleFilter != ReciterStyleFilter.all ? 1 : 0) +
        (completeOnly ? 1 : 0) +
        (favoritesOnly ? 1 : 0);
    final miniPlayerPad = ref.watch(miniPlayerBottomPaddingProvider);

    Future<void> openFilterSheet() async {
      await showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(
            top: Radius.circular(WirdDesignTokens.sheetRadius),
          ),
        ),
        builder: (sheetCtx) {
          var tempRiwayah = riwayahFilter;
          var tempStyle = styleFilter;
          var tempComplete = completeOnly;
          var tempFav = favoritesOnly;
          return StatefulBuilder(
            builder: (context, setSheetState) {
              return SafeArea(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              'تصفية القراء',
                              style: theme.textTheme.titleMedium?.copyWith(
                                fontWeight: FontWeight.w700,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          const SizedBox(width: 8),
                          TextButton(
                            onPressed: () {
                              setSheetState(() {
                                tempRiwayah = ReciterRiwayahFilter.all;
                                tempStyle = ReciterStyleFilter.all;
                                tempComplete = false;
                                tempFav = false;
                              });
                              onRiwayahChanged(ReciterRiwayahFilter.all);
                              onStyleChanged(ReciterStyleFilter.all);
                              onCompleteToggled(false);
                              onFavoritesToggled(false);
                            },
                            child: const Text('إعادة ضبط'),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Text('الرواية', style: theme.textTheme.labelLarge),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          for (final f in ReciterRiwayahFilter.values)
                            ChoiceChip(
                              label: Text(f.labelAr),
                              selected: tempRiwayah == f,
                              onSelected: (_) {
                                setSheetState(() => tempRiwayah = f);
                                onRiwayahChanged(f);
                              },
                            ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      Text('الأسلوب', style: theme.textTheme.labelLarge),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          for (final s in ReciterStyleFilter.values)
                            ChoiceChip(
                              label: Text(s.labelAr),
                              selected: tempStyle == s,
                              onSelected: (_) {
                                setSheetState(() => tempStyle = s);
                                onStyleChanged(s);
                              },
                            ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        title: const Text('مصاحف كاملة فقط (114 سورة)'),
                        value: tempComplete,
                        onChanged: (v) {
                          setSheetState(() => tempComplete = v);
                          onCompleteToggled(v);
                        },
                      ),
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        title: const Text('المفضلة فقط'),
                        value: tempFav,
                        onChanged: (v) {
                          setSheetState(() => tempFav = v);
                          onFavoritesToggled(v);
                        },
                      ),
                      const SizedBox(height: 8),
                      SizedBox(
                        width: double.infinity,
                        child: FilledButton(
                          onPressed: () => Navigator.of(sheetCtx).pop(),
                          child: const Text('تطبيق'),
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          );
        },
      );
    }

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
          child: Row(
            children: [
              Expanded(
                child: TextField(
                  controller: searchController,
                  onChanged: onQueryChanged,
                  decoration: InputDecoration(
                    hintText: 'ابحث باسم القارئ أو الرواية...',
                    prefixIcon: const Icon(Icons.search_rounded),
                    suffixIcon: query.isEmpty
                        ? null
                        : IconButton(
                            tooltip: 'مسح البحث',
                            onPressed: () {
                              searchController.clear();
                              onQueryChanged('');
                            },
                            icon: const Icon(Icons.clear_rounded),
                          ),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                    isDense: true,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Badge(
                isLabelVisible: activeFilterCount > 0,
                label: Text('$activeFilterCount'),
                child: IconButton.filledTonal(
                  tooltip: 'تصفية القراء',
                  onPressed: () => unawaited(openFilterSheet()),
                  icon: const Icon(Icons.tune_rounded),
                ),
              ),
            ],
          ),
        ),
        SizedBox(
          height: 44,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            children: [
              for (final f in ReciterRiwayahFilter.values) ...[
                ChoiceChip(
                  visualDensity: VisualDensity.compact,
                  label: Text(f.labelAr),
                  selected: riwayahFilter == f,
                  onSelected: (_) => onRiwayahChanged(f),
                ),
                const SizedBox(width: 6),
              ],
              FilterChip(
                visualDensity: VisualDensity.compact,
                label: const Text('مصحف كامل'),
                selected: completeOnly,
                onSelected: onCompleteToggled,
              ),
              const SizedBox(width: 6),
              for (final s in ReciterStyleFilter.values.skip(1)) ...[
                ChoiceChip(
                  visualDensity: VisualDensity.compact,
                  label: Text(s.labelAr),
                  selected: styleFilter == s,
                  onSelected: (selected) =>
                      onStyleChanged(selected ? s : ReciterStyleFilter.all),
                ),
                const SizedBox(width: 6),
              ],
              FilterChip(
                visualDensity: VisualDensity.compact,
                avatar: Icon(
                  favoritesOnly
                      ? Icons.favorite_rounded
                      : Icons.favorite_border_rounded,
                  size: 16,
                ),
                label: const Text('المفضلة'),
                selected: favoritesOnly,
                onSelected: onFavoritesToggled,
              ),
            ],
          ),
        ),
        const SizedBox(height: 6),
        Expanded(
          child: filtered.isEmpty
              ? EmptyStateWidget(
                  icon: Icons.record_voice_over_outlined,
                  title: 'لا توجد نتائج مطابقة',
                  subtitle: favoritesOnly
                      ? 'أضف قراءك المفضلين بالنقر على أيقونة القلب.'
                      : 'جرّب تغيير البحث أو إزالة بعض الفلاتر.',
                )
              : ListView.separated(
                  padding: EdgeInsets.fromLTRB(16, 4, 16, 28 + miniPlayerPad),
                  itemCount: filtered.length,
                  separatorBuilder: (context, index) =>
                      const SizedBox(height: 10),
                  itemBuilder: (context, index) {
                    final reciter = filtered[index];
                    final isFav = libState.favoriteReciterIds.contains(
                      reciter.id,
                    );
                    final offlineCount = offlineCounts[reciter.id] ?? 0;
                    final totalText = ArabicNormalizer.formatNumber(
                      reciter.availableSurahCount,
                      useArabicDigits: useArabicDigits,
                    );
                    final badgeLabel = reciter.hasFullMushaf
                        ? 'مصحف كامل ($totalText سورة)'
                        : '$totalText سورة';

                    return Card(
                      child: InkWell(
                        borderRadius: BorderRadius.circular(18),
                        onTap: () => context.push(
                          '${AppRoutes.audioLibrary}/reciter/${reciter.id}',
                        ),
                        child: Padding(
                          padding: const EdgeInsets.all(12),
                          child: Row(
                            children: [
                              ReciterAvatar(reciter: reciter, radius: 28),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      reciter.nameAr,
                                      style: theme.textTheme.titleSmall,
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                    const SizedBox(height: 3),
                                    Wrap(
                                      spacing: 6,
                                      runSpacing: 4,
                                      crossAxisAlignment:
                                          WrapCrossAlignment.center,
                                      children: [
                                        Text(
                                          reciter.styleAr,
                                          style: theme.textTheme.bodySmall,
                                        ),
                                        if (reciter.countryAr.isNotEmpty)
                                          Text(
                                            '• ${reciter.countryAr}',
                                            style: theme.textTheme.bodySmall,
                                          ),
                                      ],
                                    ),
                                    const SizedBox(height: 4),
                                    Wrap(
                                      spacing: 6,
                                      runSpacing: 4,
                                      children: [
                                        _TinyPill(
                                          label: badgeLabel,
                                          color: ext.subtleBadgeSurface,
                                          textColor: theme.colorScheme.primary,
                                        ),
                                        if (reciter.supportsAyahByAyah)
                                          _TinyPill(
                                            label: 'آية بآية',
                                            color: ext.goldContainer,
                                            textColor: ext.goldAccent,
                                          ),
                                        if (offlineCount > 0)
                                          _TinyPill(
                                            label:
                                                'محمّل: ${ArabicNormalizer.formatNumber(offlineCount, useArabicDigits: useArabicDigits)}',
                                            color: theme
                                                .colorScheme
                                                .primaryContainer,
                                            textColor: theme
                                                .colorScheme
                                                .onPrimaryContainer,
                                          ),
                                      ],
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
                                      .read(audioLibraryProvider.notifier)
                                      .toggleFavoriteReciter(reciter.id),
                                ),
                                icon: Icon(
                                  isFav
                                      ? Icons.favorite_rounded
                                      : Icons.favorite_border_rounded,
                                  color: isFav
                                      ? theme.colorScheme.error
                                      : theme.colorScheme.onSurfaceVariant,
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
  }
}

class _PlaylistsTab extends ConsumerWidget {
  const _PlaylistsTab();

  Future<void> _promptCreatePlaylist(
    BuildContext context,
    WidgetRef ref,
  ) async {
    final controller = TextEditingController();
    final name = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('قائمة تشغيل جديدة'),
        content: TextField(
          controller: controller,
          autofocus: true,
          decoration: const InputDecoration(
            hintText: 'مثال: سور الصباح أو مراجعة جزء عم',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('إلغاء'),
          ),
          FilledButton(
            onPressed: () =>
                Navigator.of(dialogContext).pop(controller.text.trim()),
            child: const Text('إنشاء'),
          ),
        ],
      ),
    );
    controller.dispose();
    if (name != null && name.isNotEmpty) {
      await ref.read(audioLibraryProvider.notifier).createPlaylist(name);
    }
  }

  Future<void> _promptRenamePlaylist(
    BuildContext context,
    WidgetRef ref,
    AudioPlaylist playlist,
  ) async {
    final controller = TextEditingController(text: playlist.nameAr);
    final name = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('إعادة تسمية القائمة'),
        content: TextField(controller: controller, autofocus: true),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('إلغاء'),
          ),
          FilledButton(
            onPressed: () =>
                Navigator.of(dialogContext).pop(controller.text.trim()),
            child: const Text('حفظ'),
          ),
        ],
      ),
    );
    controller.dispose();
    if (name != null && name.isNotEmpty) {
      await ref
          .read(audioLibraryProvider.notifier)
          .renamePlaylist(playlist.id, name);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final playlists = ref.watch(audioLibraryProvider).playlists;
    final handler = ref.read(quranAudioHandlerProvider);

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
      children: [
        SizedBox(
          width: double.infinity,
          child: FilledButton.icon(
            onPressed: () => unawaited(_promptCreatePlaylist(context, ref)),
            icon: const Icon(Icons.playlist_add_rounded),
            label: const Text('إنشاء قائمة تشغيل جديدة'),
          ),
        ),
        const SizedBox(height: 14),
        for (final pl in playlists) ...[
          Card(
            child: ExpansionTile(
              leading: Icon(
                pl.id == AudioPlaylist.favoritesPlaylistId
                    ? Icons.favorite_rounded
                    : pl.id == AudioPlaylist.sleepPlaylistId
                    ? Icons.bedtime_rounded
                    : Icons.queue_music_rounded,
                color: theme.colorScheme.primary,
              ),
              title: Text(pl.nameAr, style: theme.textTheme.titleSmall),
              subtitle: Text(
                '${pl.tracks.length} تلاوة',
                style: theme.textTheme.bodySmall,
              ),
              trailing: pl.isSystem
                  ? null
                  : PopupMenuButton<String>(
                      onSelected: (action) {
                        if (action == 'rename') {
                          unawaited(_promptRenamePlaylist(context, ref, pl));
                        } else if (action == 'delete') {
                          unawaited(
                            ref
                                .read(audioLibraryProvider.notifier)
                                .deletePlaylist(pl.id),
                          );
                        }
                      },
                      itemBuilder: (context) => const [
                        PopupMenuItem(
                          value: 'rename',
                          child: Text('إعادة تسمية'),
                        ),
                        PopupMenuItem(value: 'delete', child: Text('حذف')),
                      ],
                    ),
              children: [
                if (pl.tracks.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
                    child: Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        FilledButton.tonalIcon(
                          onPressed: () {
                            final queue = pl.tracks
                                .map(
                                  (t) => (
                                    reciterId: t.reciterId,
                                    surahId: t.surahId,
                                    surahNameAr: t.surahNameAr,
                                    totalAyahs: t.totalAyahs,
                                  ),
                                )
                                .toList(growable: false);
                            unawaited(handler.playSurahQueue(tracks: queue));
                            context.push(AppRoutes.quranPlayer);
                          },
                          icon: const Icon(Icons.play_arrow_rounded, size: 18),
                          label: const Text('تشغيل الكل'),
                        ),
                        OutlinedButton.icon(
                          onPressed: () {
                            final queue = pl.tracks
                                .map(
                                  (t) => (
                                    reciterId: t.reciterId,
                                    surahId: t.surahId,
                                    surahNameAr: t.surahNameAr,
                                    totalAyahs: t.totalAyahs,
                                  ),
                                )
                                .toList(growable: false);
                            unawaited(
                              handler.playSurahQueue(
                                tracks: queue,
                                shuffle: true,
                              ),
                            );
                            context.push(AppRoutes.quranPlayer);
                          },
                          icon: const Icon(Icons.shuffle_rounded, size: 18),
                          label: const Text('عشوائي'),
                        ),
                      ],
                    ),
                  ),
                if (pl.tracks.isEmpty)
                  Padding(
                    padding: const EdgeInsets.all(14),
                    child: Text(
                      'القائمة فارغة — يمكنك إضافة أي سورة من صفحة القارئ أو المشغل.',
                      style: theme.textTheme.bodySmall,
                      textAlign: TextAlign.center,
                    ),
                  )
                else
                  for (var i = 0; i < pl.tracks.length; i++)
                    Builder(
                      builder: (context) {
                        final track = pl.tracks[i];
                        final reciter = QuranReciter.byId(track.reciterId);
                        return ListTile(
                          dense: true,
                          leading: ReciterAvatar(reciter: reciter, radius: 18),
                          title: Text('سورة ${track.surahNameAr}'),
                          subtitle: Text(reciter.nameAr),
                          onTap: () {
                            final queue = pl.tracks
                                .map(
                                  (t) => (
                                    reciterId: t.reciterId,
                                    surahId: t.surahId,
                                    surahNameAr: t.surahNameAr,
                                    totalAyahs: t.totalAyahs,
                                  ),
                                )
                                .toList(growable: false);
                            unawaited(
                              handler.playSurahQueue(
                                tracks: queue,
                                initialIndex: i,
                              ),
                            );
                            context.push(AppRoutes.quranPlayer);
                          },
                          trailing: IconButton(
                            tooltip: 'إزالة',
                            onPressed: () => unawaited(
                              ref
                                  .read(audioLibraryProvider.notifier)
                                  .toggleTrackInPlaylist(
                                    playlistId: pl.id,
                                    track: track,
                                  ),
                            ),
                            icon: const Icon(
                              Icons.remove_circle_outline_rounded,
                              size: 20,
                            ),
                          ),
                        );
                      },
                    ),
              ],
            ),
          ),
          const SizedBox(height: 10),
        ],
      ],
    );
  }
}

class _DownloadQueueTab extends ConsumerWidget {
  const _DownloadQueueTab();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final queue = ref.watch(mp3DownloadQueueProvider);
    final queueNotifier = ref.read(mp3DownloadQueueProvider.notifier);
    final downloadsAsync = ref.watch(downloadedSurahsProvider);
    final downloads = downloadsAsync.asData?.value ?? const [];

    final bytesByReciter = <String, int>{};
    final countByReciter = <String, int>{};
    var totalBytes = 0;
    for (final item in downloads) {
      totalBytes += item.bytes;
      bytesByReciter[item.reciterId] =
          (bytesByReciter[item.reciterId] ?? 0) + item.bytes;
      countByReciter[item.reciterId] =
          (countByReciter[item.reciterId] ?? 0) + 1;
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              children: [
                Icon(Icons.storage_rounded, color: theme.colorScheme.primary),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'إجمالي مساحة التلاوات المحمّلة',
                        style: theme.textTheme.titleSmall,
                      ),
                      Text(
                        '${downloads.length} سورة • ${formatStorageSize(totalBytes)}',
                        style: theme.textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        if (queue.items.isNotEmpty) ...[
          const SizedBox(height: 16),
          const WirdSectionHeader(title: 'طابور التحميل'),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              if (queue.isPaused)
                FilledButton.tonalIcon(
                  onPressed: queueNotifier.resumeQueue,
                  icon: const Icon(Icons.play_arrow_rounded, size: 18),
                  label: const Text('استئناف'),
                )
              else if (queue.pendingCount > 0)
                FilledButton.tonalIcon(
                  onPressed: queueNotifier.pauseQueue,
                  icon: const Icon(Icons.pause_rounded, size: 18),
                  label: const Text('إيقاف مؤقت'),
                ),
              OutlinedButton.icon(
                onPressed: queueNotifier.clearFinished,
                icon: const Icon(Icons.cleaning_services_outlined, size: 18),
                label: const Text('مسح المكتمل'),
              ),
              TextButton.icon(
                onPressed: queueNotifier.cancelAllAndClear,
                icon: const Icon(Icons.cancel_outlined, size: 18),
                label: const Text('إلغاء الكل'),
              ),
            ],
          ),
          const SizedBox(height: 10),
          for (final item in queue.items.take(40)) ...[
            Card(
              child: ListTile(
                dense: true,
                title: Text(
                  'سورة ${item.surahNameAr} — ${QuranReciter.byId(item.reciterId).nameAr}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                subtitle: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item.errorMessage ?? item.status.labelAr,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: item.status == Mp3QueueItemStatus.failed
                            ? theme.colorScheme.error
                            : null,
                      ),
                    ),
                    if (item.status == Mp3QueueItemStatus.downloading)
                      Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: LinearProgressIndicator(value: item.progress),
                      ),
                  ],
                ),
                trailing:
                    item.status == Mp3QueueItemStatus.queued ||
                        item.status == Mp3QueueItemStatus.downloading ||
                        item.status == Mp3QueueItemStatus.paused
                    ? IconButton(
                        tooltip: 'إلغاء',
                        onPressed: () => queueNotifier.cancelItem(
                          item.reciterId,
                          item.surahId,
                        ),
                        icon: const Icon(Icons.close_rounded, size: 18),
                      )
                    : Icon(
                        item.status == Mp3QueueItemStatus.completed
                            ? Icons.check_circle_rounded
                            : Icons.error_outline_rounded,
                        color: item.status == Mp3QueueItemStatus.completed
                            ? theme.colorScheme.primary
                            : theme.colorScheme.error,
                        size: 20,
                      ),
              ),
            ),
            const SizedBox(height: 6),
          ],
        ],
        const SizedBox(height: 18),
        const WirdSectionHeader(title: 'الملفات المحمّلة حسب القارئ'),
        if (bytesByReciter.isEmpty)
          const WirdEmptyView(
            icon: Icons.download_for_offline_outlined,
            title: 'لا توجد تلاوات محمّلة بعد',
            subtitle:
                'افتح صفحة أي قارئ لتحميل سورة أو المصحف كاملاً بدون إنترنت.',
          )
        else
          for (final entry in bytesByReciter.entries)
            Builder(
              builder: (context) {
                final reciter = QuranReciter.byId(entry.key);
                final count = countByReciter[entry.key] ?? 0;
                return Card(
                  margin: const EdgeInsets.only(bottom: 10),
                  child: ListTile(
                    leading: ReciterAvatar(reciter: reciter, radius: 22),
                    title: Text(
                      reciter.nameAr,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    subtitle: Text(
                      '$count سورة • ${formatStorageSize(entry.value)}',
                    ),
                    trailing: IconButton(
                      tooltip: 'حذف ملفات القارئ',
                      onPressed: () async {
                        final confirmed = await showDialog<bool>(
                          context: context,
                          builder: (dialogContext) => AlertDialog(
                            title: const Text('حذف ملفات القارئ؟'),
                            content: Text(
                              'سيتم حذف جميع السور المحمّلة (${formatStorageSize(entry.value)}) للقارئ ${reciter.nameAr}.',
                            ),
                            actions: [
                              TextButton(
                                onPressed: () =>
                                    Navigator.of(dialogContext).pop(false),
                                child: const Text('إلغاء'),
                              ),
                              FilledButton(
                                onPressed: () =>
                                    Navigator.of(dialogContext).pop(true),
                                child: const Text('حذف'),
                              ),
                            ],
                          ),
                        );
                        if (confirmed == true) {
                          await ref
                              .read(audioDownloadManagerProvider)
                              .deleteReciter(entry.key);
                          ref.invalidate(downloadedSurahsProvider);
                        }
                      },
                      icon: Icon(
                        Icons.delete_outline_rounded,
                        color: theme.colorScheme.error,
                      ),
                    ),
                  ),
                );
              },
            ),
      ],
    );
  }
}

class _TinyPill extends StatelessWidget {
  const _TinyPill({
    required this.label,
    required this.color,
    required this.textColor,
  });

  final String label;
  final Color color;
  final Color textColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Text(
        label,
        style: Theme.of(context).textTheme.labelSmall
            ?.copyWith(color: textColor, fontWeight: FontWeight.w600),
      ),
    );
  }
}
