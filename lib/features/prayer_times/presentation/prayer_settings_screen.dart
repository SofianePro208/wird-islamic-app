import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/router/app_router.dart';
import '../../../app/theme/wird_theme.dart';
import '../../../core/errors/failures.dart';
import '../../../core/platform/platform_capabilities.dart';
import '../../../core/platform/wird_platform_bridge.dart';
import '../../../core/providers/core_providers.dart';
import '../../../core/storage/user_preferences.dart';
import '../../../core/utils/wird_number_formatter.dart';
import '../../../core/widgets/state_views.dart';
import '../domain/prayer_entities.dart';
import 'prayer_providers.dart';

/// Dedicated settings screen for calculation authority, madhab, manual minute
/// offsets (`-30..+30`), Android 13+/12+ notification permissions, Adhan sounds
/// with local preview, Iqamah alerts, and smart Islamic reminders.
class PrayerSettingsScreen extends ConsumerStatefulWidget {
  const PrayerSettingsScreen({super.key});

  @override
  ConsumerState<PrayerSettingsScreen> createState() =>
      _PrayerSettingsScreenState();
}

class _PrayerSettingsScreenState extends ConsumerState<PrayerSettingsScreen> {
  AdhanSoundOption? _previewingSound;
  late final WirdPlatformBridge _platformBridge;

  @override
  void initState() {
    super.initState();
    _platformBridge = ref.read(wirdPlatformBridgeProvider);
  }

  @override
  void dispose() {
    unawaited(_platformBridge.stopAdhanPreview());
    super.dispose();
  }

  void _showResult(BuildContext context, Failure? failure, {String? okText}) {
    if (!context.mounted) {
      return;
    }
    if (failure != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(failure.message),
          backgroundColor: Theme.of(context).colorScheme.error,
        ),
      );
    } else if (okText != null) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(okText)));
    }
  }

  Future<void> _togglePreview(AdhanSoundOption option) async {
    final notifier = ref.read(prayerTimesProvider.notifier);
    if (_previewingSound == option) {
      await notifier.stopAdhanPreview();
      if (mounted) {
        setState(() => _previewingSound = null);
      }
      return;
    }
    final started = await notifier.previewAdhanSound(option);
    if (!mounted) {
      return;
    }
    if (started) {
      setState(() => _previewingSound = option);
    } else {
      setState(() => _previewingSound = null);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('معاينة الصوت متاحة على أجهزة أندرويد.'),
          duration: Duration(seconds: 2),
        ),
      );
    }
  }

  Future<void> _pickMethod(
    BuildContext context,
    CalculationMethodId current,
  ) async {
    final selected = await showModalBottomSheet<CalculationMethodId>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (sheetContext) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.72,
        minChildSize: 0.45,
        maxChildSize: 0.92,
        builder: (context, controller) {
          final theme = Theme.of(context);
          return ListView.separated(
            controller: controller,
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
            itemCount: CalculationMethodId.values.length + 1,
            separatorBuilder: (context, index) =>
                index == 0 ? const SizedBox(height: 8) : const Divider(),
            itemBuilder: (context, index) {
              if (index == 0) {
                return Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Text(
                    'هيئة حساب مواقيت الصلاة',
                    style: theme.textTheme.titleLarge,
                  ),
                );
              }
              final method = CalculationMethodId.values[index - 1];
              final isSelected = method == current;
              final angles = method.ishaAngle > 0
                  ? 'الفجر ${method.fajrAngle}° • العشاء ${method.ishaAngle}°'
                  : 'الفجر ${method.fajrAngle}° • العشاء بفترة ثابتة بعد المغرب';
              return ListTile(
                title: Text(
                  method.labelAr,
                  style: theme.textTheme.titleSmall?.copyWith(
                    color: isSelected ? theme.colorScheme.primary : null,
                  ),
                ),
                subtitle: Text(angles, style: theme.textTheme.bodySmall),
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
      ),
    );

    if (selected != null && selected != current) {
      final failure = await ref
          .read(userPreferencesProvider.notifier)
          .setCalculationMethod(selected);
      if (context.mounted) {
        _showResult(context, failure);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final ext = context.wirdColors;
    final prefs = ref.watch(userPreferencesProvider);
    final prayerState = ref.watch(prayerTimesProvider);
    final settings = prayerState.settings;
    final reminders = settings.smartReminders;
    final prayerNotifier = ref.read(prayerTimesProvider.notifier);
    final prefNotifier = ref.read(userPreferencesProvider.notifier);
    final permStatus = prayerState.notificationStatus;
    final hijriOffsetLabel = prefs.hijriOffsetDays == 0
        ? '${WirdNumberFormatter.formatInt(0, useArabicDigits: prefs.useArabicDigits)} يوم'
        : '${prefs.hijriOffsetDays > 0 ? '+' : ''}${WirdNumberFormatter.formatInt(prefs.hijriOffsetDays, useArabicDigits: prefs.useArabicDigits)} يوم';

    return Scaffold(
      appBar: AppBar(title: const Text('إعدادات المواقيت والأذان')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
        children: [
          const WirdSectionHeader(title: 'الهيئة والمذهب'),
          Card(
            child: Column(
              children: [
                ListTile(
                  leading: Icon(
                    Icons.mosque_outlined,
                    color: theme.colorScheme.primary,
                  ),
                  title: const Text('هيئة الحساب'),
                  subtitle: Text(prefs.calculationMethod.labelAr),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () => _pickMethod(context, prefs.calculationMethod),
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
                              label: Text('مالكي / شافعي'),
                            ),
                            ButtonSegment(
                              value: MadhabPreference.hanafi,
                              label: Text('حنفي'),
                            ),
                          ],
                          selected: {prefs.madhab},
                          onSelectionChanged: (sel) async {
                            final failure = await prefNotifier.setMadhab(
                              sel.first,
                            );
                            if (context.mounted) {
                              _showResult(context, failure);
                            }
                          },
                        ),
                      ),
                    ],
                  ),
                ),
                if (prefs.calculationMethod ==
                    CalculationMethodId.ummAlQura) ...[
                  const Divider(),
                  SwitchListTile(
                    title: Text(
                      'توقيت رمضان (أم القرى: +${WirdNumberFormatter.formatInt(30, useArabicDigits: prefs.useArabicDigits)} د للعشاء)',
                      style: theme.textTheme.titleSmall,
                    ),
                    subtitle: Text(
                      'يُحسب العشاء بعد المغرب بـ ${WirdNumberFormatter.formatInt(120, useArabicDigits: prefs.useArabicDigits)} دقيقة بدلاً من ${WirdNumberFormatter.formatInt(90, useArabicDigits: prefs.useArabicDigits)} دقيقة.',
                    ),
                    value: settings.ramadanUmmAlQuraPlus30,
                    onChanged: (enabled) async {
                      final failure = await prayerNotifier
                          .setRamadanUmmAlQuraPlus30(enabled: enabled);
                      if (context.mounted) {
                        _showResult(context, failure);
                      }
                    },
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 22),
          const WirdSectionHeader(
            title: 'صوت الأذان (قنوات مستقلة دون إنترنت)',
          ),
          Card(
            child: Column(
              children: [
                for (var i = 0; i < AdhanSoundOption.values.length; i++) ...[
                  _AdhanSoundTile(
                    option: AdhanSoundOption.values[i],
                    selected: settings.adhanSound == AdhanSoundOption.values[i],
                    isPreviewing:
                        _previewingSound == AdhanSoundOption.values[i],
                    onSelect: () async {
                      final opt = AdhanSoundOption.values[i];
                      final failure = await prayerNotifier.setAdhanSound(opt);
                      if (context.mounted) {
                        _showResult(
                          context,
                          failure,
                          okText: 'تم اعتماد: ${opt.labelAr}',
                        );
                      }
                    },
                    onPreview: AdhanSoundOption.values[i].isSilent
                        ? null
                        : () => unawaited(
                            _togglePreview(AdhanSoundOption.values[i]),
                          ),
                  ),
                  if (i < AdhanSoundOption.values.length - 1) const Divider(),
                ],
              ],
            ),
          ),
          const SizedBox(height: 16),
          const WirdSectionHeader(title: 'صوت أذان الفجر (مستقل)'),
          Card(
            child: Column(
              children: [
                ListTile(
                  leading: Icon(
                    settings.fajrAdhanSound == null
                        ? Icons.radio_button_checked_rounded
                        : Icons.radio_button_off_rounded,
                    color: settings.fajrAdhanSound == null
                        ? theme.colorScheme.primary
                        : theme.colorScheme.onSurfaceVariant,
                  ),
                  title: Text(
                    'نفس صوت باقي الصلوات',
                    style: theme.textTheme.titleSmall?.copyWith(
                      color: settings.fajrAdhanSound == null
                          ? theme.colorScheme.primary
                          : null,
                    ),
                  ),
                  subtitle: Text(
                    settings.adhanSound.labelAr,
                    style: theme.textTheme.bodySmall,
                  ),
                  onTap: () async {
                    final failure = await prayerNotifier.setFajrAdhanSound(
                      null,
                    );
                    if (context.mounted) {
                      _showResult(
                        context,
                        failure,
                        okText: 'تم ربط أذان الفجر بصوت باقي الصلوات.',
                      );
                    }
                  },
                ),
                for (final opt in AdhanSoundOption.values) ...[
                  const Divider(),
                  _AdhanSoundTile(
                    option: opt,
                    selected: settings.fajrAdhanSound == opt,
                    isPreviewing: _previewingSound == opt,
                    onSelect: () async {
                      final failure = await prayerNotifier.setFajrAdhanSound(
                        opt,
                      );
                      if (context.mounted) {
                        _showResult(
                          context,
                          failure,
                          okText: 'تم اعتماد صوت الفجر: ${opt.labelAr}',
                        );
                      }
                    },
                    onPreview: opt.isSilent
                        ? null
                        : () => unawaited(_togglePreview(opt)),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 22),
          const WirdSectionHeader(title: 'نوع التنبيه لكل صلاة'),
          Card(
            child: Column(
              children: [
                for (final prayer in const [
                  PrayerType.fajr,
                  PrayerType.dhuhr,
                  PrayerType.asr,
                  PrayerType.maghrib,
                  PrayerType.isha,
                ]) ...[
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(prayer.labelAr, style: theme.textTheme.titleSmall),
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          children: PrayerNotificationMode.values.map((mode) {
                            return ChoiceChip(
                              label: Text(mode.labelAr),
                              selected: settings.modeFor(prayer) == mode,
                              onSelected: (_) async {
                                final failure = await prayerNotifier
                                    .setPrayerNotificationMode(prayer, mode);
                                if (context.mounted) {
                                  _showResult(context, failure);
                                }
                              },
                            );
                          }).toList(),
                        ),
                      ],
                    ),
                  ),
                  if (prayer != PrayerType.isha) const Divider(),
                ],
              ],
            ),
          ),
          const SizedBox(height: 22),
          const WirdSectionHeader(title: 'إشعارات الأذان والإقامة'),
          Card(
            child: Column(
              children: [
                SwitchListTile(
                  title: Text(
                    'تفعيل تنبيهات مواقيت الصلاة',
                    style: theme.textTheme.titleSmall,
                  ),
                  subtitle: Text(
                    'جدولة محلية لـ ${WirdNumberFormatter.formatInt(7, useArabicDigits: prefs.useArabicDigits)} أيام تعمل حتى لو أُغلق التطبيق أو أُعيد تشغيل الهاتف.',
                  ),
                  value: settings.notificationsEnabled,
                  onChanged: (enabled) async {
                    final failure = await prayerNotifier
                        .setNotificationsEnabled(enabled: enabled);
                    if (context.mounted) {
                      _showResult(context, failure);
                    }
                  },
                ),
                const Divider(),
                if (PlatformCapabilities.currentSupportsOngoingCountdown) ...[
                  SwitchListTile(
                    title: Text(
                      'إشعار العداد التنازلي الدائم للصلاة القادمة',
                      style: theme.textTheme.titleSmall,
                    ),
                    subtitle: const Text(
                      'يعرض الوقت المتبقي باستمرار في شريط الإشعارات دون صوت أو إزعاج.',
                    ),
                    value: settings.ongoingCountdownEnabled,
                    onChanged: (enabled) async {
                      final failure = await prayerNotifier
                          .setOngoingCountdownEnabled(enabled: enabled);
                      if (context.mounted) {
                        _showResult(context, failure);
                      }
                    },
                  ),
                  if (settings.ongoingCountdownEnabled) ...[
                    const Divider(),
                    SwitchListTile(
                      title: Text(
                        'إظهار التاريخ الهجري في الإشعار الدائم',
                        style: theme.textTheme.titleSmall,
                      ),
                      value: settings.ongoingCountdownShowHijri,
                      onChanged: (show) async {
                        final failure = await prayerNotifier
                            .setOngoingCountdownShowHijri(show: show);
                        if (context.mounted) {
                          _showResult(context, failure);
                        }
                      },
                    ),
                  ],
                  const Divider(),
                ],
                ListTile(
                  leading: Icon(
                    permStatus?.fullyReady == true
                        ? Icons.verified_user_rounded
                        : Icons.security_rounded,
                    color: permStatus?.fullyReady == true
                        ? theme.colorScheme.primary
                        : ext.goldAccent,
                  ),
                  title: Text(
                    PlatformCapabilities.currentIsIOS
                        ? 'حالة صلاحية الإشعارات (iOS)'
                        : 'حالة الصلاحيات (Android ${WirdNumberFormatter.formatInt(13, useArabicDigits: prefs.useArabicDigits)}+)',
                  ),
                  subtitle: Text(
                    permStatus == null
                        ? 'جاري التحقق...'
                        : PlatformCapabilities.currentIsIOS
                        ? 'الإشعارات: ${permStatus.notificationsGranted ? 'مفعّلة' : 'موقوفة'} • نافذة حتى 60 تنبيهاً متجدداً'
                        : 'الإشعارات: ${permStatus.notificationsGranted ? 'مفعّلة' : 'موقوفة'}'
                              ' • المنبه الدقيق: ${permStatus.exactAlarmsGranted ? 'مفعّل' : 'مقيّد'}',
                    style: theme.textTheme.bodySmall,
                  ),
                  trailing: TextButton(
                    onPressed: () async {
                      final failure = await prayerNotifier
                          .requestNotificationPermissions();
                      if (context.mounted) {
                        _showResult(
                          context,
                          failure,
                          okText: PlatformCapabilities.currentIsIOS
                              ? 'تم تحديث صلاحية الإشعارات.'
                              : 'تم تحديث صلاحيات الإشعارات والمنبه الدقيق.',
                        );
                      }
                    },
                    child: const Text('طلب الصلاحية'),
                  ),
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
                        ? 'حالة الإشعارات والموقع، نافذة الـ 60 تنبيهاً، وتجربة صوت الأذان.'
                        : 'فحص البطارية والمنبهات الدقيقة، إرشادات هاتفك، واختبار ${WirdNumberFormatter.formatInt(5, useArabicDigits: prefs.useArabicDigits)} ثوانٍ.',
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
                        'التنبيه قبل الأذان',
                        style: theme.textTheme.titleSmall,
                      ),
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: PrayerSettings.supportedReminderMinutes.map((
                          mins,
                        ) {
                          final label = mins == 0
                              ? 'إيقاف'
                              : '${WirdNumberFormatter.formatInt(mins, useArabicDigits: prefs.useArabicDigits)} د';
                          return ChoiceChip(
                            label: Text(label),
                            selected: settings.preAdhanReminderMinutes == mins,
                            onSelected: (_) async {
                              final failure = await prayerNotifier
                                  .setPreAdhanReminderMinutes(mins);
                              if (context.mounted) {
                                _showResult(context, failure);
                              }
                            },
                          );
                        }).toList(),
                      ),
                    ],
                  ),
                ),
                const Divider(),
                SwitchListTile(
                  title: Text(
                    'تنبيه الإقامة بعد الأذان',
                    style: theme.textTheme.titleSmall,
                  ),
                  subtitle: const Text(
                    'يرسل تذكيراً هادئاً بعد دخول وقت الصلاة بالمدة المختارة.',
                  ),
                  value: settings.iqamahEnabled,
                  onChanged: (enabled) async {
                    final failure = await prayerNotifier.setIqamahEnabled(
                      enabled: enabled,
                    );
                    if (context.mounted) {
                      _showResult(context, failure);
                    }
                  },
                ),
                if (settings.iqamahEnabled) ...[
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
                    child: Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: PrayerSettings.supportedIqamahMinutes.map((
                          mins,
                        ) {
                          final label =
                              'بعد ${WirdNumberFormatter.formatInt(mins, useArabicDigits: prefs.useArabicDigits)} د';
                          return ChoiceChip(
                            label: Text(label),
                            selected: settings.iqamahDelayMinutes == mins,
                            onSelected: (_) async {
                              final failure = await prayerNotifier
                                  .setIqamahDelayMinutes(mins);
                              if (context.mounted) {
                                _showResult(context, failure);
                              }
                            },
                          );
                        }).toList(),
                      ),
                    ),
                  ),
                ],
                if (PlatformCapabilities.currentSupportsMosqueAutoDnd) ...[
                  const Divider(),
                  ListTile(
                    leading: Icon(
                      Icons.do_not_disturb_on_outlined,
                      color: theme.colorScheme.primary,
                    ),
                    title: const Text('الوضع الصامت التلقائي للمسجد'),
                    subtitle: const Text(
                      'تفعيل عدم الإزعاج أثناء الصلاة واستعادة الرنين تلقائياً بعد المدة.',
                    ),
                    trailing: const Icon(Icons.chevron_right_rounded),
                    onTap: () => context.push(AppRoutes.mosqueDnd),
                  ),
                ],
                const Divider(),
                ListTile(
                  leading: Icon(
                    Icons.notifications_active_outlined,
                    color: theme.colorScheme.primary,
                  ),
                  title: const Text('إرسال إشعار تجريبي الآن'),
                  subtitle: Text(
                    'القناة الحالية: ${settings.adhanSound.labelAr}',
                  ),
                  onTap: () async {
                    final failure = await prayerNotifier.sendTestNotification();
                    if (context.mounted) {
                      _showResult(
                        context,
                        failure,
                        okText: 'تم إرسال إشعار الاختبار.',
                      );
                    }
                  },
                ),
              ],
            ),
          ),
          const SizedBox(height: 22),
          const WirdSectionHeader(title: 'التذكيرات الدينية الذكية'),
          Card(
            child: Column(
              children: [
                SwitchListTile(
                  title: Text(
                    'تذكير سورة الكهف يوم الجمعة',
                    style: theme.textTheme.titleSmall,
                  ),
                  subtitle: Text(
                    'صباح الجمعة الساعة ${WirdNumberFormatter.formatClock(reminders.kahfReminderHour, reminders.kahfReminderMinute, useArabicDigits: prefs.useArabicDigits)} — يفتح سورة الكهف مباشرة عند النقر.',
                  ),
                  value: reminders.kahfFridayEnabled,
                  onChanged: (enabled) async {
                    final failure = await prayerNotifier.updateSmartReminders(
                      reminders.copyWith(kahfFridayEnabled: enabled),
                    );
                    if (context.mounted) {
                      _showResult(context, failure);
                    }
                  },
                ),
                if (reminders.kahfFridayEnabled)
                  _ReminderTimeRow(
                    label: 'وقت تذكير سورة الكهف',
                    hour: reminders.kahfReminderHour,
                    minute: reminders.kahfReminderMinute,
                    useArabicDigits: prefs.useArabicDigits,
                    onPicked: (time) async {
                      final failure = await prayerNotifier.updateSmartReminders(
                        reminders.copyWith(
                          kahfReminderHour: time.hour,
                          kahfReminderMinute: time.minute,
                        ),
                      );
                      if (context.mounted) {
                        _showResult(context, failure);
                      }
                    },
                  ),
                const Divider(),
                SwitchListTile(
                  title: Text(
                    'تذكير أذكار الصباح',
                    style: theme.textTheme.titleSmall,
                  ),
                  subtitle: Text(
                    reminders.useFixedMorningTime
                        ? 'يومياً الساعة ${WirdNumberFormatter.formatClock(reminders.morningAdhkarHour, reminders.morningAdhkarMinute, useArabicDigits: prefs.useArabicDigits)}.'
                        : 'بعد صلاة الفجر بـ ${WirdNumberFormatter.formatInt(reminders.morningAdhkarDelayMinutes, useArabicDigits: prefs.useArabicDigits)} دقيقة.',
                  ),
                  value: reminders.morningAdhkarEnabled,
                  onChanged: (enabled) async {
                    final failure = await prayerNotifier.updateSmartReminders(
                      reminders.copyWith(morningAdhkarEnabled: enabled),
                    );
                    if (context.mounted) {
                      _showResult(context, failure);
                    }
                  },
                ),
                if (reminders.morningAdhkarEnabled) ...[
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                    child: Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: SegmentedButton<bool>(
                        segments: const [
                          ButtonSegment(value: false, label: Text('بعد الفجر')),
                          ButtonSegment(value: true, label: Text('وقت ثابت')),
                        ],
                        selected: {reminders.useFixedMorningTime},
                        onSelectionChanged: (sel) async {
                          final failure = await prayerNotifier
                              .updateSmartReminders(
                                reminders.copyWith(
                                  useFixedMorningTime: sel.first,
                                ),
                              );
                          if (context.mounted) {
                            _showResult(context, failure);
                          }
                        },
                      ),
                    ),
                  ),
                  if (reminders.useFixedMorningTime)
                    _ReminderTimeRow(
                      label: 'وقت أذكار الصباح',
                      hour: reminders.morningAdhkarHour,
                      minute: reminders.morningAdhkarMinute,
                      useArabicDigits: prefs.useArabicDigits,
                      onPicked: (time) async {
                        final failure = await prayerNotifier
                            .updateSmartReminders(
                              reminders.copyWith(
                                morningAdhkarHour: time.hour,
                                morningAdhkarMinute: time.minute,
                              ),
                            );
                        if (context.mounted) {
                          _showResult(context, failure);
                        }
                      },
                    )
                  else
                    _DelayChipsRow(
                      selectedMinutes: reminders.morningAdhkarDelayMinutes,
                      useArabicDigits: prefs.useArabicDigits,
                      onSelect: (mins) async {
                        final failure = await prayerNotifier
                            .updateSmartReminders(
                              reminders.copyWith(
                                morningAdhkarDelayMinutes: mins,
                              ),
                            );
                        if (context.mounted) {
                          _showResult(context, failure);
                        }
                      },
                    ),
                ],
                const Divider(),
                SwitchListTile(
                  title: Text(
                    'تذكير أذكار المساء',
                    style: theme.textTheme.titleSmall,
                  ),
                  subtitle: Text(
                    reminders.useFixedEveningTime
                        ? 'يومياً الساعة ${WirdNumberFormatter.formatClock(reminders.eveningAdhkarHour, reminders.eveningAdhkarMinute, useArabicDigits: prefs.useArabicDigits)}.'
                        : 'بعد صلاة العصر بـ ${WirdNumberFormatter.formatInt(reminders.eveningAdhkarDelayMinutes, useArabicDigits: prefs.useArabicDigits)} دقيقة.',
                  ),
                  value: reminders.eveningAdhkarEnabled,
                  onChanged: (enabled) async {
                    final failure = await prayerNotifier.updateSmartReminders(
                      reminders.copyWith(eveningAdhkarEnabled: enabled),
                    );
                    if (context.mounted) {
                      _showResult(context, failure);
                    }
                  },
                ),
                if (reminders.eveningAdhkarEnabled) ...[
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                    child: Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: SegmentedButton<bool>(
                        segments: const [
                          ButtonSegment(value: false, label: Text('بعد العصر')),
                          ButtonSegment(value: true, label: Text('وقت ثابت')),
                        ],
                        selected: {reminders.useFixedEveningTime},
                        onSelectionChanged: (sel) async {
                          final failure = await prayerNotifier
                              .updateSmartReminders(
                                reminders.copyWith(
                                  useFixedEveningTime: sel.first,
                                ),
                              );
                          if (context.mounted) {
                            _showResult(context, failure);
                          }
                        },
                      ),
                    ),
                  ),
                  if (reminders.useFixedEveningTime)
                    _ReminderTimeRow(
                      label: 'وقت أذكار المساء',
                      hour: reminders.eveningAdhkarHour,
                      minute: reminders.eveningAdhkarMinute,
                      useArabicDigits: prefs.useArabicDigits,
                      onPicked: (time) async {
                        final failure = await prayerNotifier
                            .updateSmartReminders(
                              reminders.copyWith(
                                eveningAdhkarHour: time.hour,
                                eveningAdhkarMinute: time.minute,
                              ),
                            );
                        if (context.mounted) {
                          _showResult(context, failure);
                        }
                      },
                    )
                  else
                    _DelayChipsRow(
                      selectedMinutes: reminders.eveningAdhkarDelayMinutes,
                      useArabicDigits: prefs.useArabicDigits,
                      onSelect: (mins) async {
                        final failure = await prayerNotifier
                            .updateSmartReminders(
                              reminders.copyWith(
                                eveningAdhkarDelayMinutes: mins,
                              ),
                            );
                        if (context.mounted) {
                          _showResult(context, failure);
                        }
                      },
                    ),
                ],
                const Divider(),
                SwitchListTile(
                  title: Text(
                    'تذكير أذكار النوم وسورة الملك',
                    style: theme.textTheme.titleSmall,
                  ),
                  subtitle: Text(
                    'يومياً الساعة ${WirdNumberFormatter.formatClock(reminders.sleepAdhkarHour, reminders.sleepAdhkarMinute, useArabicDigits: prefs.useArabicDigits)}.',
                  ),
                  value: reminders.sleepAdhkarEnabled,
                  onChanged: (enabled) async {
                    final failure = await prayerNotifier.updateSmartReminders(
                      reminders.copyWith(sleepAdhkarEnabled: enabled),
                    );
                    if (context.mounted) {
                      _showResult(context, failure);
                    }
                  },
                ),
                if (reminders.sleepAdhkarEnabled)
                  _ReminderTimeRow(
                    label: 'وقت تذكير أذكار النوم',
                    hour: reminders.sleepAdhkarHour,
                    minute: reminders.sleepAdhkarMinute,
                    useArabicDigits: prefs.useArabicDigits,
                    onPicked: (time) async {
                      final failure = await prayerNotifier.updateSmartReminders(
                        reminders.copyWith(
                          sleepAdhkarHour: time.hour,
                          sleepAdhkarMinute: time.minute,
                        ),
                      );
                      if (context.mounted) {
                        _showResult(context, failure);
                      }
                    },
                  ),
                const Divider(),
                SwitchListTile(
                  title: Text(
                    'تذكير صيام الأيام البيض',
                    style: theme.textTheme.titleSmall,
                  ),
                  subtitle: Text(
                    'مساء ${WirdNumberFormatter.formatInt(12, useArabicDigits: prefs.useArabicDigits)} و${WirdNumberFormatter.formatInt(13, useArabicDigits: prefs.useArabicDigits)} و${WirdNumberFormatter.formatInt(14, useArabicDigits: prefs.useArabicDigits)} هجرياً • مع إزاحة الهجري: $hijriOffsetLabel',
                  ),
                  value: reminders.whiteDaysEnabled,
                  onChanged: (enabled) async {
                    final failure = await prayerNotifier.updateSmartReminders(
                      reminders.copyWith(whiteDaysEnabled: enabled),
                    );
                    if (context.mounted) {
                      _showResult(context, failure);
                    }
                  },
                ),
                const Divider(),
                SwitchListTile(
                  title: Text(
                    'تذكير صيام الإثنين والخميس',
                    style: theme.textTheme.titleSmall,
                  ),
                  subtitle: const Text(
                    'تذكير مسائي يومي الأحد والأربعاء لتبييت النية.',
                  ),
                  value: reminders.mondayThursdayEnabled,
                  onChanged: (enabled) async {
                    final failure = await prayerNotifier.updateSmartReminders(
                      reminders.copyWith(mondayThursdayEnabled: enabled),
                    );
                    if (context.mounted) {
                      _showResult(context, failure);
                    }
                  },
                ),
                const Divider(),
                SwitchListTile(
                  title: Text(
                    'مواسم الصيام السنوية (تاسوعاء/عاشوراء، عرفة، ست من شوال)',
                    style: theme.textTheme.titleSmall,
                  ),
                  subtitle: Text(
                    'تذكير مسائي قبل اليوم المبارك بيوم واحد • إزاحة الهجري: $hijriOffsetLabel',
                  ),
                  value: reminders.annualSunnahFastingEnabled,
                  onChanged: (enabled) async {
                    final failure = await prayerNotifier.updateSmartReminders(
                      reminders.copyWith(annualSunnahFastingEnabled: enabled),
                    );
                    if (context.mounted) {
                      _showResult(context, failure);
                    }
                  },
                ),
                if (reminders.whiteDaysEnabled ||
                    reminders.mondayThursdayEnabled ||
                    reminders.annualSunnahFastingEnabled)
                  _ReminderTimeRow(
                    label: 'وقت تذكير الصيام المسائي',
                    hour: reminders.fastingReminderHour,
                    minute: reminders.fastingReminderMinute,
                    useArabicDigits: prefs.useArabicDigits,
                    onPicked: (time) async {
                      final failure = await prayerNotifier.updateSmartReminders(
                        reminders.copyWith(
                          fastingReminderHour: time.hour,
                          fastingReminderMinute: time.minute,
                        ),
                      );
                      if (context.mounted) {
                        _showResult(context, failure);
                      }
                    },
                  ),
                const Divider(),
                SwitchListTile(
                  title: Text(
                    'تنبيه القيام والوتر (الثلث الأخير من الليل)',
                    style: theme.textTheme.titleSmall,
                  ),
                  subtitle: Text(
                    reminders.witrQiyamMinutesBeforeFajr == 0
                        ? 'عند بداية ثلث الليل الأخير تماماً.'
                        : 'قبل الفجر بـ ${WirdNumberFormatter.formatInt(reminders.witrQiyamMinutesBeforeFajr, useArabicDigits: prefs.useArabicDigits)} دقيقة.',
                  ),
                  value: reminders.witrQiyamEnabled,
                  onChanged: (enabled) async {
                    final failure = await prayerNotifier.updateSmartReminders(
                      reminders.copyWith(witrQiyamEnabled: enabled),
                    );
                    if (context.mounted) {
                      _showResult(context, failure);
                    }
                  },
                ),
                if (reminders.witrQiyamEnabled)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                    child: Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: Wrap(
                        spacing: 8,
                        runSpacing: 6,
                        children: SmartRemindersSettings.supportedQiyamOffsets.map((
                          mins,
                        ) {
                          final label = mins == 0
                              ? 'بداية الثلث الأخير'
                              : 'قبل الفجر ${WirdNumberFormatter.formatInt(mins, useArabicDigits: prefs.useArabicDigits)} د';
                          return ChoiceChip(
                            label: Text(label),
                            selected:
                                reminders.witrQiyamMinutesBeforeFajr == mins,
                            onSelected: (_) async {
                              final failure = await prayerNotifier
                                  .updateSmartReminders(
                                    reminders.copyWith(
                                      witrQiyamMinutesBeforeFajr: mins,
                                    ),
                                  );
                              if (context.mounted) {
                                _showResult(context, failure);
                              }
                            },
                          );
                        }).toList(),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 22),
          WirdSectionHeader(
            title: 'تعديل الدقائق يدوياً (-30 إلى +30)',
            trailing: settings.offsets.hasAnyOffset
                ? TextButton(
                    onPressed: () async {
                      final failure = await prayerNotifier.resetOffsets();
                      if (context.mounted) {
                        _showResult(
                          context,
                          failure,
                          okText: 'تم تصفير جميع التعديلات اليدوية.',
                        );
                      }
                    },
                    child: const Text('تصفير الكل'),
                  )
                : null,
          ),
          Card(
            child: Column(
              children: [
                for (var i = 0; i < PrayerType.values.length; i++) ...[
                  _OffsetStepperRow(
                    prayer: PrayerType.values[i],
                    minutes: settings.offsets.forPrayer(PrayerType.values[i]),
                    useArabicDigits: prefs.useArabicDigits,
                    onChanged: (value) async {
                      final failure = await prayerNotifier.setOffset(
                        PrayerType.values[i],
                        value,
                      );
                      if (context.mounted) {
                        _showResult(context, failure);
                      }
                    },
                  ),
                  if (i < PrayerType.values.length - 1) const Divider(),
                ],
              ],
            ),
          ),
          const SizedBox(height: 16),
          Card(
            color: ext.subtleBadgeSurface,
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Text(
                'جميع أصوات الأذان مدمجة محلياً داخل موارد أندرويد (res/raw) مع قناة '
                'إشعار مستقلة لكل صوت حتى يتغيّر الصوت فعلياً في أندرويد 8+ دون الحاجة للإنترنت.',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurface,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _AdhanSoundTile extends StatelessWidget {
  const _AdhanSoundTile({
    required this.option,
    required this.selected,
    required this.isPreviewing,
    required this.onSelect,
    required this.onPreview,
  });

  final AdhanSoundOption option;
  final bool selected;
  final bool isPreviewing;
  final VoidCallback onSelect;
  final VoidCallback? onPreview;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return ListTile(
      leading: Icon(
        selected
            ? Icons.radio_button_checked_rounded
            : Icons.radio_button_off_rounded,
        color: selected
            ? theme.colorScheme.primary
            : theme.colorScheme.onSurfaceVariant,
      ),
      title: Text(
        option.labelAr,
        style: theme.textTheme.titleSmall?.copyWith(
          color: selected ? theme.colorScheme.primary : null,
        ),
      ),
      subtitle: Text(option.subtitleAr, style: theme.textTheme.bodySmall),
      trailing: onPreview == null
          ? null
          : IconButton(
              tooltip: isPreviewing ? 'إيقاف المعاينة' : 'معاينة الصوت',
              onPressed: onPreview,
              icon: Icon(
                isPreviewing
                    ? Icons.stop_circle_rounded
                    : Icons.play_circle_outline_rounded,
                color: isPreviewing
                    ? theme.colorScheme.error
                    : theme.colorScheme.primary,
              ),
            ),
      onTap: onSelect,
    );
  }
}

class _ReminderTimeRow extends StatelessWidget {
  const _ReminderTimeRow({
    required this.label,
    required this.hour,
    required this.minute,
    required this.useArabicDigits,
    required this.onPicked,
  });

  final String label;
  final int hour;
  final int minute;
  final bool useArabicDigits;
  final ValueChanged<TimeOfDay> onPicked;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return ListTile(
      leading: Icon(Icons.schedule_rounded, color: theme.colorScheme.primary),
      title: Text(label),
      subtitle: Text(
        WirdNumberFormatter.formatClock(
          hour,
          minute,
          useArabicDigits: useArabicDigits,
        ),
      ),
      trailing: TextButton(
        onPressed: () async {
          final picked = await showTimePicker(
            context: context,
            initialTime: TimeOfDay(hour: hour, minute: minute),
          );
          if (picked != null && context.mounted) {
            onPicked(picked);
          }
        },
        child: const Text('تغيير'),
      ),
    );
  }
}

class _DelayChipsRow extends StatelessWidget {
  const _DelayChipsRow({
    required this.selectedMinutes,
    required this.useArabicDigits,
    required this.onSelect,
  });

  final int selectedMinutes;
  final bool useArabicDigits;
  final ValueChanged<int> onSelect;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
      child: Align(
        alignment: AlignmentDirectional.centerStart,
        child: Wrap(
          spacing: 8,
          runSpacing: 6,
          children: SmartRemindersSettings.supportedAdhkarDelays.map((mins) {
            final label =
                '${WirdNumberFormatter.formatInt(mins, useArabicDigits: useArabicDigits)} د';
            return ChoiceChip(
              label: Text(label),
              selected: selectedMinutes == mins,
              onSelected: (_) => onSelect(mins),
            );
          }).toList(),
        ),
      ),
    );
  }
}

class _OffsetStepperRow extends StatelessWidget {
  const _OffsetStepperRow({
    required this.prayer,
    required this.minutes,
    required this.useArabicDigits,
    required this.onChanged,
  });

  final PrayerType prayer;
  final int minutes;
  final bool useArabicDigits;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final label = minutes == 0
        ? WirdNumberFormatter.formatInt(0, useArabicDigits: useArabicDigits)
        : '${minutes > 0 ? '+' : ''}${WirdNumberFormatter.formatInt(minutes, useArabicDigits: useArabicDigits)}';
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      child: Row(
        children: [
          Expanded(
            child: Text(prayer.labelAr, style: theme.textTheme.titleSmall),
          ),
          IconButton(
            tooltip: 'إنقاص دقيقة لـ ${prayer.labelAr}',
            onPressed: minutes > PrayerManualOffsets.minOffsetMinutes
                ? () => onChanged(minutes - 1)
                : null,
            icon: const Icon(Icons.remove_circle_outline_rounded),
          ),
          SizedBox(
            width: 44,
            child: Text(
              '$label د',
              textAlign: TextAlign.center,
              style: theme.textTheme.titleSmall?.copyWith(
                color: minutes != 0 ? theme.colorScheme.primary : null,
              ),
            ),
          ),
          IconButton(
            tooltip: 'زيادة دقيقة لـ ${prayer.labelAr}',
            onPressed: minutes < PrayerManualOffsets.maxOffsetMinutes
                ? () => onChanged(minutes + 1)
                : null,
            icon: const Icon(Icons.add_circle_outline_rounded),
          ),
        ],
      ),
    );
  }
}
