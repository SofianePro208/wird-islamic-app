import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart' show DateFormat;
import 'package:material_ui/material_ui.dart';

import '../../../app/theme/wird_theme.dart';
import '../../../core/providers/core_providers.dart';
import '../../../core/utils/arabic_normalizer.dart';
import '../domain/prayer_calculator.dart';
import '../domain/prayer_entities.dart';
import 'prayer_providers.dart';

/// Offline monthly prayer timetable (Imsakiya) for the active city & authority.
class MonthlyPrayerScreen extends ConsumerStatefulWidget {
  const MonthlyPrayerScreen({super.key});

  @override
  ConsumerState<MonthlyPrayerScreen> createState() =>
      _MonthlyPrayerScreenState();
}

class _MonthlyPrayerScreenState extends ConsumerState<MonthlyPrayerScreen> {
  late DateTime _visibleMonth;

  @override
  void initState() {
    super.initState();
    final today = ref.read(prayerTimesProvider).schedule.date;
    _visibleMonth = DateTime(today.year, today.month);
  }

  void _shiftMonth(int delta) {
    setState(() {
      _visibleMonth = DateTime(_visibleMonth.year, _visibleMonth.month + delta);
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final ext = context.wirdColors;
    final prefs = ref.watch(userPreferencesProvider);
    final prayerState = ref.watch(prayerTimesProvider);
    final calc = ref.watch(prayerCalculatorProvider);

    final schedules = calc.calculateMonth(
      year: _visibleMonth.year,
      month: _visibleMonth.month,
      location: prayerState.settings.location,
      method: prefs.calculationMethod,
      madhab: prefs.madhab,
      offsets: prayerState.settings.offsets,
      ramadanUmmAlQuraPlus30: prayerState.settings.ramadanUmmAlQuraPlus30,
    );

    final rawTitle = DateFormat('MMMM yyyy', 'ar').format(_visibleMonth);
    final monthTitle = prefs.useArabicDigits
        ? ArabicNormalizer.toArabicDigits(rawTitle)
        : rawTitle;
    final todayDate = prayerState.schedule.date;

    return Scaffold(
      appBar: AppBar(title: const Text('الجدول الشهري للمواقيت')),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
            child: Card(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                child: Row(
                  children: [
                    IconButton(
                      tooltip: 'الشهر السابق',
                      onPressed: () => _shiftMonth(-1),
                      icon: const Icon(Icons.chevron_left_rounded),
                    ),
                    Expanded(
                      child: Column(
                        children: [
                          Text(
                            monthTitle,
                            style: theme.textTheme.titleMedium,
                            textAlign: TextAlign.center,
                          ),
                          Text(
                            prayerState.settings.location.cityNameAr,
                            style: theme.textTheme.bodySmall,
                            textAlign: TextAlign.center,
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      tooltip: 'الشهر التالي',
                      onPressed: () => _shiftMonth(1),
                      icon: const Icon(Icons.chevron_right_rounded),
                    ),
                  ],
                ),
              ),
            ),
          ),
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
              child: Card(
                clipBehavior: Clip.antiAlias,
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: DataTable(
                    headingRowColor: WidgetStatePropertyAll(
                      ext.subtleBadgeSurface,
                    ),
                    columnSpacing: 18,
                    horizontalMargin: 14,
                    columns: [
                      const DataColumn(label: Text('اليوم')),
                      for (final prayer in PrayerType.values)
                        DataColumn(label: Text(prayer.labelAr)),
                    ],
                    rows: schedules.map((day) {
                      final isToday =
                          day.date.year == todayDate.year &&
                          day.date.month == todayDate.month &&
                          day.date.day == todayDate.day;
                      final dayNum = ArabicNormalizer.formatNumber(
                        day.date.day,
                        useArabicDigits: prefs.useArabicDigits,
                      );
                      return DataRow(
                        color: isToday
                            ? WidgetStatePropertyAll(
                                theme.colorScheme.primaryContainer.withValues(
                                  alpha: 0.65,
                                ),
                              )
                            : null,
                        cells: [
                          DataCell(
                            Text(
                              dayNum,
                              style: theme.textTheme.titleSmall?.copyWith(
                                color: isToday
                                    ? theme.colorScheme.primary
                                    : null,
                                fontWeight: isToday
                                    ? FontWeight.w700
                                    : FontWeight.w500,
                              ),
                            ),
                          ),
                          for (final prayer in PrayerType.values)
                            DataCell(
                              Text(
                                PrayerCalculator.formatTime24(
                                  day.timeOf(prayer),
                                  useArabicDigits: prefs.useArabicDigits,
                                ),
                                textDirection: TextDirection.ltr,
                                style: TextStyle(
                                  fontWeight: isToday
                                      ? FontWeight.w700
                                      : FontWeight.w400,
                                  fontFeatures: const [
                                    FontFeature.tabularFigures(),
                                  ],
                                ),
                              ),
                            ),
                        ],
                      );
                    }).toList(),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
