import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/theme/wird_theme.dart';
import '../../../core/providers/core_providers.dart';
import '../../../core/utils/arabic_normalizer.dart';
import '../../../core/utils/wird_number_formatter.dart';
import '../../../core/widgets/state_views.dart';
import '../../privacy_lock/domain/privacy_lock_entities.dart';
import '../../privacy_lock/presentation/privacy_gate.dart';
import '../domain/worship_heatmap.dart';
import 'worship_providers.dart';

enum _HeatmapRange {
  monthly('شهري'),
  yearly('سنوي');

  const _HeatmapRange(this.labelAr);
  final String labelAr;
}

/// Private Worship Consistency Heatmap screen supporting monthly & yearly
/// 5-level grids covering obligatory prayers, Quran Wird, and daily Adhkar.
/// Automatically guarded by [PrivacyGate] for [PrivacySection.worshipTracker].
class WorshipHeatmapScreen extends ConsumerStatefulWidget {
  const WorshipHeatmapScreen({super.key});

  @override
  ConsumerState<WorshipHeatmapScreen> createState() =>
      _WorshipHeatmapScreenState();
}

class _WorshipHeatmapScreenState extends ConsumerState<WorshipHeatmapScreen> {
  _HeatmapRange _range = _HeatmapRange.monthly;
  late DateTime _cursor;
  WorshipHeatmapDay? _selectedDay;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _cursor = DateTime(now.year, now.month);
  }

  Color _colorForLevel(int level, ThemeData theme) {
    final primary = theme.colorScheme.primary;
    return switch (level) {
      0 => theme.colorScheme.surfaceContainerHighest,
      1 => primary.withValues(alpha: 0.25),
      2 => primary.withValues(alpha: 0.48),
      3 => primary.withValues(alpha: 0.74),
      _ => primary,
    };
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final ext = context.wirdColors;
    final useArabicDigits = ref.watch(
      userPreferencesProvider.select((p) => p.useArabicDigits),
    );
    final logs = ref.watch(worshipTrackerProvider);
    final today = DateTime.now();
    final summary = WorshipHeatmapCalculator.computeSummary(
      logs,
      referenceDate: _cursor.year == today.year && _cursor.month == today.month
          ? today
          : DateTime(_cursor.year, _cursor.month, 28),
    );

    String fmt(int v) =>
        ArabicNormalizer.formatNumber(v, useArabicDigits: useArabicDigits);

    final periodTitle = _range == _HeatmapRange.monthly
        ? WirdNumberFormatter.formatDate(
            _cursor,
            'MMMM yyyy',
            useArabicDigits: useArabicDigits,
          )
        : fmt(_cursor.year);

    final days = _range == _HeatmapRange.monthly
        ? WorshipHeatmapCalculator.buildMonthlyDays(
            logs,
            year: _cursor.year,
            month: _cursor.month,
          )
        : WorshipHeatmapCalculator.buildYearlyDays(logs, year: _cursor.year);

    final canStepForward = _range == _HeatmapRange.monthly
        ? (_cursor.year < today.year ||
              (_cursor.year == today.year && _cursor.month < today.month))
        : _cursor.year < today.year;

    return PrivacyGate(
      section: PrivacySection.worshipTracker,
      child: Scaffold(
        appBar: AppBar(title: const Text('خريطة المواظبة')),
        body: ListView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 36),
          children: [
            SizedBox(
              width: double.infinity,
              child: SegmentedButton<_HeatmapRange>(
                segments: [
                  for (final r in _HeatmapRange.values)
                    ButtonSegment<_HeatmapRange>(
                      value: r,
                      label: Text(r.labelAr),
                    ),
                ],
                selected: <_HeatmapRange>{_range},
                onSelectionChanged: (sel) => setState(() {
                  _range = sel.first;
                  _selectedDay = null;
                }),
              ),
            ),
            const SizedBox(height: 14),
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: [
                _CalmStatCard(
                  label: 'أطول سلسلة مواظبة',
                  value: '${fmt(summary.longestStreakDays)} يوم',
                  accent: theme.colorScheme.primary,
                ),
                _CalmStatCard(
                  label: 'أيام هذا الشهر',
                  value: fmt(summary.activeDaysThisMonth),
                  accent: ext.goldAccent,
                ),
                _CalmStatCard(
                  label: 'أيام السنة النشطة',
                  value: fmt(summary.totalActiveDaysInYear),
                  accent: theme.colorScheme.primary,
                ),
              ],
            ),
            const SizedBox(height: 16),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        IconButton(
                          tooltip: 'الفترة السابقة',
                          onPressed: () => setState(() {
                            _cursor = _range == _HeatmapRange.monthly
                                ? DateTime(_cursor.year, _cursor.month - 1)
                                : DateTime(_cursor.year - 1, _cursor.month);
                            _selectedDay = null;
                          }),
                          icon: const Icon(Icons.chevron_left_rounded),
                        ),
                        Expanded(
                          child: Text(
                            periodTitle,
                            textAlign: TextAlign.center,
                            style: theme.textTheme.titleSmall?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        IconButton(
                          tooltip: 'الفترة التالية',
                          onPressed: canStepForward
                              ? () => setState(() {
                                  _cursor = _range == _HeatmapRange.monthly
                                      ? DateTime(
                                          _cursor.year,
                                          _cursor.month + 1,
                                        )
                                      : DateTime(
                                          _cursor.year + 1,
                                          _cursor.month,
                                        );
                                  _selectedDay = null;
                                })
                              : null,
                          icon: const Icon(Icons.chevron_right_rounded),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    if (_range == _HeatmapRange.monthly)
                      _MonthlyGrid(
                        days: days,
                        colorForLevel: (l) => _colorForLevel(l, theme),
                        fmt: fmt,
                        selectedKey: _selectedDay?.dateKey,
                        onSelect: (d) => setState(() => _selectedDay = d),
                      )
                    else
                      _YearlyHeatmapGrid(
                        days: days,
                        colorForLevel: (l) => _colorForLevel(l, theme),
                        selectedKey: _selectedDay?.dateKey,
                        onSelect: (d) => setState(() => _selectedDay = d),
                      ),
                    const SizedBox(height: 14),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text('الأقل', style: theme.textTheme.labelSmall),
                        const SizedBox(width: 6),
                        for (var lvl = 0; lvl <= 4; lvl++) ...[
                          Container(
                            width: 14,
                            height: 14,
                            decoration: BoxDecoration(
                              color: _colorForLevel(lvl, theme),
                              borderRadius: BorderRadius.circular(3),
                            ),
                          ),
                          const SizedBox(width: 4),
                        ],
                        Text('الأكثر', style: theme.textTheme.labelSmall),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            if (_selectedDay != null) ...[
              const SizedBox(height: 14),
              _DayDetailCard(
                day: _selectedDay!,
                fmt: fmt,
                useArabicDigits: useArabicDigits,
              ),
            ],
            const SizedBox(height: 14),
            const WirdSectionHeader(title: 'مؤشر الكثافة اليومي'),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Text(
                  'تُحسب الدرجات الخمس محلياً فقط من الصلوات المفروضة (في وقتها أو جماعة)، وورد القرآن اليومي، وأذكار الصباح والمساء — لمتابعة هادئة وخاصة دون أي مقارنة أو مشاركة خارجية.',
                  style: theme.textTheme.bodySmall?.copyWith(height: 1.55),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CalmStatCard extends StatelessWidget {
  const _CalmStatCard({
    required this.label,
    required this.value,
    required this.accent,
  });

  final String label;
  final String value;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      constraints: const BoxConstraints(minWidth: 100),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: theme.colorScheme.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            value,
            style: theme.textTheme.titleMedium?.copyWith(
              color: accent,
              fontWeight: FontWeight.w700,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
          const SizedBox(height: 2),
          Text(label, style: theme.textTheme.labelSmall),
        ],
      ),
    );
  }
}

class _MonthlyGrid extends StatelessWidget {
  const _MonthlyGrid({
    required this.days,
    required this.colorForLevel,
    required this.fmt,
    required this.selectedKey,
    required this.onSelect,
  });

  final List<WorshipHeatmapDay> days;
  final Color Function(int level) colorForLevel;
  final String Function(int value) fmt;
  final String? selectedKey;
  final ValueChanged<WorshipHeatmapDay> onSelect;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 7,
        crossAxisSpacing: 6,
        mainAxisSpacing: 6,
      ),
      itemCount: days.length,
      itemBuilder: (context, index) {
        final day = days[index];
        final isSelected = day.dateKey == selectedKey;
        final textColor = day.intensity >= 3
            ? Colors.white
            : theme.colorScheme.onSurface;
        return InkWell(
          borderRadius: BorderRadius.circular(8),
          onTap: () => onSelect(day),
          child: Container(
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: colorForLevel(day.intensity),
              borderRadius: BorderRadius.circular(8),
              border: isSelected
                  ? Border.all(color: theme.colorScheme.onSurface, width: 1.8)
                  : null,
            ),
            child: Text(
              fmt(day.date.day),
              style: theme.textTheme.labelSmall?.copyWith(
                color: textColor,
                fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ),
        );
      },
    );
  }
}

class _YearlyHeatmapGrid extends StatelessWidget {
  const _YearlyHeatmapGrid({
    required this.days,
    required this.colorForLevel,
    required this.selectedKey,
    required this.onSelect,
  });

  final List<WorshipHeatmapDay> days;
  final Color Function(int level) colorForLevel;
  final String? selectedKey;
  final ValueChanged<WorshipHeatmapDay> onSelect;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final weeks = (days.length / 7).ceil();
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (var w = 0; w < weeks; w++)
            Padding(
              padding: const EdgeInsetsDirectional.only(end: 3),
              child: Column(
                children: [
                  for (var r = 0; r < 7; r++)
                    Builder(
                      builder: (context) {
                        final idx = w * 7 + r;
                        if (idx >= days.length) {
                          return const SizedBox(width: 12, height: 15);
                        }
                        final day = days[idx];
                        final isSelected = day.dateKey == selectedKey;
                        return Padding(
                          padding: const EdgeInsets.only(bottom: 3),
                          child: GestureDetector(
                            onTap: () => onSelect(day),
                            child: Container(
                              width: 12,
                              height: 12,
                              decoration: BoxDecoration(
                                color: colorForLevel(day.intensity),
                                borderRadius: BorderRadius.circular(2.5),
                                border: isSelected
                                    ? Border.all(
                                        color: theme.colorScheme.onSurface,
                                      )
                                    : null,
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _DayDetailCard extends StatelessWidget {
  const _DayDetailCard({
    required this.day,
    required this.fmt,
    required this.useArabicDigits,
  });

  final WorshipHeatmapDay day;
  final String Function(int value) fmt;
  final bool useArabicDigits;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final dateText = WirdNumberFormatter.formatDate(
      day.date,
      'EEEE d MMMM yyyy',
      useArabicDigits: useArabicDigits,
    );
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              dateText,
              style: theme.textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                Chip(label: Text('الفروض: ${fmt(day.obligatoryCount)}/5')),
                Chip(
                  label: Text(
                    day.quranWirdDone ? 'ورد القرآن ✓' : 'ورد القرآن —',
                  ),
                ),
                Chip(
                  label: Text(
                    day.morningAdhkarDone ? 'أذكار الصباح ✓' : 'أذكار الصباح —',
                  ),
                ),
                Chip(
                  label: Text(
                    day.eveningAdhkarDone ? 'أذكار المساء ✓' : 'أذكار المساء —',
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
