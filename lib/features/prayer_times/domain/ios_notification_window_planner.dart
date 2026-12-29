/// Pure deterministic planner guaranteeing iOS never exceeds Apple's
/// strict 64 pending local notification limit (`maxCount = 60` safety margin).
///
/// Priority order:
/// - Tier `0`: Obligatory daily prayers (Fajr, Dhuhr, Asr, Maghrib, Isha)
/// - Tier `1`: Sunrise, pre-Adhan reminders, and Iqamah alerts
/// - Tier `2`: Smart Islamic reminders (Adhkar, Kahf, fasting) & daily Khatmah/Hifz/Qada
final class IosScheduledNotificationCandidate {
  const IosScheduledNotificationCandidate({
    required this.id,
    required this.priorityTier,
    required this.scheduledAt,
    required this.title,
    required this.body,
    required this.payload,
    required this.category,
    this.soundResource,
    this.playSound = true,
  });

  final int id;
  final int priorityTier;
  final DateTime scheduledAt;
  final String title;
  final String body;
  final String payload;
  final IosNotificationCategory category;
  final String? soundResource;
  final bool playSound;
}

enum IosNotificationCategory { prayer, preAdhan, iqamah, smartReminder }

abstract final class IosNotificationWindowPlanner {
  /// Strict operational ceiling leaving 4 slots free under Apple's 64-item cap
  /// for delayed test alerts or ad-hoc user reminders.
  static const int maxPendingNotifications = 60;

  /// Filters to strictly future notifications, selects up to [maxCount] items
  /// prioritizing obligatory prayers first (then chronologically within each
  /// tier), and returns the final schedule sorted chronologically.
  static List<IosScheduledNotificationCandidate> selectWindow({
    required List<IosScheduledNotificationCandidate> candidates,
    required DateTime now,
    int maxCount = maxPendingNotifications,
  }) {
    if (maxCount <= 0 || candidates.isEmpty) {
      return const <IosScheduledNotificationCandidate>[];
    }

    final nowUtc = now.toUtc();
    final uniqueById = <int, IosScheduledNotificationCandidate>{};
    for (final c in candidates) {
      if (c.scheduledAt.toUtc().isAfter(nowUtc)) {
        uniqueById[c.id] = c;
      }
    }

    final sortedByPriority = uniqueById.values.toList(growable: false)
      ..sort((a, b) {
        final tierCmp = a.priorityTier.compareTo(b.priorityTier);
        if (tierCmp != 0) return tierCmp;
        final timeCmp = a.scheduledAt.toUtc().compareTo(b.scheduledAt.toUtc());
        if (timeCmp != 0) return timeCmp;
        return a.id.compareTo(b.id);
      });

    final capped = sortedByPriority.take(maxCount).toList(growable: false)
      ..sort((a, b) {
        final timeCmp = a.scheduledAt.toUtc().compareTo(b.scheduledAt.toUtc());
        if (timeCmp != 0) return timeCmp;
        return a.id.compareTo(b.id);
      });

    return capped;
  }
}
