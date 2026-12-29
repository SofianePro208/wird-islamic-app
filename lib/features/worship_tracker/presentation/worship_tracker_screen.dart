import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/router/app_router.dart';
import '../../../app/theme/wird_theme.dart';
import '../../../core/providers/core_providers.dart';
import '../../../core/utils/arabic_normalizer.dart';
import '../../../core/utils/wird_number_formatter.dart';
import '../../../core/widgets/state_views.dart';
import '../../privacy_lock/domain/privacy_lock_entities.dart';
import '../../privacy_lock/presentation/privacy_gate.dart';
import '../../quran/presentation/quran_mini_player.dart';
import '../domain/worship_entities.dart';
import '../domain/worship_heatmap.dart';
import 'worship_providers.dart';

/// Private offline daily worship tracker covering the 5 obligatory prayers,
/// Sunnah Rawatib, Duha, Witr, Quran Wird (auto-linked with Khatmah),
/// morning/evening Adhkar, voluntary fasting, day strip, and streak stats.
class WorshipTrackerScreen extends ConsumerStatefulWidget {
  const WorshipTrackerScreen({super.key});

  @override
  ConsumerState<WorshipTrackerScreen> createState() =>
      _WorshipTrackerScreenState();
}

class _WorshipTrackerScreenState extends ConsumerState<WorshipTrackerScreen> {
  late DateTime _selectedDate;

  @override
  void initState() {
    super.initState();
    _selectedDate = WorshipCalculator.dateOnly(DateTime.now());
  }

  Future<void> _pickDate(DateTime today) async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate.isAfter(today) ? today : _selectedDate,
      firstDate: DateTime(today.year - 2),
      lastDate: today,
      helpText: 'اختر يوماً لمراجعته أو تعديله',
    );
    if (picked != null && mounted) {
      if (WorshipCalculator.isFutureDate(picked, today)) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('لا يمكن تسجيل عبادات لأيام مستقبلية.')),
        );
        return;
      }
      setState(() => _selectedDate = WorshipCalculator.dateOnly(picked));
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final ext = context.wirdColors;
    final useArabicDigits = ref.watch(
      userPreferencesProvider.select((p) => p.useArabicDigits),
    );
    final logs = ref.watch(worshipTrackerProvider);
    final notifier = ref.read(worshipTrackerProvider.notifier);
    final today = WorshipCalculator.dateOnly(DateTime.now());
    final selectedKey = WorshipCalculator.dateKey(_selectedDate);
    final currentLog =
        logs[selectedKey] ?? DailyWorshipLog(dateKey: selectedKey);
    final stats = WorshipCalculator.computeStats(logs, today);

    String fmtInt(int v) =>
        ArabicNormalizer.formatNumber(v, useArabicDigits: useArabicDigits);

    final dayLabel = WirdNumberFormatter.formatDate(
      _selectedDate,
      'EEEE d MMMM',
      useArabicDigits: useArabicDigits,
    );
    final isToday = selectedKey == WorshipCalculator.dateKey(today);
    final stripDays = List<DateTime>.generate(
      14,
      (i) => today.subtract(Duration(days: 13 - i)),
      growable: false,
    );

    return PrivacyGate(
      section: PrivacySection.worshipTracker,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('متتبع العبادات اليومي'),
          actions: [
            IconButton(
              tooltip: 'اختيار يوم من التقويم',
              onPressed: () => unawaited(_pickDate(today)),
              icon: const Icon(Icons.calendar_month_rounded),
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
            // In RTL Arabic: swipe right moves to earlier day; swipe left moves to next day.
            final delta = vx > 0 ? -1 : 1;
            final candidate = WorshipCalculator.dateOnly(
              _selectedDate.add(Duration(days: delta)),
            );
            if (!WorshipCalculator.isFutureDate(candidate, today)) {
              setState(() => _selectedDate = candidate);
            }
          },
          child: ListView(
            padding: EdgeInsets.fromLTRB(
              16,
              12,
              16,
              36 + ref.watch(miniPlayerBottomPaddingProvider),
            ),
            children: [
              _StatsBanner(stats: stats, fmtInt: fmtInt, ext: ext),
              const SizedBox(height: 12),
              _HeatmapShortcutCard(logs: logs, today: today, fmtInt: fmtInt),
              const SizedBox(height: 16),
              SizedBox(
                height: 78,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  reverse: true,
                  itemCount: stripDays.length,
                  separatorBuilder: (_, _) => const SizedBox(width: 8),
                  itemBuilder: (context, idx) {
                    final day = stripDays[stripDays.length - 1 - idx];
                    final key = WorshipCalculator.dateKey(day);
                    final isSelected = key == selectedKey;
                    final hasAllFards = logs[key]?.allFardsOnTime ?? false;
                    final weekdayShort = WirdNumberFormatter.formatDate(
                      day,
                      'E',
                      useArabicDigits: useArabicDigits,
                    );
                    return InkWell(
                      borderRadius: BorderRadius.circular(14),
                      onTap: () => setState(() => _selectedDate = day),
                      child: Container(
                        width: 60,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 4,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          color: isSelected
                              ? theme.colorScheme.primary
                              : theme.colorScheme.surfaceContainerLow,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: isSelected
                                ? theme.colorScheme.primary
                                : hasAllFards
                                ? ext.goldAccent
                                : theme.colorScheme.outlineVariant,
                          ),
                        ),
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Text(
                                weekdayShort,
                                style: theme.textTheme.labelSmall?.copyWith(
                                  color: isSelected
                                      ? Colors.white.withValues(alpha: 0.9)
                                      : theme.colorScheme.onSurfaceVariant,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                fmtInt(day.day),
                                style: theme.textTheme.titleMedium?.copyWith(
                                  color: isSelected
                                      ? Colors.white
                                      : theme.colorScheme.onSurface,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              if (hasAllFards)
                                Container(
                                  margin: const EdgeInsets.only(top: 2),
                                  width: 6,
                                  height: 6,
                                  decoration: BoxDecoration(
                                    color: isSelected
                                        ? ext.goldAccent
                                        : theme.colorScheme.primary,
                                    shape: BoxShape.circle,
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      isToday ? 'اليوم • $dayLabel' : dayLabel,
                      style: theme.textTheme.titleSmall?.copyWith(
                        color: theme.colorScheme.primary,
                      ),
                    ),
                  ),
                  Text(
                    '${fmtInt(currentLog.completedCoreCount)}/${fmtInt(DailyWorshipLog.totalCoreItems)}',
                    style: theme.textTheme.labelLarge?.copyWith(
                      color: ext.goldAccent,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: LinearProgressIndicator(
                  value: currentLog.completionRatio,
                  minHeight: 8,
                ),
              ),
              const SizedBox(height: 20),
              const WirdSectionHeader(title: 'الصلوات الخمس المفروضة'),
              Card(
                child: Column(
                  children: [
                    for (
                      var i = 0;
                      i < TrackedFardPrayer.values.length;
                      i++
                    ) ...[
                      if (i > 0) const Divider(),
                      _FardPrayerRow(
                        prayer: TrackedFardPrayer.values[i],
                        status: currentLog.statusFor(
                          TrackedFardPrayer.values[i],
                        ),
                        onChanged: (status) => unawaited(
                          notifier.setFardStatus(
                            date: _selectedDate,
                            prayer: TrackedFardPrayer.values[i],
                            status: status,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 20),
              const WirdSectionHeader(title: 'السنن والنوافل'),
              Card(
                child: Column(
                  children: [
                    CheckboxListTile(
                      value: currentLog.sunnahRawatib,
                      onChanged: (_) => unawaited(
                        notifier.toggleSunnahRawatib(_selectedDate),
                      ),
                      title: const Text('السنن الرواتب'),
                      subtitle: const Text(
                        'الركعات المؤكدة قبل الصلوات وبعدها',
                      ),
                    ),
                    const Divider(),
                    CheckboxListTile(
                      value: currentLog.duhaPrayer,
                      onChanged: (_) =>
                          unawaited(notifier.toggleDuha(_selectedDate)),
                      title: const Text('صلاة الضحى'),
                      subtitle: const Text('ركعتان فأكثر بعد الشروق'),
                    ),
                    const Divider(),
                    CheckboxListTile(
                      value: currentLog.witrPrayer,
                      onChanged: (_) =>
                          unawaited(notifier.toggleWitr(_selectedDate)),
                      title: const Text('صلاة الوتر'),
                      subtitle: const Text('ختام صلاة الليل'),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),
              const WirdSectionHeader(title: 'الأوراد اليومية والصيام'),
              Card(
                child: Column(
                  children: [
                    CheckboxListTile(
                      value: currentLog.quranWird,
                      onChanged: (_) =>
                          unawaited(notifier.toggleQuranWird(_selectedDate)),
                      title: const Text('ورد القرآن اليومي'),
                      subtitle: const Text(
                        'يتعلّم تلقائياً عند إتمام ورد الختمة',
                      ),
                    ),
                    const Divider(),
                    CheckboxListTile(
                      value: currentLog.morningAdhkar,
                      onChanged: (_) => unawaited(
                        notifier.toggleMorningAdhkar(_selectedDate),
                      ),
                      title: const Text('أذكار الصباح'),
                    ),
                    const Divider(),
                    CheckboxListTile(
                      value: currentLog.eveningAdhkar,
                      onChanged: (_) => unawaited(
                        notifier.toggleEveningAdhkar(_selectedDate),
                      ),
                      title: const Text('أذكار المساء'),
                    ),
                    const Divider(),
                    CheckboxListTile(
                      value: currentLog.voluntaryFasting,
                      onChanged: (_) => unawaited(
                        notifier.toggleVoluntaryFasting(_selectedDate),
                      ),
                      title: const Text('صيام التطوع'),
                      subtitle: const Text(
                        'الاثنين والخميس أو الأيام البيض (إضافي)',
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              Text(
                'جميع بيانات المتابعة خاصة ومحفوظة محلياً على جهازك فقط.',
                textAlign: TextAlign.center,
                style: theme.textTheme.bodySmall,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _StatsBanner extends StatelessWidget {
  const _StatsBanner({
    required this.stats,
    required this.fmtInt,
    required this.ext,
  });

  final WorshipStats stats;
  final String Function(int) fmtInt;
  final WirdThemeColors ext;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: AlignmentDirectional.topStart,
          end: AlignmentDirectional.bottomEnd,
          colors: [ext.heroGradientStart, ext.heroGradientEnd],
        ),
        borderRadius: BorderRadius.circular(22),
      ),
      child: Wrap(
        alignment: WrapAlignment.spaceAround,
        spacing: 12,
        runSpacing: 12,
        children: [
          _StatPill(
            label: 'الأسبوع',
            value: '${fmtInt(stats.weeklyPercent)}%',
            accent: ext.goldAccent,
            theme: theme,
          ),
          _StatPill(
            label: 'الشهر',
            value: '${fmtInt(stats.monthlyPercent)}%',
            accent: ext.goldAccent,
            theme: theme,
          ),
          _StatPill(
            label: 'السلسلة المتتالية',
            value: '${fmtInt(stats.currentStreak)} ي',
            accent: ext.goldAccent,
            theme: theme,
          ),
        ],
      ),
    );
  }
}

class _StatPill extends StatelessWidget {
  const _StatPill({
    required this.label,
    required this.value,
    required this.accent,
    required this.theme,
  });

  final String label;
  final String value;
  final Color accent;
  final ThemeData theme;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          value,
          style: theme.textTheme.headlineSmall?.copyWith(
            color: accent,
            fontWeight: FontWeight.w800,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
        const SizedBox(height: 2),
        Text(
          label,
          style: theme.textTheme.labelSmall?.copyWith(
            color: Colors.white.withValues(alpha: 0.88),
          ),
        ),
      ],
    );
  }
}

class _FardPrayerRow extends StatelessWidget {
  const _FardPrayerRow({
    required this.prayer,
    required this.status,
    required this.onChanged,
  });

  final TrackedFardPrayer prayer;
  final FardStatus status;
  final ValueChanged<FardStatus> onChanged;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(prayer.labelAr, style: theme.textTheme.titleSmall),
              ),
              Text(
                status.labelAr,
                style: theme.textTheme.labelSmall?.copyWith(
                  color: status.isCompletedOnTime
                      ? theme.colorScheme.primary
                      : theme.colorScheme.onSurfaceVariant,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: FardStatus.values
                .map(
                  (option) => ChoiceChip(
                    label: Text(option.labelAr),
                    selected: status == option,
                    onSelected: (_) => onChanged(option),
                    visualDensity: VisualDensity.compact,
                  ),
                )
                .toList(growable: false),
          ),
        ],
      ),
    );
  }
}

class _HeatmapShortcutCard extends StatelessWidget {
  const _HeatmapShortcutCard({
    required this.logs,
    required this.today,
    required this.fmtInt,
  });

  final Map<String, DailyWorshipLog> logs;
  final DateTime today;
  final String Function(int value) fmtInt;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final summary = WorshipHeatmapCalculator.computeSummary(
      logs,
      referenceDate: today,
    );
    final recentDays = List<DateTime>.generate(
      14,
      (i) => today.subtract(Duration(days: 13 - i)),
      growable: false,
    );
    Color levelColor(int lvl) => switch (lvl) {
      0 => theme.colorScheme.surfaceContainerHighest,
      1 => theme.colorScheme.primary.withValues(alpha: 0.25),
      2 => theme.colorScheme.primary.withValues(alpha: 0.48),
      3 => theme.colorScheme.primary.withValues(alpha: 0.74),
      _ => theme.colorScheme.primary,
    };

    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => context.push(AppRoutes.worshipHeatmap),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(
                    Icons.grid_view_rounded,
                    size: 19,
                    color: theme.colorScheme.primary,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Wrap(
                      spacing: 8,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(
                          'خريطة المواظبة (شهري وسنوي)',
                          style: theme.textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        Text(
                          'أطول سلسلة: ${fmtInt(summary.longestStreakDays)} يوم',
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: theme.colorScheme.primary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  for (var i = 0; i < recentDays.length; i++) ...[
                    if (i > 0) const SizedBox(width: 3),
                    Expanded(
                      child: AspectRatio(
                        aspectRatio: 1,
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            color: levelColor(
                              WorshipHeatmapCalculator.intensityFor(
                                logs[WorshipCalculator.dateKey(recentDays[i])],
                              ),
                            ),
                            borderRadius: BorderRadius.circular(4),
                          ),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
