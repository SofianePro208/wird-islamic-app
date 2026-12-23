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
import 'features/prayer_times/data/adhan_notification_service_impl.dart';
import 'features/prayer_times/presentation/prayer_providers.dart';
import 'features/quran/data/audio_download_manager.dart';
import 'features/quran/data/quran_audio_handler.dart';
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

Future<QuranAudioHandler> _initAudioHandler(
  AudioDownloadManager downloadManager,
) async {
  try {
    return await AudioService.init(
      builder: () => QuranAudioHandler(downloadManager: downloadManager),
      config: const AudioServiceConfig(
        androidNotificationChannelId: 'com.wird.wird.audio',
        androidNotificationChannelName: 'تلاوة القرآن الكريم — وِرد',
        androidNotificationChannelDescription:
            'أدوات التحكم بالتلاوة الصوتية في الخلفية وشاشة القفل',
        androidNotificationOngoing: true,
      ),
    );
  } on Object {
    return QuranAudioHandler(downloadManager: downloadManager);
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
  final audioHandler = await _initAudioHandler(downloadManager);

  runApp(
    ProviderScope(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(sharedPreferences),
        connectivityProvider.overrideWithValue(connectivity),
        dioClientProvider.overrideWithValue(dioClient),
        adhanNotificationServiceProvider.overrideWithValue(notificationService),
        audioDownloadManagerProvider.overrideWithValue(downloadManager),
        quranAudioHandlerProvider.overrideWithValue(audioHandler),
      ],
      child: const WirdApp(),
    ),
  );
}
