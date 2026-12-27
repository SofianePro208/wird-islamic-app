import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/router/app_router.dart';
import '../../../app/theme/wird_theme.dart';
import '../../../core/providers/core_providers.dart';
import '../../../core/utils/arabic_normalizer.dart';
import '../../../core/widgets/state_views.dart';
import '../data/adhan_notification_service_impl.dart';
import '../domain/adhan_diagnostics_entities.dart';
import 'prayer_providers.dart';

/// Overridable provider querying live Android Adhan background diagnostics.
final adhanDiagnosticsProvider = FutureProvider<AdhanDiagnosticsStatus?>((ref) {
  return ref.watch(wirdPlatformBridgeProvider).getAdhanDiagnostics();
});

/// Dedicated diagnostics & reliability guide helping users keep Adhan alarms,
/// exact scheduling, battery exemptions, and OEM autostart healthy.
class AdhanDiagnosticsScreen extends ConsumerStatefulWidget {
  const AdhanDiagnosticsScreen({super.key});

  @override
  ConsumerState<AdhanDiagnosticsScreen> createState() =>
      _AdhanDiagnosticsScreenState();
}

class _AdhanDiagnosticsScreenState extends ConsumerState<AdhanDiagnosticsScreen>
    with WidgetsBindingObserver {
  Timer? _countdownTimer;
  int _testSecondsLeft = 0;
  bool _schedulingTest = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _countdownTimer?.cancel();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      ref.invalidate(adhanDiagnosticsProvider);
      unawaited(
        ref.read(prayerTimesProvider.notifier).refreshPermissionStatus(),
      );
    }
  }

  Future<void> _scheduleFiveSecondTest() async {
    if (_schedulingTest) return;
    setState(() => _schedulingTest = true);
    try {
      final service = ref.read(adhanNotificationServiceProvider);
      final sound = ref.read(prayerTimesProvider).settings.adhanSound;
      final res = service is LocalAdhanNotificationService
          ? await service.scheduleDelayedTestNotification(sound: sound)
          : await service.sendTestNotification(sound: sound);

      if (!mounted) return;
      final failure = res.failureOrNull;
      if (failure != null) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(failure.message),
            backgroundColor: Theme.of(context).colorScheme.error,
          ),
        );
        return;
      }

      _countdownTimer?.cancel();
      setState(() => _testSecondsLeft = 5);
      _countdownTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
        if (!mounted) {
          timer.cancel();
          return;
        }
        if (_testSecondsLeft <= 1) {
          timer.cancel();
          setState(() => _testSecondsLeft = 0);
        } else {
          setState(() => _testSecondsLeft--);
        }
      });

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'تمت جدولة تنبيه اختباري بعد 5 ثوانٍ. يمكنك إغلاق التطبيق أو قفل الشاشة الآن للتحقق.',
          ),
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _schedulingTest = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final ext = context.wirdColors;
    final useArabicDigits = ref.watch(userPreferencesProvider).useArabicDigits;
    final asyncStatus = ref.watch(adhanDiagnosticsProvider);
    final bridge = ref.read(wirdPlatformBridgeProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('تشخيص الأذان في الخلفية'),
        actions: [
          IconButton(
            tooltip: 'إعادة الفحص',
            onPressed: () {
              ref.invalidate(adhanDiagnosticsProvider);
              unawaited(
                ref
                    .read(prayerTimesProvider.notifier)
                    .refreshPermissionStatus(),
              );
            },
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: asyncStatus.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (_, _) => WirdEmptyView(
          icon: Icons.warning_amber_rounded,
          title: 'تعذّر قراءة حالة الجهاز',
          subtitle: 'أعد المحاولة أو راجع صلاحيات التطبيق من إعدادات النظام.',
          actionLabel: 'إعادة المحاولة',
          onAction: () => ref.invalidate(adhanDiagnosticsProvider),
        ),
        data: (status) {
          if (status == null) {
            return ListView(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
              children: [
                const WirdEmptyView(
                  icon: Icons.phone_android_rounded,
                  title: 'الفحص المباشر متاح على أندرويد',
                  subtitle: 'على أجهزة أندرويد يعرض هذا القسم حالة البطارية والمنبهات الدقيقة وإرشادات الشركة المصنّعة.',
                ),
                const SizedBox(height: 16),
                _buildTestCard(theme, ext, useArabicDigits),
              ],
            );
          }

          final guidance = OemBatteryGuidance.forDevice(
            manufacturer: status.manufacturer,
            brand: status.brand,
          );
          final readyText = ArabicNormalizer.formatNumber(
            status.readyCriticalCount,
            useArabicDigits: useArabicDigits,
          );
          final totalText = ArabicNormalizer.formatNumber(
            3,
            useArabicDigits: useArabicDigits,
          );

          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 36),
            children: [
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: AlignmentDirectional.topStart,
                    end: AlignmentDirectional.bottomEnd,
                    colors: status.isAllCriticalReady
                        ? [ext.heroGradientStart, ext.heroGradientEnd]
                        : [
                            theme.colorScheme.errorContainer,
                            theme.colorScheme.surfaceContainerHigh,
                          ],
                  ),
                  borderRadius: BorderRadius.circular(22),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(
                          status.isAllCriticalReady
                              ? Icons.verified_rounded
                              : Icons.warning_amber_rounded,
                          size: 32,
                          color: status.isAllCriticalReady
                              ? ext.goldAccent
                              : theme.colorScheme.error,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            status.isAllCriticalReady
                                ? 'جاهزية الأذان ممتازة ($readyText/$totalText)'
                                : 'توجد صلاحية تحتاج ضبطاً ($readyText/$totalText)',
                            style: theme.textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.w700,
                              color: status.isAllCriticalReady
                                  ? Colors.white
                                  : theme.colorScheme.onErrorContainer,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      status.isAllCriticalReady
                          ? 'جميع المتطلبات الأساسية مفعّلة على ${status.deviceSummary} لضمان عمل الأذان بدقة حتى عند إغلاق التطبيق.'
                          : 'اضبط البنود التحذيرية أدناه على ${status.deviceSummary} لضمان عدم كتم الأذان أو تأخيره في وضع السكون.',
                      style: theme.textTheme.bodySmall?.copyWith(
                        height: 1.55,
                        color: status.isAllCriticalReady
                            ? Colors.white.withValues(alpha: 0.9)
                            : theme.colorScheme.onErrorContainer,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),
              const WirdSectionHeader(title: 'المتطلبات الأساسية للأذان'),
              Card(
                child: Column(
                  children: [
                    _DiagnosticRow(
                      title: 'إذن الإشعارات',
                      subtitle: status.notificationsEnabled
                          ? 'مفعّل — ستصل إشعارات الصلاة والتنبيهات.'
                          : 'موقوف — فعّله حتى يظهر الأذان على الشاشة.',
                      ok: status.notificationsEnabled,
                      actionLabel: status.notificationsEnabled
                          ? 'مراجعة'
                          : 'تفعيل',
                      onAction: () =>
                          unawaited(bridge.openNotificationSettings()),
                    ),
                    const Divider(),
                    _DiagnosticRow(
                      title: 'المنبهات الدقيقة (Android 12+)',
                      subtitle: status.canScheduleExactAlarms
                          ? 'مفعّل — ينطلق الأذان في الثانية الدقيقة.'
                          : 'مقيّد — قد يتأخر الأذان عدة دقائق أثناء السكون.',
                      ok: status.canScheduleExactAlarms,
                      actionLabel: status.canScheduleExactAlarms
                          ? 'مراجعة'
                          : 'فتح الإذن',
                      onAction: () =>
                          unawaited(bridge.openExactAlarmSettings()),
                    ),
                    const Divider(),
                    _DiagnosticRow(
                      title: 'استثناء من تحسين البطارية',
                      subtitle: status.isIgnoringBatteryOptimizations
                          ? 'مستثنى — لا يوقف النظام جدولة الأذان.'
                          : 'مقيّد بتوفير البطارية — يُنصح باستثناء «وِرد».',
                      ok: status.isIgnoringBatteryOptimizations,
                      actionLabel: status.isIgnoringBatteryOptimizations
                          ? 'مراجعة'
                          : 'استثناء',
                      onAction: () =>
                          unawaited(bridge.openBatteryOptimizationSettings()),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),
              const WirdSectionHeader(title: 'صلاحيات الميزات الإضافية'),
              Card(
                child: Column(
                  children: [
                    _DiagnosticRow(
                      title: 'الظهور فوق التطبيقات (الأذكار العائمة)',
                      subtitle: status.overlayPermissionGranted
                          ? 'ممنوح — بطاقة الأذكار العائمة جاهزة.'
                          : 'اختياري — يُطلب فقط عند تفعيل الأذكار العائمة.',
                      ok: status.overlayPermissionGranted,
                      isOptional: true,
                      actionLabel: 'إعدادات',
                      onAction: () => context.push(AppRoutes.floatingAdhkar),
                    ),
                    const Divider(),
                    _DiagnosticRow(
                      title: 'عدم الإزعاج (وضع المسجد الصامت)',
                      subtitle: status.dndPermissionGranted
                          ? 'ممنوح — كتم الهاتف تلقائياً أثناء الصلاة متاح.'
                          : 'اختياري — يُطلب فقط عند تفعيل صامت المسجد.',
                      ok: status.dndPermissionGranted,
                      isOptional: true,
                      actionLabel: 'إعدادات',
                      onAction: () => context.push(AppRoutes.mosqueDnd),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),
              _buildTestCard(theme, ext, useArabicDigits),
              const SizedBox(height: 20),
              WirdSectionHeader(
                title: 'إرشادات هاتفك (${guidance.vendorTitleAr})',
              ),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        guidance.summaryAr,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 12),
                      for (var i = 0; i < guidance.stepsAr.length; i++) ...[
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '${ArabicNormalizer.formatNumber(i + 1, useArabicDigits: useArabicDigits)}.',
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: theme.colorScheme.primary,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                guidance.stepsAr[i],
                                style: theme.textTheme.bodySmall?.copyWith(
                                  height: 1.55,
                                ),
                              ),
                            ),
                          ],
                        ),
                        if (i < guidance.stepsAr.length - 1)
                          const SizedBox(height: 8),
                      ],
                      const SizedBox(height: 14),
                      SizedBox(
                        width: double.infinity,
                        child: OutlinedButton.icon(
                          onPressed: () =>
                              unawaited(bridge.openAppDetailsSettings()),
                          icon: const Icon(
                            Icons.settings_applications_outlined,
                          ),
                          label: const Text('فتح إعدادات تطبيق «وِرد»'),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildTestCard(
    ThemeData theme,
    WirdThemeColors ext,
    bool useArabicDigits,
  ) {
    final countdownStr = ArabicNormalizer.formatNumber(
      _testSecondsLeft,
      useArabicDigits: useArabicDigits,
    );
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.alarm_on_rounded, color: theme.colorScheme.primary),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'اختبار تنبيه الأذان الآن',
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              _testSecondsLeft > 0
                  ? 'سيصل الإشعار التجريبي خلال $countdownStr ثانية. أقفل الشاشة أو عد إلى الشاشة الرئيسية للتأكد من وصوله.'
                  : 'يجدول إشعاراً فعلياً بعد 5 ثوانٍ بصوت الأذان المختار للتأكد من عمل المنبهات في الخلفية.',
              style: theme.textTheme.bodySmall?.copyWith(height: 1.5),
            ),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: _schedulingTest ? null : _scheduleFiveSecondTest,
                icon: _schedulingTest
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.notifications_active_rounded),
                label: Text(
                  _testSecondsLeft > 0
                      ? 'جاري الاختبار ($countdownStr ث)...'
                      : 'اختبار تنبيه الأذان بعد 5 ثوانٍ',
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _DiagnosticRow extends StatelessWidget {
  const _DiagnosticRow({
    required this.title,
    required this.subtitle,
    required this.ok,
    required this.actionLabel,
    required this.onAction,
    this.isOptional = false,
  });

  final String title;
  final String subtitle;
  final bool ok;
  final String actionLabel;
  final VoidCallback onAction;
  final bool isOptional;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = ok
        ? theme.colorScheme.primary
        : (isOptional ? theme.colorScheme.outline : Colors.amber.shade800);
    final icon = ok
        ? Icons.check_circle_rounded
        : (isOptional
              ? Icons.info_outline_rounded
              : Icons.warning_amber_rounded);

    return ListTile(
      leading: Icon(icon, color: color),
      title: Text(title, style: theme.textTheme.titleSmall),
      subtitle: Text(subtitle, style: theme.textTheme.bodySmall),
      trailing: TextButton(onPressed: onAction, child: Text(actionLabel)),
    );
  }
}
