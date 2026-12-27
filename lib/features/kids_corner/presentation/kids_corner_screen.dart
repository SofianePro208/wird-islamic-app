import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/theme/wird_theme.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/providers/core_providers.dart';
import '../../../core/utils/arabic_normalizer.dart';
import '../../quran/domain/audio_entities.dart';
import '../../quran/domain/quran_entities.dart';
import '../../quran/presentation/quran_providers.dart';
import '../../quran/presentation/tafsir_audio_providers.dart';
import '../domain/kids_entities.dart';
import 'kids_providers.dart';

/// Calm, joyful Muslim Child Corner featuring Juz Amma Mu'allim audio
/// (`78..114`), offline download & surah repeat, stars/badges encouragement,
/// large clear Quran reader, and simplified daily kids adhkar.
class KidsCornerScreen extends ConsumerStatefulWidget {
  const KidsCornerScreen({super.key, this.initialTab = 0});

  final int initialTab;

  @override
  ConsumerState<KidsCornerScreen> createState() => _KidsCornerScreenState();
}

class _KidsCornerScreenState extends ConsumerState<KidsCornerScreen> {
  final Map<String, double> _downloadProgress = <String, double>{};
  final Set<String> _downloadedKeys = <String>{};

  @override
  void initState() {
    super.initState();
    unawaited(_refreshDownloads());
  }

  String _key(String reciterId, int surahId) => '$reciterId:$surahId';

  Future<void> _refreshDownloads() async {
    final manager = ref.read(audioDownloadManagerProvider);
    final result = await manager.listDownloads();
    if (!mounted) {
      return;
    }
    result.when(
      success: (items) {
        final next = <String>{};
        for (final item in items) {
          next.add(_key(item.reciterId, item.surahId));
        }
        setState(() {
          _downloadedKeys
            ..clear()
            ..addAll(next);
        });
      },
      failure: (_) {},
    );
  }

  Future<void> _playSurah(
    QuranReciter reciter,
    JuzAmmaSurahMeta surah, {
    bool repeatSurah = false,
  }) async {
    final handler = ref.read(quranAudioHandlerProvider);
    if (repeatSurah) {
      await handler.setQuranRepeatMode(AudioRepeatMode.surah);
    }
    await handler.playSurah(
      reciter: reciter,
      surahId: surah.id,
      surahNameAr: surah.nameAr,
      totalAyahs: surah.ayahCount,
      forceFullSurah: true,
    );
    if (!mounted) {
      return;
    }
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          repeatSurah
              ? 'تشغيل متكرر لسورة ${surah.nameAr} — ${reciter.nameAr}'
              : 'تشغيل سورة ${surah.nameAr} — ${reciter.nameAr}',
        ),
        duration: const Duration(seconds: 2),
      ),
    );
  }

  Future<void> _downloadSurah(
    QuranReciter reciter,
    JuzAmmaSurahMeta surah,
  ) async {
    final k = _key(reciter.id, surah.id);
    if (_downloadProgress.containsKey(k)) {
      return;
    }
    setState(() => _downloadProgress[k] = 0.01);
    final res = await ref
        .read(audioDownloadManagerProvider)
        .downloadSurah(
          reciter: reciter,
          surahId: surah.id,
          onProgress: (p) {
            if (mounted) {
              setState(() => _downloadProgress[k] = p);
            }
          },
        );
    if (!mounted) {
      return;
    }
    setState(() => _downloadProgress.remove(k));
    res.when(
      success: (_) {
        setState(() => _downloadedKeys.add(k));
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('تم تحميل سورة ${surah.nameAr} للاستماع دون إنترنت.'),
          ),
        );
      },
      failure: (f) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(f.message)));
      },
    );
  }

  Future<void> _openSurahReader(
    JuzAmmaSurahMeta surah,
    QuranReciter reciter,
  ) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => _KidsSurahReaderSheet(
        surah: surah,
        onPlay: () => unawaited(_playSurah(reciter, surah)),
        onRepeatPlay: () =>
            unawaited(_playSurah(reciter, surah, repeatSurah: true)),
      ),
    );
  }

  Future<void> _confirmResetDhikrs() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('إعادة أذكار اليوم؟'),
        content: const Text(
          'هل تريد البدء من جديد في عدّ أذكار الطفل اليومية؟',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('إلغاء'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('نعم'),
          ),
        ],
      ),
    );
    if (ok == true) {
      await ref.read(kidsProgressProvider.notifier).resetDhikrCounts();
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final ext = context.wirdColors;
    final prefs = ref.watch(userPreferencesProvider);
    final progress = ref.watch(kidsProgressProvider);
    final selectedReciter = ref.watch(selectedMuallimReciterProvider);
    final audioSnap = ref.watch(audioSnapshotProvider).asData?.value;
    final useArabicDigits = prefs.useArabicDigits;

    final starsText = ArabicNormalizer.formatNumber(
      progress.totalStars,
      useArabicDigits: useArabicDigits,
    );
    final doneText = ArabicNormalizer.formatNumber(
      progress.completedSurahCount,
      useArabicDigits: useArabicDigits,
    );
    final totalText = ArabicNormalizer.formatNumber(
      JuzAmmaSurahMeta.all.length,
      useArabicDigits: useArabicDigits,
    );

    return DefaultTabController(
      initialIndex: widget.initialTab.clamp(0, 1),
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('ركن الطفل المسلم'),
          bottom: const TabBar(
            tabs: [
              Tab(icon: Icon(Icons.menu_book_rounded), text: 'المصحف المعلّم'),
              Tab(icon: Icon(Icons.auto_awesome_rounded), text: 'أذكار الطفل'),
            ],
          ),
        ),
        body: TabBarView(
          children: [
            // Tab 1: Juz Amma Mu'allim (37 surahs)
            ListView(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 28),
              children: [
                _KidsRewardHeader(
                  starsText: starsText,
                  doneText: doneText,
                  totalText: totalText,
                  ratio: progress.juzAmmaRatio,
                  badges: progress.unlockedBadges,
                ),
                const SizedBox(height: 14),
                Text('اختر القارئ المعلّم', style: theme.textTheme.titleSmall),
                const SizedBox(height: 8),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      for (final reciter in KidsMuallimCatalog.reciters) ...[
                        ChoiceChip(
                          label: Text(reciter.nameAr),
                          selected: selectedReciter.id == reciter.id,
                          onSelected: (_) => unawaited(
                            ref
                                .read(selectedMuallimReciterProvider.notifier)
                                .select(reciter),
                          ),
                        ),
                        const SizedBox(width: 8),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                for (final surah in JuzAmmaSurahMeta.all) ...[
                  Builder(
                    builder: (context) {
                      final done = progress.completedSurahIds.contains(
                        surah.id,
                      );
                      final k = _key(selectedReciter.id, surah.id);
                      final isDownloaded = _downloadedKeys.contains(k);
                      final dlProgress = _downloadProgress[k];
                      final isPlayingThis =
                          audioSnap != null &&
                          audioSnap.isPlaying &&
                          audioSnap.reciter.id == selectedReciter.id &&
                          audioSnap.surahId == surah.id;
                      final numStr = ArabicNormalizer.formatNumber(
                        surah.id,
                        useArabicDigits: useArabicDigits,
                      );
                      final ayahStr = ArabicNormalizer.formatNumber(
                        surah.ayahCount,
                        useArabicDigits: useArabicDigits,
                      );

                      return Card(
                        color: done
                            ? ext.goldContainer.withValues(alpha: 0.55)
                            : null,
                        margin: const EdgeInsets.only(bottom: 10),
                        child: Padding(
                          padding: const EdgeInsets.all(12),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Row(
                                children: [
                                  CircleAvatar(
                                    backgroundColor: done
                                        ? ext.goldAccent
                                        : ext.subtleBadgeSurface,
                                    foregroundColor: done
                                        ? Colors.white
                                        : theme.colorScheme.primary,
                                    child: Text(
                                      numStr,
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          'سورة ${surah.nameAr}',
                                          style: theme.textTheme.titleMedium,
                                        ),
                                        Text(
                                          '$ayahStr آيات${isDownloaded ? ' • محمّلة محلياً' : ''}',
                                          style: theme.textTheme.bodySmall,
                                        ),
                                      ],
                                    ),
                                  ),
                                  IconButton(
                                    tooltip: done
                                        ? 'إلغاء إتمام السورة'
                                        : 'أتممت حفظ/مراجعة السورة (+10 نجوم)',
                                    onPressed: () {
                                      unawaited(HapticFeedback.mediumImpact());
                                      unawaited(
                                        ref
                                            .read(kidsProgressProvider.notifier)
                                            .toggleSurahCompleted(surah.id),
                                      );
                                    },
                                    icon: Icon(
                                      done
                                          ? Icons.star_rounded
                                          : Icons.star_outline_rounded,
                                      color: done
                                          ? ext.goldAccent
                                          : theme.colorScheme.onSurfaceVariant,
                                      size: 28,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 8),
                              Wrap(
                                spacing: 6,
                                runSpacing: 6,
                                children: [
                                  FilledButton.tonalIcon(
                                    onPressed: () {
                                      if (isPlayingThis) {
                                        unawaited(
                                          ref
                                              .read(quranAudioHandlerProvider)
                                              .pause(),
                                        );
                                      } else {
                                        unawaited(
                                          _playSurah(selectedReciter, surah),
                                        );
                                      }
                                    },
                                    icon: Icon(
                                      isPlayingThis
                                          ? Icons.pause_rounded
                                          : Icons.play_arrow_rounded,
                                      size: 20,
                                    ),
                                    label: Text(
                                      isPlayingThis ? 'إيقاف' : 'استماع',
                                    ),
                                  ),
                                  OutlinedButton.icon(
                                    onPressed: () => unawaited(
                                      _playSurah(
                                        selectedReciter,
                                        surah,
                                        repeatSurah: true,
                                      ),
                                    ),
                                    icon: const Icon(
                                      Icons.repeat_one_rounded,
                                      size: 18,
                                    ),
                                    label: const Text('تكرار'),
                                  ),
                                  OutlinedButton.icon(
                                    onPressed: () => unawaited(
                                      _openSurahReader(surah, selectedReciter),
                                    ),
                                    icon: const Icon(
                                      Icons.menu_book_rounded,
                                      size: 18,
                                    ),
                                    label: const Text('قراءة'),
                                  ),
                                  if (!isDownloaded && dlProgress == null)
                                    IconButton.outlined(
                                      tooltip: 'تحميل للاستماع دون إنترنت',
                                      onPressed: () => unawaited(
                                        _downloadSurah(selectedReciter, surah),
                                      ),
                                      icon: const Icon(
                                        Icons.download_rounded,
                                        size: 20,
                                      ),
                                    )
                                  else if (dlProgress != null)
                                    SizedBox(
                                      width: 36,
                                      height: 36,
                                      child: Padding(
                                        padding: const EdgeInsets.all(6),
                                        child: CircularProgressIndicator(
                                          value: dlProgress,
                                          strokeWidth: 3,
                                        ),
                                      ),
                                    )
                                  else
                                    Padding(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 8,
                                        vertical: 10,
                                      ),
                                      child: Icon(
                                        Icons.offline_pin_rounded,
                                        color: theme.colorScheme.primary,
                                        size: 22,
                                      ),
                                    ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ],
              ],
            ),
            // Tab 2: Kids Daily Adhkar
            ListView(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 28),
              children: [
                Card(
                  color: ext.subtleBadgeSurface,
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Row(
                      children: [
                        Icon(
                          Icons.star_rounded,
                          color: ext.goldAccent,
                          size: 28,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            'اضغط على كل بطاقة عند قراءتها لتكسب نجمتين!',
                            style: theme.textTheme.titleSmall,
                          ),
                        ),
                        IconButton(
                          tooltip: 'إعادة أذكار اليوم',
                          onPressed: _confirmResetDhikrs,
                          icon: const Icon(Icons.restart_alt_rounded),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                for (final dhikr in KidDhikr.all) ...[
                  Builder(
                    builder: (context) {
                      final done = progress.completedDhikrIds.contains(
                        dhikr.id,
                      );
                      final count = progress.dhikrTapCounts[dhikr.id] ?? 0;
                      final countStr = ArabicNormalizer.formatNumber(
                        count.clamp(0, dhikr.targetCount),
                        useArabicDigits: useArabicDigits,
                      );
                      final targetStr = ArabicNormalizer.formatNumber(
                        dhikr.targetCount,
                        useArabicDigits: useArabicDigits,
                      );

                      return Card(
                        color: done
                            ? theme.colorScheme.primaryContainer.withValues(
                                alpha: 0.45,
                              )
                            : null,
                        margin: const EdgeInsets.only(bottom: 12),
                        clipBehavior: Clip.antiAlias,
                        child: InkWell(
                          onTap: done
                              ? null
                              : () async {
                                  final finished = await ref
                                      .read(kidsProgressProvider.notifier)
                                      .tapDhikr(dhikr);
                                  unawaited(
                                    finished
                                        ? HapticFeedback.mediumImpact()
                                        : HapticFeedback.selectionClick(),
                                  );
                                  if (finished && context.mounted) {
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      SnackBar(
                                        content: Text(
                                          'أحسنت يا بطل! كسبت نجمتين من «${dhikr.titleAr}».',
                                        ),
                                        duration: const Duration(seconds: 2),
                                      ),
                                    );
                                  }
                                },
                          child: Padding(
                            padding: const EdgeInsets.all(16),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Row(
                                  children: [
                                    Expanded(
                                      child: Text(
                                        dhikr.titleAr,
                                        style: theme.textTheme.titleMedium
                                            ?.copyWith(
                                              color: theme.colorScheme.primary,
                                            ),
                                      ),
                                    ),
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 10,
                                        vertical: 4,
                                      ),
                                      decoration: BoxDecoration(
                                        color: done
                                            ? ext.goldAccent
                                            : ext.subtleBadgeSurface,
                                        borderRadius: BorderRadius.circular(14),
                                      ),
                                      child: Text(
                                        done
                                            ? 'أحسنت! ✓'
                                            : '$countStr / $targetStr',
                                        style: theme.textTheme.labelMedium
                                            ?.copyWith(
                                              color: done
                                                  ? Colors.white
                                                  : theme.colorScheme.primary,
                                              fontWeight: FontWeight.w700,
                                            ),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 10),
                                Text(
                                  dhikr.textAr,
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    fontFamily: AppConstants.quranFontFamily,
                                    fontSize: 22,
                                    height: 2.0,
                                    color: theme.colorScheme.onSurface,
                                  ),
                                ),
                                const SizedBox(height: 8),
                                Text(
                                  dhikr.explanationAr,
                                  style: theme.textTheme.bodyMedium,
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  dhikr.referenceAr,
                                  style: theme.textTheme.labelSmall?.copyWith(
                                    color: theme.colorScheme.onSurfaceVariant,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      );
                    },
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

class _KidsRewardHeader extends StatelessWidget {
  const _KidsRewardHeader({
    required this.starsText,
    required this.doneText,
    required this.totalText,
    required this.ratio,
    required this.badges,
  });

  final String starsText;
  final String doneText;
  final String totalText;
  final double ratio;
  final List<KidsBadge> badges;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final ext = context.wirdColors;
    return Card(
      color: ext.goldContainer,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              spacing: 10,
              runSpacing: 6,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Icon(Icons.star_rounded, color: ext.goldAccent, size: 30),
                Text(
                  '$starsText نجمة',
                  style: theme.textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
                Text(
                  '• جزء عمّ: $doneText من $totalText سورة',
                  style: theme.textTheme.bodyMedium,
                ),
              ],
            ),
            const SizedBox(height: 10),
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: LinearProgressIndicator(
                value: ratio,
                minHeight: 8,
                backgroundColor: theme.colorScheme.surface,
              ),
            ),
            if (badges.isNotEmpty) ...[
              const SizedBox(height: 10),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final badge in badges)
                    Chip(
                      avatar: Icon(
                        Icons.workspace_premium_rounded,
                        size: 18,
                        color: ext.goldAccent,
                      ),
                      label: Text(badge.titleAr),
                      visualDensity: VisualDensity.compact,
                    ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _KidsSurahReaderSheet extends ConsumerWidget {
  const _KidsSurahReaderSheet({
    required this.surah,
    required this.onPlay,
    required this.onRepeatPlay,
  });

  final JuzAmmaSurahMeta surah;
  final VoidCallback onPlay;
  final VoidCallback onRepeatPlay;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final riwayah = ref.watch(quranRiwayahProvider);
    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.8,
      minChildSize: 0.5,
      maxChildSize: 0.95,
      builder: (context, controller) {
        return FutureBuilder(
          future: ref
              .read(quranRepositoryProvider)
              .getSurahAyahs(surah.id, riwayah: riwayah),
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const Center(child: CircularProgressIndicator());
            }
            final res = snapshot.data;
            final ayahs = res?.valueOrNull ?? const <AyahEntry>[];
            if (ayahs.isEmpty) {
              return Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      'سورة ${surah.nameAr}',
                      style: theme.textTheme.titleLarge,
                    ),
                    const SizedBox(height: 10),
                    const Text(
                      'افتح تبويب القرآن مرة واحدة لتهيئة النص العثماني محلياً ثم أعد المحاولة.',
                      textAlign: TextAlign.center,
                    ),
                  ],
                ),
              );
            }
            return ListView(
              controller: controller,
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 28),
              children: [
                Text(
                  'سورة ${surah.nameAr}',
                  textAlign: TextAlign.center,
                  style: theme.textTheme.headlineSmall,
                ),
                const SizedBox(height: 10),
                Wrap(
                  alignment: WrapAlignment.center,
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    FilledButton.icon(
                      onPressed: onPlay,
                      icon: const Icon(Icons.play_arrow_rounded),
                      label: const Text('تشغيل المعلّم'),
                    ),
                    OutlinedButton.icon(
                      onPressed: onRepeatPlay,
                      icon: const Icon(Icons.repeat_one_rounded),
                      label: const Text('تكرار السورة'),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                if (surah.id != 9)
                  Text(
                    'بِسْمِ اللَّهِ الرَّحْمَٰنِ الرَّحِيمِ',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontFamily: AppConstants.quranFontFamily,
                      fontSize: 24,
                      height: 2.0,
                      color: theme.colorScheme.primary,
                    ),
                  ),
                const SizedBox(height: 10),
                for (final ayah in ayahs)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    child: Text(
                      '${ayah.textUthmani} ﴿${ArabicNormalizer.toArabicDigits(ayah.ayahNumber.toString())}﴾',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontFamily: AppConstants.quranFontFamily,
                        fontSize: 26,
                        height: 2.2,
                        color: theme.colorScheme.onSurface,
                      ),
                    ),
                  ),
              ],
            );
          },
        );
      },
    );
  }
}
