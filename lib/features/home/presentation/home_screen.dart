import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/router/app_router.dart';
import '../../../app/theme/wird_theme.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/providers/core_providers.dart';
import '../../../core/utils/arabic_normalizer.dart';
import '../../../core/widgets/islamic_pattern_painter.dart';
import '../../../core/widgets/state_views.dart';
import '../../hadith/domain/hadith_entities.dart';
import '../../hadith/presentation/hadith_providers.dart';
import '../../hijri_calendar/domain/hijri_calendar_service.dart';
import '../../hijri_calendar/presentation/hijri_providers.dart';
import '../../memorization/presentation/memorization_providers.dart';
import '../../prayer_times/domain/prayer_calculator.dart';
import '../../prayer_times/presentation/prayer_providers.dart';
import '../../quran/domain/quran_entities.dart';
import '../../quran/presentation/khatmah_providers.dart';
import '../../quran/presentation/quran_providers.dart';
import '../../ramadan/domain/ramadan_entities.dart';
import '../../ramadan/presentation/ramadan_providers.dart';
import '../../widgets_studio/presentation/widget_studio_providers.dart';
import '../../worship_tracker/domain/worship_entities.dart';
import '../../worship_tracker/presentation/worship_providers.dart';
import '../domain/home_layout.dart';
import '../domain/quick_wird_helper.dart';
import 'home_layout_providers.dart';

/// Home dashboard displaying the Wird brand hero banner, modular customizable
/// cards (drag-reordered & toggled), active offline settings, and module links.
class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final ext = context.wirdColors;
    final prefs = ref.watch(userPreferencesProvider);
    final connectivityAsync = ref.watch(isOnlineProvider);

    final isOnline = connectivityAsync.asData?.value ?? false;
    final prayerState = ref.watch(prayerTimesProvider);
    final now = ref.watch(clockProvider).asData?.value ?? DateTime.now();
    final todayHijri = ref.watch(todayHijriProvider);
    final hijriLabel = HijriCalendarService.formatHijriDate(
      todayHijri,
      useArabicDigits: prefs.useArabicDigits,
    );
    final nextInfo = prayerState.schedule.nextPrayer(now);
    final nextTime = PrayerCalculator.formatTime24(
      nextInfo.time,
      useArabicDigits: prefs.useArabicDigits,
    );
    final countdown = PrayerCalculator.formatCountdown(
      nextInfo.remaining,
      useArabicDigits: prefs.useArabicDigits,
    );
    final fontPercent = ArabicNormalizer.formatNumber(
      (prefs.quranFontScale * 100).round(),
      useArabicDigits: prefs.useArabicDigits,
    );
    final dailyHadith = ref.watch(dailyHadithProvider);
    final isRamadanActive = ref.watch(isRamadanActiveProvider);
    final ramadanPrefs = ref.watch(ramadanProvider.select((s) => s.prefs));
    final ramadanCountdown = isRamadanActive
        ? ImsakiyahCalculator.countdown(
            schedule: prayerState.schedule,
            now: now,
            imsakOffsetMinutes: ramadanPrefs.imsakOffsetMinutes,
          )
        : null;
    final layout = ref.watch(homeLayoutProvider);
    final khatmah = ref.watch(khatmahProvider);
    final memState = ref.watch(memorizationReviewProvider);
    final worshipLogs = ref.watch(worshipTrackerProvider);
    final todayKey = WorshipCalculator.dateKey(now);
    final todayLog = worshipLogs[todayKey];
    final dueCount = memState.dueToday(now).length;

    Widget? buildModuleCard(HomeCardId id) {
      switch (id) {
        case HomeCardId.ramadanBanner:
          if (ramadanCountdown == null) {
            return null;
          }
          return Card(
            color: ext.goldContainer,
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: () => context.push(AppRoutes.ramadan),
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Row(
                  children: [
                    Icon(Icons.nights_stay_rounded, color: ext.goldAccent),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'وضع رمضان مفعّل • ${ramadanCountdown.labelAr}',
                            style: theme.textTheme.titleSmall,
                          ),
                          Text(
                            'اضغط لفتح الإمساكية وخطط الختم والمتابعة',
                            style: theme.textTheme.bodySmall,
                          ),
                        ],
                      ),
                    ),
                    Text(
                      PrayerCalculator.formatCountdown(
                        ramadanCountdown.remaining,
                        useArabicDigits: prefs.useArabicDigits,
                      ),
                      textDirection: TextDirection.ltr,
                      style: theme.textTheme.titleSmall?.copyWith(
                        color: theme.colorScheme.primary,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );

        case HomeCardId.nextPrayer:
          return Card(
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: () => context.go(AppRoutes.prayerTimes),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Row(
                  children: [
                    Container(
                      width: 46,
                      height: 46,
                      decoration: BoxDecoration(
                        color: ext.subtleBadgeSurface,
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Icon(
                        Icons.access_time_filled_rounded,
                        color: theme.colorScheme.primary,
                        size: 24,
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            nextInfo.isTomorrow
                                ? 'الصلاة القادمة (غداً): ${nextInfo.type.labelAr}'
                                : 'الصلاة القادمة: ${nextInfo.type.labelAr}',
                            style: theme.textTheme.titleSmall,
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '${prayerState.settings.location.cityNameAr} • الساعة $nextTime',
                            style: theme.textTheme.bodySmall,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      countdown,
                      textDirection: TextDirection.ltr,
                      style: theme.textTheme.titleMedium?.copyWith(
                        color: theme.colorScheme.primary,
                        fontWeight: FontWeight.w700,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );

        case HomeCardId.dailyHadith:
          if (dailyHadith == null) {
            return null;
          }
          return _DailyHadithCard(
            hadith: dailyHadith,
            useArabicDigits: prefs.useArabicDigits,
            onTap: () =>
                context.push('${AppRoutes.hadithDetail}?id=${dailyHadith.id}'),
          );

        case HomeCardId.dailyAyah:
          return _DailyAyahHomeCard(
            now: now,
            useArabicDigits: prefs.useArabicDigits,
          );

        case HomeCardId.quickWird:
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const WirdSectionHeader(title: 'الورد السريع'),
              _QuickWirdStrip(now: now),
            ],
          );

        case HomeCardId.khatmahProgress:
          final donePages = khatmah?.completedPages ?? 0;
          final ratio = khatmah == null
              ? 0.0
              : (donePages / QuranConstants.totalPages).clamp(0.0, 1.0);
          final pctStr = ArabicNormalizer.formatNumber(
            (ratio * 100).round(),
            useArabicDigits: prefs.useArabicDigits,
          );
          final doneStr = ArabicNormalizer.formatNumber(
            donePages,
            useArabicDigits: prefs.useArabicDigits,
          );
          final totalStr = ArabicNormalizer.formatNumber(
            QuranConstants.totalPages,
            useArabicDigits: prefs.useArabicDigits,
          );
          return Card(
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: () => context.push(AppRoutes.quranKhatmah),
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(
                          Icons.auto_graph_rounded,
                          color: theme.colorScheme.primary,
                          size: 20,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'تقدم الختمة اليومية',
                            style: theme.textTheme.titleSmall,
                          ),
                        ),
                        Text(
                          khatmah == null ? 'ابدأ خطة' : '$pctStr%',
                          style: theme.textTheme.labelLarge?.copyWith(
                            color: theme.colorScheme.primary,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      khatmah == null
                          ? 'خطّط لختم القرآن مع إعادة التوزيع الذكي لورد اليوم'
                          : 'أنجزت $doneStr من $totalStr صفحة',
                      style: theme.textTheme.bodySmall,
                    ),
                    if (khatmah != null) ...[
                      const SizedBox(height: 8),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(8),
                        child: LinearProgressIndicator(
                          value: ratio,
                          minHeight: 7,
                          backgroundColor: ext.subtleBadgeSurface,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          );

        case HomeCardId.memorizationDue:
          final dueStr = ArabicNormalizer.formatNumber(
            dueCount,
            useArabicDigits: prefs.useArabicDigits,
          );
          return Card(
            clipBehavior: Clip.antiAlias,
            child: ListTile(
              leading: Icon(
                Icons.psychology_outlined,
                color: theme.colorScheme.primary,
              ),
              title: const Text('مراجعة الحفظ المستحقة'),
              subtitle: Text(
                dueCount > 0
                    ? 'لديك $dueStr سور مستحقة للمراجعة اليوم (SM-2)'
                    : 'لا توجد سور متأخرة اليوم — أضف سورك المحفوظة للمتابعة',
              ),
              trailing: const Icon(Icons.chevron_right_rounded),
              onTap: () => context.push(AppRoutes.quranMemorization),
            ),
          );

        case HomeCardId.worshipTracker:
          final coreDone = todayLog?.completedCoreCount ?? 0;
          final coreDoneStr = ArabicNormalizer.formatNumber(
            coreDone,
            useArabicDigits: prefs.useArabicDigits,
          );
          final coreTotalStr = ArabicNormalizer.formatNumber(
            DailyWorshipLog.totalCoreItems,
            useArabicDigits: prefs.useArabicDigits,
          );
          return Card(
            clipBehavior: Clip.antiAlias,
            child: ListTile(
              leading: Icon(
                Icons.checklist_rounded,
                color: theme.colorScheme.primary,
              ),
              title: const Text('متتبع العبادات اليومي'),
              subtitle: Text(
                'إنجاز اليوم: $coreDoneStr من $coreTotalStr عبادة أساسية',
              ),
              trailing: const Icon(Icons.chevron_right_rounded),
              onTap: () => context.push(AppRoutes.worshipTracker),
            ),
          );

        case HomeCardId.libraryPortal:
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const WirdSectionHeader(title: 'المكتبة والأدوات الإسلامية'),
              _ModuleLinkCard(
                icon: Icons.radio_rounded,
                title: 'إذاعات القرآن المباشرة',
                subtitle: 'بث مباشر من مكة والقاهرة والجزائر، والتفسير والرقية والسيرة وإذاعات القراء',
                badgeLabel: 'مباشر',
                isReady: true,
                onTap: () => context.push(AppRoutes.liveRadio),
              ),
              const SizedBox(height: 10),
              _ModuleLinkCard(
                icon: Icons.health_and_safety_outlined,
                title: 'الرقية الشرعية الشاملة',
                subtitle: 'آيات عثمانية وأدعية نبوية صحيحة بعداد تفاعلي + استماع وتحميل محلي لعدة قراء',
                badgeLabel: 'محلي',
                isReady: true,
                onTap: () => context.push(AppRoutes.ruqyah),
              ),
              const SizedBox(height: 10),
              _ModuleLinkCard(
                icon: Icons.mosque_outlined,
                title: 'دليل العمرة والحج والفقه',
                subtitle: 'خطوات المناسك والأدعية، عداد أشواط الطواف والسعي (7 أشواط)، وسجود السهو والتلاوة',
                badgeLabel: 'محلي',
                isReady: true,
                onTap: () => context.push(AppRoutes.manasik),
              ),
              const SizedBox(height: 10),
              _ModuleLinkCard(
                icon: Icons.menu_book_outlined,
                title: 'الأربعون النووية',
                subtitle: '42 حديثاً كاملاً بالشرح والفوائد، بحث فوري، مفضلة ومشاركة كصورة',
                badgeLabel: 'محلي',
                isReady: true,
                onTap: () => context.push(AppRoutes.hadith),
              ),
              const SizedBox(height: 10),
              _ModuleLinkCard(
                icon: Icons.brightness_7_outlined,
                title: 'أسماء الله الحسنى',
                subtitle: '99 اسماً بالتشكيل الصحيح والمعاني والدلالات الإيمانية دون إنترنت',
                badgeLabel: 'محلي',
                isReady: true,
                onTap: () => context.push(AppRoutes.asmaAllah),
              ),
              const SizedBox(height: 10),
              _ModuleLinkCard(
                icon: Icons.calculate_outlined,
                title: 'حاسبة الزكاة',
                subtitle: 'النقود والذهب (24/21/18) والفضة وعروض التجارة والديون بالدينار الجزائري وغيره',
                badgeLabel: 'محلي',
                isReady: true,
                onTap: () => context.push(AppRoutes.zakat),
              ),
              const SizedBox(height: 10),
              _ModuleLinkCard(
                icon: Icons.checklist_rounded,
                title: 'متتبع العبادات اليومي',
                subtitle: 'متابعة الصلوات الخمس والسنن والأوراد والصيام وسلسلة الالتزام بخصوصية تامة',
                badgeLabel: 'محلي',
                isReady: true,
                onTap: () => context.push(AppRoutes.worshipTracker),
              ),
              const SizedBox(height: 10),
              _ModuleLinkCard(
                icon: Icons.nights_stay_outlined,
                title: 'وضع رمضان والإمساكية',
                subtitle: 'عداد الإفطار/الإمساك، إمساكية الشهر Offline، تصدير PDF/صورة، وخطط الختم',
                badgeLabel: 'موسمي',
                isReady: true,
                onTap: () => context.push(AppRoutes.ramadan),
              ),
              const SizedBox(height: 10),
              _ModuleLinkCard(
                icon: Icons.event_repeat_outlined,
                title: 'متتبع القضاء (الصيام والصلوات)',
                subtitle: 'متابعة أيام الصيام والصلوات الفائتة مع السبب والسجل وحماية الخصوصية',
                badgeLabel: 'خاص',
                isReady: true,
                onTap: () => context.push(AppRoutes.qada),
              ),
              const SizedBox(height: 10),
              _ModuleLinkCard(
                icon: Icons.library_music_outlined,
                title: 'مكتبة القرآن الصوتي MP3',
                subtitle: '34 قارئاً ومصحفاً (حفص وورش) بصور القراء، قوائم التشغيل، وطابور التحميل',
                badgeLabel: 'MP3',
                isReady: true,
                onTap: () => context.push(AppRoutes.audioLibrary),
              ),
              const SizedBox(height: 10),
              _ModuleLinkCard(
                icon: Icons.child_care_rounded,
                title: 'ركن الطفل المسلم',
                subtitle: 'المصحف المعلّم لجزء عمّ (37 سورة بالتلقين)، النجوم والأوسمة، وأذكار الطفل',
                badgeLabel: 'للعائلة',
                isReady: true,
                onTap: () => context.push(AppRoutes.kidsCorner),
              ),
              const SizedBox(height: 10),
              _ModuleLinkCard(
                icon: Icons.auto_stories_rounded,
                title: 'المكتبة المعرفية',
                subtitle: 'السيرة النبوية المختصرة، قصص الأنبياء، وفقه العبادات (سؤال وجواب) Offline',
                badgeLabel: 'محلي',
                isReady: true,
                onTap: () => context.push(AppRoutes.knowledgeLibrary),
              ),
            ],
          );
      }
    }

    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
          children: [
            _HeroBanner(
              quranFontScale: prefs.quranFontScale,
              isOnline: isOnline,
              hijriLabel: hijriLabel,
              ext: ext,
            ),
            const SizedBox(height: 10),
            Align(
              alignment: AlignmentDirectional.centerEnd,
              child: TextButton.icon(
                onPressed: () => context.push(AppRoutes.homeCustomize),
                icon: const Icon(Icons.dashboard_customize_outlined, size: 18),
                label: const Text('تخصيص الرئيسية'),
              ),
            ),
            for (final id in layout.visibleCards) ...[
              if (buildModuleCard(id) case final card?) ...[
                const SizedBox(height: 12),
                card,
              ],
            ],
            const SizedBox(height: 22),
            WirdSectionHeader(
              title: 'إعداداتك الفعّالة الآن',
              trailing: TextButton(
                onPressed: () => context.go(AppRoutes.settings),
                child: const Text('تعديل'),
              ),
            ),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  children: [
                    _ConfigSummaryRow(
                      icon: Icons.mosque_outlined,
                      label: 'هيئة الحساب',
                      value: prefs.calculationMethod.labelAr,
                    ),
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 12),
                      child: Divider(),
                    ),
                    _ConfigSummaryRow(
                      icon: Icons.record_voice_over_outlined,
                      label: 'رواية التلاوة الصوتية',
                      value: prefs.audioRiwayah.labelAr,
                    ),
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 12),
                      child: Divider(),
                    ),
                    _ConfigSummaryRow(
                      icon: Icons.palette_outlined,
                      label: 'المظهر وحجم خط المصحف',
                      value: '${prefs.themeMode.labelAr} • $fontPercent%',
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 24),
            const WirdSectionHeader(title: 'أقسام التطبيق'),
            _ModuleLinkCard(
              icon: Icons.menu_book_rounded,
              title: 'القرآن الكريم',
              subtitle:
                  'تابع قراءتك من صفحة ${ArabicNormalizer.formatNumber(prefs.lastQuranPage, useArabicDigits: prefs.useArabicDigits)} • رسم عثماني وبحث فوري دون إنترنت',
              badgeLabel: 'جاهز',
              isReady: true,
              onTap: () => context.go(AppRoutes.quran),
            ),
            const SizedBox(height: 12),
            _ModuleLinkCard(
              icon: Icons.access_time_filled_rounded,
              title: 'مواقيت الصلاة والأذان',
              subtitle:
                  'حساب فلكي دون إنترنت مع عداد تنازلي وإشعارات أذان دقيقة',
              badgeLabel: 'جاهز',
              isReady: true,
              onTap: () => context.go(AppRoutes.prayerTimes),
            ),
            const SizedBox(height: 12),
            _ModuleLinkCard(
              icon: Icons.explore_rounded,
              title: 'اتجاه القبلة',
              subtitle: 'بوصلة دقيقة بتصحيح الانحراف المغناطيسي WMM2025 وتنبيه المعايرة',
              badgeLabel: 'جاهز',
              isReady: true,
              onTap: () => context.push(AppRoutes.qibla),
            ),
            const SizedBox(height: 12),
            _ModuleLinkCard(
              icon: Icons.auto_awesome_rounded,
              title: 'الأذكار والمسبحة والتقويم',
              subtitle: 'حصن المسلم دون إنترنت، مسبحة إلكترونية محفوظة، وتقويم هجري بتعديل الرؤية',
              badgeLabel: 'جاهز',
              isReady: true,
              onTap: () => context.go(AppRoutes.adhkar),
            ),
            const SizedBox(height: 12),
            _ModuleLinkCard(
              icon: Icons.tune_rounded,
              title: 'الإعدادات والمصادر',
              subtitle:
                  'تحكّم فوري بالمظهر، حجم الخطوط، هيئة الحساب، والتراخيص',
              badgeLabel: 'جاهز',
              isReady: true,
              onTap: () => context.go(AppRoutes.settings),
            ),
            const SizedBox(height: 20),
            Center(
              child: Text(
                '${AppConstants.appName} — الإصدار '
                '${ArabicNormalizer.toArabicDigits(AppConstants.appVersion)}',
                style: theme.textTheme.bodySmall,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _HeroBanner extends StatelessWidget {
  const _HeroBanner({
    required this.quranFontScale,
    required this.isOnline,
    required this.hijriLabel,
    required this.ext,
  });

  final double quranFontScale;
  final bool isOnline;
  final String hijriLabel;
  final WirdThemeColors ext;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return ClipRRect(
      borderRadius: BorderRadius.circular(24),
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
                  color: Colors.white.withValues(alpha: 0.065),
                  cellSize: 64,
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(22),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              AppConstants.appName,
                              style: theme.textTheme.displaySmall?.copyWith(
                                color: Colors.white,
                                letterSpacing: 0.5,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              hijriLabel,
                              style: theme.textTheme.labelMedium?.copyWith(
                                color: ext.goldAccent,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              AppConstants.appTagline,
                              style: theme.textTheme.bodyMedium?.copyWith(
                                color: Colors.white.withValues(alpha: 0.86),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(
                            color: ext.goldAccent.withValues(alpha: 0.45),
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              isOnline
                                  ? Icons.cloud_done_outlined
                                  : Icons.offline_pin_outlined,
                              size: 14,
                              color: ext.goldAccent,
                            ),
                            const SizedBox(width: 5),
                            Text(
                              isOnline ? 'متصل' : 'وضع محلي',
                              style: theme.textTheme.labelSmall?.copyWith(
                                color: Colors.white,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 22),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 14,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.black.withValues(alpha: 0.16),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: ext.goldAccent.withValues(alpha: 0.28),
                      ),
                    ),
                    child: Column(
                      children: [
                        Text(
                          '﴿ أَلَا بِذِكْرِ اللَّهِ تَطْمَئِنُّ الْقُلُوبُ ﴾',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontFamily: AppConstants.quranFontFamily,
                            fontSize: 20 * quranFontScale.clamp(0.9, 1.35),
                            height: 2.0,
                            color: Colors.white,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'سورة الرعد • الآية ٢٨',
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: ext.goldAccent,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ConfigSummaryRow extends StatelessWidget {
  const _ConfigSummaryRow({
    required this.icon,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final ext = context.wirdColors;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: ext.subtleBadgeSurface,
            borderRadius: BorderRadius.circular(10),
          ),
          child: Icon(icon, size: 18, color: theme.colorScheme.primary),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label, style: theme.textTheme.bodySmall),
              const SizedBox(height: 2),
              Text(value, style: theme.textTheme.titleSmall),
            ],
          ),
        ),
      ],
    );
  }
}

class _ModuleLinkCard extends StatelessWidget {
  const _ModuleLinkCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.badgeLabel,
    required this.onTap,
    this.isReady = false,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final String badgeLabel;
  final VoidCallback onTap;
  final bool isReady;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final ext = context.wirdColors;
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              Container(
                width: 46,
                height: 46,
                decoration: BoxDecoration(
                  color: isReady ? ext.subtleBadgeSurface : ext.goldContainer,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(
                  icon,
                  color: isReady ? theme.colorScheme.primary : ext.goldAccent,
                  size: 24,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            title,
                            style: theme.textTheme.titleMedium,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: isReady
                                ? ext.subtleBadgeSurface
                                : ext.goldContainer,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            badgeLabel,
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: isReady
                                  ? theme.colorScheme.primary
                                  : ext.goldAccent,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(subtitle, style: theme.textTheme.bodySmall),
                  ],
                ),
              ),
              const SizedBox(width: 6),
              Icon(
                Icons.chevron_right_rounded,
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DailyHadithCard extends StatelessWidget {
  const _DailyHadithCard({
    required this.hadith,
    required this.useArabicDigits,
    required this.onTap,
  });

  final NawawiHadith hadith;
  final bool useArabicDigits;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final ext = context.wirdColors;
    final numStr = ArabicNormalizer.formatNumber(
      hadith.id,
      useArabicDigits: useArabicDigits,
    );

    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: ext.goldContainer,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      'حديث اليوم • $numStr',
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: ext.goldAccent,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  const Spacer(),
                  Icon(
                    Icons.chevron_right_rounded,
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Text(hadith.title, style: theme.textTheme.titleSmall),
              const SizedBox(height: 6),
              Text(
                hadith.text,
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.bodySmall?.copyWith(height: 1.65),
              ),
              const SizedBox(height: 8),
              Text(
                '${hadith.narrator} • ${hadith.source}',
                style: theme.textTheme.labelSmall?.copyWith(
                  color: theme.colorScheme.primary,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _QuickWirdStrip extends StatelessWidget {
  const _QuickWirdStrip({required this.now});

  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final ext = context.wirdColors;
    final items = QuickWirdHelper.itemsFor(now);

    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final item in items)
          SizedBox(
            width: double.infinity,
            child: Card(
              clipBehavior: Clip.antiAlias,
              color: item.isHighlighted ? ext.goldContainer : null,
              shape: item.isHighlighted
                  ? RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                      side: BorderSide(color: ext.goldAccent, width: 1.2),
                    )
                  : null,
              child: InkWell(
                onTap: () => context.push(item.route),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 12,
                  ),
                  child: Row(
                    children: [
                      Icon(
                        item.isHighlighted
                            ? Icons.auto_awesome_rounded
                            : Icons.menu_book_rounded,
                        size: 20,
                        color: item.isHighlighted
                            ? ext.goldAccent
                            : theme.colorScheme.primary,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Wrap(
                              spacing: 8,
                              runSpacing: 4,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: [
                                Text(
                                  item.titleAr,
                                  style: theme.textTheme.titleSmall,
                                ),
                                if (item.highlightBadgeAr != null)
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                      vertical: 2,
                                    ),
                                    decoration: BoxDecoration(
                                      color: ext.goldAccent.withValues(
                                        alpha: 0.22,
                                      ),
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                    child: Text(
                                      item.highlightBadgeAr!,
                                      style: theme.textTheme.labelSmall
                                          ?.copyWith(
                                            color: theme.colorScheme.onSurface,
                                            fontWeight: FontWeight.w700,
                                          ),
                                    ),
                                  ),
                              ],
                            ),
                            Text(
                              item.subtitleAr,
                              style: theme.textTheme.bodySmall,
                            ),
                          ],
                        ),
                      ),
                      Icon(
                        Icons.chevron_right_rounded,
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class _DailyAyahHomeCard extends ConsumerWidget {
  const _DailyAyahHomeCard({required this.now, required this.useArabicDigits});

  final DateTime now;
  final bool useArabicDigits;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final ext = context.wirdColors;
    final dayOfYear = DateTime.utc(
      now.year,
      now.month,
      now.day,
    ).difference(DateTime.utc(now.year)).inDays;
    final refEntry =
        kDailyWidgetAyahRefs[dayOfYear % kDailyWidgetAyahRefs.length];
    final riwayah = ref.watch(quranRiwayahProvider);
    final surahNum = ArabicNormalizer.formatNumber(
      refEntry.surah,
      useArabicDigits: useArabicDigits,
    );
    final ayahNum = ArabicNormalizer.formatNumber(
      refEntry.ayah,
      useArabicDigits: useArabicDigits,
    );

    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => context.push(
          '${AppRoutes.quranRead}?surah=${refEntry.surah}&ayah=${refEntry.ayah}',
        ),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: FutureBuilder(
            future: ref
                .read(quranRepositoryProvider)
                .getSurahAyahs(refEntry.surah, riwayah: riwayah),
            builder: (context, snapshot) {
              final ayahs = snapshot.data?.valueOrNull ?? const <AyahEntry>[];
              AyahEntry? found;
              for (final a in ayahs) {
                if (a.ayahNumber == refEntry.ayah) {
                  found = a;
                  break;
                }
              }
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: ext.subtleBadgeSurface,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text(
                          'آية اليوم • $surahNum:$ayahNum',
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: theme.colorScheme.primary,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      const Spacer(),
                      Icon(
                        Icons.chevron_right_rounded,
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  if (found != null)
                    Text(
                      '﴿ ${found.textUthmani} ﴾',
                      style: TextStyle(
                        fontFamily: riwayah == QuranRiwayah.warsh
                            ? AppConstants.warshFontFamily
                            : AppConstants.quranFontFamily,
                        fontSize: 19,
                        height: 1.9,
                        color: theme.colorScheme.onSurface,
                      ),
                    )
                  else
                    Text(
                      'اضغط لفتح وتدبّر آية اليوم في المصحف الشريف',
                      style: theme.textTheme.bodyMedium,
                    ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}
