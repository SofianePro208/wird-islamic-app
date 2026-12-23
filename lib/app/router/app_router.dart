import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../features/adhkar/presentation/adhkar_overview_screen.dart';
import '../../features/home/presentation/home_screen.dart';
import '../../features/prayer_times/presentation/monthly_prayer_screen.dart';
import '../../features/prayer_times/presentation/prayer_settings_screen.dart';
import '../../features/prayer_times/presentation/prayer_times_screen.dart';
import '../../features/qibla/presentation/qibla_screen.dart';
import '../../features/quran/presentation/mushaf_reader_screen.dart';
import '../../features/quran/presentation/quran_downloads_screen.dart';
import '../../features/quran/presentation/quran_hub_screen.dart';
import '../../features/quran/presentation/quran_player_screen.dart';
import '../../features/quran/presentation/quran_search_screen.dart';
import '../../features/settings/presentation/about_screen.dart';
import '../../features/settings/presentation/settings_screen.dart';
import 'app_shell.dart';

/// Stable route paths for deep linking and modular navigation.
abstract final class AppRoutes {
  static const String home = '/';
  static const String quran = '/quran';
  static const String quranRead = '/quran/read';
  static const String quranSearch = '/quran/search';
  static const String quranPlayer = '/quran/player';
  static const String quranDownloads = '/quran/downloads';
  static const String prayerTimes = '/prayer-times';
  static const String prayerSettings = '/prayer-times/settings';
  static const String prayerMonthly = '/prayer-times/monthly';
  static const String qibla = '/qibla';
  static const String adhkar = '/adhkar';
  static const String settings = '/settings';
  static const String about = '/settings/about';
}

final GlobalKey<NavigatorState> _rootNavigatorKey = GlobalKey<NavigatorState>(
  debugLabel: 'root',
);

GoRouter createAppRouter() {
  return GoRouter(
    navigatorKey: _rootNavigatorKey,
    initialLocation: AppRoutes.home,
    routes: <RouteBase>[
      StatefulShellRoute.indexedStack(
        builder: (context, state, navigationShell) {
          return AppShell(navigationShell: navigationShell);
        },
        branches: <StatefulShellBranch>[
          StatefulShellBranch(
            routes: <RouteBase>[
              GoRoute(
                path: AppRoutes.home,
                name: 'home',
                builder: (context, state) => const HomeScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: <RouteBase>[
              GoRoute(
                path: AppRoutes.quran,
                name: 'quran',
                builder: (context, state) => const QuranHubScreen(),
                routes: <RouteBase>[
                  GoRoute(
                    path: 'read',
                    name: 'quranRead',
                    parentNavigatorKey: _rootNavigatorKey,
                    builder: (context, state) {
                      final page =
                          int.tryParse(
                            state.uri.queryParameters['page'] ?? '',
                          ) ??
                          1;
                      final surah = int.tryParse(
                        state.uri.queryParameters['surah'] ?? '',
                      );
                      final ayah = int.tryParse(
                        state.uri.queryParameters['ayah'] ?? '',
                      );
                      return MushafReaderScreen(
                        initialPage: page,
                        highlightSurahId: surah,
                        highlightAyahNumber: ayah,
                      );
                    },
                  ),
                  GoRoute(
                    path: 'search',
                    name: 'quranSearch',
                    parentNavigatorKey: _rootNavigatorKey,
                    builder: (context, state) => const QuranSearchScreen(),
                  ),
                  GoRoute(
                    path: 'player',
                    name: 'quranPlayer',
                    parentNavigatorKey: _rootNavigatorKey,
                    builder: (context, state) => const QuranPlayerScreen(),
                  ),
                  GoRoute(
                    path: 'downloads',
                    name: 'quranDownloads',
                    parentNavigatorKey: _rootNavigatorKey,
                    builder: (context, state) => const QuranDownloadsScreen(),
                  ),
                ],
              ),
            ],
          ),
          StatefulShellBranch(
            routes: <RouteBase>[
              GoRoute(
                path: AppRoutes.prayerTimes,
                name: 'prayerTimes',
                builder: (context, state) => const PrayerTimesScreen(),
                routes: <RouteBase>[
                  GoRoute(
                    path: 'settings',
                    name: 'prayerSettings',
                    parentNavigatorKey: _rootNavigatorKey,
                    builder: (context, state) => const PrayerSettingsScreen(),
                  ),
                  GoRoute(
                    path: 'monthly',
                    name: 'prayerMonthly',
                    parentNavigatorKey: _rootNavigatorKey,
                    builder: (context, state) => const MonthlyPrayerScreen(),
                  ),
                ],
              ),
            ],
          ),
          StatefulShellBranch(
            routes: <RouteBase>[
              GoRoute(
                path: AppRoutes.adhkar,
                name: 'adhkar',
                builder: (context, state) => const AdhkarOverviewScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: <RouteBase>[
              GoRoute(
                path: AppRoutes.settings,
                name: 'settings',
                builder: (context, state) => const SettingsScreen(),
                routes: <RouteBase>[
                  GoRoute(
                    path: 'about',
                    name: 'about',
                    parentNavigatorKey: _rootNavigatorKey,
                    builder: (context, state) => const AboutScreen(),
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
      GoRoute(
        path: AppRoutes.qibla,
        name: 'qibla',
        parentNavigatorKey: _rootNavigatorKey,
        builder: (context, state) => const QiblaScreen(),
      ),
    ],
  );
}
