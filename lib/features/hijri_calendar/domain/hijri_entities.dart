import 'package:flutter/foundation.dart';

/// Hijri date paired with Arabic month label and offset metadata.
@immutable
final class HijriDateInfo {
  const HijriDateInfo({
    required this.year,
    required this.month,
    required this.day,
    required this.monthNameAr,
    required this.gregorianDate,
    required this.offsetDays,
  });

  final int year;
  final int month;
  final int day;
  final String monthNameAr;
  final DateTime gregorianDate;
  final int offsetDays;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is HijriDateInfo &&
          other.year == year &&
          other.month == month &&
          other.day == day &&
          other.offsetDays == offsetDays;

  @override
  int get hashCode => Object.hash(year, month, day, offsetDays);
}

/// Definition of a recognized Islamic calendar occasion.
@immutable
final class IslamicEventDefinition {
  const IslamicEventDefinition({
    required this.key,
    required this.titleAr,
    required this.subtitleAr,
    required this.month,
    required this.day,
  });

  final String key;
  final String titleAr;
  final String subtitleAr;
  final int month;
  final int day;
}

/// Upcoming Islamic event resolved to a Gregorian date with exact day countdown.
@immutable
final class UpcomingIslamicEvent {
  const UpcomingIslamicEvent({
    required this.definition,
    required this.hijriYear,
    required this.gregorianDate,
    required this.daysRemaining,
  });

  final IslamicEventDefinition definition;
  final int hijriYear;
  final DateTime gregorianDate;
  final int daysRemaining;

  bool get isToday => daysRemaining == 0;
  bool get isTomorrow => daysRemaining == 1;
}

/// Single day cell inside an interactive Hijri monthly grid.
@immutable
final class HijriMonthCell {
  const HijriMonthCell({
    required this.hijriDay,
    required this.hijriMonth,
    required this.hijriYear,
    required this.gregorianDate,
    required this.isToday,
    this.event,
  });

  final int hijriDay;
  final int hijriMonth;
  final int hijriYear;
  final DateTime gregorianDate;
  final bool isToday;
  final IslamicEventDefinition? event;
}

/// Complete month grid model ready for RTL calendar rendering.
@immutable
final class HijriMonthGrid {
  const HijriMonthGrid({
    required this.year,
    required this.month,
    required this.monthNameAr,
    required this.daysInMonth,
    required this.leadingEmptySlots,
    required this.cells,
  });

  final int year;
  final int month;
  final String monthNameAr;
  final int daysInMonth;

  /// Leading blank cells before day 1, assuming week starts on Saturday (`0`).
  final int leadingEmptySlots;
  final List<HijriMonthCell> cells;
}
