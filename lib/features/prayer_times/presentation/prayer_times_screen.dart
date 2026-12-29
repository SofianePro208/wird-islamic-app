import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/router/app_router.dart';
import '../../../app/theme/wird_design_tokens.dart';
import '../../../app/theme/wird_theme.dart';
import '../../../core/errors/failures.dart';
import '../../../core/providers/core_providers.dart';
import '../../../core/utils/arabic_normalizer.dart';
import '../../../core/utils/wird_number_formatter.dart';
import '../../../core/widgets/islamic_pattern_painter.dart';
import '../../../core/widgets/state_views.dart';
import '../../hijri_calendar/domain/hijri_calendar_service.dart';
import '../../hijri_calendar/presentation/hijri_providers.dart';
import '../../quran/presentation/quran_mini_player.dart';
import '../../traveler/domain/traveler_entities.dart';
import '../../traveler/presentation/traveler_card.dart';
import '../../traveler/presentation/traveler_providers.dart';
import '../domain/prayer_calculator.dart';
import '../domain/prayer_entities.dart';
import 'adhan_diagnostics_screen.dart';
import 'city_picker_sheet.dart';
import 'prayer_providers.dart';

/// Complete offline Prayer Times screen with live next-prayer countdown,
/// GPS detection + manual city fallback, midnight rollover, and quick Adhan toggles.
class PrayerTimesScreen extends ConsumerStatefulWidget {
  const PrayerTimesScreen({super.key});

  @override
  ConsumerState<PrayerTimesScreen> createState() => _PrayerTimesScreenState();
}

class _PrayerTimesScreenState extends ConsumerState<PrayerTimesScreen>
    with WidgetsBindingObserver {
  int _dayOffset = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      final controller = ref.read(prayerTimesProvider.notifier);
      controller.refreshForDate(DateTime.now());
      unawaited(controller.refreshPermissionStatus());
    }
  }

  Future<void> _selectManualCity() async {
    final city = await showCityPickerSheet(context);
    if (city == null || !mounted) {
      return;
    }
    final failure = await ref
        .read(prayerTimesProvider.notifier)
        .selectManualCity(city);
    if (!mounted) {
      return;
    }
    if (failure != null) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(failure.message)));
    } else {
      final suggested = city.suggestedMethod;
      final currentMethod = ref.read(userPreferencesProvider).calculationMethod;
      String msg = 'تم ضبط الموقع على: ${city.nameAr}';
      if (suggested != null && suggested != currentMethod) {
        await ref
            .read(userPreferencesProvider.notifier)
            .setCalculationMethod(suggested);
        msg =
            'تم ضبط الموقع على: ${city.nameAr} • واقتُرِحت هيئة ${suggested.labelAr} (يمكنك تغييرها من الإعدادات)';
      }
      if (!mounted) {
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
    }
  }

  Future<void> _detectGps() async {
    final failure = await ref
        .read(prayerTimesProvider.notifier)
        .detectGpsLocation();
    if (!mounted) {
      return;
    }
    if (failure == null) {
      final city = ref.read(prayerTimesProvider).settings.location.cityNameAr;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('تم تحديث الموقع تلقائياً: $city')),
      );
    }
  }

  Future<void> _cyclePrayerMode(PrayerType prayer) async {
    final state = ref.read(prayerTimesProvider);
    final current = state.settings.modeFor(prayer);
    final next = switch (current) {
      PrayerNotificationMode.adhan => PrayerNotificationMode.shortTakbir,
      PrayerNotificationMode.shortTakbir => PrayerNotificationMode.calmTone,
      PrayerNotificationMode.calmTone => PrayerNotificationMode.silent,
      PrayerNotificationMode.silent => PrayerNotificationMode.off,
      PrayerNotificationMode.off => PrayerNotificationMode.adhan,
    };
    final failure = await ref
        .read(prayerTimesProvider.notifier)
        .setPrayerNotificationMode(prayer, next);
    if (!mounted) {
      return;
    }
    if (failure != null) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(failure.message)));
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('تنبيه ${prayer.labelAr}: ${next.labelAr}'),
          duration: const Duration(seconds: 2),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final ext = context.wirdColors;
    final state = ref.watch(prayerTimesProvider);
    final prefs = ref.watch(userPreferencesProvider);
    final travelerMode = ref.watch(travelerModeProvider);
    final now = ref.watch(clockProvider).asData?.value ?? DateTime.now();

    ref.listen<AsyncValue<DateTime>>(clockProvider, (previous, next) {
      final tick = next.asData?.value;
      if (tick != null) {
        ref.read(prayerTimesProvider.notifier).refreshForDate(tick);
      }
    });

    final todaySchedule = state.schedule;
    final displayDate = DateTime(
      todaySchedule.date.year,
      todaySchedule.date.month,
      todaySchedule.date.day + _dayOffset,
    );
    final schedule = _dayOffset == 0
        ? todaySchedule
        : ref
              .read(prayerCalculatorProvider)
              .calculateDay(
                date: displayDate,
                location: state.settings.location,
                method: prefs.calculationMethod,
                madhab: prefs.madhab,
                offsets: state.settings.offsets,
              );
    final nextInfo = todaySchedule.nextPrayer(now);
    final skyPeriod = DynamicSkyHeader.resolvePeriod(todaySchedule, now);
    final skyPalette = DynamicSkyHeader.paletteFor(
      skyPeriod,
      brightness: theme.brightness,
    );
    final useArabicDigits = prefs.useArabicDigits;
    final gregDateLabel = WirdNumberFormatter.formatDate(
      displayDate,
      'EEEE d MMMM yyyy',
      useArabicDigits: useArabicDigits,
    );
    final hijriInfo = _dayOffset == 0
        ? ref.watch(todayHijriProvider)
        : HijriCalendarService.toHijriWithOffset(
            displayDate,
            offsetDays: prefs.hijriOffsetDays,
          );
    final hijriLabel = HijriCalendarService.formatHijriDate(
      hijriInfo,
      useArabicDigits: useArabicDigits,
    );
    final dateLabel = '$hijriLabel • $gregDateLabel';

    final scheduledText = ArabicNormalizer.formatNumber(
      state.scheduledCount,
      useArabicDigits: useArabicDigits,
    );
    final miniPlayerPad = ref.watch(miniPlayerBottomPaddingProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('مواقيت الصلاة'),
        actions: [
          IconButton(
            tooltip: 'أقرب المساجد',
            onPressed: () async {
              final loc = state.settings.location;
              final ok = await ref
                  .read(wirdPlatformBridgeProvider)
                  .openNearbyMosques(
                    latitude: loc.latitude,
                    longitude: loc.longitude,
                  );
              if (!ok && context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text(
                      'تعذّر فتح تطبيق الخرائط على هذا الجهاز. تحقّق من تثبيت تطبيق خرائط ثم حاول مجدداً.',
                    ),
                  ),
                );
              }
            },
            icon: const Icon(Icons.mosque_outlined),
          ),
          IconButton(
            tooltip: 'اتجاه القبلة',
            onPressed: () => context.push(AppRoutes.qibla),
            icon: const Icon(Icons.explore_outlined),
          ),
          IconButton(
            tooltip: 'الإمساكية الشهرية',
            onPressed: () => context.push(AppRoutes.prayerMonthly),
            icon: const Icon(Icons.calendar_view_month_rounded),
          ),
          IconButton(
            tooltip: 'إعدادات المواقيت والأذان',
            onPressed: () => context.push(AppRoutes.prayerSettings),
            icon: const Icon(Icons.tune_rounded),
          ),
        ],
      ),
      body: GestureDetector(
        behavior: HitTestBehavior.translucent,
        onHorizontalDragEnd: (details) {
          final vx = details.primaryVelocity ?? 0;
          if (vx.abs() < 280) {
            return;
          }
          // RTL Arabic: swipe right moves to earlier day; swipe left moves to next day.
          final delta = vx > 0 ? -1 : 1;
          setState(() {
            _dayOffset = (_dayOffset + delta).clamp(-30, 30);
          });
        },
        child: ListView(
          padding: EdgeInsets.fromLTRB(16, 8, 16, 28 + miniPlayerPad),
          children: [
            _NextPrayerHeroCard(
              location: state.settings.location,
              dateLabel: dateLabel,
              nextInfo: nextInfo,
              useArabicDigits: useArabicDigits,
              isLocating: state.isLocating,
              skyPalette: skyPalette,
              dayOffset: _dayOffset,
              onResetToday: () => setState(() => _dayOffset = 0),
            ),
            const SizedBox(height: 14),
            _QuickActionBar(
              isLocating: state.isLocating,
              onDetectGps: _detectGps,
              onPickCity: _selectManualCity,
              onOpenMonthly: () => context.push(AppRoutes.prayerMonthly),
              onOpenSettings: () => context.push(AppRoutes.prayerSettings),
            ),
            if (state.locationFailure != null) ...[
              const SizedBox(height: 14),
              _LocationRecoveryBanner(
                failure: state.locationFailure!,
                onPickCity: _selectManualCity,
                onRetry: _detectGps,
                onOpenSettings: () {
                  final notifier = ref.read(prayerTimesProvider.notifier);
                  if (state.locationFailure!.code ==
                      'location_service_disabled') {
                    unawaited(notifier.openDeviceLocationServices());
                  } else {
                    unawaited(notifier.openAppLocationSettings());
                  }
                },
              ),
            ] else if (state.settings.location.source ==
                LocationSourceType.defaultFallback) ...[
              const SizedBox(height: 12),
              _DefaultCityHintBanner(
                onDetectGps: _detectGps,
                onPickCity: _selectManualCity,
              ),
            ],
            if (state.notificationStatus != null &&
                state.settings.notificationsEnabled &&
                !state.notificationStatus!.notificationsGranted) ...[
              const SizedBox(height: 12),
              _NotificationPermissionBanner(
                onEnable: () async {
                  final failure = await ref
                      .read(prayerTimesProvider.notifier)
                      .requestNotificationPermissions();
                  if (!context.mounted) {
                    return;
                  }
                  if (failure != null) {
                    ScaffoldMessenger.of(context)
                        .showSnackBar(SnackBar(content: Text(failure.message)));
                  }
                },
              ),
            ] else if (state.settings.notificationsEnabled) ...[
              Consumer(
                builder: (context, ref, _) {
                  final diag = ref
                      .watch(adhanDiagnosticsProvider)
                      .asData
                      ?.value;
                  if (diag == null || !diag.hasCriticalMissing) {
                    return const SizedBox.shrink();
                  }
                  return Padding(
                    padding: const EdgeInsets.only(top: 12),
                    child: Card(
                      color: theme.colorScheme.secondaryContainer,
                      child: ListTile(
                        leading: Icon(
                          Icons.health_and_safety_outlined,
                          color: theme.colorScheme.onSecondaryContainer,
                        ),
                        title: Text(
                          'حسّن موثوقية الأذان في الخلفية',
                          style: theme.textTheme.titleSmall?.copyWith(
                            color: theme.colorScheme.onSecondaryContainer,
                          ),
                        ),
                        subtitle: Text(
                          'توجد صلاحية بطارية أو منبه دقيق تحتاج ضبطاً.',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.colorScheme.onSecondaryContainer,
                          ),
                        ),
                        trailing: const Icon(Icons.chevron_right_rounded),
                        onTap: () => context.push(AppRoutes.adhanDiagnostics),
                      ),
                    ),
                  );
                },
              ),
            ],
            const SizedBox(height: 20),
            WirdSectionHeader(
              title: 'جدول اليوم',
              trailing: state.settings.offsets.hasAnyOffset
                  ? Text(
                      'تعديل يدوي فعّال',
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: ext.goldAccent,
                        fontWeight: FontWeight.w700,
                      ),
                    )
                  : null,
            ),
            Card(
              child: Column(
                children: [
                  for (var i = 0; i < PrayerType.values.length; i++) ...[
                    _PrayerTimeRow(
                      prayer: PrayerType.values[i],
                      time: schedule.timeOf(PrayerType.values[i]),
                      offsetMinutes: state.settings.offsets.forPrayer(
                        PrayerType.values[i],
                      ),
                      mode: state.settings.modeFor(PrayerType.values[i]),
                      notificationsMasterOn:
                          state.settings.notificationsEnabled,
                      isNext:
                          !nextInfo.isTomorrow &&
                          nextInfo.type == PrayerType.values[i],
                      isPassed: schedule.hasPassed(PrayerType.values[i], now),
                      useArabicDigits: useArabicDigits,
                      travelerMode: travelerMode,
                      onCycleMode: () => _cyclePrayerMode(PrayerType.values[i]),
                    ),
                    if (i < PrayerType.values.length - 1) const Divider(),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 20),
            const WirdSectionHeader(title: 'أوقات إيمانية إضافية'),
            _ExtraTimesCard(
              extraTimes: ref
                  .read(prayerCalculatorProvider)
                  .calculateExtraTimes(schedule),
              useArabicDigits: useArabicDigits,
              ext: ext,
              qiyamEnabled: state.settings.smartReminders.witrQiyamEnabled,
              onToggleQiyam: (enabled) async {
                final failure = await ref
                    .read(prayerTimesProvider.notifier)
                    .updateSmartReminders(
                      state.settings.smartReminders.copyWith(
                        witrQiyamEnabled: enabled,
                      ),
                    );
                if (!context.mounted) return;
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(
                      failure?.message ??
                          (enabled
                              ? 'تم تفعيل تنبيه القيام والوتر في الثلث الأخير من الليل.'
                              : 'تم إيقاف تنبيه القيام والوتر.'),
                    ),
                  ),
                );
              },
            ),
            const SizedBox(height: 16),
            TravelerModeCard(
              enabled: travelerMode,
              isLocating: state.isLocating,
              onToggle: (enabled) => unawaited(
                ref
                    .read(travelerModeProvider.notifier)
                    .setEnabled(enabled: enabled),
              ),
              onRefreshGpsAndQibla: _detectGps,
              onOpenQibla: () => context.push(AppRoutes.qibla),
            ),
            const SizedBox(height: 16),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      prefs.calculationMethod.labelAr,
                      style: theme.textTheme.titleSmall,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'المذهب: ${prefs.madhab.labelAr}'
                      ' • التنبيهات المجدولة (7 أيام): '
                      '${state.settings.notificationsEnabled || state.settings.smartReminders.hasAnyEnabled ? scheduledText : 'متوقفة'}',
                      style: theme.textTheme.bodySmall,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'صوت الأذان: ${state.settings.adhanSound.labelAr}'
                      '${state.settings.iqamahEnabled ? ' • الإقامة بعد ${ArabicNormalizer.formatNumber(state.settings.iqamahDelayMinutes, useArabicDigits: useArabicDigits)} د' : ''}',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ExtraTimesCard extends StatelessWidget {
  const _ExtraTimesCard({
    required this.extraTimes,
    required this.useArabicDigits,
    required this.ext,
    required this.qiyamEnabled,
    required this.onToggleQiyam,
  });

  final DailyExtraTimes extraTimes;
  final bool useArabicDigits;
  final WirdThemeColors ext;
  final bool qiyamEnabled;
  final ValueChanged<bool> onToggleQiyam;

  @override
  Widget build(BuildContext context) {
    final duhaStart = PrayerCalculator.formatTime24(
      extraTimes.duhaStart,
      useArabicDigits: useArabicDigits,
    );
    final duhaEnd = PrayerCalculator.formatTime24(
      extraTimes.duhaEnd,
      useArabicDigits: useArabicDigits,
    );
    final midnight = PrayerCalculator.formatTime24(
      extraTimes.islamicMidnight,
      useArabicDigits: useArabicDigits,
    );
    final lastThird = PrayerCalculator.formatTime24(
      extraTimes.lastThirdOfNight,
      useArabicDigits: useArabicDigits,
    );

    return Card(
      child: Column(
        children: [
          _ExtraTimeRow(
            icon: Icons.wb_sunny_outlined,
            accentColor: ext.goldAccent,
            title: 'وقت صلاة الضحى',
            subtitle: 'يبدأ بعد الشروق بـ 15 د وينتهي قبل الظهر بـ 10 د',
            timeLabel: '$duhaStart – $duhaEnd',
          ),
          const Divider(),
          _ExtraTimeRow(
            icon: Icons.bedtime_outlined,
            accentColor: Theme.of(context).colorScheme.primary,
            title: 'منتصف الليل الشرعي',
            subtitle: 'منتصف المدة بين المغرب وفجر اليوم التالي',
            timeLabel: midnight,
          ),
          const Divider(),
          _ExtraTimeRow(
            icon: Icons.nights_stay_rounded,
            accentColor: Theme.of(context).colorScheme.primary,
            title: 'الثلث الأخير من الليل',
            subtitle: 'المغرب + ثلثا المدة بين المغرب وفجر اليوم التالي',
            timeLabel: lastThird,
          ),
          const Divider(),
          SwitchListTile(
            dense: true,
            secondary: Icon(
              Icons.alarm_outlined,
              color: Theme.of(context).colorScheme.primary,
            ),
            title: const Text('تنبيه لطيف للوتر وقيام الليل'),
            subtitle: const Text(
              'في ثلث الليل الأخير (قابل للتعديل من الإعدادات)',
            ),
            value: qiyamEnabled,
            onChanged: onToggleQiyam,
          ),
        ],
      ),
    );
  }
}

class _ExtraTimeRow extends StatelessWidget {
  const _ExtraTimeRow({
    required this.icon,
    required this.accentColor,
    required this.title,
    required this.subtitle,
    required this.timeLabel,
  });

  final IconData icon;
  final Color accentColor;
  final String title;
  final String subtitle;
  final String timeLabel;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: Icon(icon, size: 20, color: accentColor),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: double.infinity,
                  child: Wrap(
                    alignment: WrapAlignment.spaceBetween,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: 8,
                    runSpacing: 4,
                    children: [
                      Text(title, style: theme.textTheme.titleSmall),
                      Text(
                        timeLabel,
                        textDirection: TextDirection.ltr,
                        style: theme.textTheme.titleSmall?.copyWith(
                          color: accentColor,
                          fontWeight: FontWeight.w700,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 2),
                Text(subtitle, style: theme.textTheme.bodySmall),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _NextPrayerHeroCard extends StatelessWidget {
  const _NextPrayerHeroCard({
    required this.location,
    required this.dateLabel,
    required this.nextInfo,
    required this.useArabicDigits,
    required this.isLocating,
    required this.skyPalette,
    required this.dayOffset,
    required this.onResetToday,
  });

  final PrayerLocation location;
  final String dateLabel;
  final NextPrayerInfo nextInfo;
  final bool useArabicDigits;
  final bool isLocating;
  final DynamicSkyPalette skyPalette;
  final int dayOffset;
  final VoidCallback onResetToday;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final timeText = PrayerCalculator.formatTime24(
      nextInfo.time,
      useArabicDigits: useArabicDigits,
    );
    final countdownText = PrayerCalculator.formatCountdown(
      nextInfo.remaining,
      useArabicDigits: useArabicDigits,
    );

    final dayHint = switch (dayOffset) {
      0 => null,
      1 => 'غداً',
      -1 => 'أمس',
      > 1 =>
        'بعد ${ArabicNormalizer.formatNumber(dayOffset, useArabicDigits: useArabicDigits)} أيام',
      _ =>
        'قبل ${ArabicNormalizer.formatNumber(dayOffset.abs(), useArabicDigits: useArabicDigits)} أيام',
    };

    return ClipRRect(
      borderRadius: BorderRadius.circular(WirdDesignTokens.heroRadius),
      child: AnimatedContainer(
        duration: WirdDesignTokens.motionDuration(
          context,
          normal: const Duration(milliseconds: 450),
        ),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: AlignmentDirectional.topStart,
            end: AlignmentDirectional.bottomEnd,
            colors: [skyPalette.start, skyPalette.end],
          ),
        ),
        child: Stack(
          children: [
            Positioned.fill(
              child: CustomPaint(
                painter: IslamicPatternPainter(
                  color: Colors.white.withValues(
                    alpha: WirdDesignTokens.heroPatternOpacity,
                  ),
                  cellSize: 60,
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(
                        Icons.location_on_rounded,
                        size: 16,
                        color: skyPalette.accent,
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          location.countryAr.isNotEmpty
                              ? '${location.cityNameAr}، ${location.countryAr}'
                              : location.cityNameAr,
                          style: theme.textTheme.titleSmall?.copyWith(
                            color: skyPalette.foreground,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                          isLocating
                              ? 'جاري التحديد...'
                              : location.source.labelAr,
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: skyPalette.foreground,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          dateLabel,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: skyPalette.foreground.withValues(
                              alpha: 0.85,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        skyPalette.period.labelAr,
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: skyPalette.accent,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                  if (dayHint != null) ...[
                    const SizedBox(height: 8),
                    Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: InkWell(
                        borderRadius: BorderRadius.circular(16),
                        onTap: onResetToday,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.16),
                            borderRadius: BorderRadius.circular(16),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.today_rounded,
                                size: 14,
                                color: skyPalette.accent,
                              ),
                              const SizedBox(width: 6),
                              Flexible(
                                child: Text(
                                  'عرض مواقيت $dayHint • اضغط للعودة لليوم',
                                  style: theme.textTheme.labelSmall?.copyWith(
                                    color: skyPalette.foreground,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                  const SizedBox(height: 18),
                  Center(
                    child: Column(
                      children: [
                        Text(
                          nextInfo.isTomorrow
                              ? 'الصلاة القادمة (غداً): ${nextInfo.type.labelAr}'
                              : 'الصلاة القادمة: ${nextInfo.type.labelAr}',
                          style: theme.textTheme.titleMedium?.copyWith(
                            color: skyPalette.accent,
                          ),
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 6),
                        Text(
                          countdownText,
                          textDirection: TextDirection.ltr,
                          style: theme.textTheme.displaySmall?.copyWith(
                            color: skyPalette.foreground,
                            fontFeatures: WirdDesignTokens.tabularFigures,
                            letterSpacing: 1.4,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'الساعة $timeText',
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: skyPalette.foreground.withValues(alpha: 0.9),
                            fontFeatures: WirdDesignTokens.tabularFigures,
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

class _QuickActionBar extends StatelessWidget {
  const _QuickActionBar({
    required this.isLocating,
    required this.onDetectGps,
    required this.onPickCity,
    required this.onOpenMonthly,
    required this.onOpenSettings,
  });

  final bool isLocating;
  final VoidCallback onDetectGps;
  final VoidCallback onPickCity;
  final VoidCallback onOpenMonthly;
  final VoidCallback onOpenSettings;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        ActionChip(
          avatar: isLocating
              ? const SizedBox(
                  width: 14,
                  height: 14,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Icon(Icons.my_location_rounded, size: 16),
          label: const Text('GPS تلقائي'),
          onPressed: isLocating ? null : onDetectGps,
        ),
        ActionChip(
          avatar: const Icon(Icons.location_city_rounded, size: 16),
          label: const Text('تغيير المدينة'),
          onPressed: onPickCity,
        ),
        ActionChip(
          avatar: const Icon(Icons.calendar_month_rounded, size: 16),
          label: const Text('الجدول الشهري'),
          onPressed: onOpenMonthly,
        ),
        ActionChip(
          avatar: const Icon(Icons.tune_rounded, size: 16),
          label: const Text('التعديل والأذان'),
          onPressed: onOpenSettings,
        ),
      ],
    );
  }
}

class _LocationRecoveryBanner extends StatelessWidget {
  const _LocationRecoveryBanner({
    required this.failure,
    required this.onPickCity,
    required this.onRetry,
    required this.onOpenSettings,
  });

  final Failure failure;
  final VoidCallback onPickCity;
  final VoidCallback onRetry;
  final VoidCallback onOpenSettings;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final showSettingsButton =
        failure.code == 'location_permission_denied_forever' ||
        failure.code == 'location_service_disabled';

    return Card(
      color: theme.colorScheme.error.withValues(alpha: 0.08),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(
          color: theme.colorScheme.error.withValues(alpha: 0.35),
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  Icons.location_off_rounded,
                  color: theme.colorScheme.error,
                  size: 20,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    failure.message,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurface,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                FilledButton.tonalIcon(
                  onPressed: onPickCity,
                  icon: const Icon(Icons.search_rounded, size: 16),
                  label: const Text('اختر مدينتك يدوياً'),
                ),
                if (showSettingsButton)
                  OutlinedButton.icon(
                    onPressed: onOpenSettings,
                    icon: const Icon(Icons.settings_outlined, size: 16),
                    label: const Text('فتح الإعدادات'),
                  ),
                TextButton(
                  onPressed: onRetry,
                  child: const Text('إعادة المحاولة'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _DefaultCityHintBanner extends StatelessWidget {
  const _DefaultCityHintBanner({
    required this.onDetectGps,
    required this.onPickCity,
  });

  final VoidCallback onDetectGps;
  final VoidCallback onPickCity;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final ext = context.wirdColors;
    return Card(
      color: ext.goldContainer,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'تُعرض حالياً مواقيت الجزائر العاصمة كمدينة افتراضية. '
              'لأعلى دقة، فعّل GPS أو اختر ولايتك/مدينتك يدوياً.',
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurface,
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                FilledButton.tonal(
                  onPressed: onDetectGps,
                  child: const Text('تحديد عبر GPS'),
                ),
                OutlinedButton(
                  onPressed: onPickCity,
                  child: const Text('اختيار يدوي'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _NotificationPermissionBanner extends StatelessWidget {
  const _NotificationPermissionBanner({required this.onEnable});

  final VoidCallback onEnable;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      child: ListTile(
        leading: Icon(
          Icons.notifications_off_outlined,
          color: theme.colorScheme.error,
        ),
        title: const Text('تنبيهات الأذان غير مفعّلة'),
        subtitle: const Text(
          'امنح صلاحية الإشعارات والمنبه الدقيق لتعمل حتى والتطبيق مغلق.',
        ),
        trailing: TextButton(onPressed: onEnable, child: const Text('تفعيل')),
      ),
    );
  }
}

class _PrayerTimeRow extends StatelessWidget {
  const _PrayerTimeRow({
    required this.prayer,
    required this.time,
    required this.offsetMinutes,
    required this.mode,
    required this.notificationsMasterOn,
    required this.isNext,
    required this.isPassed,
    required this.useArabicDigits,
    required this.travelerMode,
    required this.onCycleMode,
  });

  final PrayerType prayer;
  final DateTime time;
  final int offsetMinutes;
  final PrayerNotificationMode mode;
  final bool notificationsMasterOn;
  final bool isNext;
  final bool isPassed;
  final bool useArabicDigits;
  final bool travelerMode;
  final VoidCallback onCycleMode;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final ext = context.wirdColors;
    final formattedTime = PrayerCalculator.formatTime24(
      time,
      useArabicDigits: useArabicDigits,
    );
    final iconData =
        !notificationsMasterOn || mode == PrayerNotificationMode.off
        ? Icons.notifications_off_outlined
        : switch (mode) {
            PrayerNotificationMode.silent => Icons.vibration_rounded,
            PrayerNotificationMode.calmTone => Icons.notifications_outlined,
            PrayerNotificationMode.shortTakbir =>
              Icons.notifications_active_outlined,
            PrayerNotificationMode.adhan => Icons.notifications_active_rounded,
            PrayerNotificationMode.off => Icons.notifications_off_outlined,
          };

    final rowBg = isNext
        ? theme.colorScheme.primaryContainer.withValues(alpha: 0.55)
        : Colors.transparent;

    final textColor = isNext
        ? theme.colorScheme.primary
        : isPassed
        ? theme.colorScheme.onSurfaceVariant.withValues(alpha: 0.7)
        : theme.colorScheme.onSurface;

    return Material(
      color: rowBg,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        child: Row(
          children: [
            Icon(
              _prayerIcon(prayer),
              size: 20,
              color: isNext
                  ? theme.colorScheme.primary
                  : isPassed
                  ? theme.colorScheme.onSurfaceVariant.withValues(alpha: 0.6)
                  : ext.goldAccent,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Wrap(
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 6,
                runSpacing: 2,
                children: [
                  Text(
                    prayer.labelAr,
                    style: theme.textTheme.titleSmall?.copyWith(
                      color: textColor,
                      fontWeight: isNext ? FontWeight.w700 : FontWeight.w600,
                    ),
                  ),
                  if (isNext)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 1,
                      ),
                      decoration: BoxDecoration(
                        color: theme.colorScheme.primary,
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        'القادمة',
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: theme.colorScheme.onPrimary,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  if (travelerMode && TravelerModeGuide.isShortenable(prayer))
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 1,
                      ),
                      decoration: BoxDecoration(
                        color: ext.goldContainer,
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        TravelerModeGuide.rakahLabelForTraveler(prayer),
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: ext.goldAccent,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  if (offsetMinutes != 0)
                    Text(
                      '(${offsetMinutes > 0 ? '+' : ''}${ArabicNormalizer.formatNumber(offsetMinutes, useArabicDigits: useArabicDigits)} د)',
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: ext.goldAccent,
                      ),
                    ),
                ],
              ),
            ),
            Text(
              formattedTime,
              textDirection: TextDirection.ltr,
              style: theme.textTheme.titleMedium?.copyWith(
                color: textColor,
                fontFeatures: const [FontFeature.tabularFigures()],
                fontWeight: isNext ? FontWeight.w700 : FontWeight.w600,
              ),
            ),
            const SizedBox(width: 6),
            IconButton(
              tooltip: 'تغيير تنبيه ${prayer.labelAr} (${mode.labelAr})',
              onPressed: onCycleMode,
              visualDensity: VisualDensity.compact,
              icon: Icon(
                iconData,
                size: 20,
                color:
                    !notificationsMasterOn || mode == PrayerNotificationMode.off
                    ? theme.colorScheme.onSurfaceVariant.withValues(alpha: 0.5)
                    : theme.colorScheme.primary,
              ),
            ),
          ],
        ),
      ),
    );
  }

  IconData _prayerIcon(PrayerType type) => switch (type) {
    PrayerType.fajr => Icons.wb_twilight_rounded,
    PrayerType.sunrise => Icons.wb_sunny_outlined,
    PrayerType.dhuhr => Icons.wb_sunny_rounded,
    PrayerType.asr => Icons.light_mode_outlined,
    PrayerType.maghrib => Icons.nights_stay_outlined,
    PrayerType.isha => Icons.dark_mode_rounded,
  };
}
