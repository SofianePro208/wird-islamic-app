import 'package:audio_service/audio_service.dart';

import '../../../core/storage/user_preferences.dart';
import '../../audio_library/domain/audio_library_entities.dart';
import '../../live_radio/domain/radio_entities.dart';
import '../domain/audio_entities.dart';

/// Pure-Dart Android Auto Media Browse Tree builder exposing:
/// - `fav`: Favorite reciters, radio stations, and custom playlist tracks
/// - `radio`: All verified live Quran radio stations
/// - `hafs`: All 22 Hafs reciters with their available surahs
/// - `warsh`: All 12 Warsh reciters with their available surahs
final class AndroidAutoMediaTree {
  const AndroidAutoMediaTree({
    this.favoriteReciterIds = const <String>{},
    this.favoriteRadioIds = const <String>{},
    this.playlists = const <AudioPlaylist>[],
  });

  static const String rootId = AudioService.browsableRootId;
  static const String favFolderId = 'fav';
  static const String radioFolderId = 'radio';
  static const String hafsFolderId = 'hafs';
  static const String warshFolderId = 'warsh';
  static const String reciterPrefix = 'reciter:';
  static const String playRadioPrefix = 'play:radio:';
  static const String playSurahPrefix = 'play:surah:';

  /// Verified Arabic names of all 114 surahs extracted from `quran_seed.json`.
  static const List<String> surahNamesAr = <String>[
    'الفاتحة',
    'البقرة',
    'آل عمران',
    'النساء',
    'المائدة',
    'الأنعام',
    'الأعراف',
    'الأنفال',
    'التوبة',
    'يونس',
    'هود',
    'يوسف',
    'الرعد',
    'ابراهيم',
    'الحجر',
    'النحل',
    'الإسراء',
    'الكهف',
    'مريم',
    'طه',
    'الأنبياء',
    'الحج',
    'المؤمنون',
    'النور',
    'الفرقان',
    'الشعراء',
    'النمل',
    'القصص',
    'العنكبوت',
    'الروم',
    'لقمان',
    'السجدة',
    'الأحزاب',
    'سبإ',
    'فاطر',
    'يس',
    'الصافات',
    'ص',
    'الزمر',
    'غافر',
    'فصلت',
    'الشورى',
    'الزخرف',
    'الدخان',
    'الجاثية',
    'الأحقاف',
    'محمد',
    'الفتح',
    'الحجرات',
    'ق',
    'الذاريات',
    'الطور',
    'النجم',
    'القمر',
    'الرحمن',
    'الواقعة',
    'الحديد',
    'المجادلة',
    'الحشر',
    'الممتحنة',
    'الصف',
    'الجمعة',
    'المنافقون',
    'التغابن',
    'الطلاق',
    'التحريم',
    'الملك',
    'القلم',
    'الحاقة',
    'المعارج',
    'نوح',
    'الجن',
    'المزمل',
    'المدثر',
    'القيامة',
    'الانسان',
    'المرسلات',
    'النبإ',
    'النازعات',
    'عبس',
    'التكوير',
    'الإنفطار',
    'المطففين',
    'الإنشقاق',
    'البروج',
    'الطارق',
    'الأعلى',
    'الغاشية',
    'الفجر',
    'البلد',
    'الشمس',
    'الليل',
    'الضحى',
    'الشرح',
    'التين',
    'العلق',
    'القدر',
    'البينة',
    'الزلزلة',
    'العاديات',
    'القارعة',
    'التكاثر',
    'العصر',
    'الهمزة',
    'الفيل',
    'قريش',
    'الماعون',
    'الكوثر',
    'الكافرون',
    'النصر',
    'المسد',
    'الإخلاص',
    'الفلق',
    'الناس',
  ];

  final Set<String> favoriteReciterIds;
  final Set<String> favoriteRadioIds;
  final List<AudioPlaylist> playlists;

  static String surahName(int surahId) {
    if (surahId >= 1 && surahId <= surahNamesAr.length) {
      return surahNamesAr[surahId - 1];
    }
    return 'سورة $surahId';
  }

  List<MediaItem> getChildren(String parentMediaId) {
    if (parentMediaId == rootId) {
      return const <MediaItem>[
        MediaItem(
          id: favFolderId,
          title: 'المفضلة الصوتية',
          album: 'وِرد',
          playable: false,
        ),
        MediaItem(
          id: radioFolderId,
          title: 'إذاعات القرآن المباشرة',
          album: 'وِرد',
          playable: false,
        ),
        MediaItem(
          id: hafsFolderId,
          title: 'قراء حفص',
          album: 'وِرد',
          playable: false,
        ),
        MediaItem(
          id: warshFolderId,
          title: 'قراء ورش',
          album: 'وِرد',
          playable: false,
        ),
      ];
    }

    if (parentMediaId == favFolderId) {
      final items = <MediaItem>[];
      for (final station in QuranRadioStation.catalog) {
        if (favoriteRadioIds.contains(station.id)) {
          items.add(_radioItem(station));
        }
      }
      for (final reciter in QuranReciter.catalog) {
        if (favoriteReciterIds.contains(reciter.id)) {
          items.add(_reciterFolder(reciter));
        }
      }
      for (final playlist in playlists) {
        for (final track in playlist.tracks) {
          final reciter = QuranReciter.byId(track.reciterId);
          if (reciter.hasSurah(track.surahId)) {
            items.add(
              MediaItem(
                id: '$playSurahPrefix${reciter.id}:${track.surahId}',
                title: 'سورة ${track.surahNameAr}',
                artist: reciter.nameAr,
                album: playlist.nameAr,
              ),
            );
          }
        }
      }
      return items;
    }

    if (parentMediaId == radioFolderId) {
      return QuranRadioStation.catalog.map(_radioItem).toList(growable: false);
    }

    if (parentMediaId == hafsFolderId) {
      return QuranReciter.forRiwayah(AudioRiwayahPreference.hafs)
          .map(_reciterFolder)
          .toList(growable: false);
    }

    if (parentMediaId == warshFolderId) {
      return QuranReciter.forRiwayah(AudioRiwayahPreference.warsh)
          .map(_reciterFolder)
          .toList(growable: false);
    }

    if (parentMediaId.startsWith(reciterPrefix)) {
      final reciterId = parentMediaId.substring(reciterPrefix.length);
      final reciter = QuranReciter.byId(reciterId);
      return reciter.orderedSurahIds
          .map(
            (surahId) => MediaItem(
              id: '$playSurahPrefix${reciter.id}:$surahId',
              title: 'سورة ${surahName(surahId)}',
              artist: reciter.nameAr,
              album: reciter.styleAr,
            ),
          )
          .toList(growable: false);
    }

    return const <MediaItem>[];
  }

  MediaItem _reciterFolder(QuranReciter reciter) => MediaItem(
    id: '$reciterPrefix${reciter.id}',
    title: reciter.nameAr,
    artist: reciter.countryAr,
    album: reciter.styleAr,
    playable: false,
  );

  MediaItem _radioItem(QuranRadioStation station) => MediaItem(
    id: '$playRadioPrefix${station.id}',
    title: station.nameAr,
    artist: station.category.labelAr,
    album: 'إذاعات القرآن المباشرة',
  );
}
