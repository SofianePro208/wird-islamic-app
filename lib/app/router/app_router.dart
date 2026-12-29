import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../features/adhkar/presentation/adhkar_category_screen.dart';
import '../../features/adhkar/presentation/adhkar_hub_screen.dart';
import '../../features/asma_allah/presentation/asma_screen.dart';
import '../../features/audio_library/presentation/audio_library_screen.dart';
import '../../features/audio_library/presentation/reciter_detail_screen.dart';
import '../../features/backup/presentation/backup_screen.dart';
import '../../features/floating_adhkar/presentation/floating_adhkar_screen.dart';
import '../../features/hadith/presentation/hadith_detail_screen.dart';
import '../../features/hadith/presentation/hadith_list_screen.dart';
import '../../features/hadith/presentation/hadith_share_card_screen.dart';
import '../../features/hijri_calendar/presentation/hijri_calendar_view.dart';
import '../../features/home/presentation/home_customize_screen.dart';
import '../../features/home/presentation/home_screen.dart';
import '../../features/kids_corner/presentation/kids_corner_screen.dart';
import '../../features/knowledge_library/presentation/knowledge_library_screen.dart';
import '../../features/live_radio/presentation/live_radio_screen.dart';
import '../../features/manasik/presentation/manasik_screen.dart';
import '../../features/memorization/presentation/memorization_review_screen.dart';
import '../../features/mosque_dnd/presentation/mosque_dnd_screen.dart';
import '../../features/mushaf_scanned/presentation/mushaf_editions_screen.dart';
import '../../features/mushaf_scanned/presentation/scanned_mushaf_reader_screen.dart';
import '../../features/onboarding/presentation/onboarding_screen.dart';
import '../../features/prayer_times/presentation/adhan_diagnostics_screen.dart';
import '../../features/prayer_times/presentation/monthly_prayer_screen.dart';
import '../../features/prayer_times/presentation/prayer_settings_screen.dart';
import '../../features/prayer_times/presentation/prayer_times_screen.dart';
import '../../features/privacy_lock/presentation/privacy_lock_settings_screen.dart';
import '../../features/qada/presentation/qada_screen.dart';
import '../../features/qibla/presentation/qibla_screen.dart';
import '../../features/quran/domain/quran_navigation_helper.dart';
import '../../features/quran/presentation/ayah_share_card_screen.dart';
import '../../features/quran/presentation/khatmah_screen.dart';
import '../../features/quran/presentation/mushaf_reader_screen.dart';
import '../../features/quran/presentation/quran_downloads_screen.dart';
import '../../features/quran/presentation/quran_hub_screen.dart';
import '../../features/quran/presentation/quran_player_screen.dart';
import '../../features/quran/presentation/quran_search_screen.dart';
import '../../features/ramadan/presentation/ramadan_screen.dart';
import '../../features/ruqyah/presentation/ruqyah_screen.dart';
import '../../features/settings/presentation/about_screen.dart';
import '../../features/settings/presentation/settings_screen.dart';
import '../../features/settings/presentation/sources_privacy_screen.dart';
import '../../features/tadabbur/presentation/tadabbur_screen.dart';
import '../../features/tasbih/presentation/tasbih_view.dart';
import '../../features/universal_search/presentation/universal_search_screen.dart';
import '../../features/widgets_studio/presentation/widget_studio_screen.dart';
import '../../features/worship_tracker/presentation/worship_heatmap_screen.dart';
import '../../features/worship_tracker/presentation/worship_tracker_screen.dart';
import '../../features/zakat/presentation/zakat_screen.dart';
import '../theme/wird_design_tokens.dart';
import 'app_shell.dart';

/// Stable route paths for deep linking and modular navigation.
abstract final class AppRoutes {
  static const String home = '/';
  static const String quran = '/quran';
  static const String quranRead = '/quran/read';
  static const String quranScanned = '/quran/scanned';
  static const String mushafEditions = '/quran/editions';
  static const String quranSearch = '/quran/search';
  static const String quranPlayer = '/quran/player';
  static const String quranDownloads = '/quran/downloads';
  static const String quranKhatmah = '/quran/khatmah';
  static const String quranMemorization = '/quran/memorization';
  static const String quranTadabbur = '/quran/tadabbur';
  static const String quranShareCard = '/quran/share-card';
  static const String ramadan = '/ramadan';
  static const String qada = '/qada';
  static const String audioLibrary = '/audio-library';
  static const String liveRadio = '/live-radio';
  static const String ruqyah = '/ruqyah';
  static const String manasik = '/manasik';
  static const String prayerTimes = '/prayer-times';
  static const String prayerSettings = '/prayer-times/settings';
  static const String prayerMonthly = '/prayer-times/monthly';
  static const String mosqueDnd = '/prayer-times/mosque-dnd';
  static const String adhanDiagnostics = '/prayer-times/diagnostics';
  static const String qibla = '/qibla';
  static const String adhkar = '/adhkar';
  static const String adhkarCategory = '/adhkar/category';
  static const String tasbih = '/tasbih';
  static const String hijriCalendar = '/hijri-calendar';
  static const String hadith = '/hadith';
  static const String hadithDetail = '/hadith/detail';
  static const String hadithShareCard = '/hadith/share-card';
  static const String asmaAllah = '/asma-allah';
  static const String zakat = '/zakat';
  static const String worshipTracker = '/worship-tracker';
  static const String worshipHeatmap = '/worship-tracker/heatmap';
  static const String settings = '/settings';
  static const String about = '/settings/about';
  static const String sourcesPrivacy = '/settings/sources-privacy';
  static const String backup = '/settings/backup';
  static const String floatingAdhkar = '/settings/floating-adhkar';
  static const String widgetStudio = '/settings/widgets';
  static const String privacyLock = '/settings/privacy-lock';
  static const String kidsCorner = '/kids';
  static const String knowledgeLibrary = '/library';
  static const String onboarding = '/onboarding';
  static const String homeCustomize = '/home/customize';
  static const String universalSearch = '/search';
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
                      final parsedPage = int.tryParse(
                        state.uri.queryParameters['page'] ?? '',
                      );
                      final surah = int.tryParse(
                        state.uri.queryParameters['surah'] ?? '',
                      );
                      final ayah = int.tryParse(
                        state.uri.queryParameters['ayah'] ?? '',
                      );
                      final page = QuranNavigationHelper.resolvePage(
                        page: parsedPage,
                        surahId: surah,
                      );
                      final flash = state.uri.queryParameters['flash'] == '1';
                      final startHifz =
                          state.uri.queryParameters['hifz'] == '1';
                      final hifzSurah = int.tryParse(
                        state.uri.queryParameters['hifzSurah'] ?? '',
                      );
                      return MushafReaderScreen(
                        initialPage: page,
                        highlightSurahId: surah,
                        highlightAyahNumber: ayah,
                        flashOnOpen: flash,
                        startInHifzMode: startHifz,
                        hifzSurahId: hifzSurah,
                      );
                    },
                  ),
                  GoRoute(
                    path: 'scanned',
                    name: 'quranScanned',
                    parentNavigatorKey: _rootNavigatorKey,
                    builder: (context, state) {
                      final parsedPage = int.tryParse(
                        state.uri.queryParameters['page'] ?? '',
                      );
                      final editionId = state.uri.queryParameters['edition'];
                      final surah = int.tryParse(
                        state.uri.queryParameters['surah'] ?? '',
                      );
                      final ayah = int.tryParse(
                        state.uri.queryParameters['ayah'] ?? '',
                      );
                      final page = QuranNavigationHelper.resolvePage(
                        page: parsedPage,
                        surahId: surah,
                      );
                      return ScannedMushafReaderScreen(
                        initialPage: page,
                        editionId: editionId,
                        highlightSurahId: surah,
                        highlightAyahNumber: ayah,
                      );
                    },
                  ),
                  GoRoute(
                    path: 'editions',
                    name: 'mushafEditions',
                    parentNavigatorKey: _rootNavigatorKey,
                    builder: (context, state) => const MushafEditionsScreen(),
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
                    pageBuilder: (context, state) {
                      final reduce = WirdDesignTokens.shouldReduceMotion(
                        context,
                      );
                      return CustomTransitionPage<void>(
                        key: state.pageKey,
                        transitionDuration: reduce
                            ? Duration.zero
                            : const Duration(milliseconds: 280),
                        reverseTransitionDuration: reduce
                            ? Duration.zero
                            : const Duration(milliseconds: 220),
                        child: const QuranPlayerScreen(),
                        transitionsBuilder:
                            (context, animation, secondaryAnimation, child) {
                              if (reduce) {
                                return child;
                              }
                              final curved = CurvedAnimation(
                                parent: animation,
                                curve: Curves.easeOutCubic,
                                reverseCurve: Curves.easeInCubic,
                              );
                              return SlideTransition(
                                position: Tween<Offset>(
                                  begin: const Offset(0, 1),
                                  end: Offset.zero,
                                ).animate(curved),
                                child: FadeTransition(
                                  opacity: animation,
                                  child: child,
                                ),
                              );
                            },
                      );
                    },
                  ),
                  GoRoute(
                    path: 'downloads',
                    name: 'quranDownloads',
                    parentNavigatorKey: _rootNavigatorKey,
                    builder: (context, state) => const QuranDownloadsScreen(),
                  ),
                  GoRoute(
                    path: 'khatmah',
                    name: 'quranKhatmah',
                    parentNavigatorKey: _rootNavigatorKey,
                    builder: (context, state) => const KhatmahScreen(),
                  ),
                  GoRoute(
                    path: 'memorization',
                    name: 'quranMemorization',
                    parentNavigatorKey: _rootNavigatorKey,
                    builder: (context, state) =>
                        const MemorizationReviewScreen(),
                  ),
                  GoRoute(
                    path: 'tadabbur',
                    name: 'quranTadabbur',
                    parentNavigatorKey: _rootNavigatorKey,
                    builder: (context, state) => const TadabburScreen(),
                  ),
                  GoRoute(
                    path: 'share-card',
                    name: 'quranShareCard',
                    parentNavigatorKey: _rootNavigatorKey,
                    builder: (context, state) {
                      final surah =
                          int.tryParse(
                            state.uri.queryParameters['surah'] ?? '',
                          ) ??
                          1;
                      final ayah =
                          int.tryParse(
                            state.uri.queryParameters['ayah'] ?? '',
                          ) ??
                          1;
                      return AyahShareCardScreen(
                        surahId: surah,
                        startAyah: ayah,
                      );
                    },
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
                  GoRoute(
                    path: 'mosque-dnd',
                    name: 'mosqueDnd',
                    parentNavigatorKey: _rootNavigatorKey,
                    builder: (context, state) => const MosqueDndScreen(),
                  ),
                  GoRoute(
                    path: 'diagnostics',
                    name: 'adhanDiagnostics',
                    parentNavigatorKey: _rootNavigatorKey,
                    builder: (context, state) => const AdhanDiagnosticsScreen(),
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
                builder: (context, state) => const AdhkarHubScreen(),
                routes: <RouteBase>[
                  GoRoute(
                    path: 'category/:id',
                    name: 'adhkarCategory',
                    parentNavigatorKey: _rootNavigatorKey,
                    builder: (context, state) {
                      final id =
                          int.tryParse(state.pathParameters['id'] ?? '') ?? 1;
                      final title =
                          state.uri.queryParameters['title'] ?? 'الأذكار';
                      return AdhkarCategoryScreen(
                        categoryId: id,
                        titleAr: title,
                      );
                    },
                  ),
                ],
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
                  GoRoute(
                    path: 'sources-privacy',
                    name: 'sourcesPrivacy',
                    parentNavigatorKey: _rootNavigatorKey,
                    builder: (context, state) => const SourcesPrivacyScreen(),
                  ),
                  GoRoute(
                    path: 'backup',
                    name: 'backup',
                    parentNavigatorKey: _rootNavigatorKey,
                    builder: (context, state) => const BackupScreen(),
                  ),
                  GoRoute(
                    path: 'floating-adhkar',
                    name: 'floatingAdhkar',
                    parentNavigatorKey: _rootNavigatorKey,
                    builder: (context, state) => const FloatingAdhkarScreen(),
                  ),
                  GoRoute(
                    path: 'widgets',
                    name: 'widgetStudio',
                    parentNavigatorKey: _rootNavigatorKey,
                    builder: (context, state) => const WidgetStudioScreen(),
                  ),
                  GoRoute(
                    path: 'privacy-lock',
                    name: 'privacyLock',
                    parentNavigatorKey: _rootNavigatorKey,
                    builder: (context, state) =>
                        const PrivacyLockSettingsScreen(),
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
      GoRoute(
        path: AppRoutes.ramadan,
        name: 'ramadan',
        parentNavigatorKey: _rootNavigatorKey,
        builder: (context, state) {
          final tab = int.tryParse(state.uri.queryParameters['tab'] ?? '') ?? 0;
          return RamadanScreen(initialTab: tab);
        },
      ),
      GoRoute(
        path: AppRoutes.qada,
        name: 'qada',
        parentNavigatorKey: _rootNavigatorKey,
        builder: (context, state) => const QadaScreen(),
      ),
      GoRoute(
        path: AppRoutes.worshipTracker,
        name: 'worshipTracker',
        parentNavigatorKey: _rootNavigatorKey,
        builder: (context, state) => const WorshipTrackerScreen(),
      ),
      GoRoute(
        path: AppRoutes.worshipHeatmap,
        name: 'worshipHeatmap',
        parentNavigatorKey: _rootNavigatorKey,
        builder: (context, state) => const WorshipHeatmapScreen(),
      ),
      GoRoute(
        path: AppRoutes.qibla,
        name: 'qibla',
        parentNavigatorKey: _rootNavigatorKey,
        builder: (context, state) => const QiblaScreen(),
      ),
      GoRoute(
        path: AppRoutes.tasbih,
        name: 'tasbih',
        parentNavigatorKey: _rootNavigatorKey,
        builder: (context, state) => const TasbihScreen(),
      ),
      GoRoute(
        path: AppRoutes.hijriCalendar,
        name: 'hijriCalendar',
        parentNavigatorKey: _rootNavigatorKey,
        builder: (context, state) => const HijriCalendarScreen(),
      ),
      GoRoute(
        path: AppRoutes.hadith,
        name: 'hadith',
        parentNavigatorKey: _rootNavigatorKey,
        builder: (context, state) => const HadithListScreen(),
        routes: <RouteBase>[
          GoRoute(
            path: 'detail',
            name: 'hadithDetail',
            parentNavigatorKey: _rootNavigatorKey,
            builder: (context, state) {
              final id =
                  int.tryParse(state.uri.queryParameters['id'] ?? '') ?? 1;
              return HadithDetailScreen(hadithId: id);
            },
          ),
          GoRoute(
            path: 'share-card',
            name: 'hadithShareCard',
            parentNavigatorKey: _rootNavigatorKey,
            builder: (context, state) {
              final id =
                  int.tryParse(state.uri.queryParameters['id'] ?? '') ?? 1;
              return HadithShareCardScreen(hadithId: id);
            },
          ),
        ],
      ),
      GoRoute(
        path: AppRoutes.asmaAllah,
        name: 'asmaAllah',
        parentNavigatorKey: _rootNavigatorKey,
        builder: (context, state) => const AsmaScreen(),
      ),
      GoRoute(
        path: AppRoutes.audioLibrary,
        name: 'audioLibrary',
        parentNavigatorKey: _rootNavigatorKey,
        builder: (context, state) {
          final tab = int.tryParse(state.uri.queryParameters['tab'] ?? '') ?? 0;
          return AudioLibraryScreen(initialTab: tab);
        },
        routes: <RouteBase>[
          GoRoute(
            path: 'reciter/:id',
            name: 'reciterDetail',
            parentNavigatorKey: _rootNavigatorKey,
            builder: (context, state) => ReciterDetailScreen(
              reciterId: state.pathParameters['id'] ?? 'husary_hafs',
            ),
          ),
        ],
      ),
      GoRoute(
        path: AppRoutes.zakat,
        name: 'zakat',
        parentNavigatorKey: _rootNavigatorKey,
        builder: (context, state) => const ZakatScreen(),
      ),
      GoRoute(
        path: AppRoutes.liveRadio,
        name: 'liveRadio',
        parentNavigatorKey: _rootNavigatorKey,
        builder: (context, state) => const LiveRadioScreen(),
      ),
      GoRoute(
        path: AppRoutes.ruqyah,
        name: 'ruqyah',
        parentNavigatorKey: _rootNavigatorKey,
        builder: (context, state) {
          final tab = int.tryParse(state.uri.queryParameters['tab'] ?? '') ?? 0;
          return RuqyahScreen(initialTab: tab);
        },
      ),
      GoRoute(
        path: AppRoutes.manasik,
        name: 'manasik',
        parentNavigatorKey: _rootNavigatorKey,
        builder: (context, state) {
          final tab = int.tryParse(state.uri.queryParameters['tab'] ?? '') ?? 0;
          return ManasikScreen(initialTab: tab);
        },
      ),
      GoRoute(
        path: AppRoutes.kidsCorner,
        name: 'kidsCorner',
        parentNavigatorKey: _rootNavigatorKey,
        builder: (context, state) {
          final tab = int.tryParse(state.uri.queryParameters['tab'] ?? '') ?? 0;
          return KidsCornerScreen(initialTab: tab);
        },
      ),
      GoRoute(
        path: AppRoutes.knowledgeLibrary,
        name: 'knowledgeLibrary',
        parentNavigatorKey: _rootNavigatorKey,
        builder: (context, state) {
          final tab = int.tryParse(state.uri.queryParameters['tab'] ?? '') ?? 0;
          return KnowledgeLibraryScreen(initialTab: tab);
        },
      ),
      GoRoute(
        path: AppRoutes.onboarding,
        name: 'onboarding',
        parentNavigatorKey: _rootNavigatorKey,
        builder: (context, state) => const OnboardingScreen(),
      ),
      GoRoute(
        path: AppRoutes.homeCustomize,
        name: 'homeCustomize',
        parentNavigatorKey: _rootNavigatorKey,
        builder: (context, state) => const HomeCustomizeScreen(),
      ),
      GoRoute(
        path: AppRoutes.universalSearch,
        name: 'universalSearch',
        parentNavigatorKey: _rootNavigatorKey,
        builder: (context, state) => UniversalSearchScreen(
          initialQuery: state.uri.queryParameters['q'] ?? '',
        ),
      ),
    ],
  );
}
