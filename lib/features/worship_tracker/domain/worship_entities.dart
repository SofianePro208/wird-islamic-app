import 'package:flutter/foundation.dart';

/// Performance status for a single obligatory (fard) prayer.
enum FardStatus {
  unrecorded('لم تُسجّل'),
  congregation('جماعة'),
  onTime('في الوقت'),
  qada('قضاء');

  const FardStatus(this.labelAr);
  final String labelAr;

  bool get isCompletedOnTime =>
      this == FardStatus.congregation || this == FardStatus.onTime;

  static FardStatus fromName(String? raw) {
    return FardStatus.values.firstWhere(
      (s) => s.name == raw,
      orElse: () => FardStatus.unrecorded,
    );
  }
}

/// The five daily obligatory prayers tracked in [DailyWorshipLog].
enum TrackedFardPrayer {
  fajr('الفجر'),
  dhuhr('الظهر'),
  asr('العصر'),
  maghrib('المغرب'),
  isha('العشاء');

  const TrackedFardPrayer(this.labelAr);
  final String labelAr;
}

/// Immutable private daily worship record persisted locally.
@immutable
final class DailyWorshipLog {
  const DailyWorshipLog({
    required this.dateKey,
    this.fajr = FardStatus.unrecorded,
    this.dhuhr = FardStatus.unrecorded,
    this.asr = FardStatus.unrecorded,
    this.maghrib = FardStatus.unrecorded,
    this.isha = FardStatus.unrecorded,
    this.sunnahRawatib = false,
    this.duhaPrayer = false,
    this.witrPrayer = false,
    this.quranWird = false,
    this.morningAdhkar = false,
    this.eveningAdhkar = false,
    this.voluntaryFasting = false,
  });

  factory DailyWorshipLog.fromJson(String dateKey, Map<String, dynamic> json) {
    return DailyWorshipLog(
      dateKey: dateKey,
      fajr: FardStatus.fromName(json['fajr'] as String?),
      dhuhr: FardStatus.fromName(json['dhuhr'] as String?),
      asr: FardStatus.fromName(json['asr'] as String?),
      maghrib: FardStatus.fromName(json['maghrib'] as String?),
      isha: FardStatus.fromName(json['isha'] as String?),
      sunnahRawatib: json['sunnahRawatib'] == true,
      duhaPrayer: json['duhaPrayer'] == true,
      witrPrayer: json['witrPrayer'] == true,
      quranWird: json['quranWird'] == true,
      morningAdhkar: json['morningAdhkar'] == true,
      eveningAdhkar: json['eveningAdhkar'] == true,
      voluntaryFasting: json['voluntaryFasting'] == true,
    );
  }

  static const int totalCoreItems = 11;

  final String dateKey;
  final FardStatus fajr;
  final FardStatus dhuhr;
  final FardStatus asr;
  final FardStatus maghrib;
  final FardStatus isha;
  final bool sunnahRawatib;
  final bool duhaPrayer;
  final bool witrPrayer;
  final bool quranWird;
  final bool morningAdhkar;
  final bool eveningAdhkar;
  final bool voluntaryFasting;

  FardStatus statusFor(TrackedFardPrayer prayer) => switch (prayer) {
    TrackedFardPrayer.fajr => fajr,
    TrackedFardPrayer.dhuhr => dhuhr,
    TrackedFardPrayer.asr => asr,
    TrackedFardPrayer.maghrib => maghrib,
    TrackedFardPrayer.isha => isha,
  };

  DailyWorshipLog withFardStatus(TrackedFardPrayer prayer, FardStatus status) {
    return switch (prayer) {
      TrackedFardPrayer.fajr => copyWith(fajr: status),
      TrackedFardPrayer.dhuhr => copyWith(dhuhr: status),
      TrackedFardPrayer.asr => copyWith(asr: status),
      TrackedFardPrayer.maghrib => copyWith(maghrib: status),
      TrackedFardPrayer.isha => copyWith(isha: status),
    };
  }

  DailyWorshipLog copyWith({
    FardStatus? fajr,
    FardStatus? dhuhr,
    FardStatus? asr,
    FardStatus? maghrib,
    FardStatus? isha,
    bool? sunnahRawatib,
    bool? duhaPrayer,
    bool? witrPrayer,
    bool? quranWird,
    bool? morningAdhkar,
    bool? eveningAdhkar,
    bool? voluntaryFasting,
  }) {
    return DailyWorshipLog(
      dateKey: dateKey,
      fajr: fajr ?? this.fajr,
      dhuhr: dhuhr ?? this.dhuhr,
      asr: asr ?? this.asr,
      maghrib: maghrib ?? this.maghrib,
      isha: isha ?? this.isha,
      sunnahRawatib: sunnahRawatib ?? this.sunnahRawatib,
      duhaPrayer: duhaPrayer ?? this.duhaPrayer,
      witrPrayer: witrPrayer ?? this.witrPrayer,
      quranWird: quranWird ?? this.quranWird,
      morningAdhkar: morningAdhkar ?? this.morningAdhkar,
      eveningAdhkar: eveningAdhkar ?? this.eveningAdhkar,
      voluntaryFasting: voluntaryFasting ?? this.voluntaryFasting,
    );
  }

  /// Core completed items count out of [totalCoreItems] (voluntary fasting is
  /// tracked separately as a bonus deed so non-fasting days remain fair).
  int get completedCoreCount {
    var count = 0;
    if (fajr.isCompletedOnTime) count++;
    if (dhuhr.isCompletedOnTime) count++;
    if (asr.isCompletedOnTime) count++;
    if (maghrib.isCompletedOnTime) count++;
    if (isha.isCompletedOnTime) count++;
    if (sunnahRawatib) count++;
    if (duhaPrayer) count++;
    if (witrPrayer) count++;
    if (quranWird) count++;
    if (morningAdhkar) count++;
    if (eveningAdhkar) count++;
    return count;
  }

  /// All 5 obligatory prayers performed in congregation or on time.
  bool get allFardsOnTime =>
      fajr.isCompletedOnTime &&
      dhuhr.isCompletedOnTime &&
      asr.isCompletedOnTime &&
      maghrib.isCompletedOnTime &&
      isha.isCompletedOnTime;

  bool get hasAnyActivity =>
      fajr != FardStatus.unrecorded ||
      dhuhr != FardStatus.unrecorded ||
      asr != FardStatus.unrecorded ||
      maghrib != FardStatus.unrecorded ||
      isha != FardStatus.unrecorded ||
      sunnahRawatib ||
      duhaPrayer ||
      witrPrayer ||
      quranWird ||
      morningAdhkar ||
      eveningAdhkar ||
      voluntaryFasting;

  double get completionRatio => completedCoreCount / totalCoreItems;

  Map<String, dynamic> toJson() => <String, dynamic>{
    'fajr': fajr.name,
    'dhuhr': dhuhr.name,
    'asr': asr.name,
    'maghrib': maghrib.name,
    'isha': isha.name,
    'sunnahRawatib': sunnahRawatib,
    'duhaPrayer': duhaPrayer,
    'witrPrayer': witrPrayer,
    'quranWird': quranWird,
    'morningAdhkar': morningAdhkar,
    'eveningAdhkar': eveningAdhkar,
    'voluntaryFasting': voluntaryFasting,
  };
}

/// Aggregated commitment percentages and consecutive streak statistics.
@immutable
final class WorshipStats {
  const WorshipStats({
    required this.weeklyPercent,
    required this.monthlyPercent,
    required this.currentStreak,
    required this.fastingDaysThisMonth,
  });

  final int weeklyPercent;
  final int monthlyPercent;
  final int currentStreak;
  final int fastingDaysThisMonth;
}

/// Pure date-guarding and statistical helpers for [DailyWorshipLog].
abstract final class WorshipCalculator {
  static String dateKey(DateTime date) {
    final y = date.year.toString().padLeft(4, '0');
    final m = date.month.toString().padLeft(2, '0');
    final d = date.day.toString().padLeft(2, '0');
    return '$y-$m-$d';
  }

  static DateTime dateOnly(DateTime date) =>
      DateTime(date.year, date.month, date.day);

  /// Returns true when [candidate] falls strictly after [today]'s calendar date.
  static bool isFutureDate(DateTime candidate, DateTime today) {
    return dateOnly(candidate).isAfter(dateOnly(today));
  }

  /// Computes weekly (last 7 days), monthly (last 30 days) commitment
  /// percentages, current all-fards-on-time streak, and fasting days count.
  static WorshipStats computeStats(
    Map<String, DailyWorshipLog> logs,
    DateTime today,
  ) {
    final base = dateOnly(today);

    double sumRatio(int days) {
      var total = 0.0;
      for (var i = 0; i < days; i++) {
        final key = dateKey(base.subtract(Duration(days: i)));
        total += logs[key]?.completionRatio ?? 0.0;
      }
      return (total / days) * 100.0;
    }

    var fastingDays = 0;
    for (var i = 0; i < 30; i++) {
      final key = dateKey(base.subtract(Duration(days: i)));
      if (logs[key]?.voluntaryFasting ?? false) {
        fastingDays++;
      }
    }

    // Streak starts from today if completed, otherwise gracefully from
    // yesterday so an active streak isn't broken early in the morning.
    var streak = 0;
    final todayKey = dateKey(base);
    final startOffset = (logs[todayKey]?.allFardsOnTime ?? false) ? 0 : 1;
    for (var i = startOffset; i < 3650; i++) {
      final key = dateKey(base.subtract(Duration(days: i)));
      if (logs[key]?.allFardsOnTime ?? false) {
        streak++;
      } else {
        break;
      }
    }

    return WorshipStats(
      weeklyPercent: sumRatio(7).round().clamp(0, 100),
      monthlyPercent: sumRatio(30).round().clamp(0, 100),
      currentStreak: streak,
      fastingDaysThisMonth: fastingDays,
    );
  }
}
