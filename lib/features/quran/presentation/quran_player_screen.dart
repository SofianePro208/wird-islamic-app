import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/router/app_router.dart';
import '../../../app/theme/wird_design_tokens.dart';
import '../../../app/theme/wird_theme.dart';
import '../../../core/providers/core_providers.dart';
import '../../../core/storage/user_preferences.dart';
import '../../../core/utils/arabic_normalizer.dart';
import '../../../core/widgets/islamic_pattern_painter.dart';
import '../../../core/widgets/state_views.dart';
import '../../audio_library/domain/audio_library_entities.dart';
import '../../audio_library/presentation/audio_library_providers.dart';
import '../../audio_library/presentation/widgets/reciter_avatar.dart';
import '../data/quran_audio_handler.dart';
import '../domain/audio_entities.dart';
import 'quran_providers.dart';
import 'tafsir_audio_providers.dart';

/// Full-screen Quran recitation player with Hafs & Warsh reciter selection,
/// ayah/range/surah repeat controls, playback speed, and offline surah download.
class QuranPlayerScreen extends ConsumerWidget {
  const QuranPlayerScreen({super.key});

  String _formatDuration(Duration d) {
    final safe = d.isNegative ? Duration.zero : d;
    final mins = safe.inMinutes.toString().padLeft(2, '0');
    final secs = (safe.inSeconds % 60).toString().padLeft(2, '0');
    return '$mins:$secs';
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final ext = context.wirdColors;
    final handler = ref.read(quranAudioHandlerProvider);
    final snapshot =
        ref.watch(audioSnapshotProvider).asData?.value ?? handler.snapshot;
    final selectedReciterId = ref.watch(selectedReciterIdProvider);
    final activeReciter = QuranReciter.byId(selectedReciterId);
    final surahs = ref.watch(surahsProvider).asData?.value ?? const [];
    final downloads = ref.watch(downloadsControllerProvider);
    final downloadedList =
        ref.watch(downloadedSurahsProvider).asData?.value ?? const [];
    final useArabicDigits = ref.watch(
      userPreferencesProvider.select((p) => p.useArabicDigits),
    );

    final activeSurahId = snapshot.isActive ? snapshot.surahId : 1;
    final activeSurahInfo = surahs
        .where((s) => s.id == activeSurahId)
        .firstOrNull;
    final surahName = snapshot.isActive
        ? snapshot.surahNameAr
        : (activeSurahInfo?.nameAr ?? 'الفاتحة');
    final totalAyahs = snapshot.isActive
        ? snapshot.totalAyahs
        : (activeSurahInfo?.ayahCount ?? 7);

    final downloadKey = '${activeReciter.id}:$activeSurahId';
    final downloadProgress = downloads.surahProgress[downloadKey];
    final isDownloaded = downloadedList.any(
      (item) =>
          item.reciterId == activeReciter.id && item.surahId == activeSurahId,
    );

    final maxMs = snapshot.duration.inMilliseconds.clamp(1, 1 << 30).toDouble();
    final posMs = snapshot.position.inMilliseconds.clamp(0, maxMs).toDouble();

    final isLive = snapshot.isLiveStream;
    final isDirect = snapshot.isDirectAudio;
    final isDisconnectedLive =
        isLive && snapshot.streamStatus == LiveStreamStatus.disconnected;

    final shownReciter = snapshot.isActive ? snapshot.reciter : activeReciter;
    final libState = ref.watch(audioLibraryProvider);
    final currentTrack = AudioTrackRef(
      reciterId: shownReciter.id,
      surahId: activeSurahId,
      surahNameAr: surahName,
      totalAyahs: totalAyahs,
    );
    final isFavTrack = libState.isTrackInPlaylist(
      AudioPlaylist.favoritesPlaylistId,
      shownReciter.id,
      activeSurahId,
    );

    return GestureDetector(
      onVerticalDragEnd: (details) {
        if ((details.primaryVelocity ?? 0) > 450 &&
            Navigator.of(context).canPop()) {
          Navigator.of(context).pop();
        }
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text(
            isLive
                ? 'إذاعة مباشرة'
                : (isDirect ? 'مشغل الرقية الشرعية' : 'مشغل التلاوة'),
          ),
          actions: [
            if (!isLive && !isDirect)
              IconButton(
                tooltip: isFavTrack
                    ? 'إزالة من المفضلة'
                    : 'إضافة للمفضلة الصوتية',
                onPressed: () async {
                  final added = await ref
                      .read(audioLibraryProvider.notifier)
                      .toggleTrackInPlaylist(
                        playlistId: AudioPlaylist.favoritesPlaylistId,
                        track: currentTrack,
                      );
                  if (!context.mounted) {
                    return;
                  }
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(
                        added
                            ? 'أُضيفت السورة إلى «المفضلة الصوتية».'
                            : 'أُزيلت السورة من «المفضلة الصوتية».',
                      ),
                    ),
                  );
                },
                icon: Icon(
                  isFavTrack
                      ? Icons.favorite_rounded
                      : Icons.favorite_border_rounded,
                  color: isFavTrack ? theme.colorScheme.error : null,
                ),
              ),
            IconButton(
              tooltip: 'مكتبة القراء MP3',
              onPressed: () => context.push(AppRoutes.audioLibrary),
              icon: const Icon(Icons.library_music_outlined),
            ),
            IconButton(
              tooltip: 'إدارة التنزيلات',
              onPressed: () => context.push(AppRoutes.quranDownloads),
              icon: const Icon(Icons.download_done_rounded),
            ),
          ],
        ),
        body: ListView(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 32),
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(24),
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
                          color: Colors.white.withValues(
                            alpha: WirdDesignTokens.heroPatternOpacity,
                          ),
                          cellSize: 60,
                        ),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.all(22),
                      child: Column(
                        children: [
                          Wrap(
                            spacing: 8,
                            runSpacing: 6,
                            alignment: WrapAlignment.center,
                            children: [
                              if (isLive)
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 4,
                                  ),
                                  decoration: BoxDecoration(
                                    color:
                                        snapshot.streamStatus ==
                                            LiveStreamStatus.live
                                        ? theme.colorScheme.error.withValues(
                                            alpha: 0.85,
                                          )
                                        : Colors.white.withValues(alpha: 0.2),
                                    borderRadius: BorderRadius.circular(14),
                                  ),
                                  child: Text(
                                    snapshot.streamStatus.labelAr,
                                    style: theme.textTheme.labelSmall?.copyWith(
                                      color: Colors.white,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                )
                              else if (isDirect)
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 4,
                                  ),
                                  decoration: BoxDecoration(
                                    color: Colors.white.withValues(alpha: 0.16),
                                    borderRadius: BorderRadius.circular(14),
                                  ),
                                  child: Text(
                                    'الرقية الشرعية',
                                    style: theme.textTheme.labelSmall?.copyWith(
                                      color: Colors.white,
                                    ),
                                  ),
                                )
                              else ...[
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 4,
                                  ),
                                  decoration: BoxDecoration(
                                    color: Colors.white.withValues(alpha: 0.16),
                                    borderRadius: BorderRadius.circular(14),
                                  ),
                                  child: Text(
                                    shownReciter.riwayah.labelAr,
                                    style: theme.textTheme.labelSmall?.copyWith(
                                      color: Colors.white,
                                    ),
                                  ),
                                ),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 4,
                                  ),
                                  decoration: BoxDecoration(
                                    color: Colors.white.withValues(alpha: 0.14),
                                    borderRadius: BorderRadius.circular(14),
                                  ),
                                  child: Text(
                                    shownReciter.style.labelAr,
                                    style: theme.textTheme.labelSmall?.copyWith(
                                      color: Colors.white,
                                    ),
                                  ),
                                ),
                              ],
                              if (snapshot.isPlayingOffline)
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 4,
                                  ),
                                  decoration: BoxDecoration(
                                    color: ext.goldAccent.withValues(
                                      alpha: 0.25,
                                    ),
                                    borderRadius: BorderRadius.circular(14),
                                  ),
                                  child: Text(
                                    'بدون إنترنت',
                                    style: theme.textTheme.labelSmall?.copyWith(
                                      color: Colors.white,
                                    ),
                                  ),
                                ),
                            ],
                          ),
                          const SizedBox(height: 16),
                          if (isLive || isDirect)
                            Container(
                              width: 88,
                              height: 88,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: Colors.white.withValues(alpha: 0.14),
                                border: Border.all(
                                  color: ext.goldAccent,
                                  width: 2.2,
                                ),
                              ),
                              child: Icon(
                                isLive
                                    ? Icons.radio_rounded
                                    : Icons.health_and_safety_rounded,
                                color: Colors.white,
                                size: 40,
                              ),
                            )
                          else
                            ReciterAvatar(
                              reciter: shownReciter,
                              radius: 44,
                              borderWidth: 2.2,
                            ),
                          const SizedBox(height: 14),
                          Text(
                            isLive || isDirect
                                ? snapshot.displayTitleAr
                                : 'سورة $surahName',
                            style: theme.textTheme.displaySmall?.copyWith(
                              color: Colors.white,
                            ),
                            textAlign: TextAlign.center,
                          ),
                          const SizedBox(height: 6),
                          Text(
                            isLive || isDirect
                                ? (snapshot.customSubtitleAr ?? '')
                                : shownReciter.nameAr,
                            style: theme.textTheme.titleMedium?.copyWith(
                              color: ext.goldAccent,
                            ),
                            textAlign: TextAlign.center,
                          ),
                          const SizedBox(height: 4),
                          Text(
                            isLive
                                ? 'بث صوتي متواصل عبر الإنترنت'
                                : isDirect
                                ? (snapshot.isPlayingOffline
                                      ? 'تشغيل محلي بدون إنترنت'
                                      : 'بث صوتي مباشر للرقية')
                                : snapshot.isAyahByAyah
                                ? 'الآية ${ArabicNormalizer.formatNumber(snapshot.ayahNumber, useArabicDigits: useArabicDigits)} من ${ArabicNormalizer.formatNumber(totalAyahs, useArabicDigits: useArabicDigits)}'
                                : 'تشغيل السورة كاملة',
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: Colors.white.withValues(alpha: 0.85),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            if (snapshot.errorMessage != null) ...[
              const SizedBox(height: 12),
              Card(
                color: theme.colorScheme.error.withValues(alpha: 0.08),
                child: ListTile(
                  leading: Icon(
                    Icons.wifi_off_rounded,
                    color: theme.colorScheme.error,
                  ),
                  title: Text(
                    snapshot.errorMessage!,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurface,
                    ),
                  ),
                ),
              ),
            ],
            const SizedBox(height: 16),
            if (!isLive) ...[
              Slider(
                value: posMs,
                max: maxMs,
                onChanged: snapshot.duration.inMilliseconds > 0
                    ? (val) => unawaited(
                        handler.seek(Duration(milliseconds: val.round())),
                      )
                    : null,
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      _formatDuration(snapshot.position),
                      style: theme.textTheme.labelSmall?.copyWith(
                        fontFeatures: WirdDesignTokens.tabularFigures,
                      ),
                    ),
                    Text(
                      _formatDuration(snapshot.duration),
                      style: theme.textTheme.labelSmall?.copyWith(
                        fontFeatures: WirdDesignTokens.tabularFigures,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 8),
            ],
            Wrap(
              alignment: WrapAlignment.center,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 4,
              runSpacing: 6,
              children: [
                if (!isLive)
                  IconButton(
                    tooltip: 'تأخير 10 ثوانٍ',
                    onPressed: snapshot.isActive
                        ? () => unawaited(
                            handler.seekBy(const Duration(seconds: -10)),
                          )
                        : null,
                    icon: const Icon(Icons.replay_10_rounded),
                  ),
                if (!isLive && !isDirect)
                  IconButton(
                    tooltip: 'السابق',
                    iconSize: 30,
                    onPressed: snapshot.isActive
                        ? () => unawaited(handler.skipToPrevious())
                        : null,
                    icon: const Icon(Icons.skip_next_rounded),
                  ),
                FilledButton(
                  style: FilledButton.styleFrom(
                    shape: const CircleBorder(),
                    padding: const EdgeInsets.all(16),
                  ),
                  onPressed: () {
                    if (isDisconnectedLive) {
                      unawaited(handler.reconnectLiveStream());
                    } else if (snapshot.isPlaying) {
                      unawaited(handler.pause());
                    } else if (snapshot.isActive) {
                      unawaited(handler.play());
                    } else {
                      unawaited(
                        handler.playSurah(
                          reciter: activeReciter,
                          surahId: activeSurahId,
                          surahNameAr: surahName,
                          totalAyahs: totalAyahs,
                        ),
                      );
                    }
                  },
                  child: snapshot.isBuffering
                      ? const SizedBox(
                          width: 26,
                          height: 26,
                          child: CircularProgressIndicator(
                            strokeWidth: 2.5,
                            color: Colors.white,
                          ),
                        )
                      : Icon(
                          isDisconnectedLive
                              ? Icons.refresh_rounded
                              : (snapshot.isPlaying
                                    ? Icons.pause_rounded
                                    : Icons.play_arrow_rounded),
                          size: 32,
                        ),
                ),
                if (!isLive && !isDirect)
                  IconButton(
                    tooltip: 'التالي',
                    iconSize: 30,
                    onPressed: snapshot.isActive
                        ? () => unawaited(handler.skipToNext())
                        : null,
                    icon: const Icon(Icons.skip_previous_rounded),
                  ),
                if (!isLive)
                  IconButton(
                    tooltip: 'تقديم 10 ثوانٍ',
                    onPressed: snapshot.isActive
                        ? () => unawaited(
                            handler.seekBy(const Duration(seconds: 10)),
                          )
                        : null,
                    icon: const Icon(Icons.forward_10_rounded),
                  ),
              ],
            ),
            if (!isLive && !isDirect) ...[
              const SizedBox(height: 8),
              Wrap(
                alignment: WrapAlignment.center,
                spacing: 8,
                runSpacing: 6,
                children: [
                  FilterChip(
                    avatar: Icon(
                      Icons.shuffle_rounded,
                      size: 16,
                      color: snapshot.shuffleEnabled
                          ? theme.colorScheme.primary
                          : null,
                    ),
                    label: const Text('تشغيل عشوائي'),
                    selected: snapshot.shuffleEnabled,
                    onSelected: (enabled) =>
                        unawaited(handler.setShuffleEnabled(enabled: enabled)),
                  ),
                  ActionChip(
                    avatar: const Icon(Icons.library_music_outlined, size: 16),
                    label: Text(
                      'القراء (${QuranReciter.activeCatalog.length})',
                    ),
                    onPressed: () => context.push(AppRoutes.audioLibrary),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              'التحميل للاستماع بدون إنترنت',
                              style: theme.textTheme.titleSmall,
                            ),
                          ),
                          if (isDownloaded)
                            Icon(
                              Icons.offline_pin_rounded,
                              color: theme.colorScheme.primary,
                            ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      if (downloadProgress != null) ...[
                        LinearProgressIndicator(value: downloadProgress),
                        const SizedBox(height: 6),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              'جاري التحميل... ${(downloadProgress * 100).round()}%',
                              style: theme.textTheme.labelSmall,
                            ),
                            TextButton(
                              onPressed: () => ref
                                  .read(downloadsControllerProvider.notifier)
                                  .cancelSurah(activeReciter.id, activeSurahId),
                              child: const Text('إلغاء'),
                            ),
                          ],
                        ),
                      ] else
                        SizedBox(
                          width: double.infinity,
                          child: OutlinedButton.icon(
                            onPressed: isDownloaded
                                ? () => context.push(AppRoutes.quranDownloads)
                                : () async {
                                    final failure = await ref
                                        .read(
                                          downloadsControllerProvider.notifier,
                                        )
                                        .downloadSurah(
                                          activeReciter,
                                          activeSurahId,
                                        );
                                    if (!context.mounted) {
                                      return;
                                    }
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      SnackBar(
                                        content: Text(
                                          failure?.message ??
                                              'تم تحميل سورة $surahName بنجاح للاستماع دون إنترنت.',
                                        ),
                                      ),
                                    );
                                  },
                            icon: Icon(
                              isDownloaded
                                  ? Icons.folder_open_rounded
                                  : Icons.download_rounded,
                              size: 18,
                            ),
                            label: Text(
                              isDownloaded
                                  ? 'السورة محمّلة — إدارة التنزيلات'
                                  : 'تحميل سورة $surahName (${activeReciter.nameAr})',
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ],
            if (!isLive && !isDirect) ...[
              const SizedBox(height: 20),
              const WirdSectionHeader(title: 'التكرار وسرعة التلاوة'),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('وضع التكرار', style: theme.textTheme.titleSmall),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: AudioRepeatMode.values.map((mode) {
                          final supported =
                              snapshot.isAyahByAyah ||
                              mode == AudioRepeatMode.off ||
                              mode == AudioRepeatMode.surah;
                          return ChoiceChip(
                            label: Text(mode.labelAr),
                            selected: snapshot.repeatMode == mode,
                            onSelected: supported
                                ? (_) => unawaited(
                                    handler.setQuranRepeatMode(mode),
                                  )
                                : null,
                          );
                        }).toList(),
                      ),
                      if (snapshot.isAyahByAyah &&
                          snapshot.repeatMode == AudioRepeatMode.range) ...[
                        const SizedBox(height: 12),
                        _RangeSelectorRow(
                          startAyah: snapshot.rangeStartAyah,
                          endAyah: snapshot.rangeEndAyah,
                          totalAyahs: totalAyahs,
                          onChanged: (start, end) => unawaited(
                            handler.setAyahRange(
                              startAyah: start,
                              endAyah: end,
                            ),
                          ),
                        ),
                      ],
                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: 12),
                        child: Divider(),
                      ),
                      Text('سرعة التلاوة', style: theme.textTheme.titleSmall),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        children: const [0.75, 1.0, 1.25, 1.5].map((spd) {
                          return ChoiceChip(
                            label: Text('${spd}x'),
                            selected: (snapshot.speed - spd).abs() < 0.01,
                            onSelected: (_) =>
                                unawaited(handler.setPlaybackSpeed(spd)),
                          );
                        }).toList(),
                      ),
                    ],
                  ),
                ),
              ),
            ],
            const SizedBox(height: 20),
            const WirdSectionHeader(title: 'مؤقت النوم'),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(
                          Icons.bedtime_outlined,
                          color: snapshot.hasActiveSleepTimer
                              ? theme.colorScheme.primary
                              : theme.colorScheme.onSurfaceVariant,
                          size: 20,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            snapshot.stopAtEndOfSurah
                                ? 'سيتوقف التشغيل عند نهاية السورة الحالية'
                                : snapshot.sleepTimerRemaining != null
                                ? 'يتوقف خلال ${_formatDuration(snapshot.sleepTimerRemaining!)}'
                                : 'إيقاف التشغيل تلقائياً مع خفض تدريجي للصوت',
                            style: theme.textTheme.titleSmall?.copyWith(
                              color: snapshot.hasActiveSleepTimer
                                  ? theme.colorScheme.primary
                                  : null,
                              fontFeatures: WirdDesignTokens.tabularFigures,
                            ),
                          ),
                        ),
                        if (snapshot.hasActiveSleepTimer)
                          TextButton(
                            onPressed: handler.cancelSleepTimer,
                            child: const Text('إلغاء'),
                          ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final mins
                            in QuranAudioHandler.supportedSleepMinutes)
                          ChoiceChip(
                            label: Text(
                              '${ArabicNormalizer.formatNumber(mins, useArabicDigits: useArabicDigits)} د',
                            ),
                            selected:
                                snapshot.sleepTimerRemaining != null &&
                                    snapshot.sleepTimerRemaining!.inMinutes ==
                                        mins - 1 ||
                                (snapshot.sleepTimerRemaining?.inSeconds ==
                                    mins * 60),
                            onSelected: (_) => handler.startSleepTimer(
                              Duration(minutes: mins),
                            ),
                          ),
                        if (!isLive)
                          ChoiceChip(
                            label: const Text('نهاية السورة'),
                            selected: snapshot.stopAtEndOfSurah,
                            onSelected: (selected) => unawaited(
                              handler.setSleepAtEndOfSurah(enabled: selected),
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            if (!isLive && !isDirect) ...[
              const SizedBox(height: 20),
              const WirdSectionHeader(title: 'اختر القارئ (حفص وورش)'),
              Card(
                child: Column(
                  children: [
                    for (final riwayah in AudioRiwayahPreference.values) ...[
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
                        child: Align(
                          alignment: AlignmentDirectional.centerStart,
                          child: Text(
                            riwayah.labelAr,
                            style: theme.textTheme.labelMedium?.copyWith(
                              color: ext.goldAccent,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ),
                      for (final reciter in QuranReciter.forRiwayah(riwayah))
                        ListTile(
                          dense: true,
                          leading: Icon(
                            reciter.id == selectedReciterId
                                ? Icons.radio_button_checked_rounded
                                : Icons.radio_button_off_rounded,
                            color: reciter.id == selectedReciterId
                                ? theme.colorScheme.primary
                                : theme.colorScheme.onSurfaceVariant,
                          ),
                          title: Text(reciter.nameAr),
                          subtitle: Text(
                            reciter.styleAr,
                            style: theme.textTheme.bodySmall,
                          ),
                          onTap: () async {
                            await ref
                                .read(selectedReciterIdProvider.notifier)
                                .select(reciter.id);
                            if (snapshot.isActive) {
                              unawaited(
                                handler.playSurah(
                                  reciter: reciter,
                                  surahId: activeSurahId,
                                  surahNameAr: surahName,
                                  totalAyahs: totalAyahs,
                                ),
                              );
                            }
                          },
                        ),
                      if (riwayah == AudioRiwayahPreference.hafs)
                        const Divider(),
                    ],
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _RangeSelectorRow extends StatelessWidget {
  const _RangeSelectorRow({
    required this.startAyah,
    required this.endAyah,
    required this.totalAyahs,
    required this.onChanged,
  });

  final int startAyah;
  final int endAyah;
  final int totalAyahs;
  final void Function(int start, int end) onChanged;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      children: [
        Expanded(
          child: Row(
            children: [
              Text('من: ', style: theme.textTheme.labelMedium),
              IconButton(
                onPressed: startAyah > 1
                    ? () => onChanged(startAyah - 1, endAyah)
                    : null,
                icon: const Icon(Icons.remove_circle_outline_rounded, size: 20),
              ),
              Text('$startAyah'),
              IconButton(
                onPressed: startAyah < endAyah
                    ? () => onChanged(startAyah + 1, endAyah)
                    : null,
                icon: const Icon(Icons.add_circle_outline_rounded, size: 20),
              ),
            ],
          ),
        ),
        Expanded(
          child: Row(
            children: [
              Text('إلى: ', style: theme.textTheme.labelMedium),
              IconButton(
                onPressed: endAyah > startAyah
                    ? () => onChanged(startAyah, endAyah - 1)
                    : null,
                icon: const Icon(Icons.remove_circle_outline_rounded, size: 20),
              ),
              Text('$endAyah'),
              IconButton(
                onPressed: endAyah < totalAyahs
                    ? () => onChanged(startAyah, endAyah + 1)
                    : null,
                icon: const Icon(Icons.add_circle_outline_rounded, size: 20),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
