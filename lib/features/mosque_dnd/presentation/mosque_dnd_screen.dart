import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/theme/wird_theme.dart';
import '../../../core/providers/core_providers.dart';
import '../../../core/utils/arabic_normalizer.dart';
import '../../../core/widgets/state_views.dart';
import '../domain/mosque_dnd_entities.dart';
import 'mosque_dnd_providers.dart';

/// Settings screen for optional automatic Mosque Silent / Do Not Disturb mode.
/// Automatically re-checks `ACCESS_NOTIFICATION_POLICY` on resume and provides
/// a manual safety restore button.
class MosqueDndScreen extends ConsumerStatefulWidget {
  const MosqueDndScreen({super.key});

  @override
  ConsumerState<MosqueDndScreen> createState() => _MosqueDndScreenState();
}

class _MosqueDndScreenState extends ConsumerState<MosqueDndScreen>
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
    if (state == AppLifecycleState.resumed) {
      final notifier = ref.read(mosqueDndProvider.notifier);
      unawaited(
        notifier.refreshStatus().then((_) => notifier.syncWithSchedules()),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final ext = context.wirdColors;
    final state = ref.watch(mosqueDndProvider);
    final config = state.config;
    final notifier = ref.read(mosqueDndProvider.notifier);
    final useArabicDigits = ref.watch(
      userPreferencesProvider.select((p) => p.useArabicDigits),
    );

    return Scaffold(
      appBar: AppBar(title: const Text('الوضع الصامت للمسجد')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
        children: [
          Card(
            color: state.hasPermission
                ? ext.subtleBadgeSurface
                : ext.goldContainer,
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(
                        state.hasPermission
                            ? Icons.verified_user_rounded
                            : Icons.do_not_disturb_on_outlined,
                        color: state.hasPermission
                            ? theme.colorScheme.primary
                            : ext.goldAccent,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              state.hasPermission
                                  ? 'صلاحية «عدم الإزعاج» مفعّلة'
                                  : 'مطلوب إذن «الوصول إلى عدم الإزعاج»',
                              style: theme.textTheme.titleSmall,
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'يحتاج التطبيق إلى هذا الإذن لتفعيل الوضع الصامت أثناء الصلاة فقط '
                              '(مع إبقاء المنبهات مفعّلة)، ويُحفظ وضع الرنين السابق محلياً '
                              'لاستعادته تلقائياً بعد انتهاء المدة أو عند إعادة تشغيل الهاتف.',
                              style: theme.textTheme.bodySmall,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  if (!state.hasPermission) ...[
                    const SizedBox(height: 10),
                    FilledButton.tonalIcon(
                      onPressed: () async {
                        final opened = await notifier.requestPermission();
                        if (!opened && context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text(
                                'ميزة الوضع الصامت التلقائي متاحة على أجهزة أندرويد.',
                              ),
                            ),
                          );
                        }
                      },
                      icon: const Icon(Icons.settings_outlined, size: 18),
                      label: const Text('منح الصلاحية من الإعدادات'),
                    ),
                  ],
                ],
              ),
            ),
          ),
          if (state.isCurrentlySilenced) ...[
            const SizedBox(height: 12),
            Card(
              color: theme.colorScheme.error.withValues(alpha: 0.08),
              child: ListTile(
                leading: Icon(
                  Icons.notifications_paused_rounded,
                  color: theme.colorScheme.error,
                ),
                title: const Text('الهاتف حالياً في وضع المسجد الصامت'),
                subtitle: const Text(
                  'سيعود تلقائياً بعد انتهاء المدة، أو اضغط للاستعادة الفورية.',
                ),
                trailing: TextButton(
                  onPressed: () async {
                    await notifier.restoreNow();
                    if (!context.mounted) {
                      return;
                    }
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('تمت استعادة وضع الرنين السابق.'),
                      ),
                    );
                  },
                  child: const Text('استعادة الآن'),
                ),
              ),
            ),
          ],
          const SizedBox(height: 16),
          Card(
            child: SwitchListTile(
              title: Text(
                'تفعيل الوضع الصامت التلقائي',
                style: theme.textTheme.titleSmall,
              ),
              subtitle: const Text(
                'تفعيل عدم الإزعاج تلقائياً عند دخول وقت الصلاة واستعادة الرنين بعدها.',
              ),
              value: config.enabled,
              onChanged: (enabled) => unawaited(
                notifier.updateConfig(config.copyWith(enabled: enabled)),
              ),
            ),
          ),
          const SizedBox(height: 20),
          const WirdSectionHeader(title: 'مدة الصمت والتأخير بعد الأذان'),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'التفعيل بعد الأذان بـ',
                    style: theme.textTheme.titleSmall,
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final mins in MosqueDndConfig.supportedDelays)
                        ChoiceChip(
                          label: Text(
                            mins == 0
                                ? 'فوراً عند الأذان'
                                : 'بعد ${ArabicNormalizer.formatNumber(mins, useArabicDigits: useArabicDigits)} د',
                          ),
                          selected: config.delayMinutesAfterAdhan == mins,
                          onSelected: (_) => unawaited(
                            notifier.updateConfig(
                              config.copyWith(delayMinutesAfterAdhan: mins),
                            ),
                          ),
                        ),
                    ],
                  ),
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 12),
                    child: Divider(),
                  ),
                  Text('مدة الوضع الصامت', style: theme.textTheme.titleSmall),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final mins in MosqueDndConfig.supportedDurations)
                        ChoiceChip(
                          label: Text(
                            '${ArabicNormalizer.formatNumber(mins, useArabicDigits: useArabicDigits)} دقيقة',
                          ),
                          selected: config.durationMinutes == mins,
                          onSelected: (_) => unawaited(
                            notifier.updateConfig(
                              config.copyWith(durationMinutes: mins),
                            ),
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 20),
          const WirdSectionHeader(
            title: 'الصلوات المشمولة (اضغط لاستثناء صلاة)',
          ),
          Card(
            child: Column(
              children: [
                for (
                  var i = 0;
                  i < MosqueDndConfig.obligatoryPrayers.length;
                  i++
                ) ...[
                  Builder(
                    builder: (context) {
                      final prayer = MosqueDndConfig.obligatoryPrayers[i];
                      final included = config.isPrayerIncluded(prayer);
                      return SwitchListTile(
                        title: Text(
                          prayer.labelAr,
                          style: theme.textTheme.titleSmall,
                        ),
                        subtitle: Text(
                          included ? 'مشمولة بالوضع الصامت' : 'مستثناة',
                          style: theme.textTheme.bodySmall,
                        ),
                        value: included,
                        onChanged: (_) =>
                            unawaited(notifier.togglePrayerExcluded(prayer)),
                      );
                    },
                  ),
                  if (i < MosqueDndConfig.obligatoryPrayers.length - 1)
                    const Divider(),
                ],
              ],
            ),
          ),
          const SizedBox(height: 16),
          OutlinedButton.icon(
            onPressed: () async {
              await notifier.restoreNow();
              if (!context.mounted) {
                return;
              }
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text(
                    'تم التحقق واستعادة وضع الرنين الافتراضي بأمان.',
                  ),
                ),
              );
            },
            icon: const Icon(Icons.restore_rounded),
            label: const Text('استعادة وضع الرنين الآن (زر أمان)'),
          ),
        ],
      ),
    );
  }
}
