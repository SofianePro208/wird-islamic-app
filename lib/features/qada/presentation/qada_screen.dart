import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/providers/core_providers.dart';
import '../../../core/utils/arabic_normalizer.dart';
import '../../../core/utils/wird_number_formatter.dart';
import '../../../core/widgets/state_views.dart';
import '../../hijri_calendar/presentation/hijri_providers.dart';
import '../../privacy_lock/domain/privacy_lock_entities.dart';
import '../../privacy_lock/presentation/privacy_gate.dart';
import '../domain/qada_entities.dart';
import 'qada_providers.dart';

/// Private Qada Tracker for missed fasting days and missed obligatory prayers.
class QadaScreen extends ConsumerStatefulWidget {
  const QadaScreen({super.key});

  @override
  ConsumerState<QadaScreen> createState() => _QadaScreenState();
}

class _QadaScreenState extends ConsumerState<QadaScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _showAddFastDialog() async {
    final daysCtrl = TextEditingController(text: '1');
    final yearCtrl = TextEditingController(
      text: '${ref.read(todayHijriProvider).year}',
    );
    final noteCtrl = TextEditingController();
    var reason = QadaFastEntry.presetReasons.first;

    try {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => StatefulBuilder(
          builder: (context, setDialogState) => AlertDialog(
            title: const Text('إضافة أيام صيام فائتة'),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextField(
                    controller: daysCtrl,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'عدد الأيام',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 10),
                  DropdownButtonFormField<String>(
                    initialValue: reason,
                    decoration: const InputDecoration(
                      labelText: 'السبب',
                      border: OutlineInputBorder(),
                    ),
                    items: [
                      for (final r in QadaFastEntry.presetReasons)
                        DropdownMenuItem(value: r, child: Text(r)),
                    ],
                    onChanged: (v) {
                      if (v != null) setDialogState(() => reason = v);
                    },
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: yearCtrl,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'السنة الهجرية',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: noteCtrl,
                    decoration: const InputDecoration(
                      labelText: 'ملاحظة (اختياري)',
                      border: OutlineInputBorder(),
                    ),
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
          ),
        ),
      );
      if (confirmed == true && mounted) {
        final days = int.tryParse(daysCtrl.text.trim()) ?? 0;
        final year = int.tryParse(yearCtrl.text.trim()) ?? 1447;
        if (days > 0) {
          await ref
              .read(qadaProvider.notifier)
              .addFastEntry(
                totalDays: days,
                reason: reason,
                hijriYear: year,
                note: noteCtrl.text,
              );
        }
      }
    } finally {
      daysCtrl.dispose();
      yearCtrl.dispose();
      noteCtrl.dispose();
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final qada = ref.watch(qadaProvider);
    final useArabicDigits = ref.watch(
      userPreferencesProvider.select((p) => p.useArabicDigits),
    );
    String fmt(int n) =>
        ArabicNormalizer.formatNumber(n, useArabicDigits: useArabicDigits);

    return PrivacyGate(
      section: PrivacySection.qadaTracker,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('متتبع القضاء'),
          actions: [
            IconButton(
              tooltip: qada.reminderEnabled
                  ? 'إيقاف تذكير القضاء'
                  : 'تفعيل تذكير القضاء',
              onPressed: () async {
                if (qada.reminderEnabled) {
                  await ref
                      .read(qadaProvider.notifier)
                      .updateReminder(enabled: false);
                } else {
                  final picked = await showTimePicker(
                    context: context,
                    initialTime: TimeOfDay(
                      hour: qada.reminderHour,
                      minute: qada.reminderMinute,
                    ),
                  );
                  if (picked != null && mounted) {
                    await ref
                        .read(qadaProvider.notifier)
                        .updateReminder(
                          enabled: true,
                          hour: picked.hour,
                          minute: picked.minute,
                        );
                  }
                }
              },
              icon: Icon(
                qada.reminderEnabled
                    ? Icons.notifications_active_rounded
                    : Icons.notifications_none_rounded,
              ),
            ),
          ],
          bottom: TabBar(
            controller: _tabController,
            isScrollable: true,
            tabAlignment: TabAlignment.start,
            tabs: [
              Tab(text: 'الصيام (${fmt(qada.totalRemainingFastDays)})'),
              Tab(text: 'الصلوات (${fmt(qada.totalMissedPrayers)})'),
              Tab(text: 'السجل (${fmt(qada.history.length)})'),
            ],
          ),
        ),
        floatingActionButton: FloatingActionButton.extended(
          onPressed: () => unawaited(_showAddFastDialog()),
          icon: const Icon(Icons.add_rounded),
          label: const Text('إضافة صيام'),
        ),
        body: TabBarView(
          controller: _tabController,
          children: [
            _FastsTab(qada: qada, fmt: fmt, theme: theme),
            _PrayersTab(qada: qada, fmt: fmt, theme: theme),
            _HistoryTab(history: qada.history),
          ],
        ),
      ),
    );
  }
}

class _FastsTab extends ConsumerWidget {
  const _FastsTab({required this.qada, required this.fmt, required this.theme});

  final QadaState qada;
  final String Function(int) fmt;
  final ThemeData theme;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (qada.fastEntries.isEmpty) {
      return const WirdEmptyView(
        icon: Icons.wb_twilight_rounded,
        title: 'لا توجد أيام صيام مسجّلة للقضاء',
        subtitle: 'اضغط «إضافة صيام» لتسجيل الأيام الفائتة مع السبب والسنة.',
      );
    }
    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 88),
      itemCount: qada.fastEntries.length,
      separatorBuilder: (_, _) => const SizedBox(height: 10),
      itemBuilder: (context, index) {
        final e = qada.fastEntries[index];
        final progress = e.totalDays == 0 ? 0.0 : e.completedDays / e.totalDays;
        return Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        '${e.reason} • سنة ${fmt(e.hijriYear)} هـ',
                        style: theme.textTheme.titleSmall,
                      ),
                    ),
                    IconButton(
                      tooltip: 'حذف',
                      visualDensity: VisualDensity.compact,
                      onPressed: () => unawaited(
                        ref.read(qadaProvider.notifier).deleteFastEntry(e.id),
                      ),
                      icon: Icon(
                        Icons.delete_outline_rounded,
                        color: theme.colorScheme.error,
                      ),
                    ),
                  ],
                ),
                if (e.note.isNotEmpty) ...[
                  Text(e.note, style: theme.textTheme.bodySmall),
                  const SizedBox(height: 6),
                ],
                LinearProgressIndicator(value: progress),
                const SizedBox(height: 8),
                Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 8,
                  runSpacing: 6,
                  children: [
                    Text(
                      'المتبقي: ${fmt(e.remainingDays)} من ${fmt(e.totalDays)} يوم',
                      style: theme.textTheme.bodyMedium,
                    ),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        OutlinedButton(
                          onPressed: e.completedDays > 0
                              ? () => unawaited(
                                  ref
                                      .read(qadaProvider.notifier)
                                      .adjustFastCompleted(e.id, -1),
                                )
                              : null,
                          child: const Text('-1'),
                        ),
                        const SizedBox(width: 8),
                        FilledButton.tonal(
                          onPressed: e.remainingDays > 0
                              ? () => unawaited(
                                  ref
                                      .read(qadaProvider.notifier)
                                      .adjustFastCompleted(e.id, 1),
                                )
                              : null,
                          child: const Text('قُضي +1'),
                        ),
                      ],
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _PrayersTab extends ConsumerWidget {
  const _PrayersTab({
    required this.qada,
    required this.fmt,
    required this.theme,
  });

  final QadaState qada;
  final String Function(int) fmt;
  final ThemeData theme;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 88),
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Text(
              'إجمالي الصلوات الفائتة: ${fmt(qada.totalMissedPrayers)} فرضاً',
              style: theme.textTheme.titleMedium,
            ),
          ),
        ),
        const SizedBox(height: 10),
        for (final prayer in MissedPrayerType.values)
          Card(
            margin: const EdgeInsets.only(bottom: 8),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(prayer.labelAr, style: theme.textTheme.titleSmall),
                        Text(
                          '${fmt(qada.countFor(prayer))} صلاة',
                          style: theme.textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ),
                  IconButton.outlined(
                    tooltip: 'قضاء صلاة (-1)',
                    onPressed: qada.countFor(prayer) > 0
                        ? () => unawaited(
                            ref
                                .read(qadaProvider.notifier)
                                .adjustPrayer(
                                  prayer,
                                  -1,
                                  recordCompletion: true,
                                ),
                          )
                        : null,
                    icon: const Icon(Icons.remove_rounded),
                  ),
                  const SizedBox(width: 8),
                  IconButton.filledTonal(
                    tooltip: 'إضافة فائتة (+1)',
                    onPressed: () => unawaited(
                      ref.read(qadaProvider.notifier).adjustPrayer(prayer, 1),
                    ),
                    icon: const Icon(Icons.add_rounded),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

class _HistoryTab extends ConsumerWidget {
  const _HistoryTab({required this.history});

  final List<QadaHistoryEntry> history;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final useArabicDigits = ref.watch(
      userPreferencesProvider.select((p) => p.useArabicDigits),
    );
    if (history.isEmpty) {
      return const WirdEmptyView(
        icon: Icons.history_rounded,
        title: 'لا يوجد سجل بعد',
        subtitle: 'كل صلاة أو يوم صيام تُسجّل قضاءه سيظهر هنا بتاريخه.',
      );
    }
    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 88),
      itemCount: history.length,
      separatorBuilder: (_, _) => const Divider(height: 1),
      itemBuilder: (context, index) {
        final item = history[index];
        return ListTile(
          leading: const Icon(Icons.check_circle_outline_rounded),
          title: Text(item.labelAr),
          subtitle: Text(
            WirdNumberFormatter.formatDate(
              item.timestamp,
              'yyyy/MM/dd HH:mm',
              useArabicDigits: useArabicDigits,
            ),
          ),
        );
      },
    );
  }
}
