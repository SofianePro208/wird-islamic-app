import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/theme/wird_theme.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/providers/core_providers.dart';
import '../../../core/storage/user_preferences.dart';
import '../../../core/utils/arabic_normalizer.dart';
import '../../../core/widgets/state_views.dart';

/// Phase 1 Quran module overview exposing live Uthmani typography preview,
/// dynamic font scaling, and audio riwayah selection ready for Phase 3 data.
class QuranOverviewScreen extends ConsumerWidget {
  const QuranOverviewScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final ext = context.wirdColors;
    final prefs = ref.watch(userPreferencesProvider);
    final notifier = ref.read(userPreferencesProvider.notifier);

    final percentLabel = ArabicNormalizer.formatNumber(
      (prefs.quranFontScale * 100).round(),
      useArabicDigits: prefs.useArabicDigits,
    );

    return Scaffold(
      appBar: AppBar(title: const Text('القرآن الكريم')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
        children: [
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: ext.mushafSurface,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: ext.cardBorder),
            ),
            child: Column(
              children: [
                Text(
                  'بِسْمِ اللَّهِ الرَّحْمَٰنِ الرَّحِيمِ',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontFamily: AppConstants.quranFontFamily,
                    fontSize: 22 * prefs.quranFontScale,
                    height: 2.0,
                    color: ext.mushafText,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  'الْحَمْدُ لِلَّهِ رَبِّ الْعَالَمِينَ ﴿١﴾ الرَّحْمَٰنِ الرَّحِيمِ ﴿٢﴾',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontFamily: AppConstants.quranFontFamily,
                    fontSize: 20 * prefs.quranFontScale,
                    height: 2.0,
                    color: ext.mushafText,
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  'معاينة خط Amiri Quran للرسم العثماني (Tanzil v1.1)',
                  style: theme.textTheme.bodySmall,
                  textAlign: TextAlign.center,
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          const WirdSectionHeader(title: 'حجم الخط القرآني'),
          Card(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          'المقياس الحالي',
                          style: theme.textTheme.titleSmall,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        '$percentLabel%',
                        style: theme.textTheme.titleSmall?.copyWith(
                          color: theme.colorScheme.primary,
                        ),
                      ),
                    ],
                  ),
                  Slider(
                    value: prefs.quranFontScale,
                    min: AppConstants.minQuranFontScale,
                    max: AppConstants.maxQuranFontScale,
                    divisions: 19,
                    onChanged: (value) async {
                      final failure = await notifier.setQuranFontScale(value);
                      if (failure != null && context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(content: Text(failure.message)),
                        );
                      }
                    },
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 20),
          const WirdSectionHeader(title: 'رواية التلاوة الصوتية المفضلة'),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: SegmentedButton<AudioRiwayahPreference>(
                segments: AudioRiwayahPreference.values
                    .map(
                      (r) => ButtonSegment<AudioRiwayahPreference>(
                        value: r,
                        label: Text(r.labelAr),
                      ),
                    )
                    .toList(),
                selected: {prefs.audioRiwayah},
                onSelectionChanged: (selection) async {
                  final failure = await notifier.setAudioRiwayah(
                    selection.first,
                  );
                  if (failure != null && context.mounted) {
                    ScaffoldMessenger.of(context)
                        .showSnackBar(SnackBar(content: Text(failure.message)));
                  }
                },
              ),
            ),
          ),
          const SizedBox(height: 20),
          const WirdSectionHeader(title: 'خطة التفعيل في المراحل القادمة'),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'المرحلة ٣: المصحف الكامل والبحث والعلامات',
                    style: theme.textTheme.titleSmall,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'تضمين نص Tanzil العثماني (114 سورة / 6,236 آية / 604 صفحة) محلياً '
                    'مع بحث FTS5 بدون تشكيل، علامات مرجعية ملوّنة، وحفظ آخر صفحة تلقائياً.',
                    style: theme.textTheme.bodySmall,
                  ),
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 12),
                    child: Divider(),
                  ),
                  Text(
                    'المرحلة ٤: التفسير والتلاوة الصوتية',
                    style: theme.textTheme.titleSmall,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'تضمين التفسير الميسّر للعمل Offline، تحميل التفاسير الأخرى عند الطلب، '
                    'وتلاوة متعددة القراء بروايتي حفص وورش مع العمل بالخلفية والتحميل المحلي.',
                    style: theme.textTheme.bodySmall,
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
