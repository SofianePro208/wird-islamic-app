import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/router/app_router.dart';
import '../../../app/theme/wird_theme.dart';
import '../../../core/providers/core_providers.dart';
import '../../../core/utils/arabic_normalizer.dart';
import '../../../core/widgets/state_views.dart';

/// Phase 1 Adhkar, Tasbih, and Hijri module overview displaying the saved
/// crescent-sighting offset and ready schema summary for Phase 6.
class AdhkarOverviewScreen extends ConsumerWidget {
  const AdhkarOverviewScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final ext = context.wirdColors;
    final prefs = ref.watch(userPreferencesProvider);
    final offset = prefs.hijriOffsetDays;
    final offsetLabel = offset == 0
        ? 'بدون تعديل (٠)'
        : '${offset > 0 ? '+' : ''}'
              '${ArabicNormalizer.formatNumber(offset, useArabicDigits: prefs.useArabicDigits)} يوم';

    return Scaffold(
      appBar: AppBar(title: const Text('الأذكار والمسبحة والتقويم')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: ext.goldContainer,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(
                      Icons.calendar_month_rounded,
                      color: ext.goldAccent,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'تعديل رؤية الهلال اليدوي',
                          style: theme.textTheme.bodySmall,
                        ),
                        Text(offsetLabel, style: theme.textTheme.titleSmall),
                      ],
                    ),
                  ),
                  TextButton(
                    onPressed: () => context.go(AppRoutes.settings),
                    child: const Text('ضبط'),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 20),
          const WirdSectionHeader(title: 'مكونات المرحلة ٦ (100% Offline)'),
          const _PhaseFeatureTile(
            icon: Icons.wb_sunny_outlined,
            title: 'أذكار الصباح والمساء والأدعية',
            description:
                'محتوى حصن المسلم الموثق والمصنّف مع عداد تفاعلي لكل ذكر، '
                'حفظ الإنجاز اليومي، مفضلة، وبحث فوري دون إنترنت.',
          ),
          const SizedBox(height: 12),
          const _PhaseFeatureTile(
            icon: Icons.touch_app_outlined,
            title: 'المسبحة الإلكترونية',
            description:
                'أذكار مسبقة وقابلة للتخصيص مع أهداف (٣٣ / ٩٩ / ١٠٠ / مفتوح) '
                'وحفظ فوري للدورات والمجموع اليومي والتراكمي محلياً.',
          ),
          const SizedBox(height: 12),
          const _PhaseFeatureTile(
            icon: Icons.event_note_outlined,
            title: 'التقويم الهجري والمناسبات',
            description:
                'تقويم مزدوج (هجري وميلادي) دون إنترنت مع تعديل الرؤية (-٢ إلى +٢ يوم) '
                'وقائمة المناسبات الإسلامية القادمة وتذكيراتها.',
          ),
        ],
      ),
    );
  }
}

class _PhaseFeatureTile extends StatelessWidget {
  const _PhaseFeatureTile({
    required this.icon,
    required this.title,
    required this.description,
  });

  final IconData icon;
  final String title;
  final String description;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final ext = context.wirdColors;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: ext.subtleBadgeSurface,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(icon, color: theme.colorScheme.primary, size: 22),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: theme.textTheme.titleSmall),
                  const SizedBox(height: 4),
                  Text(description, style: theme.textTheme.bodySmall),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
