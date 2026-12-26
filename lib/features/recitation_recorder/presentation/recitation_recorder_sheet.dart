import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/theme/wird_theme.dart';
import '../../quran/domain/audio_entities.dart';
import '../../quran/domain/quran_entities.dart';
import '../../quran/presentation/quran_providers.dart';
import '../../quran/presentation/tafsir_audio_providers.dart';
import '../domain/recorder_entities.dart';
import 'recitation_recorder_providers.dart';

/// Opens the local recitation self-check recorder Bottom Sheet for an ayah/page.
Future<void> showRecitationRecorderSheet(
  BuildContext context, {
  required int surahId,
  required String surahNameAr,
  required int ayahNumber,
  required int pageNumber,
  QuranRiwayah riwayah = QuranRiwayah.hafs,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    useSafeArea: true,
    builder: (_) => _RecitationRecorderSheet(
      surahId: surahId,
      surahNameAr: surahNameAr,
      ayahNumber: ayahNumber,
      pageNumber: pageNumber,
      riwayah: riwayah,
    ),
  );
}

class _RecitationRecorderSheet extends ConsumerWidget {
  const _RecitationRecorderSheet({
    required this.surahId,
    required this.surahNameAr,
    required this.ayahNumber,
    required this.pageNumber,
    required this.riwayah,
  });

  final int surahId;
  final String surahNameAr;
  final int ayahNumber;
  final int pageNumber;
  final QuranRiwayah riwayah;

  String _formatElapsed(int seconds) {
    final m = seconds ~/ 60;
    final s = seconds % 60;
    return '${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}';
  }

  String _formatTotalBytes(int bytes) {
    if (bytes < 1024 * 1024) {
      return '${(bytes / 1024).toStringAsFixed(0)} ك.ب';
    }
    return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} م.ب';
  }

  Future<void> _compareWithReciter(WidgetRef ref) async {
    await ref.read(recitationRecorderProvider.notifier).stopPlayback();
    final selected = QuranReciter.byId(ref.read(selectedReciterIdProvider));
    final reciter = riwayah == QuranRiwayah.warsh && selected.supportsAyahByAyah
        ? QuranReciter.byId('yassen_warsh')
        : selected;
    final surahs = ref.read(surahsProvider).asData?.value ?? const [];
    final totalAyahs =
        surahs
            .where((s) => s.id == surahId)
            .map((s) => s.ayahCount)
            .firstOrNull ??
        ayahNumber;
    await ref
        .read(quranAudioHandlerProvider)
        .playSurah(
          reciter: reciter,
          surahId: surahId,
          surahNameAr: surahNameAr,
          totalAyahs: totalAyahs,
          startAyah: riwayah == QuranRiwayah.warsh ? 1 : ayahNumber,
        );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final ext = context.wirdColors;
    final state = ref.watch(recitationRecorderProvider);
    final isRecording = state.status == RecorderStatus.recording;

    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.65,
      minChildSize: 0.42,
      maxChildSize: 0.9,
      builder: (context, scrollController) {
        return ListView(
          controller: scrollController,
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
          children: [
            Text(
              'المسجل الصوتي لتصحيح التلاوة',
              style: theme.textTheme.titleLarge,
            ),
            const SizedBox(height: 4),
            Text(
              'سورة $surahNameAr • آية $ayahNumber • صفحة $pageNumber',
              style: theme.textTheme.bodySmall,
            ),
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: isRecording
                    ? theme.colorScheme.errorContainer.withValues(alpha: 0.45)
                    : ext.subtleBadgeSurface,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(
                  color: isRecording ? theme.colorScheme.error : ext.cardBorder,
                ),
              ),
              child: Column(
                children: [
                  Icon(
                    isRecording
                        ? Icons.graphic_eq_rounded
                        : Icons.mic_none_rounded,
                    size: 40,
                    color: isRecording
                        ? theme.colorScheme.error
                        : theme.colorScheme.primary,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    isRecording
                        ? 'جاري التسجيل... ${_formatElapsed(state.elapsedSeconds)}'
                        : 'سجّل قراءتك محلياً ثم قارنها بتلاوة القارئ',
                    style: theme.textTheme.titleSmall,
                    textAlign: TextAlign.center,
                  ),
                  if (state.errorMessage != null) ...[
                    const SizedBox(height: 8),
                    Text(
                      state.errorMessage!,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.error,
                      ),
                      textAlign: TextAlign.center,
                    ),
                  ],
                  const SizedBox(height: 14),
                  Wrap(
                    alignment: WrapAlignment.center,
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      FilledButton.icon(
                        style: isRecording
                            ? FilledButton.styleFrom(
                                backgroundColor: theme.colorScheme.error,
                              )
                            : null,
                        onPressed: () {
                          final notifier = ref.read(
                            recitationRecorderProvider.notifier,
                          );
                          if (isRecording) {
                            unawaited(notifier.stopRecording());
                          } else {
                            unawaited(
                              notifier.startRecording(
                                surahId: surahId,
                                surahNameAr: surahNameAr,
                                ayahNumber: ayahNumber,
                                pageNumber: pageNumber,
                              ),
                            );
                          }
                        },
                        icon: Icon(
                          isRecording ? Icons.stop_rounded : Icons.mic_rounded,
                        ),
                        label: Text(
                          isRecording ? 'إيقاف وحفظ' : 'ابدأ التسجيل',
                        ),
                      ),
                      OutlinedButton.icon(
                        onPressed: isRecording
                            ? null
                            : () => unawaited(_compareWithReciter(ref)),
                        icon: const Icon(Icons.headphones_rounded, size: 18),
                        label: const Text('سماع القارئ للمقارنة'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: Text(
                    'التسجيلات المحفوظة (${state.recordings.length})',
                    style: theme.textTheme.titleSmall,
                  ),
                ),
                if (state.recordings.isNotEmpty) ...[
                  Text(
                    _formatTotalBytes(state.totalBytes),
                    style: theme.textTheme.labelSmall,
                  ),
                  const SizedBox(width: 8),
                  TextButton(
                    onPressed: () => unawaited(
                      ref.read(recitationRecorderProvider.notifier).clearAll(),
                    ),
                    child: Text(
                      'مسح الكل',
                      style: TextStyle(color: theme.colorScheme.error),
                    ),
                  ),
                ],
              ],
            ),
            const SizedBox(height: 6),
            if (state.recordings.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 16),
                child: Text(
                  'لا توجد تسجيلات مؤقتة حالياً. تُحفظ التسجيلات داخل التطبيق فقط ويمكنك حذفها في أي وقت.',
                  style: theme.textTheme.bodySmall,
                  textAlign: TextAlign.center,
                ),
              )
            else
              for (final rec in state.recordings)
                Card(
                  margin: const EdgeInsets.only(bottom: 8),
                  child: ListTile(
                    leading: IconButton(
                      tooltip: state.playingRecordingId == rec.id
                          ? 'إيقاف'
                          : 'تشغيل',
                      onPressed: () => unawaited(
                        ref
                            .read(recitationRecorderProvider.notifier)
                            .playRecording(rec.id),
                      ),
                      icon: Icon(
                        state.playingRecordingId == rec.id
                            ? Icons.stop_circle_rounded
                            : Icons.play_circle_filled_rounded,
                        color: theme.colorScheme.primary,
                      ),
                    ),
                    title: Text(
                      'سورة ${rec.surahNameAr} • آية ${rec.ayahNumber}',
                      style: theme.textTheme.titleSmall,
                    ),
                    subtitle: Text(
                      'ص ${rec.pageNumber} • ${rec.durationLabel} • ${rec.sizeLabel}',
                    ),
                    trailing: IconButton(
                      tooltip: 'حذف التسجيل',
                      onPressed: () => unawaited(
                        ref
                            .read(recitationRecorderProvider.notifier)
                            .deleteRecording(rec.id),
                      ),
                      icon: Icon(
                        Icons.delete_outline_rounded,
                        color: theme.colorScheme.error,
                      ),
                    ),
                  ),
                ),
          ],
        );
      },
    );
  }
}
