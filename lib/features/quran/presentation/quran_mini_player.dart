import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/router/app_router.dart';
import '../../../app/theme/wird_design_tokens.dart';
import '../../../app/theme/wird_theme.dart';
import '../../../core/providers/core_providers.dart';
import '../../../core/utils/arabic_normalizer.dart';
import '../../audio_library/presentation/widgets/reciter_avatar.dart';
import '../domain/audio_entities.dart';
import 'tafsir_audio_providers.dart';

/// Dynamic bottom clearance height so scrollable lists never hide content
/// beneath the floating [QuranMiniPlayer].
final miniPlayerBottomPaddingProvider = Provider<double>((ref) {
  final active =
      ref.watch(audioSnapshotProvider).asData?.value.isActive ?? false;
  return active ? WirdDesignTokens.floatingMiniPlayerClearance : 0.0;
});

/// Persistent floating compact audio card shown above navigation chrome.
class QuranMiniPlayer extends ConsumerWidget {
  const QuranMiniPlayer({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final snapshot = ref.watch(audioSnapshotProvider).asData?.value;
    if (snapshot == null || !snapshot.isActive) {
      return const SizedBox.shrink();
    }

    final theme = Theme.of(context);
    final ext = context.wirdColors;
    final handler = ref.read(quranAudioHandlerProvider);
    final useArabicDigits = ref.watch(
      userPreferencesProvider.select((p) => p.useArabicDigits),
    );
    final ayahLabel = ArabicNormalizer.formatNumber(
      snapshot.ayahNumber,
      useArabicDigits: useArabicDigits,
    );

    final isLive = snapshot.isLiveStream;
    final isDisconnectedLive =
        isLive && snapshot.streamStatus == LiveStreamStatus.disconnected;

    final subtitle = snapshot.errorMessage != null
        ? snapshot.errorMessage!
        : isLive
        ? '${snapshot.streamStatus.labelAr} • ${snapshot.customSubtitleAr ?? ''}'
        : snapshot.isDirectAudio
        ? '${snapshot.customSubtitleAr ?? ''}${snapshot.isPlayingOffline ? ' • محلي' : ''}'
        : snapshot.isAyahByAyah
        ? '${snapshot.reciter.nameAr} • آية $ayahLabel'
        : '${snapshot.reciter.nameAr}${snapshot.isPlayingOffline ? ' • محلي' : ''}';

    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
      child: Material(
        color: theme.colorScheme.surfaceContainerHigh,
        elevation: 3,
        shadowColor: Colors.black.withValues(alpha: 0.18),
        borderRadius: BorderRadius.circular(WirdDesignTokens.miniPlayerRadius),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => context.push(
            isLive ? AppRoutes.liveRadio : AppRoutes.quranPlayer,
          ),
          child: Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(
                WirdDesignTokens.miniPlayerRadius,
              ),
              border: Border.all(color: ext.goldAccent.withValues(alpha: 0.32)),
            ),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
            child: Row(
              children: [
                if (isLive || snapshot.isDirectAudio)
                  Container(
                    width: 38,
                    height: 38,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: ext.subtleBadgeSurface,
                      border: Border.all(
                        color:
                            isLive &&
                                snapshot.streamStatus == LiveStreamStatus.live
                            ? theme.colorScheme.error
                            : ext.goldAccent.withValues(alpha: 0.7),
                        width: 1.3,
                      ),
                    ),
                    child: Icon(
                      isLive
                          ? Icons.radio_rounded
                          : Icons.health_and_safety_rounded,
                      color:
                          isLive &&
                              snapshot.streamStatus == LiveStreamStatus.live
                          ? theme.colorScheme.error
                          : theme.colorScheme.primary,
                      size: 19,
                    ),
                  )
                else
                  ReciterAvatar(
                    reciter: snapshot.reciter,
                    radius: 19,
                    borderWidth: 1.3,
                  ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        snapshot.displayTitleAr,
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontFeatures: WirdDesignTokens.tabularFigures,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      Text(
                        subtitle,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color:
                              snapshot.errorMessage != null ||
                                  isDisconnectedLive
                              ? theme.colorScheme.error
                              : null,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
                if (snapshot.isBuffering)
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
                    tooltip: isDisconnectedLive
                        ? 'إعادة الاتصال'
                        : (snapshot.isPlaying ? 'إيقاف مؤقت' : 'تشغيل'),
                    onPressed: () => unawaited(
                      isDisconnectedLive
                          ? handler.reconnectLiveStream()
                          : (snapshot.isPlaying
                                ? handler.pause()
                                : handler.play()),
                    ),
                    icon: Icon(
                      isDisconnectedLive
                          ? Icons.refresh_rounded
                          : (snapshot.isPlaying
                                ? Icons.pause_rounded
                                : Icons.play_arrow_rounded),
                      color: theme.colorScheme.primary,
                    ),
                  ),
                IconButton(
                  tooltip: 'إغلاق المشغل',
                  onPressed: () => unawaited(handler.stop()),
                  icon: const Icon(Icons.close_rounded, size: 20),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
