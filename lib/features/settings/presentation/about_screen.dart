import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/router/app_router.dart';
import '../../../app/theme/wird_theme.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/widgets/islamic_pattern_painter.dart';
import '../../../core/widgets/state_views.dart';

/// Credits, content provenance, font licenses, and open-source attributions.
class AboutScreen extends StatelessWidget {
  const AboutScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final ext = context.wirdColors;
    return Scaffold(
      appBar: AppBar(title: const Text('حول وِرد والمصادر')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
        children: [
          ClipRRect(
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
                        cellSize: 52,
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      children: [
                        Text(
                          AppConstants.appName,
                          style: theme.textTheme.displaySmall?.copyWith(
                            color: Colors.white,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          AppConstants.appTagline,
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: Colors.white.withValues(alpha: 0.88),
                          ),
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 10),
                        Text(
                          'الإصدار ${AppConstants.appVersion}',
                          style: theme.textTheme.labelMedium?.copyWith(
                            color: ext.goldAccent,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 22),
          const WirdSectionHeader(title: 'مصادر المحتوى القرآني والإسلامي'),
          const Card(
            child: Column(
              children: [
                _AttributionTile(
                  title: 'مشروع Tanzil — النص القرآني العثماني (v1.1)',
                  subtitle:
                      'مُرخّص بموجب CC BY 3.0 دون أي تعديل في النص الحرفي.',
                  url: AppConstants.tanzilUrl,
                ),
                Divider(),
                _AttributionTile(
                  title: 'الخطوط المدمجة (SIL OFL 1.1)',
                  subtitle: 'IBM Plex Sans Arabic للواجهة و Amiri Quran للرسم العثماني.',
                  url: 'https://fonts.google.com',
                ),
                Divider(),
                _AttributionTile(
                  title: 'التفاسير العربية',
                  subtitle: 'التفسير الميسّر (مجمع الملك فهد — مدمج دون إنترنت) و spa5k/tafsir_api.',
                  url: 'https://alquran.cloud',
                ),
                Divider(),
                _AttributionTile(
                  title: 'التلاوات الصوتية (حفص وورش)',
                  subtitle:
                      'MP3Quran API v4 (السور الكاملة) و EveryAyah (آية بآية).',
                  url: AppConstants.everyAyahBaseUrl,
                ),
                Divider(),
                _AttributionTile(
                  title: 'الأذكار والأدعية (حصن المسلم)',
                  subtitle: 'كتاب حصن المسلم للشيخ سعيد بن علي بن وهف القحطاني عبر osamayy/azkar-db و rn0x/hisn_almuslim_json، والأدعية القرآنية من نص Tanzil.',
                  url: 'https://github.com/rn0x/hisn_almuslim_json',
                ),
                Divider(),
                _AttributionTile(
                  title: 'الأربعون النووية وأسماء الله الحسنى',
                  subtitle: 'متن الأربعين النووية عبر fawazahmed0/hadith-api وشرحها عبر osamayy/40-hadith-nawawi-db؛ أسماء الله الحسنى من كتاب د. سعيد القحطاني عبر rn0x/Names_Of_Allah_Json (MIT).',
                  url: 'https://github.com/rn0x/Names_Of_Allah_Json',
                ),
                Divider(),
                _AttributionTile(
                  title: 'مصحف رواية ورش عن نافع (KFGQPC v10)',
                  subtitle: 'النص القرآني والخط (warsh.10.ttf) من مجمع الملك فهد لطباعة المصحف الشريف عبر thetruetruth/quran-data-kfgqpc، مع مرجع ترقيم حفص للتفسير عبر iptvchecker/content-quran-json (CC BY-SA 4.0).',
                  url: 'https://qurancomplex.gov.sa/en/techquran/dev/',
                ),
                Divider(),
                _AttributionTile(
                  title: 'القبلة والتقويم الهجري',
                  subtitle: 'بوصلة أصلية بـ Kotlin (SensorManager) وتصحيح الانحراف المغناطيسي تلقائياً عبر android.hardware.GeomagneticField، وتحويل تقويم أم القرى (hijri_core).',
                  url:
                      'https://www.ncei.noaa.gov/products/world-magnetic-model',
                ),
              ],
            ),
          ),
          const SizedBox(height: 22),
          const WirdSectionHeader(title: 'الخصوصية وتراخيص البرمجيات المفتوحة'),
          Card(
            child: Column(
              children: [
                ListTile(
                  leading: Icon(
                    Icons.shield_outlined,
                    color: theme.colorScheme.primary,
                  ),
                  title: const Text('سياسة الخصوصية والمصادر الكاملة'),
                  subtitle: const Text('صفر إعلانات، صفر تتبع، عمل محلي 100%'),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () => context.push(AppRoutes.sourcesPrivacy),
                ),
                const Divider(),
                ListTile(
                  leading: Icon(
                    Icons.description_outlined,
                    color: theme.colorScheme.primary,
                  ),
                  title: const Text('عرض تراخيص المكتبات'),
                  subtitle: const Text(
                    'Flutter والحزم البرمجية المستخدمة في وِرد',
                  ),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () => showLicensePage(
                    context: context,
                    applicationName: AppConstants.appName,
                    applicationVersion: AppConstants.appVersion,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _AttributionTile extends StatelessWidget {
  const _AttributionTile({
    required this.title,
    required this.subtitle,
    required this.url,
  });

  final String title;
  final String subtitle;
  final String url;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: theme.textTheme.titleSmall),
          const SizedBox(height: 4),
          Text(subtitle, style: theme.textTheme.bodySmall),
          const SizedBox(height: 6),
          Text(
            url,
            textDirection: TextDirection.ltr,
            style: theme.textTheme.labelSmall?.copyWith(
              color: theme.colorScheme.primary,
            ),
          ),
        ],
      ),
    );
  }
}
