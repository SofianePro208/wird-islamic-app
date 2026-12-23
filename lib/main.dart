import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/data/latest_all.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

import 'app/app.dart';
import 'core/providers/core_providers.dart';
import 'features/prayer_times/data/adhan_notification_service_impl.dart';

Future<void> _initTimezones() async {
  tz_data.initializeTimeZones();
  try {
    final localInfo = await FlutterTimezone.getLocalTimezone();
    tz.setLocalLocation(tz.getLocation(localInfo.identifier));
  } on Object {
    tz.setLocalLocation(tz.getLocation('Africa/Algiers'));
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

  runApp(
    ProviderScope(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(sharedPreferences),
      ],
      child: const WirdApp(),
    ),
  );
}
