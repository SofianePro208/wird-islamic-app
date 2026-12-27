import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/providers/core_providers.dart';
import '../../../core/utils/arabic_normalizer.dart';
import '../../../core/widgets/state_views.dart';
import '../../share_studio/presentation/share_card_studio.dart';
import 'hadith_providers.dart';

/// Designed Hadith Share Card Studio preview & high-DPI PNG exporter backed
/// by [ShareCardStudioView] (`1:1` & `9:16`, 6 calm templates, 3x export).
class HadithShareCardScreen extends ConsumerWidget {
  const HadithShareCardScreen({super.key, required this.hadithId});

  final int hadithId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final useArabicDigits = ref.watch(
      userPreferencesProvider.select((p) => p.useArabicDigits),
    );
    final hadithsAsync = ref.watch(nawawiHadithsProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('استوديو بطاقة الحديث')),
      body: hadithsAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, _) => WirdErrorView(
          message: 'تعذّر تحميل الحديث حالياً.',
          technicalDetails: error.toString(),
          onAction: () => ref.invalidate(nawawiHadithsProvider),
        ),
        data: (hadiths) {
          final hadith = hadiths.firstWhere(
            (h) => h.id == hadithId,
            orElse: () => hadiths.first,
          );
          final numStr = ArabicNormalizer.formatNumber(
            hadith.id,
            useArabicDigits: useArabicDigits,
          );
          final textFontSize = hadith.text.length > 700
              ? 13.5
              : hadith.text.length > 420
              ? 15.5
              : 18.0;

          return ShareCardStudioView(
            headerLabel: 'الأربعون النووية • الحديث $numStr • ${hadith.title}',
            bodyText: hadith.text,
            referenceText: '${hadith.narrator} • ${hadith.source}',
            referenceToggleLabel: 'إظهار الراوي والتخريج',
            shareCaption:
                'الحديث ${hadith.id} من الأربعين النووية — تطبيق وِرد',
            filePrefix: 'wird_hadith_card_',
            initialFontSize: textFontSize,
            minFontSize: 11.0,
            maxFontSize: 26.0,
          );
        },
      ),
    );
  }
}
