import 'dart:async';

import 'package:audio_service/audio_service.dart';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/data/latest_all.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

import 'app/app.dart';
import 'core/network/dio_client.dart';
import 'core/providers/core_providers.dart';
import 'features/audio_library/data/audio_library_repository.dart';
import 'features/audio_library/data/reciter_portrait_cache.dart';
import 'features/audio_library/domain/audio_library_entities.dart';
import 'features/audio_library/presentation/audio_library_providers.dart';
import 'features/live_radio/presentation/radio_providers.dart';
import 'features/prayer_times/data/adhan_notification_service_impl.dart';
import 'features/prayer_times/presentation/prayer_providers.dart';
import 'features/quran/data/android_auto_media_tree.dart';
import 'features/quran/data/audio_download_manager.dart';
import 'features/quran/data/quran_audio_handler.dart';
import 'features/quran/domain/audio_entities.dart';
import 'features/quran/presentation/tafsir_audio_providers.dart';

Future<void> _initTimezones() async {
  tz_data.initializeTimeZones();
  try {
    final localInfo = await FlutterTimezone.getLocalTimezone();
    tz.setLocalLocation(tz.getLocation(localInfo.identifier));
  } on Object {
    tz.setLocalLocation(tz.getLocation('Africa/Algiers'));
  }
}

Future<QuranAudioHandler> _initAudioHandler({
  required AudioDownloadManager downloadManager,
  required ReciterPortraitCache portraitCache,
  required AudioLibraryRepository libraryRepo,
  required SharedPreferences prefs,
}) async {
  void persistResume(
    String reciterId,
    int surahId,
    Duration position,
    Duration duration,
  ) {
    final current = Map<String, ResumePosition>.from(
      libraryRepo.loadResumePositions(),
    );
    final key = '$reciterId:$surahId';
    final nearEnd =
        duration.inMilliseconds > 5000 &&
        position.inMilliseconds >= duration.inMilliseconds - 3000;
    if (position.inMilliseconds < 2000 || nearEnd) {
      if (!current.containsKey(key)) {
        return;
      }
      current.remove(key);
    } else {
      current[key] = ResumePosition(
        reciterId: reciterId,
        surahId: surahId,
        positionMs: position.inMilliseconds,
        durationMs: duration.inMilliseconds,
        updatedAtMs: DateTime.now().millisecondsSinceEpoch,
      );
    }
    unawaited(libraryRepo.saveResumePositions(current));
  }

  Future<Uri?> resolvePortrait(QuranReciter reciter) async {
    final file = await portraitCache.resolvePortrait(reciter);
    return file != null ? Uri.file(file.path) : null;
  }

  AndroidAutoMediaTree buildMediaTree() {
    return AndroidAutoMediaTree(
      favoriteReciterIds: libraryRepo.loadFavoriteReciters(),
      favoriteRadioIds:
          (prefs.getStringList(RadioFavoritesRepository.storageKey) ??
                  const <String>[])
              .toSet(),
      playlists: libraryRepo.loadPlaylists(),
    );
  }

  try {
    return await AudioService.init(
      builder: () => QuranAudioHandler(
        downloadManager: downloadManager,
        portraitFileResolver: resolvePortrait,
        onPositionSaved: persistResume,
        mediaTreeBuilder: buildMediaTree,
      ),
      config: const AudioServiceConfig(
        androidNotificationChannelId: 'com.wird.wird.audio',
        androidNotificationChannelName: 'تلاوة القرآن الكريم — وِرد',
        androidNotificationChannelDescription: 'أدوات التحكم بالتلاوة الصوتية في الخلفية وشاشة القفل وAndroid Auto',
        androidNotificationOngoing: true,
      ),
    );
  } on Object {
    return QuranAudioHandler(
      downloadManager: downloadManager,
      portraitFileResolver: resolvePortrait,
      onPositionSaved: persistResume,
      mediaTreeBuilder: buildMediaTree,
    );
  }
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  Intl.defaultLocale = 'ar';
  await initializeDateFormatting('ar');
  await _initTimezones();

  final notificationService = LocalAdhanNotificationService();
  await notificationService.initialize();

  final sharedPreferences = await SharedPreferences.getInstance();
  final connectivity = Connectivity();
  final dioClient = DioClient(connectivity: connectivity);
  final downloadManager = AudioDownloadManager(dioClient: dioClient);
  final portraitCache = ReciterPortraitCache(dioClient: dioClient);
  final libraryRepo = AudioLibraryRepository(sharedPreferences);
  final audioHandler = await _initAudioHandler(
    downloadManager: downloadManager,
    portraitCache: portraitCache,
    libraryRepo: libraryRepo,
    prefs: sharedPreferences,
  );

  runApp(
    ProviderScope(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(sharedPreferences),
        connectivityProvider.overrideWithValue(connectivity),
        dioClientProvider.overrideWithValue(dioClient),
        adhanNotificationServiceProvider.overrideWithValue(notificationService),
        audioDownloadManagerProvider.overrideWithValue(downloadManager),
        reciterPortraitCacheProvider.overrideWithValue(portraitCache),
        quranAudioHandlerProvider.overrideWithValue(audioHandler),
      ],
      child: const WirdApp(),
    ),
  );
}
