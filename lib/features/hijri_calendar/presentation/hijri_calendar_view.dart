import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/router/app_router.dart';
import '../../../app/theme/wird_theme.dart';
import '../../../core/providers/core_providers.dart';
import '../../../core/utils/arabic_normalizer.dart';
import '../../../core/utils/wird_number_formatter.dart';
import '../../../core/widgets/islamic_pattern_painter.dart';
import '../../../core/widgets/state_views.dart';
import '../domain/hijri_calendar_service.dart';
import '../domain/hijri_entities.dart';
import 'hijri_providers.dart';

/// Standalone route wrapper for the Hijri calendar and upcoming Islamic events.
class HijriCalendarScreen extends StatelessWidget {
  const HijriCalendarScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('التقويم الهجري والمناسبات')),
      body: const HijriCalendarView(),
    );
  }
}

/// Interactive offline Hijri/Gregorian calendar view reacting immediately to
/// the persisted `-2..+2` crescent-sighting offset.
class HijriCalendarView extends ConsumerStatefulWidget {
  const HijriCalendarView({super.key});

  @override
  ConsumerState<HijriCalendarView> createState() => _HijriCalendarViewState();
}

class _HijriCalendarViewState extends ConsumerState<HijriCalendarView> {
  int? _viewedYear;
  int? _viewedMonth;
  int? _selectedDay;

  void _shiftMonth(int baseYear, int baseMonth, int delta) {
    final shifted = HijriCalendarService.shiftMonth(baseYear, baseMonth, delta);
    setState(() {
      _viewedYear = shifted.year;
      _viewedMonth = shifted.month;
      _selectedDay = null;
    });
  }

  void _jumpToToday() {
    setState(() {
      _viewedYear = null;
      _viewedMonth = null;
      _selectedDay = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final ext = context.wirdColors;
    final prefs = ref.watch(userPreferencesProvider);
    final useArabicDigits = prefs.useArabicDigits;
    final offset = prefs.hijriOffsetDays;

    final todayHijri = ref.watch(todayHijriProvider);
    final upcomingEvents = ref.watch(upcomingIslamicEventsProvider);

    final activeYear = _viewedYear ?? todayHijri.year;
    final activeMonth = _viewedMonth ?? todayHijri.month;
    final grid = HijriCalendarService.buildMonthGrid(
      year: activeYear,
      month: activeMonth,
      offsetDays: offset,
      today: todayHijri.gregorianDate,
    );

    HijriMonthCell? selectedCell;
    if (_selectedDay != null) {
      for (final c in grid.cells) {
        if (c.hijriDay == _selectedDay) {
          selectedCell = c;
          break;
        }
      }
    } else {
      for (final c in grid.cells) {
        if (c.isToday) {
          selectedCell = c;
          break;
        }
      }
    }

    String fmt(int n) =>
        ArabicNormalizer.formatNumber(n, useArabicDigits: useArabicDigits);
    final gregToday = WirdNumberFormatter.formatDate(
      todayHijri.gregorianDate,
      'EEEE d MMMM yyyy',
      useArabicDigits: useArabicDigits,
    );
    final offsetText = offset == 0
        ? 'بدون تعديل'
        : '${offset > 0 ? '+' : ''}${fmt(offset)} يوم';

    final totalSlots = grid.leadingEmptySlots + grid.daysInMonth;

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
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
                      cellSize: 56,
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.all(18),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              HijriCalendarService.formatHijriDate(
                                todayHijri,
                                useArabicDigits: useArabicDigits,
                              ),
                              style: theme.textTheme.headlineSmall?.copyWith(
                                color: Colors.white,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          ActionChip(
                            label: Text(
                              'تصحيح: $offsetText',
                              style: theme.textTheme.labelSmall?.copyWith(
                                color: Colors.white,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            backgroundColor: Colors.white.withValues(
                              alpha: 0.16,
                            ),
                            side: BorderSide(
                              color: ext.goldAccent.withValues(alpha: 0.5),
                            ),
                            onPressed: () => context.go(AppRoutes.settings),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        gregToday,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: Colors.white.withValues(alpha: 0.88),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              children: [
                Row(
                  children: [
                    IconButton(
                      tooltip: 'الشهر السابق',
                      onPressed: () => _shiftMonth(activeYear, activeMonth, -1),
                      icon: const Icon(Icons.chevron_left_rounded),
                    ),
                    Expanded(
                      child: Column(
                        children: [
                          Text(
                            '${grid.monthNameAr} ${fmt(grid.year)} هـ',
                            style: theme.textTheme.titleMedium?.copyWith(
                              color: theme.colorScheme.primary,
                            ),
                          ),
                          if (_viewedYear != null || _viewedMonth != null)
                            TextButton(
                              style: TextButton.styleFrom(
                                visualDensity: VisualDensity.compact,
                                padding: EdgeInsets.zero,
                              ),
                              onPressed: _jumpToToday,
                              child: const Text('العودة إلى اليوم'),
                            ),
                        ],
                      ),
                    ),
                    IconButton(
                      tooltip: 'الشهر التالي',
                      onPressed: () => _shiftMonth(activeYear, activeMonth, 1),
                      icon: const Icon(Icons.chevron_right_rounded),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Row(
                  children: [
                    for (
                      var i = 0;
                      i < HijriCalendarService.weekdayLabelsAr.length;
                      i++
                    )
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 1),
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                              HijriCalendarService.weekdayLabelsAr[i],
                              maxLines: 1,
                              softWrap: false,
                              textAlign: TextAlign.center,
                              style: theme.textTheme.labelSmall?.copyWith(
                                color: i == 6
                                    ? theme.colorScheme.primary
                                    : theme.colorScheme.onSurfaceVariant,
                                fontWeight: i == 6
                                    ? FontWeight.w800
                                    : FontWeight.w700,
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 8),
                GridView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 7,
                    mainAxisSpacing: 4,
                    crossAxisSpacing: 4,
                    childAspectRatio: 0.92,
                  ),
                  itemCount: totalSlots,
                  itemBuilder: (context, index) {
                    if (index < grid.leadingEmptySlots) {
                      return const SizedBox.shrink();
                    }
                    final cell = grid.cells[index - grid.leadingEmptySlots];
                    final isSelected = selectedCell?.hijriDay == cell.hijriDay;
                    final hasEvent = cell.event != null;

                    return InkWell(
                      borderRadius: BorderRadius.circular(10),
                      onTap: () => setState(() => _selectedDay = cell.hijriDay),
                      child: Container(
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(10),
                          color: cell.isToday
                              ? theme.colorScheme.primary
                              : isSelected
                              ? theme.colorScheme.primaryContainer
                              : hasEvent
                              ? ext.goldContainer.withValues(alpha: 0.65)
                              : Colors.transparent,
                          border: isSelected && !cell.isToday
                              ? Border.all(
                                  color: theme.colorScheme.primary,
                                  width: 1.4,
                                )
                              : null,
                        ),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text(
                              fmt(cell.hijriDay),
                              style: theme.textTheme.labelMedium?.copyWith(
                                fontWeight: cell.isToday || hasEvent
                                    ? FontWeight.w700
                                    : FontWeight.w500,
                                color: cell.isToday
                                    ? theme.colorScheme.onPrimary
                                    : theme.colorScheme.onSurface,
                              ),
                            ),
                            Text(
                              fmt(cell.gregorianDate.day),
                              style: theme.textTheme.labelSmall?.copyWith(
                                fontSize: 9.5,
                                color: cell.isToday
                                    ? theme.colorScheme.onPrimary.withValues(
                                        alpha: 0.85,
                                      )
                                    : theme.colorScheme.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
                if (selectedCell != null) ...[
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 10),
                    child: Divider(),
                  ),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(
                        selectedCell.event != null
                            ? Icons.star_rounded
                            : Icons.event_outlined,
                        color: selectedCell.event != null
                            ? ext.goldAccent
                            : theme.colorScheme.primary,
                        size: 20,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '${fmt(selectedCell.hijriDay)} ${grid.monthNameAr} ${fmt(selectedCell.hijriYear)} هـ'
                              ' • ${WirdNumberFormatter.formatDate(selectedCell.gregorianDate, 'd MMMM yyyy', useArabicDigits: useArabicDigits)}',
                              style: theme.textTheme.titleSmall,
                            ),
                            if (selectedCell.event != null) ...[
                              const SizedBox(height: 2),
                              Text(
                                selectedCell.event!.titleAr,
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: ext.goldAccent,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ),
        const SizedBox(height: 20),
        const WirdSectionHeader(title: 'المناسبات الإسلامية القادمة'),
        Card(
          child: Column(
            children: [
              for (var i = 0; i < upcomingEvents.length; i++) ...[
                _UpcomingEventTile(
                  event: upcomingEvents[i],
                  useArabicDigits: useArabicDigits,
                ),
                if (i < upcomingEvents.length - 1) const Divider(),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

class _UpcomingEventTile extends StatelessWidget {
  const _UpcomingEventTile({
    required this.event,
    required this.useArabicDigits,
  });

  final UpcomingIslamicEvent event;
  final bool useArabicDigits;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final ext = context.wirdColors;
    final gregLabel = WirdNumberFormatter.formatDate(
      event.gregorianDate,
      'd MMMM yyyy',
      useArabicDigits: useArabicDigits,
    );
    final daysStr = ArabicNormalizer.formatNumber(
      event.daysRemaining,
      useArabicDigits: useArabicDigits,
    );
    final countdownLabel = event.isToday
        ? 'اليوم'
        : event.isTomorrow
        ? 'غداً'
        : 'بعد $daysStr يوم';

    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
      leading: Container(
        width: 42,
        height: 42,
        decoration: BoxDecoration(
          color: event.isToday ? theme.colorScheme.primary : ext.goldContainer,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Icon(
          Icons.brightness_4_rounded,
          color: event.isToday ? theme.colorScheme.onPrimary : ext.goldAccent,
          size: 20,
        ),
      ),
      title: Text(event.definition.titleAr, style: theme.textTheme.titleSmall),
      subtitle: Text(
        '${event.definition.subtitleAr}\n$gregLabel',
        style: theme.textTheme.bodySmall,
      ),
      isThreeLine: true,
      trailing: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: event.isToday
              ? theme.colorScheme.primary
              : ext.subtleBadgeSurface,
          borderRadius: BorderRadius.circular(14),
        ),
        child: Text(
          countdownLabel,
          style: theme.textTheme.labelSmall?.copyWith(
            color: event.isToday
                ? theme.colorScheme.onPrimary
                : theme.colorScheme.primary,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
  }
}
