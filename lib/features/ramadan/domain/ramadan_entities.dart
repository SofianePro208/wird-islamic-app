import 'package:flutter/foundation.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../../../core/storage/user_preferences.dart';
import '../../hijri_calendar/domain/hijri_calendar_service.dart';
import '../../prayer_times/domain/prayer_calculator.dart';
import '../../prayer_times/domain/prayer_entities.dart';

/// User preferences for Ramadan Mode and manual year-round preview.
@immutable
final class RamadanPrefs {
  const RamadanPrefs({
    this.manualPreviewEnabled = false,
    this.imsakOffsetMinutes = 10,
  });

  factory RamadanPrefs.fromJson(Map<String, dynamic> json) {
    return RamadanPrefs(
      manualPreviewEnabled: json['manualPreviewEnabled'] == true,
      imsakOffsetMinutes: ((json['imsakOffsetMinutes'] as num?)?.toInt() ?? 10)
          .clamp(5, 30),
    );
  }

  final bool manualPreviewEnabled;
  final int imsakOffsetMinutes;

  RamadanPrefs copyWith({bool? manualPreviewEnabled, int? imsakOffsetMinutes}) {
    return RamadanPrefs(
      manualPreviewEnabled: manualPreviewEnabled ?? this.manualPreviewEnabled,
      imsakOffsetMinutes: (imsakOffsetMinutes ?? this.imsakOffsetMinutes).clamp(
        5,
        30,
      ),
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
    'manualPreviewEnabled': manualPreviewEnabled,
    'imsakOffsetMinutes': imsakOffsetMinutes,
  };
}

/// Daily Ramadan worship checklist record (Tarawih, Qiyam, Sadaqah, Last 10).
@immutable
final class RamadanDayLog {
  const RamadanDayLog({
    required this.hijriDay,
    this.tarawihDone = false,
    this.qiyamDone = false,
    this.sadaqahDone = false,
    this.extraGoodDeed = false,
  });

  factory RamadanDayLog.fromJson(Map<String, dynamic> json) {
    return RamadanDayLog(
      hijriDay: ((json['hijriDay'] as num?)?.toInt() ?? 1).clamp(1, 30),
      tarawihDone: json['tarawihDone'] == true,
      qiyamDone: json['qiyamDone'] == true,
      sadaqahDone: json['sadaqahDone'] == true,
      extraGoodDeed: json['extraGoodDeed'] == true,
    );
  }

  final int hijriDay;
  final bool tarawihDone;
  final bool qiyamDone;
  final bool sadaqahDone;
  final bool extraGoodDeed;

  bool get isLastTenNights => hijriDay >= 21;
  bool get isOddNight => hijriDay >= 21 && hijriDay.isOdd;

  int get completedCount =>
      (tarawihDone ? 1 : 0) +
      (qiyamDone ? 1 : 0) +
      (sadaqahDone ? 1 : 0) +
      (extraGoodDeed ? 1 : 0);

  RamadanDayLog copyWith({
    bool? tarawihDone,
    bool? qiyamDone,
    bool? sadaqahDone,
    bool? extraGoodDeed,
  }) {
    return RamadanDayLog(
      hijriDay: hijriDay,
      tarawihDone: tarawihDone ?? this.tarawihDone,
      qiyamDone: qiyamDone ?? this.qiyamDone,
      sadaqahDone: sadaqahDone ?? this.sadaqahDone,
      extraGoodDeed: extraGoodDeed ?? this.extraGoodDeed,
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
    'hijriDay': hijriDay,
    'tarawihDone': tarawihDone,
    'qiyamDone': qiyamDone,
    'sadaqahDone': sadaqahDone,
    'extraGoodDeed': extraGoodDeed,
  };
}

/// One computed row of the offline Ramadan Imsakiyah timetable.
@immutable
final class ImsakiyahDayRow {
  const ImsakiyahDayRow({
    required this.hijriYear,
    required this.hijriDay,
    required this.gregorianDate,
    required this.imsak,
    required this.fajr,
    required this.sunrise,
    required this.dhuhr,
    required this.asr,
    required this.maghrib,
    required this.isha,
  });

  final int hijriYear;
  final int hijriDay;
  final DateTime gregorianDate;
  final DateTime imsak;
  final DateTime fajr;
  final DateTime sunrise;
  final DateTime dhuhr;
  final DateTime asr;
  final DateTime maghrib;
  final DateTime isha;

  bool get isLastTenNights => hijriDay >= 21;
  bool get isOddNight => hijriDay >= 21 && hijriDay.isOdd;
}

/// Pure offline countdown result targeting Iftar (Maghrib) or Imsak (Fajr).
@immutable
final class RamadanCountdownInfo {
  const RamadanCountdownInfo({
    required this.labelAr,
    required this.targetTime,
    required this.remaining,
    required this.isIftar,
  });

  final String labelAr;
  final DateTime targetTime;
  final Duration remaining;
  final bool isIftar;
}

/// Pure offline Ramadan calendar & Imsakiyah generator respecting Hijri offset.
abstract final class ImsakiyahCalculator {
  /// Returns `true` during Hijri month 9 (Ramadan) with [hijriOffsetDays], or
  /// when the user enables year-round preview/planning mode.
  static bool isRamadanActive({
    required DateTime now,
    required int hijriOffsetDays,
    required bool manualPreviewEnabled,
  }) {
    if (manualPreviewEnabled) return true;
    final hijri = HijriCalendarService.toHijriWithOffset(
      now,
      offsetDays: hijriOffsetDays,
    );
    return hijri.month == 9;
  }

  /// Resolves the active or next upcoming Ramadan Hijri year.
  static int targetRamadanHijriYear(
    DateTime now, {
    required int hijriOffsetDays,
  }) {
    final hijri = HijriCalendarService.toHijriWithOffset(
      now,
      offsetDays: hijriOffsetDays,
    );
    return hijri.month <= 9 ? hijri.year : hijri.year + 1;
  }

  /// Generates the complete 29- or 30-day offline Ramadan Imsakiyah for the
  /// user's location, calculation method, madhab, manual offsets, and Hijri
  /// sighting offset.
  static List<ImsakiyahDayRow> buildImsakiyah({
    required PrayerCalculator calculator,
    required PrayerLocation location,
    required CalculationMethodId method,
    required MadhabPreference madhab,
    required PrayerManualOffsets offsets,
    required int hijriOffsetDays,
    required int ramadanHijriYear,
    int imsakOffsetMinutes = 10,
  }) {
    final startUtc = HijriCalendarService.toGregorianWithOffset(
      year: ramadanHijriYear,
      month: 9,
      day: 1,
      offsetDays: hijriOffsetDays,
    );
    if (startUtc == null) {
      return const <ImsakiyahDayRow>[];
    }

    final rows = <ImsakiyahDayRow>[];
    final safeImsak = imsakOffsetMinutes.clamp(5, 30);
    for (var day = 0; day < 30; day++) {
      final gregUtc = startUtc.add(Duration(days: day));
      final hijriCheck = HijriCalendarService.toHijriWithOffset(
        gregUtc,
        offsetDays: hijriOffsetDays,
      );
      // Stop cleanly at 29 days if the local sighting/Umm al-Qura month ends early.
      if (day == 29 && hijriCheck.month != 9) {
        break;
      }
      final localDate = DateTime(gregUtc.year, gregUtc.month, gregUtc.day);
      final schedule = calculator.calculateDay(
        date: localDate,
        location: location,
        method: method,
        madhab: madhab,
        offsets: offsets,
      );
      final fajr = schedule.timeOf(PrayerType.fajr);
      rows.add(
        ImsakiyahDayRow(
          hijriYear: ramadanHijriYear,
          hijriDay: day + 1,
          gregorianDate: localDate,
          imsak: fajr.subtract(Duration(minutes: safeImsak)),
          fajr: fajr,
          sunrise: schedule.timeOf(PrayerType.sunrise),
          dhuhr: schedule.timeOf(PrayerType.dhuhr),
          asr: schedule.timeOf(PrayerType.asr),
          maghrib: schedule.timeOf(PrayerType.maghrib),
          isha: schedule.timeOf(PrayerType.isha),
        ),
      );
    }
    return rows;
  }

  /// Calculates the live countdown toward Imsak (before Fajr) or Iftar (Maghrib).
  static RamadanCountdownInfo countdown({
    required DailyPrayerSchedule schedule,
    required DateTime now,
    int imsakOffsetMinutes = 10,
  }) {
    final safeImsak = imsakOffsetMinutes.clamp(5, 30);
    final fajr = schedule.timeOf(PrayerType.fajr);
    final maghrib = schedule.timeOf(PrayerType.maghrib);
    final imsak = fajr.subtract(Duration(minutes: safeImsak));
    if (now.isBefore(imsak)) {
      return RamadanCountdownInfo(
        labelAr: 'موعد الإمساك',
        targetTime: imsak,
        remaining: imsak.difference(now),
        isIftar: false,
      );
    }
    if (now.isBefore(maghrib)) {
      return RamadanCountdownInfo(
        labelAr: 'موعد الإفطار',
        targetTime: maghrib,
        remaining: maghrib.difference(now),
        isIftar: true,
      );
    }
    final nextImsak = schedule.tomorrowFajr.subtract(
      Duration(minutes: safeImsak),
    );
    return RamadanCountdownInfo(
      labelAr: 'إمساك الغد',
      targetTime: nextImsak,
      remaining: nextImsak.isAfter(now)
          ? nextImsak.difference(now)
          : Duration.zero,
      isIftar: false,
    );
  }
}

/// Builds a crisp printable single-page A4 PDF wrapping the rendered Arabic RTL
/// Imsakiyah PNG (ensuring perfect connected IBM Plex Sans Arabic shaping).
abstract final class ImsakiyahPdfExporter {
  static Future<Uint8List> buildPdfFromImage(Uint8List pngBytes) async {
    final doc = pw.Document();
    final image = pw.MemoryImage(pngBytes);
    doc.addPage(
      pw.Page(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(16),
        build: (_) => pw.Center(child: pw.Image(image)),
      ),
    );
    return doc.save();
  }
}
