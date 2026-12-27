import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/router/app_router.dart';
import '../../../app/theme/wird_theme.dart';
import '../../../core/errors/failures.dart';
import '../../../core/platform/wird_platform_bridge.dart';
import '../../../core/providers/core_providers.dart';
import '../../../core/storage/user_preferences.dart';
import '../../../core/utils/arabic_normalizer.dart';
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
        ? '٠ يوم'
        : '${prefs.hijriOffsetDays > 0 ? '+' : ''}${ArabicNormalizer.formatNumber(prefs.hijriOffsetDays, useArabicDigits: prefs.useArabicDigits)} يوم';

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
                      'توقيت رمضان (أم القرى: +30 د للعشاء)',
                      style: theme.textTheme.titleSmall,
                    ),
                    subtitle: const Text(
                      'يُحسب العشاء بعد المغرب بـ 120 دقيقة بدلاً من 90 دقيقة.',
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
                  subtitle: const Text(
                    'جدولة محلية لـ 7 أيام تعمل حتى لو أُغلق التطبيق أو أُعيد تشغيل الهاتف.',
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
                ListTile(
                  leading: Icon(
                    permStatus?.fullyReady == true
                        ? Icons.verified_user_rounded
                        : Icons.security_rounded,
                    color: permStatus?.fullyReady == true
                        ? theme.colorScheme.primary
                        : ext.goldAccent,
                  ),
                  title: const Text('حالة الصلاحيات (Android 13+)'),
                  subtitle: Text(
                    permStatus == null
                        ? 'جاري التحقق...'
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
                          okText: 'تم تحديث صلاحيات الإشعارات والمنبه الدقيق.',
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
                  title: const Text('تشخيص وضمان عمل الأذان في الخلفية'),
                  subtitle: const Text(
                    'فحص البطارية والمنبهات الدقيقة، إرشادات هاتفك، واختبار 5 ثوانٍ.',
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
                              : '${ArabicNormalizer.formatNumber(mins, useArabicDigits: prefs.useArabicDigits)} د';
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
                              'بعد ${ArabicNormalizer.formatNumber(mins, useArabicDigits: prefs.useArabicDigits)} د';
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
                  subtitle: const Text(
                    'صباح الجمعة الساعة ٠٩:٠٠ — يفتح سورة الكهف مباشرة عند النقر.',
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
                const Divider(),
                SwitchListTile(
                  title: Text(
                    'تذكير أذكار الصباح',
                    style: theme.textTheme.titleSmall,
                  ),
                  subtitle: Text(
                    'بعد صلاة الفجر بـ ${ArabicNormalizer.formatNumber(reminders.morningAdhkarDelayMinutes, useArabicDigits: prefs.useArabicDigits)} دقيقة.',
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
                if (reminders.morningAdhkarEnabled)
                  _DelayChipsRow(
                    selectedMinutes: reminders.morningAdhkarDelayMinutes,
                    useArabicDigits: prefs.useArabicDigits,
                    onSelect: (mins) async {
                      final failure = await prayerNotifier.updateSmartReminders(
                        reminders.copyWith(morningAdhkarDelayMinutes: mins),
                      );
                      if (context.mounted) {
                        _showResult(context, failure);
                      }
                    },
                  ),
                const Divider(),
                SwitchListTile(
                  title: Text(
                    'تذكير أذكار المساء',
                    style: theme.textTheme.titleSmall,
                  ),
                  subtitle: Text(
                    'بعد صلاة العصر بـ ${ArabicNormalizer.formatNumber(reminders.eveningAdhkarDelayMinutes, useArabicDigits: prefs.useArabicDigits)} دقيقة.',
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
                if (reminders.eveningAdhkarEnabled)
                  _DelayChipsRow(
                    selectedMinutes: reminders.eveningAdhkarDelayMinutes,
                    useArabicDigits: prefs.useArabicDigits,
                    onSelect: (mins) async {
                      final failure = await prayerNotifier.updateSmartReminders(
                        reminders.copyWith(eveningAdhkarDelayMinutes: mins),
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
                    'مساء ١٢ و١٣ و١٤ هجرياً • مع إزاحة الهجري: $hijriOffsetLabel',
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
                    reminders.annualSunnahFastingEnabled) ...[
                  ListTile(
                    leading: Icon(
                      Icons.schedule_rounded,
                      color: theme.colorScheme.primary,
                    ),
                    title: const Text('وقت تذكير الصيام المسائي'),
                    subtitle: Text(
                      ArabicNormalizer.toArabicDigits(
                        '${reminders.fastingReminderHour.toString().padLeft(2, '0')}:${reminders.fastingReminderMinute.toString().padLeft(2, '0')}',
                      ),
                    ),
                    trailing: TextButton(
                      onPressed: () async {
                        final picked = await showTimePicker(
                          context: context,
                          initialTime: TimeOfDay(
                            hour: reminders.fastingReminderHour,
                            minute: reminders.fastingReminderMinute,
                          ),
                        );
                        if (picked == null || !context.mounted) return;
                        final failure = await prayerNotifier
                            .updateSmartReminders(
                              reminders.copyWith(
                                fastingReminderHour: picked.hour,
                                fastingReminderMinute: picked.minute,
                              ),
                            );
                        if (context.mounted) {
                          _showResult(context, failure);
                        }
                      },
                      child: const Text('تغيير'),
                    ),
                  ),
                ],
                const Divider(),
                SwitchListTile(
                  title: Text(
                    'تنبيه القيام والوتر (الثلث الأخير من الليل)',
                    style: theme.textTheme.titleSmall,
                  ),
                  subtitle: Text(
                    reminders.witrQiyamMinutesBeforeFajr == 0
                        ? 'عند بداية ثلث الليل الأخير تماماً.'
                        : 'قبل الفجر بـ ${ArabicNormalizer.formatNumber(reminders.witrQiyamMinutesBeforeFajr, useArabicDigits: prefs.useArabicDigits)} دقيقة.',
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
                              : 'قبل الفجر ${ArabicNormalizer.formatNumber(mins, useArabicDigits: prefs.useArabicDigits)} د';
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
                '${ArabicNormalizer.formatNumber(mins, useArabicDigits: useArabicDigits)} د';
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
        ? ArabicNormalizer.formatNumber(0, useArabicDigits: useArabicDigits)
        : '${minutes > 0 ? '+' : ''}${ArabicNormalizer.formatNumber(minutes, useArabicDigits: useArabicDigits)}';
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
