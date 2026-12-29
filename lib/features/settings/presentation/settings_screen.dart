import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/router/app_router.dart';
import '../../../app/theme/wird_theme.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/errors/failures.dart';
import '../../../core/platform/platform_capabilities.dart';
import '../../../core/providers/core_providers.dart';
import '../../../core/storage/user_preferences.dart';
import '../../../core/utils/arabic_normalizer.dart';
import '../../../core/widgets/state_views.dart';
import '../../floating_adhkar/presentation/floating_adhkar_providers.dart';
import '../../hijri_calendar/domain/hijri_calendar_service.dart';
import '../../hijri_calendar/presentation/hijri_providers.dart';
import '../../onboarding/presentation/onboarding_providers.dart';
import '../../quran/domain/quran_entities.dart';
import '../../quran/presentation/quran_providers.dart';
import '../../senior_mode/presentation/senior_mode_providers.dart';

/// Complete settings screen persisting all preferences locally via
/// [UserPreferencesNotifier] with explicit error reporting and resume-time
/// Floating Adhkar auto-activation.
class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key});

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen>
    with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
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
                  'تم تفعيل الأذكار العائمة تلقائياً بعد منح الإذن.',
                ),
              ),
            );
          }
        }),
      );
    }
  }

  void _showFailureIfAny(BuildContext context, Failure? failure) {
    if (failure == null || !context.mounted) {
      return;
    }
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(failure.message),
        backgroundColor: Theme.of(context).colorScheme.error,
      ),
    );
  }

  Future<void> _pickCalculationMethod(
    BuildContext context,
    WidgetRef ref,
    CalculationMethodId current,
  ) async {
    final selected = await showModalBottomSheet<CalculationMethodId>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (sheetContext) {
        final theme = Theme.of(sheetContext);
        return DraggableScrollableSheet(
          expand: false,
          initialChildSize: 0.72,
          minChildSize: 0.45,
          maxChildSize: 0.92,
          builder: (context, scrollController) {
            return ListView.separated(
              controller: scrollController,
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
              itemCount: CalculationMethodId.values.length + 1,
              separatorBuilder: (context, index) =>
                  index == 0 ? const SizedBox(height: 8) : const Divider(),
              itemBuilder: (context, index) {
                if (index == 0) {
                  return Padding(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    child: Text(
                      'اختر هيئة حساب مواقيت الصلاة',
                      style: theme.textTheme.titleLarge,
                    ),
                  );
                }
                final method = CalculationMethodId.values[index - 1];
                final isSelected = method == current;
                final angleDetail = method.ishaAngle > 0
                    ? 'الفجر ${method.fajrAngle}° • العشاء ${method.ishaAngle}°'
                    : 'الفجر ${method.fajrAngle}° • العشاء بفترة ثابتة بعد المغرب';
                return ListTile(
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 2,
                  ),
                  title: Text(
                    method.labelAr,
                    style: theme.textTheme.titleSmall?.copyWith(
                      color: isSelected ? theme.colorScheme.primary : null,
                    ),
                  ),
                  subtitle: Text(angleDetail, style: theme.textTheme.bodySmall),
                  trailing: isSelected
                      ? Icon(
                          Icons.check_circle_rounded,
                          color: theme.colorScheme.primary,
                        )
                      : null,
                  onTap: () => Navigator.of(sheetContext).pop(method),
                );
              },
            );
          },
        );
      },
    );

    if (selected != null && selected != current) {
      final failure = await ref
          .read(userPreferencesProvider.notifier)
          .setCalculationMethod(selected);
      if (context.mounted) {
        _showFailureIfAny(context, failure);
      }
    }
  }

  Future<void> _confirmReset(BuildContext context, WidgetRef ref) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('إعادة ضبط الإعدادات؟'),
        content: const Text(
          'سيتم إرجاع المظهر وحجم الخط وهيئة الحساب إلى القيم الافتراضية '
          '(وزارة الشؤون الدينية الجزائرية ورواية حفص).',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('إلغاء'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('إعادة الضبط'),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      final failure = await ref
          .read(userPreferencesProvider.notifier)
          .resetAll();
      if (!context.mounted) {
        return;
      }
      if (failure != null) {
        _showFailureIfAny(context, failure);
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('تمت إعادة ضبط الإعدادات بنجاح.')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final ext = context.wirdColors;
    final prefs = ref.watch(userPreferencesProvider);
    final notifier = ref.read(userPreferencesProvider.notifier);

    final uiScaleText = ArabicNormalizer.formatNumber(
      (prefs.uiFontScale * 100).round(),
      useArabicDigits: prefs.useArabicDigits,
    );
    final quranScaleText = ArabicNormalizer.formatNumber(
      (prefs.quranFontScale * 100).round(),
      useArabicDigits: prefs.useArabicDigits,
    );
    final hijriText = prefs.hijriOffsetDays == 0
        ? ArabicNormalizer.formatNumber(
            0,
            useArabicDigits: prefs.useArabicDigits,
          )
        : '${prefs.hijriOffsetDays > 0 ? '+' : ''}'
              '${ArabicNormalizer.formatNumber(prefs.hijriOffsetDays, useArabicDigits: prefs.useArabicDigits)}';

    return Scaffold(
      appBar: AppBar(title: const Text('الإعدادات')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
        children: [
          const WirdSectionHeader(title: 'المظهر والخطوط'),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('سمة التطبيق', style: theme.textTheme.titleSmall),
                  const SizedBox(height: 10),
                  SizedBox(
                    width: double.infinity,
                    child: SegmentedButton<ThemeModePreference>(
                      segments: const [
                        ButtonSegment(
                          value: ThemeModePreference.system,
                          label: Text('تلقائي'),
                          icon: Icon(Icons.brightness_auto_rounded, size: 18),
                        ),
                        ButtonSegment(
                          value: ThemeModePreference.light,
                          label: Text('نهاري'),
                          icon: Icon(Icons.light_mode_rounded, size: 18),
                        ),
                        ButtonSegment(
                          value: ThemeModePreference.dark,
                          label: Text('ليلي'),
                          icon: Icon(Icons.dark_mode_rounded, size: 18),
                        ),
                      ],
                      selected: {prefs.themeMode},
                      onSelectionChanged: (selection) async {
                        final failure = await notifier.setThemeMode(
                          selection.first,
                        );
                        if (context.mounted) {
                          _showFailureIfAny(context, failure);
                        }
                      },
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'لوحة الألوان والثيمات (8 ثيمات)',
                    style: theme.textTheme.titleSmall,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    prefs.themePalette.subtitleAr,
                    style: theme.textTheme.bodySmall,
                  ),
                  const SizedBox(height: 10),
                  _ThemePaletteGallery(
                    selected: prefs.themePalette,
                    brightness: theme.brightness,
                    onSelected: (palette) async {
                      final failure = await notifier.setThemePalette(palette);
                      if (context.mounted) {
                        _showFailureIfAny(context, failure);
                      }
                    },
                  ),
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 10),
                    child: Divider(),
                  ),
                  if (PlatformCapabilities.currentSupportsMaterialYou)
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      secondary: Icon(
                        Icons.color_lens_outlined,
                        color: theme.colorScheme.primary,
                      ),
                      title: const Text(
                        'ألوان الجهاز الديناميكية (Material You)',
                      ),
                      subtitle: const Text(
                        'يتكيّف تلقائياً مع خلفية Android 12+ ويعود للثيم المختار على الأجهزة الأقدم',
                      ),
                      value: prefs.useDynamicColor,
                      onChanged: (enabled) async {
                        final failure = await notifier.setUseDynamicColor(
                          enabled: enabled,
                        );
                        if (context.mounted) {
                          _showFailureIfAny(context, failure);
                        }
                      },
                    ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    secondary: Icon(
                      Icons.vibration_rounded,
                      color: theme.colorScheme.primary,
                    ),
                    title: const Text('الاهتزاز اللمسي السياقي'),
                    subtitle: const Text(
                      'نقرة خفيفة للتسبيح ونبضة تأكيد للإتمام ومطابقة القبلة',
                    ),
                    value: prefs.hapticsEnabled,
                    onChanged: (enabled) async {
                      final failure = await notifier.setHapticsEnabled(
                        enabled: enabled,
                      );
                      if (context.mounted) {
                        _showFailureIfAny(context, failure);
                      }
                    },
                  ),
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 10),
                    child: Divider(),
                  ),
                  _ScaleHeader(label: 'حجم خط الواجهة', value: '$uiScaleText%'),
                  Slider(
                    value: prefs.uiFontScale,
                    min: AppConstants.minUiFontScale,
                    max: AppConstants.maxUiFontScale,
                    divisions: 10,
                    onChanged: (value) async {
                      final failure = await notifier.setUiFontScale(value);
                      if (context.mounted) {
                        _showFailureIfAny(context, failure);
                      }
                    },
                  ),
                  const SizedBox(height: 8),
                  _ScaleHeader(
                    label: 'حجم الخط القرآني',
                    value: '$quranScaleText%',
                  ),
                  Slider(
                    value: prefs.quranFontScale,
                    min: AppConstants.minQuranFontScale,
                    max: AppConstants.maxQuranFontScale,
                    divisions: 19,
                    onChanged: (value) async {
                      final failure = await notifier.setQuranFontScale(value);
                      if (context.mounted) {
                        _showFailureIfAny(context, failure);
                      }
                    },
                  ),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      color: ext.mushafSurface,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: ext.cardBorder),
                    ),
                    child: Text(
                      '﴿ إِنَّ مَعَ الْعُسْرِ يُسْرًا ﴾',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontFamily: AppConstants.quranFontFamily,
                        fontSize: 18 * prefs.quranFontScale,
                        height: 1.9,
                        color: ext.mushafText,
                      ),
                    ),
                  ),
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 14),
                    child: Divider(),
                  ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(
                      'استخدام الأرقام العربية المشرقية',
                      style: theme.textTheme.titleSmall,
                    ),
                    subtitle: Text(
                      prefs.useArabicDigits ? 'مثال: ١٢:٣٠' : 'مثال: 12:30',
                      style: theme.textTheme.bodySmall,
                    ),
                    value: prefs.useArabicDigits,
                    onChanged: (enabled) async {
                      final failure = await notifier.setUseArabicDigits(
                        enabled: enabled,
                      );
                      if (context.mounted) {
                        _showFailureIfAny(context, failure);
                      }
                    },
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 22),
          const WirdSectionHeader(title: 'الصلاة والتلاوة والتقويم'),
          Card(
            child: Column(
              children: [
                ListTile(
                  leading: Icon(
                    Icons.mosque_outlined,
                    color: theme.colorScheme.primary,
                  ),
                  title: const Text('هيئة حساب مواقيت الصلاة'),
                  subtitle: Text(prefs.calculationMethod.labelAr),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () => _pickCalculationMethod(
                    context,
                    ref,
                    prefs.calculationMethod,
                  ),
                ),
                const Divider(),
                ListTile(
                  leading: Icon(
                    Icons.notifications_active_outlined,
                    color: theme.colorScheme.primary,
                  ),
                  title: const Text('الأذان وتعديل الدقائق اليدوي'),
                  subtitle: const Text(
                    'تنبيهات الصلاة، المنبه الدقيق، وتعديل الوقت (-30 إلى +30)',
                  ),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () => context.push(AppRoutes.prayerSettings),
                ),
                const Divider(),
                ListTile(
                  leading: Icon(
                    Icons.health_and_safety_outlined,
                    color: theme.colorScheme.primary,
                  ),
                  title: Text(
                    PlatformCapabilities.currentIsIOS
                        ? 'تشخيص الأذان والتنبيهات على iOS'
                        : 'تشخيص وضمان عمل الأذان في الخلفية',
                  ),
                  subtitle: Text(
                    PlatformCapabilities.currentIsIOS
                        ? 'حالة الإشعارات والموقع، نافذة الـ 60 تنبيهاً، وتجربة صوت الأذان'
                        : 'تحسين البطارية، المنبهات الدقيقة، وإرشادات الشركة المصنّعة',
                  ),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () => context.push(AppRoutes.adhanDiagnostics),
                ),
                const Divider(),
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'مذهب حساب العصر',
                        style: theme.textTheme.titleSmall,
                      ),
                      const SizedBox(height: 10),
                      SizedBox(
                        width: double.infinity,
                        child: SegmentedButton<MadhabPreference>(
                          segments: const [
                            ButtonSegment(
                              value: MadhabPreference.shafi,
                              label: Text('مالكي / شافعي / حنبلي'),
                            ),
                            ButtonSegment(
                              value: MadhabPreference.hanafi,
                              label: Text('حنفي'),
                            ),
                          ],
                          selected: {prefs.madhab},
                          onSelectionChanged: (selection) async {
                            final failure = await notifier.setMadhab(
                              selection.first,
                            );
                            if (context.mounted) {
                              _showFailureIfAny(context, failure);
                            }
                          },
                        ),
                      ),
                    ],
                  ),
                ),
                const Divider(),
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'رواية التلاوة الصوتية الافتراضية',
                        style: theme.textTheme.titleSmall,
                      ),
                      const SizedBox(height: 10),
                      SizedBox(
                        width: double.infinity,
                        child: SegmentedButton<AudioRiwayahPreference>(
                          segments: AudioRiwayahPreference.values
                              .map(
                                (r) => ButtonSegment<AudioRiwayahPreference>(
                                  value: r,
                                  label: Text(r.labelAr),
                                ),
                              )
                              .toList(),
                          selected: {prefs.audioRiwayah},
                          onSelectionChanged: (selection) async {
                            final failure = await notifier.setAudioRiwayah(
                              selection.first,
                            );
                            if (context.mounted) {
                              _showFailureIfAny(context, failure);
                            }
                          },
                        ),
                      ),
                      const SizedBox(height: 16),
                      Text(
                        'رواية المصحف (النص القرآني)',
                        style: theme.textTheme.titleSmall,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'حفص (Tanzil 6236 آية) أو ورش (مجمع الملك فهد 6214 آية)',
                        style: theme.textTheme.bodySmall,
                      ),
                      const SizedBox(height: 8),
                      SizedBox(
                        width: double.infinity,
                        child: SegmentedButton<QuranRiwayah>(
                          segments: QuranRiwayah.values
                              .map(
                                (r) => ButtonSegment<QuranRiwayah>(
                                  value: r,
                                  label: Text(r.labelAr),
                                ),
                              )
                              .toList(),
                          selected: {ref.watch(quranRiwayahProvider)},
                          onSelectionChanged: (selection) {
                            ref
                                .read(quranRiwayahProvider.notifier)
                                .setRiwayah(selection.first);
                          },
                        ),
                      ),
                    ],
                  ),
                ),
                const Divider(),
                ListTile(
                  leading: Icon(
                    Icons.calendar_today_outlined,
                    color: theme.colorScheme.primary,
                  ),
                  title: const Text('تعديل التاريخ الهجري (أيام)'),
                  subtitle: Text(
                    'لمطابقة الرؤية المحلية (-2 إلى +2)\n'
                    'اليوم: ${HijriCalendarService.formatHijriDate(ref.watch(todayHijriProvider), useArabicDigits: prefs.useArabicDigits)}',
                  ),
                  isThreeLine: true,
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(
                        tooltip: 'إنقاص يوم',
                        onPressed:
                            prefs.hijriOffsetDays >
                                AppConstants.minHijriOffsetDays
                            ? () async {
                                final failure = await notifier
                                    .setHijriOffsetDays(
                                      prefs.hijriOffsetDays - 1,
                                    );
                                if (context.mounted) {
                                  _showFailureIfAny(context, failure);
                                }
                              }
                            : null,
                        icon: const Icon(Icons.remove_circle_outline_rounded),
                      ),
                      SizedBox(
                        width: 28,
                        child: Text(
                          hijriText,
                          textAlign: TextAlign.center,
                          style: theme.textTheme.titleSmall,
                        ),
                      ),
                      IconButton(
                        tooltip: 'زيادة يوم',
                        onPressed:
                            prefs.hijriOffsetDays <
                                AppConstants.maxHijriOffsetDays
                            ? () async {
                                final failure = await notifier
                                    .setHijriOffsetDays(
                                      prefs.hijriOffsetDays + 1,
                                    );
                                if (context.mounted) {
                                  _showFailureIfAny(context, failure);
                                }
                              }
                            : null,
                        icon: const Icon(Icons.add_circle_outline_rounded),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 22),
          const WirdSectionHeader(title: 'العائلة وإمكانية الوصول'),
          Card(
            child: Column(
              children: [
                SwitchListTile(
                  secondary: Icon(
                    Icons.accessibility_new_rounded,
                    color: theme.colorScheme.primary,
                  ),
                  title: const Text('وضع كبار السن وضعاف البصر'),
                  subtitle: const Text(
                    'واجهة عالية التباين بـ 4 أزرار كبيرة فقط وخط واضح جداً',
                  ),
                  value: ref.watch(seniorModeProvider),
                  onChanged: (enabled) => ref
                      .read(seniorModeProvider.notifier)
                      .setEnabled(enabled: enabled),
                ),
                const Divider(),
                ListTile(
                  leading: Icon(
                    Icons.child_care_rounded,
                    color: theme.colorScheme.primary,
                  ),
                  title: const Text('ركن الطفل المسلم'),
                  subtitle: const Text(
                    'المصحف المعلّم لجزء عمّ، النجوم والأوسمة، وأذكار الطفل',
                  ),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () => context.push(AppRoutes.kidsCorner),
                ),
                const Divider(),
                ListTile(
                  leading: Icon(
                    Icons.auto_stories_rounded,
                    color: theme.colorScheme.primary,
                  ),
                  title: const Text('المكتبة المعرفية (Offline)'),
                  subtitle: const Text(
                    'السيرة النبوية، قصص الأنبياء، وفقه العبادات (س/ج)',
                  ),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () => context.push(AppRoutes.knowledgeLibrary),
                ),
                const Divider(),
                ListTile(
                  leading: Icon(
                    Icons.dashboard_customize_outlined,
                    color: theme.colorScheme.primary,
                  ),
                  title: const Text('تخصيص الشاشة الرئيسية'),
                  subtitle: const Text(
                    'إظهار أو إخفاء البطاقات وإعادة ترتيبها بالسحب والإفلات',
                  ),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () => context.push(AppRoutes.homeCustomize),
                ),
                const Divider(),
                ListTile(
                  leading: Icon(
                    Icons.explore_outlined,
                    color: theme.colorScheme.primary,
                  ),
                  title: const Text('إعادة تشغيل معالج الإعداد'),
                  subtitle: const Text(
                    'مراجعة خطوات الثيم والموقع والرواية والإشعارات الأولية',
                  ),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () async {
                    await ref
                        .read(onboardingCompletedProvider.notifier)
                        .resetForReplay();
                    if (context.mounted) {
                      await context.push(AppRoutes.onboarding);
                    }
                  },
                ),
              ],
            ),
          ),
          const SizedBox(height: 22),
          WirdSectionHeader(
            title:
                (PlatformCapabilities.currentSupportsFloatingAdhkar ||
                    PlatformCapabilities.currentSupportsHomeWidgets)
                ? 'الأذكار العائمة والويدجت'
                : 'رمضان والقضاء والخصوصية',
          ),
          Card(
            child: Column(
              children: [
                if (PlatformCapabilities.currentSupportsFloatingAdhkar) ...[
                  ListTile(
                    leading: Icon(
                      Icons.layers_outlined,
                      color: theme.colorScheme.primary,
                    ),
                    title: const Text('الأذكار العائمة فوق التطبيقات'),
                    subtitle: const Text(
                      'بطاقة ذكر هادئة ودورية مع ساعات الهدوء والمعاينة',
                    ),
                    trailing: const Icon(Icons.chevron_right_rounded),
                    onTap: () => context.push(AppRoutes.floatingAdhkar),
                  ),
                  const Divider(),
                ],
                if (PlatformCapabilities.currentSupportsHomeWidgets) ...[
                  ListTile(
                    leading: Icon(
                      Icons.widgets_outlined,
                      color: theme.colorScheme.primary,
                    ),
                    title: const Text('استوديو تخصيص الويدجت'),
                    subtitle: const Text(
                      'تحكم في ألوان وشفافية الويدجت الـ 8 مع معاينة حية',
                    ),
                    trailing: const Icon(Icons.chevron_right_rounded),
                    onTap: () => context.push(AppRoutes.widgetStudio),
                  ),
                  const Divider(),
                ],
                ListTile(
                  leading: Icon(
                    Icons.nights_stay_outlined,
                    color: theme.colorScheme.primary,
                  ),
                  title: const Text('وضع رمضان والإمساكية'),
                  subtitle: const Text(
                    'تفعيل تلقائي في رمضان أو معاينة وتصدير الإمساكية PDF/صورة',
                  ),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () => context.push(AppRoutes.ramadan),
                ),
                const Divider(),
                ListTile(
                  leading: Icon(
                    Icons.event_repeat_outlined,
                    color: theme.colorScheme.primary,
                  ),
                  title: const Text('متتبع القضاء (الصيام والصلوات)'),
                  subtitle: const Text(
                    'تسجيل أيام الصيام والصلوات الفائتة مع السجل والتذكير',
                  ),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () => context.push(AppRoutes.qada),
                ),
                const Divider(),
                ListTile(
                  leading: Icon(
                    Icons.lock_outline_rounded,
                    color: theme.colorScheme.primary,
                  ),
                  title: const Text('قفل الخصوصية للعبادات'),
                  subtitle: const Text(
                    'حماية المتتبع والقضاء ودفتر التدبر بالبصمة أو رمز PIN',
                  ),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () => context.push(AppRoutes.privacyLock),
                ),
              ],
            ),
          ),
          const SizedBox(height: 22),
          const WirdSectionHeader(title: 'البيانات وحول التطبيق'),
          Card(
            child: Column(
              children: [
                ListTile(
                  leading: Icon(
                    Icons.backup_outlined,
                    color: theme.colorScheme.primary,
                  ),
                  title: const Text('النسخ الاحتياطي والاستعادة'),
                  subtitle: const Text(
                    'حفظ واستعادة جميع بياناتك محلياً بصيغة JSON موثقة',
                  ),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () => context.push(AppRoutes.backup),
                ),
                const Divider(),
                ListTile(
                  leading: Icon(
                    Icons.shield_outlined,
                    color: theme.colorScheme.primary,
                  ),
                  title: const Text('المصادر والخصوصية'),
                  subtitle: const Text(
                    'صفر إعلانات، صفر تتبع، ومصادر المحتوى المعتمدة',
                  ),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () => context.push(AppRoutes.sourcesPrivacy),
                ),
                const Divider(),
                ListTile(
                  leading: Icon(
                    Icons.info_outline_rounded,
                    color: theme.colorScheme.primary,
                  ),
                  title: const Text('المصادر والتراخيص وحول وِرد'),
                  subtitle: const Text('Tanzil CC BY 3.0، الخطوط، والـ APIs'),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () => context.push(AppRoutes.about),
                ),
                const Divider(),
                ListTile(
                  leading: Icon(
                    Icons.restore_rounded,
                    color: theme.colorScheme.error,
                  ),
                  title: Text(
                    'إعادة ضبط الإعدادات الافتراضية',
                    style: TextStyle(color: theme.colorScheme.error),
                  ),
                  onTap: () => _confirmReset(context, ref),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ThemePaletteGallery extends StatelessWidget {
  const _ThemePaletteGallery({
    required this.selected,
    required this.brightness,
    required this.onSelected,
  });

  final WirdThemePalette selected;
  final Brightness brightness;
  final ValueChanged<WirdThemePalette> onSelected;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return LayoutBuilder(
      builder: (context, constraints) {
        final itemWidth = (constraints.maxWidth - 8) / 2;
        return Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final palette in WirdThemePalette.values)
              Builder(
                builder: (context) {
                  final swatch = WirdTheme.previewColors(palette, brightness);
                  final isSelected = palette == selected;
                  return SizedBox(
                    width: itemWidth,
                    child: InkWell(
                      borderRadius: BorderRadius.circular(14),
                      onTap: () => onSelected(palette),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 180),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 10,
                        ),
                        decoration: BoxDecoration(
                          color: swatch.card,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: isSelected
                                ? theme.colorScheme.primary
                                : theme.colorScheme.outlineVariant,
                            width: isSelected ? 2 : 1,
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Container(
                                  width: 18,
                                  height: 18,
                                  decoration: BoxDecoration(
                                    color: swatch.primary,
                                    shape: BoxShape.circle,
                                  ),
                                ),
                                const SizedBox(width: 4),
                                Container(
                                  width: 14,
                                  height: 14,
                                  decoration: BoxDecoration(
                                    color: swatch.accent,
                                    shape: BoxShape.circle,
                                  ),
                                ),
                                const SizedBox(width: 4),
                                Container(
                                  width: 14,
                                  height: 14,
                                  decoration: BoxDecoration(
                                    color: swatch.surface,
                                    shape: BoxShape.circle,
                                    border: Border.all(
                                      color: theme.colorScheme.outlineVariant,
                                    ),
                                  ),
                                ),
                                const Spacer(),
                                if (isSelected)
                                  Icon(
                                    Icons.check_circle_rounded,
                                    size: 16,
                                    color: theme.colorScheme.primary,
                                  )
                                else if (palette.isAmoled)
                                  Text(
                                    'OLED',
                                    style: theme.textTheme.labelSmall?.copyWith(
                                      color: swatch.accent,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                              ],
                            ),
                            const SizedBox(height: 6),
                            Text(
                              palette.labelAr,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.labelMedium?.copyWith(
                                color: swatch.onSurface,
                                fontWeight: isSelected
                                    ? FontWeight.w700
                                    : FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  );
                },
              ),
          ],
        );
      },
    );
  }
}

class _ScaleHeader extends StatelessWidget {
  const _ScaleHeader({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      children: [
        Expanded(child: Text(label, style: theme.textTheme.titleSmall)),
        const SizedBox(width: 8),
        Text(
          value,
          style: theme.textTheme.titleSmall?.copyWith(
            color: theme.colorScheme.primary,
          ),
        ),
      ],
    );
  }
}
