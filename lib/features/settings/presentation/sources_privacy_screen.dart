import 'package:material_ui/material_ui.dart';

import '../../../app/theme/wird_theme.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/widgets/islamic_pattern_painter.dart';
import '../../../core/widgets/state_views.dart';

/// Dedicated Sources & Privacy screen explaining Wird's zero-ads, zero-tracking,
/// 100%-local privacy pledge alongside full scholarly and technical provenance.
class SourcesPrivacyScreen extends StatelessWidget {
  const SourcesPrivacyScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final ext = context.wirdColors;

    return Scaffold(
      appBar: AppBar(title: const Text('المصادر والخصوصية')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 36),
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(22),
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
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(
                          Icons.shield_outlined,
                          color: ext.goldAccent,
                          size: 32,
                        ),
                        const SizedBox(height: 10),
                        Text(
                          'صفر إعلانات • صفر تتبع • محلي 100%',
                          style: theme.textTheme.titleMedium?.copyWith(
                            color: Colors.white,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          'تطبيق «وِرد» يعمل بدون حسابات وبدون خوادم تتبّع وبدون أي إعلانات. جميع عباداتك وعلاماتك المرجعية وملاحظاتك وتسجيلاتك ونسخك الاحتياطية محفوظة محلياً على جهازك فقط.',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: Colors.white.withValues(alpha: 0.92),
                            height: 1.6,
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
          const WirdSectionHeader(title: 'سياسة الخصوصية والأذونات'),
          const Card(
            child: Column(
              children: [
                _InfoRow(
                  icon: Icons.block_rounded,
                  title: 'لا إعلانات ولا تحليلات سلوكية',
                  body: 'لا يحتوي التطبيق على أي مكتبات إعلانات أو تتبّع أو جمع لبيانات الاستخدام أو الموقع.',
                ),
                Divider(),
                _InfoRow(
                  icon: Icons.storage_rounded,
                  title: 'بياناتك لا تغادر جهازك',
                  body: 'العلامات المرجعية، متتبع العبادات، القضاء، الختمة، المسبحة، الملاحظات، وتسجيلات التلاوة تُحفظ محلياً فقط.',
                ),
                Divider(),
                _InfoRow(
                  icon: Icons.location_on_outlined,
                  title: 'الموقع الجغرافي (اختياري)',
                  body: 'يُستخدم محلياً لحساب مواقيت الصلاة وزاوية القبلة والانحراف المغناطيسي فقط، ويمكنك اختيار المدينة يدوياً دون منح الإذن.',
                ),
                Divider(),
                _InfoRow(
                  icon: Icons.mic_none_rounded,
                  title: 'الميكروفون والإشعارات والأذون الخاصة',
                  body: 'لا يُطلب الميكروفون إلا عند استخدام مسجّل التلاوة الذاتي، ولا تُطلب صلاحيات الظهور فوق التطبيقات أو عدم الإزعاج إلا عند تفعيل الميزة يدوياً.',
                ),
              ],
            ),
          ),
          const SizedBox(height: 22),
          const WirdSectionHeader(title: 'المصادر العلمية والبيانات المعتمدة'),
          const Card(
            child: Column(
              children: [
                _SourceTile(
                  title: 'القرآن الكريم — حفص عن عاصم (Tanzil v1.1)',
                  detail: 'النص العثماني الرسمي والنسخة الإملائية المبسطة للفهرسة والبحث، برخصة CC BY 3.0 دون أي تحريف أو تعديل.',
                ),
                Divider(),
                _SourceTile(
                  title: 'القرآن الكريم — ورش عن نافع (KFGQPC v10)',
                  detail: 'النص القرآني العثماني وخط ورش المعتمدان من مجمع الملك فهد لطباعة المصحف الشريف.',
                ),
                Divider(),
                _SourceTile(
                  title: 'التفاسير والعلوم القرآنية',
                  detail: 'التفسير الميسّر (مجمع الملك فهد — مدمج Offline)، التفاسير الإضافية عبر spa5k/tafsir_api، غريب القرآن، أسباب النزول للإمام الواحدي، وفهرس المتشابهات.',
                ),
                Divider(),
                _SourceTile(
                  title: 'الحديث والأذكار والمكتبة المعرفية',
                  detail: 'الأربعون النووية (42 حديثاً كاملاً مع الشرح والفوائد)، حصن المسلم للشيخ سعيد القحطاني، أسماء الله الحسنى، الرقية الشرعية، السيرة النبوية، قصص الأنبياء، وفقه العبادات المختصر.',
                ),
                Divider(),
                _SourceTile(
                  title: 'التلاوات الصوتية والمصاحف المصوّرة',
                  detail: 'فهرس القراء وتوقيتات الآيات عبر MP3Quran.net API v3، وتلاوات الآيات عبر EveryAyah.com، والمصاحف الورقية من مستودعاتها المجانية الموثقة.',
                ),
                Divider(),
                _SourceTile(
                  title: 'مواقيت الصلاة والقبلة والبيانات الجغرافية',
                  detail: 'حسابات فلكية محلية عبر adhan_dart مع دعم وزارة الشؤون الدينية الجزائرية وأم القرى ورابطة العالم الإسلامي والهيئة المصرية وغيرها؛ دليل دول وولايات العالم عبر dr5hn (ODbL-1.0)؛ والبوصلة الأصلية عبر Android SensorManager وGeomagneticField.',
                ),
              ],
            ),
          ),
          const SizedBox(height: 22),
          const WirdSectionHeader(title: 'الشفافية والتراخيص'),
          Card(
            child: ListTile(
              leading: Icon(
                Icons.description_outlined,
                color: theme.colorScheme.primary,
              ),
              title: const Text('تراخيص المكتبات المفتوحة المصدر'),
              subtitle: const Text('وِرد • الإصدار ${AppConstants.appVersion}'),
              trailing: const Icon(Icons.chevron_right_rounded),
              onTap: () => showLicensePage(
                context: context,
                applicationName: AppConstants.appName,
                applicationVersion: AppConstants.appVersion,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({required this.icon, required this.title, required this.body});

  final IconData icon;
  final String title;
  final String body;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: theme.colorScheme.primary, size: 22),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: theme.textTheme.titleSmall),
                const SizedBox(height: 4),
                Text(
                  body,
                  style: theme.textTheme.bodySmall?.copyWith(height: 1.55),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SourceTile extends StatelessWidget {
  const _SourceTile({required this.title, required this.detail});

  final String title;
  final String detail;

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
          Text(
            detail,
            style: theme.textTheme.bodySmall?.copyWith(height: 1.55),
          ),
        ],
      ),
    );
  }
}
