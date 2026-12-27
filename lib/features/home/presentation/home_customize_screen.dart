import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../domain/home_layout.dart';
import 'home_layout_providers.dart';

/// Customization screen letting users drag-reorder and show/hide modular Home
/// Dashboard cards with one-tap default layout restoration.
class HomeCustomizeScreen extends ConsumerWidget {
  const HomeCustomizeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final layout = ref.watch(homeLayoutProvider);
    final notifier = ref.read(homeLayoutProvider.notifier);

    return Scaffold(
      appBar: AppBar(
        title: const Text('تخصيص الرئيسية'),
        actions: [
          TextButton.icon(
            onPressed: () => unawaited(notifier.resetDefaults()),
            icon: const Icon(Icons.restart_alt_rounded),
            label: const Text('الافتراضي'),
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
            child: Text(
              'اسحب البطاقات لإعادة ترتيبها أو أوقف المفتاح لإخفاء أي بطاقة. يُحفظ التخطيط تلقائياً ويدخل في النسخ الاحتياطي.',
              style: theme.textTheme.bodySmall,
            ),
          ),
          Expanded(
            child: ReorderableListView.builder(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
              itemCount: layout.order.length,
              onReorderItem: (oldIndex, newIndex) => unawaited(
                notifier.reorder(oldIndex, newIndex, alreadyAdjusted: true),
              ),
              itemBuilder: (context, index) {
                final cardId = layout.order[index];
                final visible = layout.isVisible(cardId);
                return Card(
                  key: ValueKey<HomeCardId>(cardId),
                  margin: const EdgeInsets.only(bottom: 10),
                  child: ListTile(
                    leading: ReorderableDragStartListener(
                      index: index,
                      child: const Padding(
                        padding: EdgeInsets.all(4),
                        child: Icon(Icons.drag_handle_rounded),
                      ),
                    ),
                    title: Text(
                      cardId.labelAr,
                      style: theme.textTheme.titleSmall,
                    ),
                    subtitle: Text(
                      cardId.subtitleAr,
                      style: theme.textTheme.bodySmall,
                    ),
                    trailing: Switch(
                      value: visible,
                      onChanged: (v) =>
                          unawaited(notifier.setVisible(cardId, visible: v)),
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
