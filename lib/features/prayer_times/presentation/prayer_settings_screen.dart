import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/theme/wird_theme.dart';
import '../../../core/errors/failures.dart';
import '../../../core/providers/core_providers.dart';
import '../../../core/storage/user_preferences.dart';
import '../../../core/utils/arabic_normalizer.dart';
import '../../../core/widgets/state_views.dart';
import '../domain/prayer_entities.dart';
import 'prayer_providers.dart';

/// Dedicated settings screen for calculation authority, madhab, manual minute
/// offsets (`-30..+30`), Android 13+/12+ notification permissions, and Adhan alerts.
class PrayerSettingsScreen extends ConsumerWidget {
  const PrayerSettingsScreen({super.key});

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

  Future<void> _pickMethod(
    BuildContext context,
    WidgetRef ref,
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
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final ext = context.wirdColors;
    final prefs = ref.watch(userPreferencesProvider);
    final prayerState = ref.watch(prayerTimesProvider);
    final settings = prayerState.settings;
    final prayerNotifier = ref.read(prayerTimesProvider.notifier);
    final prefNotifier = ref.read(userPreferencesProvider.notifier);
    final permStatus = prayerState.notificationStatus;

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
                  onTap: () =>
                      _pickMethod(context, ref, prefs.calculationMethod),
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
          const SizedBox(height: 22),
          const WirdSectionHeader(title: 'إشعارات الأذان والمنبهات الدقيقة'),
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
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'تذكير قبل الأذان',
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
                ListTile(
                  leading: Icon(
                    Icons.notifications_active_outlined,
                    color: theme.colorScheme.primary,
                  ),
                  title: const Text('إرسال إشعار تجريبي الآن'),
                  subtitle: const Text('لاختبار قناة الصوت والتنبيه على جهازك'),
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
          const SizedBox(height: 16),
          Card(
            color: ext.subtleBadgeSurface,
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Text(
                'ملاحظة: يعتمد التطبيق صوت تنبيه مدمج خفيف (wird_adhan_alert.wav) '
                'للعمل فوراً دون إنترنت، ويمكن استبداله لاحقاً بتسجيل أذان مؤذن '
                'مفضّل داخل موارد أندرويد raw/.',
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
