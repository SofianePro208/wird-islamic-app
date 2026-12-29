import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/router/app_router.dart';
import '../../../app/theme/wird_theme.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/platform/platform_capabilities.dart';
import '../../../core/providers/core_providers.dart';
import '../../../core/storage/user_preferences.dart';
import '../../floating_adhkar/presentation/floating_adhkar_providers.dart';
import '../../prayer_times/presentation/city_picker_sheet.dart';
import '../../prayer_times/presentation/prayer_providers.dart';
import '../../quran/domain/quran_entities.dart';
import '../../quran/presentation/quran_providers.dart';
import 'onboarding_providers.dart';

/// Smooth 4-step skippable first-launch Onboarding wizard:
/// 1) Welcome, theme palette & Light/Dark/System mode
/// 2) Location (GPS or manual city) & calculation method (Algeria default)
/// 3) Default Mushaf narration (Hafs / Warsh) & reading style (Text / Scanned)
/// 4) Core notifications (Adhan, smart reminders, floating adhkar on Android)
class OnboardingScreen extends ConsumerStatefulWidget {
  const OnboardingScreen({super.key});

  @override
  ConsumerState<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends ConsumerState<OnboardingScreen>
    with WidgetsBindingObserver {
  final PageController _pageController = PageController();
  int _pageIndex = 0;
  bool _finishing = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _pageController.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed &&
        PlatformCapabilities.currentSupportsFloatingAdhkar) {
      unawaited(
        ref.read(floatingAdhkarProvider.notifier).refreshPermission().then((
          autoEnabled,
        ) {
          if (autoEnabled && mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text(
                  'تم تفعيل الأذكار العائمة تلقائياً وعرض معاينة فورية.',
                ),
              ),
            );
          }
        }),
      );
    }
  }

  Future<void> _goToPage(int index) async {
    final safe = index.clamp(0, 3);
    setState(() => _pageIndex = safe);
    await _pageController.animateToPage(
      safe,
      duration: const Duration(milliseconds: 280),
      curve: Curves.easeOutCubic,
    );
  }

  Future<void> _finish() async {
    if (_finishing) {
      return;
    }
    setState(() => _finishing = true);
    await ref.read(onboardingCompletedProvider.notifier).complete();
    if (!mounted) {
      return;
    }
    final router = GoRouter.maybeOf(context);
    if (router != null) {
      if (router.canPop()) {
        router.pop();
      } else {
        router.go(AppRoutes.home);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final ext = context.wirdColors;
    final progress = (_pageIndex + 1) / 4;

    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 6),
              child: Row(
                children: [
                  Expanded(
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: LinearProgressIndicator(
                        value: progress,
                        minHeight: 7,
                        backgroundColor: ext.subtleBadgeSurface,
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  TextButton(
                    onPressed: _finishing ? null : _finish,
                    child: const Text('تخطي'),
                  ),
                ],
              ),
            ),
            Expanded(
              child: PageView(
                controller: _pageController,
                onPageChanged: (idx) => setState(() => _pageIndex = idx),
                children: const <Widget>[
                  _WelcomeThemeStep(),
                  _LocationMethodStep(),
                  _MushafStyleStep(),
                  _NotificationsStep(),
                ],
              ),
            ),
            Container(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 16),
              decoration: BoxDecoration(
                color: theme.colorScheme.surface,
                border: Border(top: BorderSide(color: ext.cardBorder)),
              ),
              child: Row(
                children: [
                  if (_pageIndex > 0)
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () => unawaited(_goToPage(_pageIndex - 1)),
                        child: const Text('السابق'),
                      ),
                    )
                  else
                    const Spacer(),
                  const SizedBox(width: 10),
                  Expanded(
                    flex: 2,
                    child: FilledButton(
                      onPressed: _finishing
                          ? null
                          : () {
                              if (_pageIndex < 3) {
                                unawaited(_goToPage(_pageIndex + 1));
                              } else {
                                unawaited(_finish());
                              }
                            },
                      child: Text(_pageIndex < 3 ? 'التالي' : 'ابدأ الآن'),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _WelcomeThemeStep extends ConsumerWidget {
  const _WelcomeThemeStep();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final ext = context.wirdColors;
    final prefs = ref.watch(userPreferencesProvider);
    final notifier = ref.read(userPreferencesProvider.notifier);

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(18, 12, 18, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: AlignmentDirectional.topStart,
                end: AlignmentDirectional.bottomEnd,
                colors: [ext.heroGradientStart, ext.heroGradientEnd],
              ),
              borderRadius: BorderRadius.circular(22),
            ),
            child: Column(
              children: [
                Text(
                  'مرحباً بك في ${AppConstants.appName}',
                  textAlign: TextAlign.center,
                  style: theme.textTheme.headlineSmall?.copyWith(
                    color: Colors.white,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  AppConstants.appTagline,
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: Colors.white.withValues(alpha: 0.9),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          Text('اختر وضع الإضاءة', style: theme.textTheme.titleMedium),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final mode in ThemeModePreference.values)
                ChoiceChip(
                  label: Text(mode.labelAr),
                  selected: prefs.themeMode == mode,
                  onSelected: (_) => unawaited(notifier.setThemeMode(mode)),
                ),
            ],
          ),
          const SizedBox(height: 18),
          Text('اختر الثيم المفضل', style: theme.textTheme.titleMedium),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final palette in WirdThemePalette.values)
                Builder(
                  builder: (context) {
                    final swatch = WirdTheme.previewColors(
                      palette,
                      theme.brightness,
                    );
                    final selected = prefs.themePalette == palette;
                    return ChoiceChip(
                      avatar: CircleAvatar(
                        radius: 8,
                        backgroundColor: swatch.primary,
                      ),
                      label: Text(palette.labelAr),
                      selected: selected,
                      onSelected: (_) =>
                          unawaited(notifier.setThemePalette(palette)),
                    );
                  },
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _LocationMethodStep extends ConsumerWidget {
  const _LocationMethodStep();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final prayerState = ref.watch(prayerTimesProvider);
    final prefs = ref.watch(userPreferencesProvider);
    final prayerNotifier = ref.read(prayerTimesProvider.notifier);

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(18, 12, 18, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'الموقع وهيئة حساب المواقيت',
            style: theme.textTheme.headlineSmall,
          ),
          const SizedBox(height: 6),
          Text(
            'تُحسب المواقيت محلياً دون إنترنت. يمكنك استخدام GPS أو اختيار مدينتك يدوياً.',
            style: theme.textTheme.bodyMedium,
          ),
          const SizedBox(height: 16),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'المدينة الحالية: ${prayerState.settings.location.cityNameAr}',
                    style: theme.textTheme.titleMedium,
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      FilledButton.tonalIcon(
                        onPressed: prayerState.isLocating
                            ? null
                            : () async {
                                final failure = await prayerNotifier
                                    .detectGpsLocation();
                                if (failure != null && context.mounted) {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(content: Text(failure.message)),
                                  );
                                }
                              },
                        icon: const Icon(Icons.my_location_rounded),
                        label: const Text('تحديد عبر GPS'),
                      ),
                      OutlinedButton.icon(
                        onPressed: () async {
                          final city = await showCityPickerSheet(context);
                          if (city != null) {
                            await prayerNotifier.selectManualCity(city);
                            final suggested = city.suggestedMethod;
                            if (suggested != null &&
                                suggested != prefs.calculationMethod) {
                              await ref
                                  .read(userPreferencesProvider.notifier)
                                  .setCalculationMethod(suggested);
                            }
                          }
                        },
                        icon: const Icon(Icons.location_city_rounded),
                        label: const Text('اختيار مدينة يدوياً'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          Text('هيئة حساب المواقيت', style: theme.textTheme.titleMedium),
          const SizedBox(height: 8),
          for (final method in CalculationMethodId.values)
            Card(
              margin: const EdgeInsets.only(bottom: 8),
              child: ListTile(
                title: Text(method.labelAr),
                trailing: prefs.calculationMethod == method
                    ? Icon(
                        Icons.check_circle_rounded,
                        color: theme.colorScheme.primary,
                      )
                    : null,
                onTap: () => unawaited(
                  ref
                      .read(userPreferencesProvider.notifier)
                      .setCalculationMethod(method),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _MushafStyleStep extends ConsumerWidget {
  const _MushafStyleStep();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final riwayah = ref.watch(quranRiwayahProvider);
    final style = ref.watch(preferredMushafStyleProvider);

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(18, 12, 18, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('المصحف وأسلوب القراءة', style: theme.textTheme.headlineSmall),
          const SizedBox(height: 6),
          Text(
            'يمكنك تغيير الرواية أو التبديل بين المصحف النصي والورقي لاحقاً في أي وقت.',
            style: theme.textTheme.bodyMedium,
          ),
          const SizedBox(height: 18),
          Text('الرواية الافتراضية', style: theme.textTheme.titleMedium),
          const SizedBox(height: 8),
          for (final item in QuranRiwayah.values)
            Card(
              margin: const EdgeInsets.only(bottom: 8),
              child: ListTile(
                leading: const Icon(Icons.menu_book_rounded),
                title: Text(item.labelAr),
                trailing: riwayah == item
                    ? Icon(
                        Icons.check_circle_rounded,
                        color: theme.colorScheme.primary,
                      )
                    : null,
                onTap: () => unawaited(
                  ref.read(quranRiwayahProvider.notifier).setRiwayah(item),
                ),
              ),
            ),
          const SizedBox(height: 18),
          Text('أسلوب القراءة المفضل', style: theme.textTheme.titleMedium),
          const SizedBox(height: 8),
          for (final option in PreferredMushafStyle.values)
            Card(
              margin: const EdgeInsets.only(bottom: 8),
              child: ListTile(
                leading: Icon(
                  option == PreferredMushafStyle.text
                      ? Icons.text_fields_rounded
                      : Icons.auto_stories_rounded,
                ),
                title: Text(option.labelAr),
                trailing: style == option
                    ? Icon(
                        Icons.check_circle_rounded,
                        color: theme.colorScheme.primary,
                      )
                    : null,
                onTap: () => unawaited(
                  ref
                      .read(preferredMushafStyleProvider.notifier)
                      .select(option),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _NotificationsStep extends ConsumerWidget {
  const _NotificationsStep();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final prayerState = ref.watch(prayerTimesProvider);
    final floatingState = ref.watch(floatingAdhkarProvider);
    final settings = prayerState.settings;
    final hasAnySmart = settings.smartReminders.hasAnyEnabled;

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(18, 12, 18, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('الإشعارات والتذكيرات', style: theme.textTheme.headlineSmall),
          const SizedBox(height: 6),
          Text(
            'كل إذن اختياري وواضح الغرض؛ لا نطلب أي صلاحية إلا عند تفعيل الميزة.',
            style: theme.textTheme.bodyMedium,
          ),
          const SizedBox(height: 16),
          Card(
            child: SwitchListTile(
              secondary: const Icon(Icons.notifications_active_outlined),
              title: const Text('إشعارات الأذان'),
              subtitle: Text(
                PlatformCapabilities.currentIsIOS
                    ? 'جدولة تنبيهات الصلاة محلياً بأصوات الأذان (حتى 60 تنبيهاً متجدداً تلقائياً).'
                    : 'جدولة منبّهات الصلاة الدقيقة محلياً حتى عند إغلاق التطبيق.',
              ),
              value: settings.notificationsEnabled,
              onChanged: (enabled) async {
                if (enabled) {
                  await ref
                      .read(adhanNotificationServiceProvider)
                      .requestPermissions();
                }
                await ref
                    .read(prayerTimesProvider.notifier)
                    .setNotificationsEnabled(enabled: enabled);
              },
            ),
          ),
          const SizedBox(height: 10),
          Card(
            child: SwitchListTile(
              secondary: const Icon(Icons.event_note_outlined),
              title: const Text('التذكيرات الدينية الذكية'),
              subtitle: const Text(
                'سورة الكهف الجمعة، أذكار الصباح والمساء، وصيام الأيام البيض.',
              ),
              value: hasAnySmart,
              onChanged: (enabled) async {
                final cur = settings.smartReminders;
                await ref
                    .read(prayerTimesProvider.notifier)
                    .updateSmartReminders(
                      cur.copyWith(
                        kahfFridayEnabled: enabled,
                        morningAdhkarEnabled: enabled,
                        eveningAdhkarEnabled: enabled,
                        whiteDaysEnabled: enabled,
                        mondayThursdayEnabled: enabled,
                      ),
                    );
              },
            ),
          ),
          if (PlatformCapabilities.currentSupportsFloatingAdhkar) ...[
            const SizedBox(height: 10),
            Card(
              child: SwitchListTile(
                secondary: const Icon(Icons.layers_outlined),
                title: const Text('الأذكار العائمة فوق التطبيقات'),
                subtitle: const Text(
                  'يتطلب إذن «الظهور فوق التطبيقات الأخرى» لعرض بطاقة ذكر صغيرة دورياً.',
                ),
                value: floatingState.config.enabled,
                onChanged: (enabled) async {
                  if (enabled && !floatingState.hasOverlayPermission) {
                    await ref
                        .read(floatingAdhkarProvider.notifier)
                        .requestEnableAfterPermission();
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text(
                            'فعّل إذن الظهور فوق التطبيقات وستعمل الأذكار العائمة تلقائياً فور عودتك.',
                          ),
                        ),
                      );
                    }
                    return;
                  }
                  await ref
                      .read(floatingAdhkarProvider.notifier)
                      .setEnabled(enabled: enabled);
                },
              ),
            ),
          ],
        ],
      ),
    );
  }
}
