import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/providers/core_providers.dart';
import '../../quran/domain/quran_entities.dart';
import '../data/tadabbur_repository.dart';
import '../domain/tadabbur_entities.dart';

final tadabburRepositoryProvider = Provider<TadabburRepository>((ref) {
  return TadabburRepository(ref.watch(sharedPreferencesProvider));
});

final class TadabburNotesNotifier extends Notifier<List<TadabburNote>> {
  @override
  List<TadabburNote> build() {
    return ref.watch(tadabburRepositoryProvider).loadAll();
  }

  Future<TadabburNote> addOrUpdate({
    String? id,
    required QuranRiwayah riwayah,
    required int surahId,
    required String surahNameAr,
    required int ayahNumber,
    required int pageNumber,
    required String content,
    required List<String> tags,
  }) async {
    final now = DateTime.now();
    final trimmed = content.trim();
    final cleanedTags = tags
        .map((t) => t.trim())
        .where((t) => t.isNotEmpty)
        .toSet()
        .toList(growable: false);

    final next = List<TadabburNote>.from(state);
    final existingIdx = id == null ? -1 : next.indexWhere((n) => n.id == id);
    final TadabburNote saved;
    if (existingIdx >= 0) {
      saved = next[existingIdx].copyWith(
        content: trimmed,
        tags: cleanedTags,
        updatedAt: now,
      );
      next[existingIdx] = saved;
    } else {
      saved = TadabburNote(
        id: 'td_${now.microsecondsSinceEpoch}',
        riwayah: riwayah,
        surahId: surahId,
        surahNameAr: surahNameAr,
        ayahNumber: ayahNumber,
        pageNumber: pageNumber,
        content: trimmed,
        tags: cleanedTags,
        createdAt: now,
        updatedAt: now,
      );
      next.insert(0, saved);
    }
    next.sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
    state = next;
    await ref.read(tadabburRepositoryProvider).saveAll(next);
    return saved;
  }

  Future<void> deleteById(String id) async {
    final next = state.where((n) => n.id != id).toList(growable: false);
    state = next;
    await ref.read(tadabburRepositoryProvider).saveAll(next);
  }
}

final tadabburNotesProvider =
    NotifierProvider<TadabburNotesNotifier, List<TadabburNote>>(
      TadabburNotesNotifier.new,
    );

/// Fast O(1) lookup set of `riwayah:surahId:ayahNumber` keys that have notes.
final tadabburNoteKeysProvider = Provider<Set<String>>((ref) {
  final notes = ref.watch(tadabburNotesProvider);
  return <String>{for (final n in notes) n.ayahKey};
});
