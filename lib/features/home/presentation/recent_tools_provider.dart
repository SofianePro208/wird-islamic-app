import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/providers/core_providers.dart';
import '../domain/tools_catalog.dart';

/// Persists the last 4 opened tools in [SharedPreferences] for quick return
/// inside the Home Tools Hub (automatically captured in Backup/Restore).
final class RecentToolsNotifier extends Notifier<List<String>> {
  static const String storageKey = 'recent_tool_ids_v1';
  static const int maxItems = 4;

  @override
  List<String> build() {
    final saved =
        ref.watch(sharedPreferencesProvider).getStringList(storageKey) ??
        const <String>[];
    final valid = saved
        .where((id) => ToolsCatalog.byId(id) != null)
        .take(maxItems)
        .toList(growable: false);
    return List<String>.unmodifiable(valid);
  }

  Future<void> recordOpen(String toolId) async {
    if (ToolsCatalog.byId(toolId) == null) {
      return;
    }
    final next = <String>[
      toolId,
      ...state.where((id) => id != toolId),
    ].take(maxItems).toList(growable: false);
    state = List<String>.unmodifiable(next);
    await ref.read(sharedPreferencesProvider).setStringList(storageKey, next);
  }

  Future<void> clear() async {
    state = const <String>[];
    await ref.read(sharedPreferencesProvider).remove(storageKey);
  }
}

final recentToolsProvider = NotifierProvider<RecentToolsNotifier, List<String>>(
  RecentToolsNotifier.new,
);
