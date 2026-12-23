import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/providers/core_providers.dart';
import '../../prayer_times/presentation/prayer_providers.dart';
import '../domain/hijri_calendar_service.dart';
import '../domain/hijri_entities.dart';

/// Today's Hijri date automatically adjusted by the user's `-2..+2` offset.
final todayHijriProvider = Provider<HijriDateInfo>((ref) {
  final now = ref.watch(clockProvider).asData?.value ?? DateTime.now();
  final offset = ref.watch(
    userPreferencesProvider.select((p) => p.hijriOffsetDays),
  );
  return HijriCalendarService.toHijriWithOffset(now, offsetDays: offset);
});

/// Upcoming Islamic occasions automatically recalculated when offset or day changes.
final upcomingIslamicEventsProvider = Provider<List<UpcomingIslamicEvent>>((
  ref,
) {
  final now = ref.watch(clockProvider).asData?.value ?? DateTime.now();
  final offset = ref.watch(
    userPreferencesProvider.select((p) => p.hijriOffsetDays),
  );
  return HijriCalendarService.upcomingEvents(today: now, offsetDays: offset);
});
