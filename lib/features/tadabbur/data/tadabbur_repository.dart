import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../domain/tadabbur_entities.dart';

/// Persists personal Tadabbur notes in [SharedPreferences] so they are
/// automatically covered by Backup/Restore with zero DB schema disruption.
final class TadabburRepository {
  const TadabburRepository(this._prefs);

  final SharedPreferences _prefs;

  static const String storageKey = 'tadabbur_notes_v1';

  List<TadabburNote> loadAll() {
    final raw = _prefs.getString(storageKey);
    if (raw == null || raw.trim().isEmpty) {
      return const <TadabburNote>[];
    }
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! List) {
        return const <TadabburNote>[];
      }
      final notes = <TadabburNote>[];
      for (final item in decoded) {
        if (item is Map) {
          final note = TadabburNote.fromJson(Map<String, dynamic>.from(item));
          if (note.content.trim().isNotEmpty) {
            notes.add(note);
          }
        }
      }
      notes.sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
      return notes;
    } on Object {
      return const <TadabburNote>[];
    }
  }

  Future<void> saveAll(List<TadabburNote> notes) async {
    final jsonList = notes.map((n) => n.toJson()).toList(growable: false);
    await _prefs.setString(storageKey, jsonEncode(jsonList));
  }
}
