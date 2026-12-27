import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/router/app_router.dart';
import '../../../app/theme/wird_theme.dart';
import '../../../core/widgets/islamic_pattern_painter.dart';
import '../../quran/data/quran_audio_handler.dart';
import '../../quran/domain/audio_entities.dart';
import '../../quran/presentation/tafsir_audio_providers.dart';
import '../domain/radio_entities.dart';
import 'radio_providers.dart';

/// Live Quran & Islamic Radio screen integrated directly with
/// [QuranAudioHandler] (background service, lock screen, Mini-Player,
/// bounded auto-reconnect, and Sleep Timer).
class LiveRadioScreen extends ConsumerStatefulWidget {
  const LiveRadioScreen({super.key});

  @override
  ConsumerState<LiveRadioScreen> createState() => _LiveRadioScreenState();
}

class _LiveRadioScreenState extends ConsumerState<LiveRadioScreen> {
  final TextEditingController _searchController = TextEditingController();
  RadioCategory _selectedCategory = RadioCategory.all;
  bool _favoritesOnly = false;
  String _query = '';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _openSleepTimerSheet(BuildContext context, QuranAudioHandler handler) {
    unawaited(
      showModalBottomSheet<void>(
        context: context,
        showDragHandle: true,
        builder: (sheetContext) {
          final snap = handler.snapshot;
          return SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'مؤقت النوم للبث المباشر',
                    style: Theme.of(sheetContext).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final mins
                          in QuranAudioHandler.supportedSleepMinutes)
                        ChoiceChip(
                          label: Text('$mins دقيقة'),
                          selected:
                              snap.sleepTimerRemaining != null &&
                              ((snap.sleepTimerRemaining!.inMinutes ==
                                      mins - 1) ||
                                  (snap.sleepTimerRemaining!.inSeconds ==
                                      mins * 60)),
                          onSelected: (_) {
                            handler.startSleepTimer(Duration(minutes: mins));
                            Navigator.of(sheetContext).pop();
                          },
                        ),
                      if (snap.hasActiveSleepTimer)
                        ActionChip(
                          avatar: const Icon(Icons.close_rounded, size: 16),
                          label: const Text('إلغاء المؤقت'),
                          onPressed: () {
                            handler.cancelSleepTimer();
                            Navigator.of(sheetContext).pop();
                          },
                        ),
                    ],
                  ),
                ],
              ),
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
    final favorites = ref.watch(radioFavoritesProvider);
    final handler = ref.read(quranAudioHandlerProvider);
    final snapshot =
        ref.watch(audioSnapshotProvider).asData?.value ?? handler.snapshot;

    final filtered = filterRadioStations(
      stations: QuranRadioStation.catalog,
      category: _selectedCategory,
      favoritesOnly: _favoritesOnly,
      favoriteIds: favorites,
      query: _query,
    );

    final isRadioActive = snapshot.isActive && snapshot.isLiveStream;
    final activeStation = isRadioActive && snapshot.liveStationId != null
        ? QuranRadioStation.byId(snapshot.liveStationId!)
        : null;

    return Scaffold(
      appBar: AppBar(
        title: const Text('إذاعات القرآن المباشرة'),
        actions: [
          if (isRadioActive)
            IconButton(
              tooltip: 'مؤقت النوم',
              onPressed: () => _openSleepTimerSheet(context, handler),
              icon: Icon(
                snapshot.hasActiveSleepTimer
                    ? Icons.bedtime_rounded
                    : Icons.bedtime_outlined,
                color: snapshot.hasActiveSleepTimer
                    ? theme.colorScheme.primary
                    : null,
              ),
            ),
          IconButton(
            tooltip: 'مكتبة القراء MP3',
            onPressed: () => context.push(AppRoutes.audioLibrary),
            icon: const Icon(Icons.library_music_outlined),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 32),
        children: [
          if (activeStation != null) ...[
            _NowPlayingBanner(
              station: activeStation,
              snapshot: snapshot,
              ext: ext,
              onTogglePlay: () {
                if (snapshot.streamStatus == LiveStreamStatus.disconnected) {
                  unawaited(handler.reconnectLiveStream());
                } else if (snapshot.isPlaying) {
                  unawaited(handler.pause());
                } else {
                  unawaited(handler.play());
                }
              },
              onStop: () => unawaited(handler.stop()),
            ),
            const SizedBox(height: 14),
          ],
          TextField(
            controller: _searchController,
            textInputAction: TextInputAction.search,
            decoration: InputDecoration(
              hintText: 'ابحث عن إذاعة (مكة، الجزائر، تفسير، ورش...)',
              prefixIcon: const Icon(Icons.search_rounded),
              suffixIcon: _query.isNotEmpty
                  ? IconButton(
                      tooltip: 'مسح البحث',
                      onPressed: () {
                        _searchController.clear();
                        setState(() => _query = '');
                      },
                      icon: const Icon(Icons.close_rounded),
                    )
                  : null,
            ),
            onChanged: (value) => setState(() => _query = value),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              for (final cat in RadioCategory.values)
                ChoiceChip(
                  label: Text(cat.labelAr),
                  selected: _selectedCategory == cat,
                  onSelected: (_) => setState(() => _selectedCategory = cat),
                ),
              FilterChip(
                avatar: Icon(
                  _favoritesOnly
                      ? Icons.favorite_rounded
                      : Icons.favorite_border_rounded,
                  size: 16,
                  color: _favoritesOnly ? theme.colorScheme.error : null,
                ),
                label: Text('المفضلة (${favorites.length})'),
                selected: _favoritesOnly,
                onSelected: (value) => setState(() => _favoritesOnly = value),
              ),
            ],
          ),
          const SizedBox(height: 14),
          if (filtered.isEmpty)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  children: [
                    Icon(
                      Icons.radio_rounded,
                      size: 36,
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      _favoritesOnly
                          ? 'لا توجد إذاعات في المفضلة بعد.'
                          : 'لا توجد إذاعات مطابقة لبحثك.',
                      style: theme.textTheme.bodyMedium,
                      textAlign: TextAlign.center,
                    ),
                  ],
                ),
              ),
            )
          else
            Card(
              child: Column(
                children: [
                  for (var i = 0; i < filtered.length; i++) ...[
                    _RadioStationTile(
                      station: filtered[i],
                      isActive:
                          isRadioActive &&
                          snapshot.liveStationId == filtered[i].id,
                      status:
                          isRadioActive &&
                              snapshot.liveStationId == filtered[i].id
                          ? snapshot.streamStatus
                          : LiveStreamStatus.idle,
                      isPlaying:
                          isRadioActive &&
                          snapshot.liveStationId == filtered[i].id &&
                          snapshot.isPlaying,
                      isFavorite: favorites.contains(filtered[i].id),
                      onTap: () {
                        final st = filtered[i];
                        if (isRadioActive && snapshot.liveStationId == st.id) {
                          if (snapshot.streamStatus ==
                              LiveStreamStatus.disconnected) {
                            unawaited(handler.reconnectLiveStream());
                          } else if (snapshot.isPlaying) {
                            unawaited(handler.pause());
                          } else {
                            unawaited(handler.play());
                          }
                        } else {
                          unawaited(
                            handler.playLiveStream(
                              id: st.id,
                              title: st.nameAr,
                              subtitle: st.subtitleAr,
                              url: st.streamUrl,
                            ),
                          );
                        }
                      },
                      onToggleFavorite: () => unawaited(
                        ref
                            .read(radioFavoritesProvider.notifier)
                            .toggle(filtered[i].id),
                      ),
                    ),
                    if (i < filtered.length - 1) const Divider(),
                  ],
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _NowPlayingBanner extends StatelessWidget {
  const _NowPlayingBanner({
    required this.station,
    required this.snapshot,
    required this.ext,
    required this.onTogglePlay,
    required this.onStop,
  });

  final QuranRadioStation station;
  final QuranAudioSnapshot snapshot;
  final WirdThemeColors ext;
  final VoidCallback onTogglePlay;
  final VoidCallback onStop;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isLive = snapshot.streamStatus == LiveStreamStatus.live;
    final isDisconnected =
        snapshot.streamStatus == LiveStreamStatus.disconnected;

    return ClipRRect(
      borderRadius: BorderRadius.circular(20),
      child: DecoratedBox(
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
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: isLive
                              ? theme.colorScheme.error.withValues(alpha: 0.9)
                              : isDisconnected
                              ? Colors.orange.withValues(alpha: 0.85)
                              : Colors.white.withValues(alpha: 0.2),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                          snapshot.streamStatus.labelAr,
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: Colors.white,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      if (snapshot.hasActiveSleepTimer &&
                          snapshot.sleepTimerRemaining != null)
                        Text(
                          'إيقاف خلال ${snapshot.sleepTimerRemaining!.inMinutes + 1} د',
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: ext.goldAccent,
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              station.nameAr,
                              style: theme.textTheme.titleMedium?.copyWith(
                                color: Colors.white,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              snapshot.errorMessage ?? station.subtitleAr,
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: Colors.white.withValues(alpha: 0.85),
                              ),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        tooltip: isDisconnected
                            ? 'إعادة الاتصال'
                            : (snapshot.isPlaying ? 'إيقاف مؤقت' : 'تشغيل'),
                        onPressed: onTogglePlay,
                        icon: snapshot.isBuffering
                            ? const SizedBox(
                                width: 22,
                                height: 22,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              )
                            : Icon(
                                isDisconnected
                                    ? Icons.refresh_rounded
                                    : (snapshot.isPlaying
                                          ? Icons.pause_circle_filled_rounded
                                          : Icons.play_circle_filled_rounded),
                                color: Colors.white,
                                size: 38,
                              ),
                      ),
                      IconButton(
                        tooltip: 'إيقاف البث',
                        onPressed: onStop,
                        icon: const Icon(
                          Icons.stop_circle_outlined,
                          color: Colors.white,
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
    );
  }
}

class _RadioStationTile extends StatelessWidget {
  const _RadioStationTile({
    required this.station,
    required this.isActive,
    required this.status,
    required this.isPlaying,
    required this.isFavorite,
    required this.onTap,
    required this.onToggleFavorite,
  });

  final QuranRadioStation station;
  final bool isActive;
  final LiveStreamStatus status;
  final bool isPlaying;
  final bool isFavorite;
  final VoidCallback onTap;
  final VoidCallback onToggleFavorite;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final ext = context.wirdColors;
    final badgeColor = status == LiveStreamStatus.live
        ? theme.colorScheme.error
        : (status == LiveStreamStatus.disconnected
              ? Colors.orange
              : theme.colorScheme.primary);

    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
      leading: Container(
        width: 44,
        height: 44,
        decoration: BoxDecoration(
          color: isActive
              ? theme.colorScheme.primary.withValues(alpha: 0.14)
              : ext.subtleBadgeSurface,
          borderRadius: BorderRadius.circular(14),
        ),
        child: Icon(
          isActive && isPlaying
              ? Icons.graphic_eq_rounded
              : Icons.radio_rounded,
          color: isActive ? badgeColor : theme.colorScheme.primary,
        ),
      ),
      title: Text(
        station.nameAr,
        style: theme.textTheme.titleSmall?.copyWith(
          color: isActive ? theme.colorScheme.primary : null,
        ),
      ),
      subtitle: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(station.subtitleAr, style: theme.textTheme.bodySmall),
          if (isActive) ...[
            const SizedBox(height: 2),
            Text(
              status.labelAr,
              style: theme.textTheme.labelSmall?.copyWith(
                color: badgeColor,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ],
      ),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          IconButton(
            tooltip: isFavorite ? 'إزالة من المفضلة' : 'إضافة للمفضلة',
            onPressed: onToggleFavorite,
            icon: Icon(
              isFavorite
                  ? Icons.favorite_rounded
                  : Icons.favorite_border_rounded,
              color: isFavorite ? theme.colorScheme.error : null,
              size: 20,
            ),
          ),
          Icon(
            isActive && status == LiveStreamStatus.disconnected
                ? Icons.refresh_rounded
                : (isActive && isPlaying
                      ? Icons.pause_rounded
                      : Icons.play_arrow_rounded),
            color: theme.colorScheme.primary,
          ),
        ],
      ),
      onTap: onTap,
    );
  }
}
