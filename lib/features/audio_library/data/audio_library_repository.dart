import 'package:shared_preferences/shared_preferences.dart';

import '../domain/audio_library_entities.dart';

/// Persists favorite reciters, custom MP3 playlists, and per-surah resume
/// positions inside `SharedPreferences` so Backup & Restore includes them all.
final class AudioLibraryRepository {
  const AudioLibraryRepository(this._prefs);

  static const String favRecitersKey = 'audio_fav_reciters_v1';
  static const String playlistsKey = 'audio_playlists_v1';
  static const String resumePositionsKey = 'audio_resume_positions_v1';

  final SharedPreferences _prefs;

  Set<String> loadFavoriteReciters() {
    final list = _prefs.getStringList(favRecitersKey) ?? const <String>[];
    return Set<String>.unmodifiable(list);
  }

  Future<void> saveFavoriteReciters(Set<String> ids) async {
    final sorted = ids.toList()..sort();
    await _prefs.setStringList(favRecitersKey, sorted);
  }

  List<AudioPlaylist> loadPlaylists() {
    return AudioPlaylist.decodeList(_prefs.getString(playlistsKey));
  }

  Future<void> savePlaylists(List<AudioPlaylist> playlists) async {
    await _prefs.setString(playlistsKey, AudioPlaylist.encodeList(playlists));
  }

  Map<String, ResumePosition> loadResumePositions() {
    return ResumePosition.decodeMap(_prefs.getString(resumePositionsKey));
  }

  Future<void> saveResumePositions(Map<String, ResumePosition> map) async {
    await _prefs.setString(resumePositionsKey, ResumePosition.encodeMap(map));
  }
}
