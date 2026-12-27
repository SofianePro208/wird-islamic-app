import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';

import '../../../app/theme/wird_theme.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/providers/core_providers.dart';
import '../../../core/utils/arabic_normalizer.dart';
import '../../../core/utils/wird_haptics.dart';
import '../../../core/widgets/state_views.dart';
import '../../senior_mode/domain/arabic_tts_service.dart';
import '../../senior_mode/presentation/senior_mode_providers.dart';
import '../../share_studio/presentation/share_card_studio.dart';
import '../domain/adhkar_entities.dart';
import 'adhkar_providers.dart';

/// Interactive Adhkar category reader featuring tap-to-count cards, haptics,
/// smooth auto-scroll to the next unfinished item, progress tracking, copy/share,
/// optional Arabic TTS readout, favorite toggle, and category reset confirmation.
class AdhkarCategoryScreen extends ConsumerStatefulWidget {
  const AdhkarCategoryScreen({
    super.key,
    required this.categoryId,
    required this.titleAr,
  });

  final int categoryId;
  final String titleAr;

  @override
  ConsumerState<AdhkarCategoryScreen> createState() =>
      _AdhkarCategoryScreenState();
}

class _AdhkarCategoryScreenState extends ConsumerState<AdhkarCategoryScreen> {
  final Map<int, GlobalKey> _itemKeys = <int, GlobalKey>{};
  int? _speakingItemId;
  ArabicTtsService? _ttsService;

  @override
  void initState() {
    super.initState();
    _ttsService = ref.read(arabicTtsServiceProvider);
    _ttsService?.setOnComplete(() {
      if (mounted) {
        setState(() => _speakingItemId = null);
      }
    });
  }

  @override
  void dispose() {
    _ttsService?.setOnComplete(null);
    if (_speakingItemId != null) {
      unawaited(_ttsService?.stop());
    }
    super.dispose();
  }

  GlobalKey _keyFor(int itemId) => _itemKeys.putIfAbsent(itemId, GlobalKey.new);

  Future<void> _toggleSpeak(AdhkarItemModel item, bool ttsAvailable) async {
    final tts = _ttsService;
    if (tts == null) {
      return;
    }
    if (_speakingItemId == item.id) {
      await tts.stop();
      if (mounted) {
        setState(() => _speakingItemId = null);
      }
      return;
    }
    if (!ttsAvailable) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'محرك النطق العربي غير مثبّت على جهازك. يمكنك تثبيته من إعدادات الهاتف للاستماع.',
            ),
          ),
        );
      }
      return;
    }
    setState(() => _speakingItemId = item.id);
    final started = await tts.speak(item.contentAr, rate: 0.88);
    if (!mounted) {
      return;
    }
    if (!started) {
      setState(() => _speakingItemId = null);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'تعذّر تشغيل النطق الصوتي لهذا الذكر. تحقّق من توفر الصوت العربي في الجهاز.',
          ),
        ),
      );
    }
  }

  Future<void> _onTapItem(
    AdhkarItemModel item,
    List<AdhkarItemModel> allItems,
  ) async {
    if (item.isCompleted) {
      return;
    }
    final todayKey = ref.read(todayDateKeyProvider);
    final res = await ref
        .read(adhkarRepositoryProvider)
        .incrementItem(item.id, todayKey);
    if (!mounted) {
      return;
    }
    final hapticsEnabled = ref.read(userPreferencesProvider).hapticsEnabled;
    res.when(
      success: (completedNow) {
        if (completedNow) {
          unawaited(WirdHaptics.completionPulse(enabled: hapticsEnabled));
          _scrollToNextIncomplete(item.id, allItems);
        } else {
          unawaited(WirdHaptics.tasbihTick(enabled: hapticsEnabled));
        }
      },
      failure: (failure) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(failure.message)));
      },
    );
  }

  void _scrollToNextIncomplete(
    int completedId,
    List<AdhkarItemModel> allItems,
  ) {
    final currentIdx = allItems.indexWhere((e) => e.id == completedId);
    if (currentIdx == -1) {
      return;
    }
    AdhkarItemModel? nextIncomplete;
    for (var i = currentIdx + 1; i < allItems.length; i++) {
      if (!allItems[i].isCompleted) {
        nextIncomplete = allItems[i];
        break;
      }
    }
    final targetContext = nextIncomplete == null
        ? null
        : _itemKeys[nextIncomplete.id]?.currentContext;
    if (targetContext != null && mounted) {
      unawaited(
        Scrollable.ensureVisible(
          targetContext,
          duration: const Duration(milliseconds: 380),
          curve: Curves.easeOutCubic,
          alignment: 0.15,
        ),
      );
    }
  }

  Future<void> _confirmResetCategory() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('إعادة تعيين أذكار القسم؟'),
        content: Text(
          'سيتم تصفير عدادات اليوم لقسم «${widget.titleAr}» لتبدأ قراءتها من جديد.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('إلغاء'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('إعادة التعيين'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) {
      return;
    }
    final todayKey = ref.read(todayDateKeyProvider);
    final res = await ref
        .read(adhkarRepositoryProvider)
        .resetCategory(widget.categoryId, todayKey);
    if (!mounted) {
      return;
    }
    if (res.isFailure) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(res.failureOrNull!.message)));
    }
  }

  Future<void> _copyText(String text) async {
    await Clipboard.setData(ClipboardData(text: text));
    if (!mounted) {
      return;
    }
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('تم نسخ الذكر مع مصدره.'),
        duration: Duration(seconds: 2),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final ext = context.wirdColors;
    final prefs = ref.watch(userPreferencesProvider);
    final itemsAsync = ref.watch(adhkarItemsProvider(widget.categoryId));
    final ttsAvailable =
        ref.watch(arabicTtsAvailableProvider).asData?.value ?? false;
    final isSenior = ref.watch(seniorModeProvider);

    return Scaffold(
      appBar: AppBar(
        title: Text(widget.titleAr),
        actions: [
          IconButton(
            tooltip: 'إعادة تعيين القسم',
            onPressed: _confirmResetCategory,
            icon: const Icon(Icons.restart_alt_rounded),
          ),
        ],
      ),
      body: itemsAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (err, _) => WirdErrorView(
          message: 'تعذّر قراءة أذكار هذا القسم.',
          onAction: () =>
              ref.invalidate(adhkarItemsProvider(widget.categoryId)),
        ),
        data: (items) {
          if (items.isEmpty) {
            return const WirdEmptyView(
              icon: Icons.menu_book_outlined,
              title: 'لا توجد أذكار في هذا القسم',
              subtitle: 'تأكد من تهيئة قاعدة البيانات المحلية ثم أعد المحاولة.',
            );
          }

          final completed = items.where((e) => e.isCompleted).length;
          final total = items.length;
          final progress = completed / total;
          final useArabicDigits = prefs.useArabicDigits;
          final doneStr = ArabicNormalizer.formatNumber(
            completed,
            useArabicDigits: useArabicDigits,
          );
          final totalStr = ArabicNormalizer.formatNumber(
            total,
            useArabicDigits: useArabicDigits,
          );

          return Column(
            children: [
              Container(
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
                decoration: BoxDecoration(
                  color: theme.colorScheme.surface,
                  border: Border(bottom: BorderSide(color: ext.cardBorder)),
                ),
                child: Column(
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            completed >= total
                                ? 'أتممت أذكار هذا القسم — بارك الله فيك'
                                : 'التقدم اليومي: $doneStr من $totalStr',
                            style: theme.textTheme.titleSmall?.copyWith(
                              color: completed >= total
                                  ? theme.colorScheme.primary
                                  : theme.colorScheme.onSurface,
                            ),
                          ),
                        ),
                        Text(
                          '${ArabicNormalizer.formatNumber((progress * 100).round(), useArabicDigits: useArabicDigits)}%',
                          style: theme.textTheme.labelLarge?.copyWith(
                            color: theme.colorScheme.primary,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: LinearProgressIndicator(
                        value: progress,
                        minHeight: 7,
                        backgroundColor: ext.subtleBadgeSurface,
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(16, 14, 16, 28),
                  child: Column(
                    children: [
                      for (final item in items) ...[
                        _AdhkarCard(
                          key: _keyFor(item.id),
                          item: item,
                          quranFontScale: isSenior
                              ? prefs.quranFontScale.clamp(1.25, 1.8)
                              : prefs.quranFontScale,
                          useArabicDigits: useArabicDigits,
                          isSpeaking: _speakingItemId == item.id,
                          showTtsControl: ttsAvailable || isSenior,
                          ttsAvailable: ttsAvailable,
                          onToggleSpeak: () =>
                              unawaited(_toggleSpeak(item, ttsAvailable)),
                          onTap: () => unawaited(_onTapItem(item, items)),
                          onReset: () => unawaited(
                            ref
                                .read(adhkarRepositoryProvider)
                                .resetItem(
                                  item.id,
                                  ref.read(todayDateKeyProvider),
                                ),
                          ),
                          onToggleFavorite: () => unawaited(
                            ref
                                .read(adhkarRepositoryProvider)
                                .toggleFavorite(item.id),
                          ),
                          onCopy: () => unawaited(_copyText(item.shareText)),
                          onShare: () => unawaited(
                            SharePlus.instance.share(
                              ShareParams(text: item.shareText),
                            ),
                          ),
                          onShareImage: () => unawaited(
                            Navigator.of(context).push(
                              MaterialPageRoute<void>(
                                builder: (_) => AdhkarShareCardScreen(
                                  dhikrText: item.contentAr,
                                  categoryTitle: widget.titleAr,
                                  referenceText: item.referenceAr,
                                ),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 12),
                      ],
                    ],
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _AdhkarCard extends StatelessWidget {
  const _AdhkarCard({
    super.key,
    required this.item,
    required this.quranFontScale,
    required this.useArabicDigits,
    required this.isSpeaking,
    required this.showTtsControl,
    required this.ttsAvailable,
    required this.onToggleSpeak,
    required this.onTap,
    required this.onReset,
    required this.onToggleFavorite,
    required this.onCopy,
    required this.onShare,
    required this.onShareImage,
  });

  final AdhkarItemModel item;
  final double quranFontScale;
  final bool useArabicDigits;
  final bool isSpeaking;
  final bool showTtsControl;
  final bool ttsAvailable;
  final VoidCallback onToggleSpeak;
  final VoidCallback onTap;
  final VoidCallback onReset;
  final VoidCallback onToggleFavorite;
  final VoidCallback onCopy;
  final VoidCallback onShare;
  final VoidCallback onShareImage;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final ext = context.wirdColors;
    final done = item.isCompleted;
    final remStr = ArabicNormalizer.formatNumber(
      item.remainingCount,
      useArabicDigits: useArabicDigits,
    );
    final targetStr = ArabicNormalizer.formatNumber(
      item.targetCount,
      useArabicDigits: useArabicDigits,
    );

    final borderColor = done ? theme.colorScheme.primary : ext.cardBorder;
    final cardColor = done
        ? theme.colorScheme.primaryContainer.withValues(alpha: 0.35)
        : theme.colorScheme.surface;

    return AnimatedContainer(
      duration: const Duration(milliseconds: 240),
      decoration: BoxDecoration(
        color: cardColor,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: borderColor, width: done ? 1.5 : 1.0),
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(18),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: done ? null : onTap,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  item.contentAr,
                  style: item.isQuranicText
                      ? TextStyle(
                          fontFamily: AppConstants.quranFontFamily,
                          fontSize: 21 * quranFontScale.clamp(0.85, 1.45),
                          height: 2.1,
                          color: theme.colorScheme.onSurface,
                        )
                      : theme.textTheme.bodyLarge?.copyWith(
                          fontSize: 16.5 * quranFontScale.clamp(0.85, 1.35),
                          height: 1.9,
                          color: theme.colorScheme.onSurface,
                        ),
                ),
                if (item.virtueAr.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: ext.goldContainer.withValues(alpha: 0.65),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      'الفضل: ${item.virtueAr}',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurface,
                      ),
                    ),
                  ),
                ],
                if (item.referenceAr.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Text(
                    'المصدر: ${item.referenceAr}',
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 10),
                  child: Divider(),
                ),
                Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Flexible(
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 6,
                            ),
                            decoration: BoxDecoration(
                              color: done
                                  ? theme.colorScheme.primary
                                  : ext.subtleBadgeSurface,
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  done
                                      ? Icons.check_circle_rounded
                                      : Icons.touch_app_rounded,
                                  size: 16,
                                  color: done
                                      ? theme.colorScheme.onPrimary
                                      : theme.colorScheme.primary,
                                ),
                                const SizedBox(width: 6),
                                Flexible(
                                  child: Text(
                                    done
                                        ? 'مكتمل ($targetStr/$targetStr)'
                                        : 'المتبقي: $remStr من $targetStr',
                                    overflow: TextOverflow.ellipsis,
                                    style: theme.textTheme.labelMedium
                                        ?.copyWith(
                                          color: done
                                              ? theme.colorScheme.onPrimary
                                              : theme.colorScheme.primary,
                                          fontWeight: FontWeight.w700,
                                        ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        if (item.currentCount > 0)
                          IconButton(
                            tooltip: 'إعادة تعيين الذكر',
                            visualDensity: VisualDensity.compact,
                            onPressed: onReset,
                            icon: const Icon(Icons.replay_rounded, size: 19),
                          ),
                      ],
                    ),
                    Wrap(
                      spacing: 2,
                      runSpacing: 2,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        if (showTtsControl)
                          IconButton(
                            tooltip: isSpeaking
                                ? 'إيقاف القراءة الصوتية'
                                : (ttsAvailable
                                      ? 'الاستماع للذكر'
                                      : 'النطق العربي غير متوفر'),
                            visualDensity: VisualDensity.compact,
                            onPressed: onToggleSpeak,
                            icon: Icon(
                              isSpeaking
                                  ? Icons.stop_circle_rounded
                                  : (ttsAvailable
                                        ? Icons.volume_up_rounded
                                        : Icons.volume_off_outlined),
                              size: 21,
                              color: isSpeaking
                                  ? theme.colorScheme.primary
                                  : (ttsAvailable
                                        ? theme.colorScheme.primary
                                        : theme.colorScheme.onSurfaceVariant),
                            ),
                          ),
                        IconButton(
                          tooltip: item.isFavorite
                              ? 'إزالة من المفضلة'
                              : 'إضافة للمفضلة',
                          visualDensity: VisualDensity.compact,
                          onPressed: onToggleFavorite,
                          icon: Icon(
                            item.isFavorite
                                ? Icons.favorite_rounded
                                : Icons.favorite_border_rounded,
                            size: 20,
                            color: item.isFavorite
                                ? theme.colorScheme.error
                                : theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                        IconButton(
                          tooltip: 'نسخ الذكر',
                          visualDensity: VisualDensity.compact,
                          onPressed: onCopy,
                          icon: const Icon(Icons.copy_rounded, size: 19),
                        ),
                        IconButton(
                          tooltip: 'مشاركة الذكر',
                          visualDensity: VisualDensity.compact,
                          onPressed: onShare,
                          icon: const Icon(Icons.share_outlined, size: 19),
                        ),
                        IconButton(
                          tooltip: 'مشاركة كبطاقة صورة',
                          visualDensity: VisualDensity.compact,
                          onPressed: onShareImage,
                          icon: const Icon(Icons.image_outlined, size: 19),
                        ),
                      ],
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
