import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/theme/wird_theme.dart';
import '../../../core/providers/core_providers.dart';
import '../../../core/utils/wird_number_formatter.dart';
import '../../../core/widgets/state_views.dart';
import '../../prayer_times/presentation/prayer_providers.dart';
import '../domain/floating_adhkar_entities.dart';
import 'floating_adhkar_providers.dart';

/// Complete settings & live preview screen for Android's Floating Adhkar Overlay.
///
/// Automatically activates pending overlay activation when returning from
/// Android system settings (`AppLifecycleState.resumed`) and shows an immediate
/// floating Dhikr card so the user verifies it works immediately.
class FloatingAdhkarScreen extends ConsumerStatefulWidget {
  const FloatingAdhkarScreen({super.key});

  @override
  ConsumerState<FloatingAdhkarScreen> createState() =>
      _FloatingAdhkarScreenState();
}

class _FloatingAdhkarScreenState extends ConsumerState<FloatingAdhkarScreen>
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

  Future<void> _pickQuietTime({
    required bool isStart,
    required int currentMinutes,
  }) async {
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(
        hour: (currentMinutes ~/ 60) % 24,
        minute: currentMinutes % 60,
      ),
      helpText: isStart ? 'بداية ساعات الهدوء' : 'نهاية ساعات الهدوء',
      cancelText: 'إلغاء',
      confirmText: 'حفظ',
    );
    if (picked == null || !mounted) {
      return;
    }
    final minutes = picked.hour * 60 + picked.minute;
    final current = ref.read(floatingAdhkarProvider).config;
    await ref
        .read(floatingAdhkarProvider.notifier)
        .updateConfig(
          isStart
              ? current.copyWith(quietStartMinutes: minutes)
              : current.copyWith(quietEndMinutes: minutes),
        );
  }

  ({Color bg, Color border, Color title, Color body, Color hint})
  _previewPalette(FloatingDhikrTheme style, ThemeData theme) {
    return switch (style) {
      FloatingDhikrTheme.dark => (
        bg: const Color(0xFF0E2B24),
        border: const Color(0xFFD9B873).withValues(alpha: 0.72),
        title: const Color(0xFFE3BE62),
        body: Colors.white,
        hint: const Color(0xFFAECBC2),
      ),
      FloatingDhikrTheme.light => (
        bg: const Color(0xFFFAF8F4),
        border: const Color(0xFF0F5C4A).withValues(alpha: 0.35),
        title: const Color(0xFF0F5C4A),
        body: const Color(0xFF16231F),
        hint: const Color(0xFF566862),
      ),
      FloatingDhikrTheme.appTheme => (
        bg: theme.colorScheme.primary,
        border: Colors.white.withValues(alpha: 0.45),
        title: theme.colorScheme.onPrimary.withValues(alpha: 0.9),
        body: theme.colorScheme.onPrimary,
        hint: theme.colorScheme.onPrimary.withValues(alpha: 0.78),
      ),
      FloatingDhikrTheme.glass => (
        bg: const Color(0xFF101D24).withValues(alpha: 0.58),
        border: Colors.white.withValues(alpha: 0.55),
        title: const Color(0xFFF2DC99),
        body: Colors.white,
        hint: const Color(0xFFD5E4E8),
      ),
    };
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final ext = context.wirdColors;
    final state = ref.watch(floatingAdhkarProvider);
    final config = state.config;
    final notifier = ref.read(floatingAdhkarProvider.notifier);
    final useArabicDigits = ref.watch(
      userPreferencesProvider.select((p) => p.useArabicDigits),
    );
    final previewEntry = config.activeEntries().first;
    final palette = _previewPalette(config.themeStyle, theme);

    String fmtNum(int n) =>
        WirdNumberFormatter.formatInt(n, useArabicDigits: useArabicDigits);

    String fmtTime(int minutes) => WirdNumberFormatter.formatMinutesOfDay(
      minutes,
      useArabicDigits: useArabicDigits,
    );

    return Scaffold(
      appBar: AppBar(title: const Text('الأذكار العائمة')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
        children: [
          _PermissionCard(
            hasPermission: state.hasOverlayPermission,
            pendingEnable: state.pendingEnableFloatingAdhkar,
            onRequestPermission: () =>
                unawaited(notifier.requestEnableAfterPermission()),
            onRecheck: () => unawaited(notifier.refreshPermission()),
          ),
          if (state.notificationsMissingWarning && config.enabled) ...[
            const SizedBox(height: 10),
            Card(
              color: theme.colorScheme.errorContainer.withValues(alpha: 0.55),
              child: ListTile(
                leading: Icon(
                  Icons.notifications_off_outlined,
                  color: theme.colorScheme.onErrorContainer,
                ),
                title: Text(
                  'إذن الإشعارات غير مفعّل',
                  style: theme.textTheme.titleSmall?.copyWith(
                    color: theme.colorScheme.onErrorContainer,
                  ),
                ),
                subtitle: Text(
                  'يُوصى بمنح إذن الإشعارات لضمان عمل خدمة الأذكار العائمة بثبات في أندرويد 14–16.',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onErrorContainer,
                  ),
                ),
                trailing: TextButton(
                  onPressed: () => unawaited(
                    ref
                        .read(adhanNotificationServiceProvider)
                        .requestPermissions()
                        .then((_) => notifier.refreshPermission()),
                  ),
                  child: const Text('تفعيل'),
                ),
              ),
            ),
          ],
          const SizedBox(height: 14),
          Card(
            child: SwitchListTile(
              title: Text(
                'تفعيل الأذكار العائمة فوق التطبيقات',
                style: theme.textTheme.titleSmall,
              ),
              subtitle: Text(
                config.enabled
                    ? 'تظهر كل ${fmtNum(config.intervalMinutes)} دقيقة لمدة ${fmtNum(config.durationSeconds)} ثوانٍ'
                    : state.pendingEnableFloatingAdhkar
                    ? 'بانتظار منح الإذن للتفعيل التلقائي فور العودة'
                    : 'موقوفة حالياً ولا تستهلك البطارية',
                style: theme.textTheme.bodySmall,
              ),
              value: config.enabled,
              onChanged: (enabled) async {
                final ok = await notifier.setEnabled(enabled: enabled);
                if (!context.mounted) {
                  return;
                }
                if (enabled && !ok) {
                  await notifier.requestEnableAfterPermission();
                  if (!context.mounted) {
                    return;
                  }
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text(
                        'فعّل إذن «الظهور فوق التطبيقات الأخرى» وستعمل الخدمة تلقائياً فور عودتك.',
                      ),
                    ),
                  );
                } else if (enabled && ok) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text(
                        'تم تفعيل الأذكار العائمة وعرض معاينة فورية.',
                      ),
                    ),
                  );
                }
              },
            ),
          ),
          const SizedBox(height: 18),
          const WirdSectionHeader(title: 'معاينة البطاقة العائمة'),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [ext.heroGradientStart, ext.heroGradientEnd],
                begin: Alignment.topRight,
                end: Alignment.bottomLeft,
              ),
              borderRadius: BorderRadius.circular(18),
            ),
            child: Column(
              children: [
                Opacity(
                  opacity: config.opacity,
                  child: Container(
                    width: double.infinity,
                    padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
                    decoration: BoxDecoration(
                      color: palette.bg,
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: palette.border),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                'وِرد • ${previewEntry.category.labelAr}',
                                style: theme.textTheme.labelSmall?.copyWith(
                                  color: palette.title,
                                  fontWeight: FontWeight.w700,
                                ),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            Icon(
                              Icons.close_rounded,
                              size: 16,
                              color: palette.hint,
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Text(
                          previewEntry.text,
                          style: TextStyle(
                            color: palette.body,
                            fontSize: 15 * config.fontScale,
                            fontWeight: FontWeight.w600,
                            height: 1.55,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          'اضغط للتالي • اسحب للإغلاق',
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: palette.hint,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    style: FilledButton.styleFrom(
                      backgroundColor: Colors.white,
                      foregroundColor: ext.heroGradientStart,
                    ),
                    onPressed: () async {
                      final shown = await notifier.previewNow();
                      if (!context.mounted) {
                        return;
                      }
                      if (!shown) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text(
                              'لم يتوفر إذن العرض فوق التطبيقات (أو الجهاز غير أندرويد).',
                            ),
                          ),
                        );
                      }
                    },
                    icon: const Icon(Icons.visibility_rounded),
                    label: const Text('معاينة الذكر العائم الآن'),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          const WirdSectionHeader(title: 'تخصيص التوقيت والمظهر'),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'النمط اللوني للبطاقة',
                    style: theme.textTheme.titleSmall,
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final style in FloatingDhikrTheme.values)
                        ChoiceChip(
                          label: Text(style.labelAr),
                          selected: config.themeStyle == style,
                          onSelected: (_) => unawaited(
                            notifier.updateConfig(
                              config.copyWith(themeStyle: style),
                            ),
                          ),
                        ),
                    ],
                  ),
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 12),
                    child: Divider(),
                  ),
                  Text(
                    'معدل الظهور (بالدقائق)',
                    style: theme.textTheme.titleSmall,
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final minutes in kFloatingDhikrIntervals)
                        ChoiceChip(
                          label: Text('كل ${fmtNum(minutes)} د'),
                          selected: config.intervalMinutes == minutes,
                          onSelected: (_) => unawaited(
                            notifier.updateConfig(
                              config.copyWith(intervalMinutes: minutes),
                            ),
                          ),
                        ),
                    ],
                  ),
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 12),
                    child: Divider(),
                  ),
                  _ValueRow(
                    label: 'مدة بقاء البطاقة',
                    value: '${fmtNum(config.durationSeconds)} ثوانٍ',
                  ),
                  Slider(
                    value: config.durationSeconds.toDouble(),
                    min: 4,
                    max: 20,
                    divisions: 16,
                    onChanged: (v) => unawaited(
                      notifier.updateConfig(
                        config.copyWith(durationSeconds: v.round()),
                      ),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text('موضع الظهور', style: theme.textTheme.titleSmall),
                  const SizedBox(height: 8),
                  SizedBox(
                    width: double.infinity,
                    child: SegmentedButton<FloatingDhikrPosition>(
                      segments: FloatingDhikrPosition.values
                          .map(
                            (pos) => ButtonSegment<FloatingDhikrPosition>(
                              value: pos,
                              label: Text(switch (pos) {
                                FloatingDhikrPosition.top => 'أعلى',
                                FloatingDhikrPosition.center => 'منتصف',
                                FloatingDhikrPosition.bottom => 'أسفل',
                              }),
                            ),
                          )
                          .toList(growable: false),
                      selected: {config.position},
                      onSelectionChanged: (sel) => unawaited(
                        notifier.updateConfig(
                          config.copyWith(position: sel.first),
                        ),
                      ),
                    ),
                  ),
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 12),
                    child: Divider(),
                  ),
                  _ValueRow(
                    label: 'حجم الخط العائم',
                    value: '${fmtNum((config.fontScale * 100).round())}%',
                  ),
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    children: [
                      for (final preset in const [
                        ('صغير', 0.88),
                        ('متوسط', 1.0),
                        ('كبير', 1.22),
                      ])
                        ChoiceChip(
                          label: Text(preset.$1),
                          selected: (config.fontScale - preset.$2).abs() < 0.05,
                          onSelected: (_) => unawaited(
                            notifier.updateConfig(
                              config.copyWith(fontScale: preset.$2),
                            ),
                          ),
                        ),
                    ],
                  ),
                  Slider(
                    value: config.fontScale,
                    min: 0.8,
                    max: 1.4,
                    divisions: 12,
                    onChanged: (v) => unawaited(
                      notifier.updateConfig(config.copyWith(fontScale: v)),
                    ),
                  ),
                  _ValueRow(
                    label: 'درجة وضوح البطاقة',
                    value: '${fmtNum((config.opacity * 100).round())}%',
                  ),
                  Slider(
                    value: config.opacity,
                    min: 0.4,
                    divisions: 12,
                    onChanged: (v) => unawaited(
                      notifier.updateConfig(config.copyWith(opacity: v)),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 20),
          const WirdSectionHeader(title: 'التصنيفات وساعات الهدوء'),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'تصنيفات الأذكار المعروضة',
                    style: theme.textTheme.titleSmall,
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final cat in FloatingDhikrCategory.values)
                        FilterChip(
                          label: Text(cat.labelAr),
                          selected: config.categories.contains(cat),
                          onSelected: (_) =>
                              unawaited(notifier.toggleCategory(cat)),
                        ),
                    ],
                  ),
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 12),
                    child: Divider(),
                  ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(
                      'ساعات الهدوء (إيقاف أثناء النوم)',
                      style: theme.textTheme.titleSmall,
                    ),
                    subtitle: Text(
                      config.quietHoursEnabled
                          ? 'تُوقَف الأذكار تلقائياً من ${fmtTime(config.quietStartMinutes)} إلى ${fmtTime(config.quietEndMinutes)}'
                          : 'تعمل الأذكار على مدار الساعة',
                      style: theme.textTheme.bodySmall,
                    ),
                    value: config.quietHoursEnabled,
                    onChanged: (enabled) => unawaited(
                      notifier.updateConfig(
                        config.copyWith(quietHoursEnabled: enabled),
                      ),
                    ),
                  ),
                  if (config.quietHoursEnabled) ...[
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        OutlinedButton.icon(
                          onPressed: () => unawaited(
                            _pickQuietTime(
                              isStart: true,
                              currentMinutes: config.quietStartMinutes,
                            ),
                          ),
                          icon: const Icon(Icons.bedtime_outlined, size: 18),
                          label: Text(
                            'من ${fmtTime(config.quietStartMinutes)}',
                          ),
                        ),
                        OutlinedButton.icon(
                          onPressed: () => unawaited(
                            _pickQuietTime(
                              isStart: false,
                              currentMinutes: config.quietEndMinutes,
                            ),
                          ),
                          icon: const Icon(Icons.wb_sunny_outlined, size: 18),
                          label: Text('إلى ${fmtTime(config.quietEndMinutes)}'),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _PermissionCard extends StatelessWidget {
  const _PermissionCard({
    required this.hasPermission,
    required this.pendingEnable,
    required this.onRequestPermission,
    required this.onRecheck,
  });

  final bool hasPermission;
  final bool pendingEnable;
  final VoidCallback onRequestPermission;
  final VoidCallback onRecheck;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final accent = hasPermission
        ? theme.colorScheme.primary
        : theme.colorScheme.tertiary;

    return Card(
      color: hasPermission
          ? theme.colorScheme.primaryContainer.withValues(alpha: 0.45)
          : theme.colorScheme.surfaceContainerLow,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  hasPermission
                      ? Icons.verified_user_rounded
                      : Icons.layers_outlined,
                  color: accent,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        hasPermission
                            ? 'إذن الظهور فوق التطبيقات مفعّل'
                            : 'مطلوب إذن الظهور فوق التطبيقات الأخرى',
                        style: theme.textTheme.titleSmall?.copyWith(
                          color: hasPermission ? accent : null,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        hasPermission
                            ? 'يمكن للتطبيق عرض بطاقة الذكر دون إزعاج أو تعطيل استخدام هاتفك.'
                            : pendingEnable
                            ? 'عند تفعيل الإذن والعودة إلى التطبيق، ستعمل الأذكار العائمة تلقائياً مع عرض معاينة فورية.'
                            : 'تسمح هذه الصلاحية بإظهار بطاقة ذكر صغيرة فوق التطبيقات الأخرى، ويمكنك إيقافها أو سحبها لإغلاقها في أي لحظة.',
                        style: theme.textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
              ],
            ),
            if (!hasPermission) ...[
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  FilledButton.icon(
                    onPressed: onRequestPermission,
                    icon: const Icon(Icons.open_in_new_rounded, size: 18),
                    label: const Text('فتح إعدادات الإذن'),
                  ),
                  TextButton.icon(
                    onPressed: onRecheck,
                    icon: const Icon(Icons.refresh_rounded, size: 18),
                    label: const Text('تحديث الحالة'),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _ValueRow extends StatelessWidget {
  const _ValueRow({required this.label, required this.value});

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
