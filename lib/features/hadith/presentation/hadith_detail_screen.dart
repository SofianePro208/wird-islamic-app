import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';

import '../../../app/router/app_router.dart';
import '../../../app/theme/wird_theme.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/providers/core_providers.dart';
import '../../../core/utils/arabic_normalizer.dart';
import '../../../core/widgets/state_views.dart';
import '../domain/hadith_entities.dart';
import 'hadith_providers.dart';

/// Full reading view for a single Nawawi hadith with vowelled Arabic matn,
/// narrator/source metadata, concise scholarly explanation, key benefits,
/// favorite toggle, copy, plain-text share, and designed image share card.
class HadithDetailScreen extends ConsumerWidget {
  const HadithDetailScreen({super.key, required this.hadithId});

  final int hadithId;

  Future<void> _copyHadith(BuildContext context, NawawiHadith hadith) async {
    await Clipboard.setData(ClipboardData(text: hadith.toShareText()));
    if (context.mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('تم نسخ الحديث بنجاح.')));
    }
  }

  Future<void> _shareHadith(NawawiHadith hadith) async {
    await SharePlus.instance.share(
      ShareParams(
        text: hadith.toShareText(),
        subject: 'الحديث ${hadith.id}: ${hadith.title}',
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final ext = context.wirdColors;
    final prefs = ref.watch(userPreferencesProvider);
    final favorites = ref.watch(hadithFavoritesProvider);
    final hadithsAsync = ref.watch(nawawiHadithsProvider);

    return hadithsAsync.when(
      loading: () => Scaffold(
        appBar: AppBar(title: const Text('تفاصيل الحديث')),
        body: const Center(child: CircularProgressIndicator()),
      ),
      error: (error, _) => Scaffold(
        appBar: AppBar(title: const Text('تفاصيل الحديث')),
        body: WirdErrorView(
          message: 'تعذّر تحميل الحديث حالياً.',
          technicalDetails: error.toString(),
          onAction: () => ref.invalidate(nawawiHadithsProvider),
        ),
      ),
      data: (hadiths) {
        final hadith = hadiths.firstWhere(
          (h) => h.id == hadithId,
          orElse: () => hadiths.first,
        );
        final isFav = favorites.contains(hadith.id);
        final numStr = ArabicNormalizer.formatNumber(
          hadith.id,
          useArabicDigits: prefs.useArabicDigits,
        );

        return Scaffold(
          appBar: AppBar(
            title: Text('الحديث $numStr'),
            actions: [
              IconButton(
                tooltip: isFav ? 'إزالة من المفضلة' : 'إضافة إلى المفضلة',
                onPressed: () => unawaited(
                  ref.read(hadithFavoritesProvider.notifier).toggle(hadith.id),
                ),
                icon: Icon(
                  isFav
                      ? Icons.favorite_rounded
                      : Icons.favorite_border_rounded,
                  color: isFav ? theme.colorScheme.primary : null,
                ),
              ),
              IconButton(
                tooltip: 'مشاركة كصورة',
                onPressed: () => unawaited(
                  context.push('${AppRoutes.hadithShareCard}?id=${hadith.id}'),
                ),
                icon: const Icon(Icons.image_outlined),
              ),
            ],
          ),
          body: ListView(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
            children: [
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: AlignmentDirectional.topStart,
                    end: AlignmentDirectional.bottomEnd,
                    colors: [ext.heroGradientStart, ext.heroGradientEnd],
                  ),
                  borderRadius: BorderRadius.circular(22),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      hadith.title,
                      textAlign: TextAlign.center,
                      style: theme.textTheme.titleLarge?.copyWith(
                        color: Colors.white,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        '${hadith.narrator} • ${hadith.source}',
                        textAlign: TextAlign.center,
                        style: theme.textTheme.labelMedium?.copyWith(
                          color: ext.goldAccent,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: SelectableText(
                    hadith.text,
                    textAlign: TextAlign.justify,
                    style: TextStyle(
                      fontFamily: AppConstants.quranFontFamily,
                      fontSize: (20 * prefs.quranFontScale).clamp(17.0, 32.0),
                      height: 2.05,
                      color: theme.colorScheme.onSurface,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  OutlinedButton.icon(
                    onPressed: () => unawaited(_copyHadith(context, hadith)),
                    icon: const Icon(Icons.copy_rounded, size: 18),
                    label: const Text('نسخ'),
                  ),
                  OutlinedButton.icon(
                    onPressed: () => unawaited(_shareHadith(hadith)),
                    icon: const Icon(Icons.share_rounded, size: 18),
                    label: const Text('مشاركة نص'),
                  ),
                  FilledButton.icon(
                    onPressed: () => unawaited(
                      context.push(
                        '${AppRoutes.hadithShareCard}?id=${hadith.id}',
                      ),
                    ),
                    icon: const Icon(Icons.image_outlined, size: 18),
                    label: const Text('بطاقة صورة'),
                  ),
                ],
              ),
              if (hadith.benefits.isNotEmpty) ...[
                const SizedBox(height: 22),
                const WirdSectionHeader(title: 'أبرز الفوائد'),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        for (var i = 0; i < hadith.benefits.length; i++) ...[
                          if (i > 0) const SizedBox(height: 10),
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Padding(
                                padding: const EdgeInsets.only(top: 6),
                                child: Container(
                                  width: 7,
                                  height: 7,
                                  decoration: BoxDecoration(
                                    color: ext.goldAccent,
                                    shape: BoxShape.circle,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  hadith.benefits[i],
                                  style: theme.textTheme.bodyMedium?.copyWith(
                                    height: 1.6,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 22),
              const WirdSectionHeader(title: 'الشرح المختصر'),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(18),
                  child: SelectableText(
                    hadith.explanation,
                    style: theme.textTheme.bodyMedium?.copyWith(height: 1.85),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
