import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/theme/wird_design_tokens.dart';
import '../../../app/theme/wird_theme.dart';
import '../../../core/providers/core_providers.dart';
import '../../../core/utils/arabic_normalizer.dart';
import '../../../core/utils/wird_haptics.dart';
import '../../../core/widgets/state_views.dart';
import '../../adhkar/presentation/adhkar_providers.dart';
import '../domain/tasbih_entities.dart';
import 'tasbih_providers.dart';

/// Standalone route wrapper for the electronic Tasbih.
class TasbihScreen extends StatelessWidget {
  const TasbihScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('المسبحة الإلكترونية')),
      body: const TasbihView(),
    );
  }
}

/// Interactive electronic Tasbih view persisting every tap immediately to Drift.
class TasbihView extends ConsumerStatefulWidget {
  const TasbihView({super.key});

  @override
  ConsumerState<TasbihView> createState() => _TasbihViewState();
}

class _TasbihViewState extends ConsumerState<TasbihView> {
  int? _selectedId;
  bool _pulse = false;

  TasbihCounterModel? _resolveActive(List<TasbihCounterModel> items) {
    if (items.isEmpty) {
      return null;
    }
    if (_selectedId != null) {
      for (final item in items) {
        if (item.id == _selectedId) {
          return item;
        }
      }
    }
    return items.first;
  }

  Future<void> _onTapCount(TasbihCounterModel active) async {
    setState(() => _pulse = true);
    unawaited(
      Future<void>.delayed(const Duration(milliseconds: 110), () {
        if (mounted) {
          setState(() => _pulse = false);
        }
      }),
    );

    final todayKey = ref.read(todayDateKeyProvider);
    final res = await ref
        .read(tasbihRepositoryProvider)
        .increment(active.id, todayKey);
    if (!mounted) {
      return;
    }
    final hapticsEnabled = ref.read(userPreferencesProvider).hapticsEnabled;
    res.when(
      success: (tap) {
        if (tap.reachedTarget) {
          unawaited(WirdHaptics.completionPulse(enabled: hapticsEnabled));
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('أتممت دورة كاملة من «${active.titleAr}»'),
              duration: const Duration(milliseconds: 1600),
            ),
          );
        } else {
          unawaited(WirdHaptics.tasbihTick(enabled: hapticsEnabled));
        }
      },
      failure: (failure) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(failure.message)));
      },
    );
  }

  Future<void> _showDhikrDialog({TasbihCounterModel? editing}) async {
    final textController = TextEditingController(text: editing?.titleAr ?? '');
    var selectedTarget = editing?.target ?? 33;

    final saved = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              title: Text(editing == null ? 'إضافة ذكر مخصص' : 'تعديل الذكر'),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    TextField(
                      controller: textController,
                      maxLines: 2,
                      textInputAction: TextInputAction.done,
                      decoration: const InputDecoration(
                        labelText: 'نص الذكر أو التسبيح',
                        hintText: 'مثال: لا حول ولا قوة إلا بالله',
                        border: OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 14),
                    Text(
                      'الهدف لكل دورة',
                      style: Theme.of(context).textTheme.titleSmall,
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      children: TasbihCounterModel.supportedTargets.map((t) {
                        final label = t == 0 ? 'مفتوح' : '$t';
                        return ChoiceChip(
                          label: Text(label),
                          selected: selectedTarget == t,
                          onSelected: (_) =>
                              setDialogState(() => selectedTarget = t),
                        );
                      }).toList(),
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(dialogContext).pop(false),
                  child: const Text('إلغاء'),
                ),
                FilledButton(
                  onPressed: () => Navigator.of(dialogContext).pop(true),
                  child: const Text('حفظ'),
                ),
              ],
            );
          },
        );
      },
    );

    final title = textController.text.trim();
    textController.dispose();

    if (saved != true || !mounted) {
      return;
    }

    final repo = ref.read(tasbihRepositoryProvider);
    if (editing == null) {
      final res = await repo.createCustom(
        titleAr: title,
        target: selectedTarget,
      );
      if (!mounted) {
        return;
      }
      res.when(
        success: (id) => setState(() => _selectedId = id),
        failure: (f) =>
            ScaffoldMessenger.of(context)
                .showSnackBar(SnackBar(content: Text(f.message))),
      );
    } else {
      final res = await repo.updateCustom(
        id: editing.id,
        titleAr: title,
        target: selectedTarget,
      );
      if (!mounted) {
        return;
      }
      if (res.isFailure) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(res.failureOrNull!.message)));
      }
    }
  }

  Future<void> _confirmDelete(TasbihCounterModel item) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('حذف الذكر المخصص؟'),
        content: Text('سيتم حذف «${item.titleAr}» وعداداته المحفوظة نهائياً.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('إلغاء'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(context).colorScheme.error,
            ),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('حذف'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) {
      return;
    }
    final res = await ref.read(tasbihRepositoryProvider).deleteCustom(item.id);
    if (!mounted) {
      return;
    }
    if (res.isSuccess) {
      setState(() => _selectedId = null);
    } else {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(res.failureOrNull!.message)));
    }
  }

  Future<void> _confirmReset(TasbihCounterModel active) async {
    final choice = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('تأكيد التصفير'),
        content: Text(
          'اختر نوع التصفير لذكر «${active.titleAr}». لن تُفقد الأعداد إلا بعد التأكيد.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('إلغاء'),
          ),
          OutlinedButton(
            onPressed: () => Navigator.of(dialogContext).pop('all'),
            child: const Text('تصفير الكل'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop('current'),
            child: const Text('العداد الحالي فقط'),
          ),
        ],
      ),
    );
    if (choice == null || !mounted) {
      return;
    }
    final repo = ref.read(tasbihRepositoryProvider);
    final todayKey = ref.read(todayDateKeyProvider);
    final res = choice == 'all'
        ? await repo.resetAllCounts(active.id, todayKey)
        : await repo.resetCurrent(active.id, todayKey);
    if (!mounted) {
      return;
    }
    if (res.isFailure) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(res.failureOrNull!.message)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final ext = context.wirdColors;
    final useArabicDigits = ref.watch(
      userPreferencesProvider.select((p) => p.useArabicDigits),
    );
    final countersAsync = ref.watch(tasbihCountersProvider);

    return countersAsync.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (err, _) => WirdErrorView(
        message: 'تعذّر قراءة بيانات المسبحة المحلية.',
        onAction: () => ref.invalidate(tasbihCountersProvider),
      ),
      data: (items) {
        final active = _resolveActive(items);
        if (active == null) {
          return WirdEmptyView(
            icon: Icons.touch_app_outlined,
            title: 'لا توجد أذكار بعد',
            subtitle: 'أضف أول صيغة تسبيح للبدء.',
            actionLabel: 'إضافة ذكر',
            onAction: () => unawaited(_showDhikrDialog()),
          );
        }

        String fmt(int n) =>
            ArabicNormalizer.formatNumber(n, useArabicDigits: useArabicDigits);
        final targetText = active.isOpenGoal ? 'مفتوح' : fmt(active.target);

        return ListView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
          children: [
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  for (final item in items) ...[
                    ChoiceChip(
                      label: Text(
                        item.titleAr,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      selected: item.id == active.id,
                      onSelected: (_) => setState(() => _selectedId = item.id),
                    ),
                    const SizedBox(width: 8),
                  ],
                  ActionChip(
                    avatar: const Icon(Icons.add_rounded, size: 18),
                    label: const Text('إضافة ذكر'),
                    onPressed: () => unawaited(_showDhikrDialog()),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            active.titleAr,
                            textAlign: TextAlign.center,
                            style: theme.textTheme.titleLarge?.copyWith(
                              color: theme.colorScheme.primary,
                              height: 1.5,
                            ),
                          ),
                        ),
                        if (!active.isPreset) ...[
                          IconButton(
                            tooltip: 'تعديل الذكر',
                            visualDensity: VisualDensity.compact,
                            onPressed: () =>
                                unawaited(_showDhikrDialog(editing: active)),
                            icon: const Icon(Icons.edit_outlined, size: 20),
                          ),
                          IconButton(
                            tooltip: 'حذف الذكر',
                            visualDensity: VisualDensity.compact,
                            onPressed: () => unawaited(_confirmDelete(active)),
                            icon: Icon(
                              Icons.delete_outline_rounded,
                              size: 20,
                              color: theme.colorScheme.error,
                            ),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      alignment: WrapAlignment.center,
                      spacing: 8,
                      runSpacing: 6,
                      children: [
                        for (final target
                            in TasbihCounterModel.supportedTargets)
                          ChoiceChip(
                            label: Text(target == 0 ? 'مفتوح' : fmt(target)),
                            selected: active.target == target,
                            onSelected: (_) => unawaited(
                              ref
                                  .read(tasbihRepositoryProvider)
                                  .updateTarget(active.id, target),
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 22),
            Center(
              child: GestureDetector(
                key: const Key('tasbih_tap_pad'),
                onTap: () => unawaited(_onTapCount(active)),
                child: AnimatedScale(
                  scale: _pulse ? 0.94 : 1.0,
                  duration: WirdDesignTokens.motionDuration(
                    context,
                    normal: const Duration(milliseconds: 110),
                  ),
                  child: SizedBox(
                    width: 224,
                    height: 224,
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        SizedBox(
                          width: 224,
                          height: 224,
                          child: CircularProgressIndicator(
                            value: active.isOpenGoal ? 1.0 : active.progress,
                            strokeWidth: 10,
                            backgroundColor: ext.subtleBadgeSurface,
                            color: active.isOpenGoal
                                ? ext.goldAccent.withValues(alpha: 0.45)
                                : theme.colorScheme.primary,
                            strokeCap: StrokeCap.round,
                          ),
                        ),
                        Container(
                          width: 190,
                          height: 190,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: theme.colorScheme.surface,
                            border: Border.all(color: ext.cardBorder),
                            boxShadow: [
                              BoxShadow(
                                color: theme.colorScheme.primary.withValues(
                                  alpha: 0.1,
                                ),
                                blurRadius: 20,
                                spreadRadius: 2,
                              ),
                            ],
                          ),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Text(
                                fmt(active.currentCount),
                                style: theme.textTheme.displayMedium?.copyWith(
                                  color: theme.colorScheme.primary,
                                  fontWeight: FontWeight.w700,
                                  fontFeatures: const [
                                    FontFeature.tabularFigures(),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                active.isOpenGoal
                                    ? 'عدّ مفتوح • اضغط للتسبيح'
                                    : 'الهدف: $targetText',
                                style: theme.textTheme.bodySmall,
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 22),
            Card(
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 14,
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: _StatColumn(
                        label: 'الدورات',
                        value: fmt(active.laps),
                      ),
                    ),
                    Expanded(
                      child: _StatColumn(
                        label: 'اليوم',
                        value: fmt(active.todayCount),
                      ),
                    ),
                    Expanded(
                      child: _StatColumn(
                        label: 'المجموع الكلي',
                        value: fmt(active.totalCount),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => unawaited(_confirmReset(active)),
                    icon: const Icon(Icons.restart_alt_rounded, size: 18),
                    label: const Text('تصفير العداد'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: FilledButton.tonalIcon(
                    onPressed: () => unawaited(_showDhikrDialog()),
                    icon: const Icon(Icons.add_rounded, size: 18),
                    label: const Text('ذكر مخصص'),
                  ),
                ),
              ],
            ),
          ],
        );
      },
    );
  }
}

class _StatColumn extends StatelessWidget {
  const _StatColumn({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      children: [
        Text(
          value,
          style: theme.textTheme.titleMedium?.copyWith(
            color: theme.colorScheme.primary,
            fontWeight: FontWeight.w700,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
        const SizedBox(height: 2),
        Text(
          label,
          style: theme.textTheme.bodySmall,
          textAlign: TextAlign.center,
        ),
      ],
    );
  }
}
