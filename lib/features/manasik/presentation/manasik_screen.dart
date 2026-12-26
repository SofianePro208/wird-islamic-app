import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/theme/wird_theme.dart';
import '../../../core/providers/core_providers.dart';
import '../../../core/utils/arabic_normalizer.dart';
import '../domain/manasik_entities.dart';

final manasikGuideProvider = FutureProvider<ManasikGuideData>((ref) {
  return ManasikGuideData.loadFromAssets();
});

/// Offline Umrah & Hajj guide with interactive 7-lap Tawaf/Sa'i counter and
/// concise practical prayer fiqh (Sujud al-Sahw & Sujud al-Tilawah).
class ManasikScreen extends ConsumerStatefulWidget {
  const ManasikScreen({super.key, this.initialTab = 0});

  final int initialTab;

  @override
  ConsumerState<ManasikScreen> createState() => _ManasikScreenState();
}

class _ManasikScreenState extends ConsumerState<ManasikScreen> {
  TawafSaiCounter _counter = const TawafSaiCounter();

  void _incrementLap() {
    if (_counter.isComplete) {
      return;
    }
    final next = _counter.increment();
    setState(() => _counter = next);
    if (next.isComplete) {
      unawaited(HapticFeedback.heavyImpact());
    } else {
      unawaited(HapticFeedback.mediumImpact());
    }
  }

  void _decrementLap() {
    setState(() => _counter = _counter.decrement());
    unawaited(HapticFeedback.selectionClick());
  }

  Future<void> _confirmReset() async {
    if (_counter.completedLaps == 0) {
      return;
    }
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('تصفير عداد الأشواط؟'),
        content: Text('سيتم إعادة عداد ${_counter.mode.labelAr} إلى البداية.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('إلغاء'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('تصفير'),
          ),
        ],
      ),
    );
    if (confirmed == true && mounted) {
      setState(() => _counter = _counter.reset());
    }
  }

  @override
  Widget build(BuildContext context) {
    final guideAsync = ref.watch(manasikGuideProvider);
    final useArabicDigits = ref.watch(
      userPreferencesProvider.select((p) => p.useArabicDigits),
    );

    return DefaultTabController(
      length: 3,
      initialIndex: widget.initialTab.clamp(0, 2),
      child: Scaffold(
        appBar: AppBar(
          title: const Text('العمرة والحج والفقه'),
          bottom: const TabBar(
            tabs: [
              Tab(text: 'العمرة'),
              Tab(text: 'الحج'),
              Tab(text: 'فقه الصلاة'),
            ],
          ),
        ),
        body: guideAsync.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (err, _) => const Center(
            child: Padding(
              padding: EdgeInsets.all(24),
              child: Text(
                'تعذّر تحميل دليل المناسك محلياً.',
                textAlign: TextAlign.center,
              ),
            ),
          ),
          data: (guide) => TabBarView(
            children: [
              ListView(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
                children: [
                  _TawafSaiCounterCard(
                    counter: _counter,
                    useArabicDigits: useArabicDigits,
                    onModeChanged: (mode) =>
                        setState(() => _counter = _counter.switchMode(mode)),
                    onIncrement: _incrementLap,
                    onDecrement: _decrementLap,
                    onReset: () => unawaited(_confirmReset()),
                  ),
                  const SizedBox(height: 16),
                  for (final step in guide.umrahSteps) ...[
                    _UmrahStepCard(
                      step: step,
                      useArabicDigits: useArabicDigits,
                    ),
                    const SizedBox(height: 12),
                  ],
                ],
              ),
              ListView(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
                children: [
                  for (final day in guide.hajjDays) ...[
                    _HajjDayCardView(day: day),
                    const SizedBox(height: 12),
                  ],
                ],
              ),
              ListView(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
                children: [
                  for (final rule in guide.fiqhRules) ...[
                    _FiqhRuleCardView(rule: rule),
                    const SizedBox(height: 12),
                  ],
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _TawafSaiCounterCard extends StatelessWidget {
  const _TawafSaiCounterCard({
    required this.counter,
    required this.useArabicDigits,
    required this.onModeChanged,
    required this.onIncrement,
    required this.onDecrement,
    required this.onReset,
  });

  final TawafSaiCounter counter;
  final bool useArabicDigits;
  final ValueChanged<ManasikCounterMode> onModeChanged;
  final VoidCallback onIncrement;
  final VoidCallback onDecrement;
  final VoidCallback onReset;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final ext = context.wirdColors;
    final doneText = ArabicNormalizer.formatNumber(
      counter.completedLaps,
      useArabicDigits: useArabicDigits,
    );
    final totalText = ArabicNormalizer.formatNumber(
      TawafSaiCounter.totalLaps,
      useArabicDigits: useArabicDigits,
    );

    return Card(
      color: counter.isComplete
          ? theme.colorScheme.primary.withValues(alpha: 0.1)
          : ext.subtleBadgeSurface,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 8,
              runSpacing: 8,
              children: [
                Text(
                  'عداد الأشواط (7 أشواط)',
                  style: theme.textTheme.titleSmall,
                ),
                Wrap(
                  spacing: 6,
                  children: [
                    for (final mode in ManasikCounterMode.values)
                      ChoiceChip(
                        label: Text(mode.labelAr),
                        selected: counter.mode == mode,
                        onSelected: (_) => onModeChanged(mode),
                      ),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 12),
            Center(
              child: Column(
                children: [
                  Text(
                    '$doneText / $totalText',
                    style: theme.textTheme.displaySmall?.copyWith(
                      color: theme.colorScheme.primary,
                      fontWeight: FontWeight.w700,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    counter.isComplete
                        ? 'تقبّل الله! أتممت أشواط ${counter.mode.labelAr} السبعة.'
                        : 'اضغط بعد إتمام كل شوط من ${counter.mode.labelAr}.',
                    style: theme.textTheme.bodySmall,
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),
            LinearProgressIndicator(value: counter.progress),
            const SizedBox(height: 12),
            Wrap(
              alignment: WrapAlignment.center,
              spacing: 8,
              runSpacing: 8,
              children: [
                FilledButton.icon(
                  onPressed: counter.isComplete ? null : onIncrement,
                  icon: const Icon(Icons.add_rounded),
                  label: Text(
                    counter.isComplete ? 'اكتملت الأشواط' : 'إتمام شوط',
                  ),
                ),
                OutlinedButton.icon(
                  onPressed: counter.completedLaps > 0 ? onDecrement : null,
                  icon: const Icon(Icons.remove_rounded, size: 18),
                  label: const Text('تراجع'),
                ),
                TextButton.icon(
                  onPressed: counter.completedLaps > 0 ? onReset : null,
                  icon: const Icon(Icons.refresh_rounded, size: 18),
                  label: const Text('تصفير'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _UmrahStepCard extends StatelessWidget {
  const _UmrahStepCard({required this.step, required this.useArabicDigits});

  final UmrahStep step;
  final bool useArabicDigits;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final ext = context.wirdColors;
    final stepNum = ArabicNormalizer.formatNumber(
      step.step,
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
                CircleAvatar(
                  radius: 14,
                  backgroundColor: theme.colorScheme.primary,
                  foregroundColor: Colors.white,
                  child: Text(
                    stepNum,
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: Colors.white,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(step.title, style: theme.textTheme.titleSmall),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              step.summary,
              style: theme.textTheme.bodyMedium?.copyWith(height: 1.65),
            ),
            const SizedBox(height: 10),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: ext.goldContainer,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                step.dua,
                style: theme.textTheme.bodyMedium?.copyWith(height: 1.7),
              ),
            ),
            if (step.tip.isNotEmpty) ...[
              const SizedBox(height: 8),
              Text(
                'فائدة: ${step.tip}',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.primary,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _HajjDayCardView extends StatelessWidget {
  const _HajjDayCardView({required this.day});

  final HajjDayCard day;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final ext = context.wirdColors;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: ext.subtleBadgeSurface,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                day.dayLabel,
                style: theme.textTheme.labelSmall?.copyWith(
                  color: theme.colorScheme.primary,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            const SizedBox(height: 8),
            Text(day.title, style: theme.textTheme.titleSmall),
            const SizedBox(height: 8),
            Text(
              day.summary,
              style: theme.textTheme.bodyMedium?.copyWith(height: 1.65),
            ),
            const SizedBox(height: 10),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: ext.goldContainer,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                day.dua,
                style: theme.textTheme.bodyMedium?.copyWith(height: 1.7),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _FiqhRuleCardView extends StatelessWidget {
  const _FiqhRuleCardView({required this.rule});

  final FiqhRuleCard rule;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final ext = context.wirdColors;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: ext.subtleBadgeSurface,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                rule.category,
                style: theme.textTheme.labelSmall?.copyWith(
                  color: theme.colorScheme.primary,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            const SizedBox(height: 8),
            Text(rule.title, style: theme.textTheme.titleSmall),
            const SizedBox(height: 10),
            for (final point in rule.points) ...[
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.only(top: 7),
                    child: Icon(Icons.circle, size: 6, color: ext.goldAccent),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      point,
                      style: theme.textTheme.bodyMedium?.copyWith(height: 1.65),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
            ],
            const SizedBox(height: 6),
            Text(
              'الدليل: ${rule.source}',
              style: theme.textTheme.labelSmall?.copyWith(
                color: theme.colorScheme.primary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
