import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/router/app_router.dart';
import '../../../app/theme/wird_design_tokens.dart';
import '../../../app/theme/wird_theme.dart';
import '../../../core/providers/core_providers.dart';
import '../../../core/utils/arabic_normalizer.dart';
import '../../../core/widgets/islamic_pattern_painter.dart';
import '../../../core/widgets/state_views.dart';
import '../domain/khatmah_entities.dart';
import '../domain/quran_entities.dart';
import 'khatmah_providers.dart';

/// Smart Khatmah Planner screen supporting day-based or daily-page-based
/// 604-page plans, live Surah/Ayah range lookup, Smart Catch-up redistribution,
/// direct Mushaf launch, and optional daily reminders.
class KhatmahScreen extends ConsumerStatefulWidget {
  const KhatmahScreen({super.key});

  @override
  ConsumerState<KhatmahScreen> createState() => _KhatmahScreenState();
}

class _KhatmahScreenState extends ConsumerState<KhatmahScreen> {
  Future<void> _confirmNewPlan(BuildContext context) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        title: const Text('بدء ختمة جديدة؟'),
        content: const Text(
          'سيتم استبدال خطة الختمة الحالية بخطة جديدة. يمكنك تعديل الخطة دون مسح التقدّم عبر زر إعادة التوزيع الذكي.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogCtx).pop(false),
            child: const Text('إلغاء'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogCtx).pop(true),
            child: const Text('نعم، بدء جديدة'),
          ),
        ],
      ),
    );
    if (confirmed == true && mounted) {
      await ref.read(khatmahProvider.notifier).deletePlan();
    }
  }

  Future<void> _showAdjustPageDialog(
    BuildContext context,
    int currentCompleted,
  ) async {
    final controller = TextEditingController(text: currentCompleted.toString());
    final value = await showDialog<int>(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        title: const Text('تحديث آخر صفحة أُتمّت'),
        content: TextField(
          controller: controller,
          keyboardType: TextInputType.number,
          decoration: const InputDecoration(
            labelText: 'عدد الصفحات المكتملة (0 - 604)',
            border: OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogCtx).pop(),
            child: const Text('إلغاء'),
          ),
          FilledButton(
            onPressed: () {
              final raw = ArabicNormalizer.toWesternDigits(
                controller.text.trim(),
              );
              final parsed = int.tryParse(raw);
              if (parsed != null &&
                  parsed >= 0 &&
                  parsed <= QuranConstants.totalPages) {
                Navigator.of(dialogCtx).pop(parsed);
              }
            },
            child: const Text('حفظ'),
          ),
        ],
      ),
    );
    controller.dispose();
    if (value != null && mounted) {
      await ref
          .read(khatmahProvider.notifier)
          .setCompletedPages(value, today: DateTime.now());
    }
  }

  Future<void> _showCatchUpDialog(
    BuildContext context,
    KhatmahProgressSnapshot progress,
  ) async {
    final controller = TextEditingController(
      text: progress.remainingDays.toString(),
    );
    final selectedDays = await showDialog<int>(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        title: const Text('إعادة التوزيع الذكي'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'المتبقي: ${progress.remainingPages} صفحة. أدخل عدد الأيام المتبقية لإعادة توزيع الصفحات تلقائياً دون فقدان ما أنجزته.',
            ),
            const SizedBox(height: 12),
            TextField(
              controller: controller,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(
                labelText: 'عدد الأيام المتبقية',
                border: OutlineInputBorder(),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogCtx).pop(),
            child: const Text('إلغاء'),
          ),
          FilledButton(
            onPressed: () {
              final raw = ArabicNormalizer.toWesternDigits(
                controller.text.trim(),
              );
              final parsed = int.tryParse(raw);
              if (parsed != null && parsed >= 1 && parsed <= 365) {
                Navigator.of(dialogCtx).pop(parsed);
              }
            },
            child: const Text('تطبيق التوزيع'),
          ),
        ],
      ),
    );
    controller.dispose();
    if (selectedDays != null && mounted) {
      await ref
          .read(khatmahProvider.notifier)
          .applySmartCatchUp(DateTime.now(), newRemainingDays: selectedDays);
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'تمت إعادة توزيع الصفحات المتبقية بنجاح دون فقدان إنجازك.',
            ),
          ),
        );
      }
    }
  }

  Future<void> _pickReminderTime(BuildContext context, KhatmahPlan plan) async {
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(
        hour: plan.reminderHour,
        minute: plan.reminderMinute,
      ),
    );
    if (picked == null || !mounted) {
      return;
    }
    await ref
        .read(khatmahProvider.notifier)
        .updateReminder(
          enabled: true,
          hour: picked.hour,
          minute: picked.minute,
        );
  }

  @override
  Widget build(BuildContext context) {
    final plan = ref.watch(khatmahProvider);
    final useArabicDigits = ref.watch(
      userPreferencesProvider.select((p) => p.useArabicDigits),
    );

    return Scaffold(
      appBar: AppBar(
        title: const Text('مُخطّط الختمة الذكي'),
        actions: [
          if (plan != null)
            IconButton(
              tooltip: 'بدء ختمة جديدة',
              onPressed: () => unawaited(_confirmNewPlan(context)),
              icon: const Icon(Icons.restart_alt_rounded),
            ),
        ],
      ),
      body: plan == null
          ? _CreateKhatmahView(useArabicDigits: useArabicDigits)
          : _ActiveKhatmahView(
              plan: plan,
              useArabicDigits: useArabicDigits,
              onAdjustPages: () => unawaited(
                _showAdjustPageDialog(context, plan.completedPages),
              ),
              onCatchUp: (progress) =>
                  unawaited(_showCatchUpDialog(context, progress)),
              onPickReminderTime: () =>
                  unawaited(_pickReminderTime(context, plan)),
              onStartNew: () => unawaited(_confirmNewPlan(context)),
            ),
    );
  }
}

class _CreateKhatmahView extends ConsumerStatefulWidget {
  const _CreateKhatmahView({required this.useArabicDigits});

  final bool useArabicDigits;

  @override
  ConsumerState<_CreateKhatmahView> createState() => _CreateKhatmahViewState();
}

class _CreateKhatmahViewState extends ConsumerState<_CreateKhatmahView> {
  KhatmahPlanMode _mode = KhatmahPlanMode.byDays;
  int _selectedDays = 30;
  int _selectedDailyPages = 20;
  bool _reminderEnabled = false;
  int _reminderHour = 21;
  int _reminderMinute = 0;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final ext = context.wirdColors;
    final previewDays = _mode == KhatmahPlanMode.byDays
        ? _selectedDays
        : (QuranConstants.totalPages / _selectedDailyPages).ceil();
    final previewDaily = _mode == KhatmahPlanMode.byDays
        ? (QuranConstants.totalPages / _selectedDays).ceil()
        : _selectedDailyPages;
    String fmt(int v) => ArabicNormalizer.formatNumber(
      v,
      useArabicDigits: widget.useArabicDigits,
    );

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(20),
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: AlignmentDirectional.topStart,
                end: AlignmentDirectional.bottomEnd,
                colors: [ext.heroGradientStart, ext.heroGradientEnd],
              ),
            ),
            child: Stack(
              children: [
                Positioned.fill(
                  child: CustomPaint(
                    painter: IslamicPatternPainter(
                      color: Colors.white.withValues(
                        alpha: WirdDesignTokens.heroPatternOpacity,
                      ),
                      cellSize: 56,
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'نظّم ختمتك بسهولة',
                        style: theme.textTheme.headlineSmall?.copyWith(
                          color: Colors.white,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'قسّم صفحات المصحف الـ ${fmt(604)} بدقة على أيامك مع إعادة توزيع ذكية إذا تأخرت أو تقدّمت.',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: Colors.white.withValues(alpha: 0.88),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 20),
        const WirdSectionHeader(title: 'طريقة التخطيط'),
        SizedBox(
          width: double.infinity,
          child: SegmentedButton<KhatmahPlanMode>(
            segments: KhatmahPlanMode.values
                .map(
                  (m) => ButtonSegment<KhatmahPlanMode>(
                    value: m,
                    label: Text(m.labelAr),
                  ),
                )
                .toList(),
            selected: {_mode},
            onSelectionChanged: (sel) => setState(() => _mode = sel.first),
          ),
        ),
        const SizedBox(height: 16),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: _mode == KhatmahPlanMode.byDays
                ? Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'اختر مدة الختمة بالأيام',
                        style: theme.textTheme.titleSmall,
                      ),
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: const [10, 15, 20, 30, 45, 60].map((d) {
                          return ChoiceChip(
                            label: Text('${fmt(d)} يوماً'),
                            selected: _selectedDays == d,
                            onSelected: (_) =>
                                setState(() => _selectedDays = d),
                          );
                        }).toList(),
                      ),
                    ],
                  )
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'اختر الورد اليومي (صفحة / جزء)',
                        style: theme.textTheme.titleSmall,
                      ),
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children:
                            const [
                              (4, '4 صفحات'),
                              (10, 'نصف جزء (10 ص)'),
                              (20, 'جزء يومياً (20 ص)'),
                              (40, 'جزءان (40 ص)'),
                            ].map((item) {
                              return ChoiceChip(
                                label: Text(item.$2),
                                selected: _selectedDailyPages == item.$1,
                                onSelected: (_) => setState(
                                  () => _selectedDailyPages = item.$1,
                                ),
                              );
                            }).toList(),
                      ),
                    ],
                  ),
          ),
        ),
        const SizedBox(height: 14),
        Card(
          child: Column(
            children: [
              ListTile(
                leading: Icon(
                  Icons.auto_stories_rounded,
                  color: theme.colorScheme.primary,
                ),
                title: const Text('ملخّص الخطة'),
                subtitle: Text(
                  'حوالي ${fmt(previewDaily)} صفحة يومياً لمدة ${fmt(previewDays)} يوماً.',
                ),
              ),
              const Divider(),
              SwitchListTile(
                title: const Text('تذكير يومي بورد الختمة'),
                subtitle: Text(
                  'الساعة ${_reminderHour.toString().padLeft(2, '0')}:${_reminderMinute.toString().padLeft(2, '0')}',
                ),
                value: _reminderEnabled,
                onChanged: (val) => setState(() => _reminderEnabled = val),
              ),
              if (_reminderEnabled)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                  child: Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: OutlinedButton.icon(
                      onPressed: () async {
                        final picked = await showTimePicker(
                          context: context,
                          initialTime: TimeOfDay(
                            hour: _reminderHour,
                            minute: _reminderMinute,
                          ),
                        );
                        if (picked != null && mounted) {
                          setState(() {
                            _reminderHour = picked.hour;
                            _reminderMinute = picked.minute;
                          });
                        }
                      },
                      icon: const Icon(Icons.schedule_rounded, size: 18),
                      label: const Text('تغيير وقت التذكير'),
                    ),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 20),
        FilledButton.icon(
          onPressed: () async {
            final notifier = ref.read(khatmahProvider.notifier);
            final today = DateTime.now();
            if (_mode == KhatmahPlanMode.byDays) {
              await notifier.createByDays(
                totalDays: _selectedDays,
                today: today,
                reminderEnabled: _reminderEnabled,
                reminderHour: _reminderHour,
                reminderMinute: _reminderMinute,
              );
            } else {
              await notifier.createByDailyPages(
                pagesPerDay: _selectedDailyPages,
                today: today,
                reminderEnabled: _reminderEnabled,
                reminderHour: _reminderHour,
                reminderMinute: _reminderMinute,
              );
            }
          },
          icon: const Icon(Icons.flag_rounded),
          label: const Text('إنشاء خطة الختمة'),
        ),
      ],
    );
  }
}

class _ActiveKhatmahView extends ConsumerWidget {
  const _ActiveKhatmahView({
    required this.plan,
    required this.useArabicDigits,
    required this.onAdjustPages,
    required this.onCatchUp,
    required this.onPickReminderTime,
    required this.onStartNew,
  });

  final KhatmahPlan plan;
  final bool useArabicDigits;
  final VoidCallback onAdjustPages;
  final ValueChanged<KhatmahProgressSnapshot> onCatchUp;
  final VoidCallback onPickReminderTime;
  final VoidCallback onStartNew;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final ext = context.wirdColors;
    final today = DateTime.now();
    final progress = KhatmahCalculator.evaluate(plan, today);
    final percent = (progress.progressFraction * 100).round();
    String fmt(int v) =>
        ArabicNormalizer.formatNumber(v, useArabicDigits: useArabicDigits);

    final (statusLabel, statusColor) = switch (progress.paceStatus) {
      KhatmahPaceStatus.completed => (
        'تقبّل الله! اكتملت الختمة',
        ext.goldAccent,
      ),
      KhatmahPaceStatus.ahead => (
        'متقدّم بـ ${fmt(progress.paceDeltaPages.abs())} صفحة',
        Colors.lightGreenAccent.shade100,
      ),
      KhatmahPaceStatus.onTrack => ('على المسار الصحيح', Colors.white),
      KhatmahPaceStatus.behind => (
        'متأخّر بـ ${fmt(progress.paceDeltaPages.abs())} صفحة',
        Colors.amberAccent.shade100,
      ),
    };

    final todayRange = progress.todayRange;
    final boundsAsync = todayRange == null
        ? null
        : ref.watch(
            khatmahRangeBoundsProvider((
              start: todayRange.startPage,
              end: todayRange.endPage,
            )),
          );
    final bounds = boundsAsync?.asData?.value;

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(22),
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: AlignmentDirectional.topStart,
                end: AlignmentDirectional.bottomEnd,
                colors: [ext.heroGradientStart, ext.heroGradientEnd],
              ),
            ),
            child: Stack(
              children: [
                Positioned.fill(
                  child: CustomPaint(
                    painter: IslamicPatternPainter(
                      color: Colors.white.withValues(
                        alpha: WirdDesignTokens.heroPatternOpacity,
                      ),
                      cellSize: 56,
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Wrap(
                        spacing: 8,
                        runSpacing: 6,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Text(
                            '${fmt(percent)}%',
                            style: theme.textTheme.displaySmall?.copyWith(
                              color: Colors.white,
                              fontFeatures: WirdDesignTokens.tabularFigures,
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.16),
                              borderRadius: BorderRadius.circular(14),
                            ),
                            child: Text(
                              statusLabel,
                              style: theme.textTheme.labelSmall?.copyWith(
                                color: statusColor,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(8),
                        child: LinearProgressIndicator(
                          value: progress.progressFraction,
                          minHeight: 8,
                          backgroundColor: Colors.white.withValues(alpha: 0.2),
                          color: ext.goldAccent,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Text(
                        'أُنجز ${fmt(progress.completedPages)} من ${fmt(QuranConstants.totalPages)} صفحة • المتبقي ${fmt(progress.remainingPages)} صفحة',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: Colors.white.withValues(alpha: 0.9),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),
        if (todayRange != null) ...[
          const WirdSectionHeader(title: 'ورد اليوم'),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'من صفحة ${fmt(todayRange.startPage)} إلى صفحة ${fmt(todayRange.endPage)} (${fmt(todayRange.pageCount)} صفحة)',
                    style: theme.textTheme.titleMedium,
                  ),
                  if (bounds != null) ...[
                    const SizedBox(height: 6),
                    Text(
                      'من سورة ${bounds.startSurahNameAr} (آية ${fmt(bounds.startAyahNumber)}) إلى سورة ${bounds.endSurahNameAr} (آية ${fmt(bounds.endAyahNumber)})',
                      style: theme.textTheme.bodySmall,
                    ),
                  ],
                  const SizedBox(height: 14),
                  FilledButton.icon(
                    onPressed: () {
                      final uri = Uri(
                        path: AppRoutes.quranRead,
                        queryParameters: {'page': '${todayRange.startPage}'},
                      );
                      unawaited(context.push(uri.toString()));
                    },
                    icon: const Icon(Icons.menu_book_rounded),
                    label: const Text('ابدأ ورد اليوم'),
                  ),
                  const SizedBox(height: 8),
                  OutlinedButton.icon(
                    onPressed: () async {
                      final previous = plan.completedPages;
                      await ref
                          .read(khatmahProvider.notifier)
                          .markTodayCompleted(DateTime.now());
                      if (!context.mounted) {
                        return;
                      }
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: const Text(
                            'تم تسجيل إتمام ورد اليوم بنجاح.',
                          ),
                          action: SnackBarAction(
                            label: 'تراجع',
                            onPressed: () => unawaited(
                              ref
                                  .read(khatmahProvider.notifier)
                                  .setCompletedPages(
                                    previous,
                                    today: DateTime.now(),
                                  ),
                            ),
                          ),
                        ),
                      );
                    },
                    icon: const Icon(Icons.check_circle_outline_rounded),
                    label: const Text('تسجيل إتمام ورد اليوم'),
                  ),
                ],
              ),
            ),
          ),
        ] else ...[
          Card(
            color: ext.goldContainer,
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Column(
                children: [
                  Icon(
                    Icons.workspace_premium_rounded,
                    color: ext.goldAccent,
                    size: 36,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'مبارك! أتممت ختمة القرآن الكريم',
                    style: theme.textTheme.titleMedium,
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 12),
                  FilledButton.icon(
                    onPressed: onStartNew,
                    icon: const Icon(Icons.add_task_rounded),
                    label: const Text('ابدأ ختمة جديدة'),
                  ),
                ],
              ),
            ),
          ),
        ],
        if (todayRange != null) ...[
          const SizedBox(height: 14),
          Card(
            color: progress.paceStatus == KhatmahPaceStatus.behind
                ? theme.colorScheme.error.withValues(alpha: 0.08)
                : ext.subtleBadgeSurface,
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    progress.paceStatus == KhatmahPaceStatus.behind
                        ? 'متأخر عن الخطة — أعد التوزيع الذكي'
                        : 'إعادة التوزيع الذكي للخطة',
                    style: theme.textTheme.titleSmall,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'المتبقي ${fmt(progress.remainingDays)} يوماً • المعدّل المقترح حالياً: ${fmt(progress.recommendedDailyPages)} صفحة يومياً.',
                    style: theme.textTheme.bodySmall,
                  ),
                  const SizedBox(height: 10),
                  FilledButton.tonalIcon(
                    onPressed: () => onCatchUp(progress),
                    icon: const Icon(Icons.auto_fix_high_rounded, size: 18),
                    label: const Text('إعادة التوزيع الذكي'),
                  ),
                ],
              ),
            ),
          ),
        ],
        const SizedBox(height: 14),
        Card(
          child: Column(
            children: [
              ListTile(
                leading: const Icon(Icons.edit_note_rounded),
                title: const Text('تعديل آخر صفحة مكتملة'),
                subtitle: Text(
                  'الحالية: ${fmt(plan.completedPages)} من ${fmt(604)}',
                ),
                onTap: onAdjustPages,
              ),
              const Divider(),
              SwitchListTile(
                title: const Text('تذكير يومي لورد الختمة'),
                subtitle: Text(
                  'الساعة ${plan.reminderHour.toString().padLeft(2, '0')}:${plan.reminderMinute.toString().padLeft(2, '0')}',
                ),
                value: plan.reminderEnabled,
                onChanged: (enabled) => unawaited(
                  ref
                      .read(khatmahProvider.notifier)
                      .updateReminder(
                        enabled: enabled,
                        hour: plan.reminderHour,
                        minute: plan.reminderMinute,
                      ),
                ),
              ),
              if (plan.reminderEnabled)
                ListTile(
                  leading: const Icon(Icons.schedule_rounded),
                  title: const Text('تغيير وقت التذكير'),
                  onTap: onPickReminderTime,
                ),
            ],
          ),
        ),
      ],
    );
  }
}
