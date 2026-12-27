import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/router/app_router.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/providers/core_providers.dart';
import '../../hijri_calendar/domain/hijri_calendar_service.dart';
import '../../hijri_calendar/presentation/hijri_providers.dart';
import '../../prayer_times/domain/prayer_calculator.dart';
import '../../prayer_times/presentation/prayer_providers.dart';
import 'senior_mode_providers.dart';

/// Ultra-clear, high-contrast home screen for seniors and low-vision users.
///
/// Displays strictly 4 large buttons (`≥ 56dp` touch targets) for the core
/// daily tasks alongside a clear one-tap button to return to normal mode.
class SeniorHomeScreen extends ConsumerWidget {
  const SeniorHomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final prefs = ref.watch(userPreferencesProvider);
    final prayerState = ref.watch(prayerTimesProvider);
    final now = ref.watch(clockProvider).asData?.value ?? DateTime.now();
    final hijri = ref.watch(todayHijriProvider);
    final nextInfo = prayerState.schedule.nextPrayer(now);

    final bgColor = isDark ? const Color(0xFF000000) : const Color(0xFFFFFFFF);
    final fgColor = isDark ? const Color(0xFFFFFFFF) : const Color(0xFF0B1F16);
    final cardBorder = isDark
        ? const Color(0xFF9AE6C7)
        : const Color(0xFF0B4F37);
    final accentBg = isDark ? const Color(0xFF0F3D2B) : const Color(0xFFE6F4EE);
    final nextTime = PrayerCalculator.formatTime24(
      nextInfo.time,
      useArabicDigits: prefs.useArabicDigits,
    );
    final hijriText = HijriCalendarService.formatHijriDate(
      hijri,
      useArabicDigits: prefs.useArabicDigits,
    );

    return Scaffold(
      backgroundColor: bgColor,
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(18, 16, 18, 28),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  color: accentBg,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: cardBorder, width: 2),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      AppConstants.appName,
                      style: TextStyle(
                        fontFamily: AppConstants.uiFontFamily,
                        fontSize: 30,
                        fontWeight: FontWeight.w800,
                        color: fgColor,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      hijriText,
                      style: TextStyle(
                        fontFamily: AppConstants.uiFontFamily,
                        fontSize: 19,
                        fontWeight: FontWeight.w700,
                        color: fgColor,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'الصلاة القادمة: ${nextInfo.type.labelAr} • $nextTime',
                      style: TextStyle(
                        fontFamily: AppConstants.uiFontFamily,
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                        color: fgColor,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),
              _SeniorActionButton(
                icon: Icons.menu_book_rounded,
                label: 'القرآن الكريم',
                backgroundColor: isDark
                    ? const Color(0xFF0E3B2B)
                    : const Color(0xFF0D5C3F),
                foregroundColor: Colors.white,
                borderColor: cardBorder,
                onTap: () => context.go(AppRoutes.quran),
              ),
              const SizedBox(height: 16),
              _SeniorActionButton(
                icon: Icons.access_time_filled_rounded,
                label: 'مواقيت الصلاة',
                backgroundColor: isDark
                    ? const Color(0xFF102B46)
                    : const Color(0xFF134074),
                foregroundColor: Colors.white,
                borderColor: cardBorder,
                onTap: () => context.go(AppRoutes.prayerTimes),
              ),
              const SizedBox(height: 16),
              _SeniorActionButton(
                icon: Icons.auto_awesome_rounded,
                label: 'الأذكار',
                backgroundColor: isDark
                    ? const Color(0xFF4A310B)
                    : const Color(0xFF8A5A10),
                foregroundColor: Colors.white,
                borderColor: cardBorder,
                onTap: () => context.go(AppRoutes.adhkar),
              ),
              const SizedBox(height: 16),
              _SeniorActionButton(
                icon: Icons.explore_rounded,
                label: 'القبلة',
                backgroundColor: isDark
                    ? const Color(0xFF3E1D2F)
                    : const Color(0xFF6B2142),
                foregroundColor: Colors.white,
                borderColor: cardBorder,
                onTap: () => context.push(AppRoutes.qibla),
              ),
              const SizedBox(height: 24),
              ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 60),
                child: OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: fgColor,
                    side: BorderSide(color: cardBorder, width: 2),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(18),
                    ),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 18,
                      vertical: 14,
                    ),
                  ),
                  onPressed: () => ref
                      .read(seniorModeProvider.notifier)
                      .setEnabled(enabled: false),
                  icon: const Icon(Icons.view_quilt_rounded, size: 28),
                  label: const Text(
                    'العودة للوضع العادي',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontFamily: AppConstants.uiFontFamily,
                      fontSize: 20,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SeniorActionButton extends StatelessWidget {
  const _SeniorActionButton({
    required this.icon,
    required this.label,
    required this.backgroundColor,
    required this.foregroundColor,
    required this.borderColor,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final Color backgroundColor;
  final Color foregroundColor;
  final Color borderColor;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 92),
      child: Material(
        color: backgroundColor,
        borderRadius: BorderRadius.circular(22),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 18),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(22),
              border: Border.all(color: borderColor, width: 2),
            ),
            child: Row(
              children: [
                Icon(icon, size: 38, color: foregroundColor),
                const SizedBox(width: 18),
                Expanded(
                  child: Text(
                    label,
                    style: TextStyle(
                      fontFamily: AppConstants.uiFontFamily,
                      fontSize: 25,
                      fontWeight: FontWeight.w800,
                      color: foregroundColor,
                    ),
                  ),
                ),
                Icon(
                  Icons.chevron_right_rounded,
                  size: 34,
                  color: foregroundColor,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
