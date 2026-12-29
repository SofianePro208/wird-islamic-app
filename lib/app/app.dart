import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../core/constants/app_constants.dart';
import '../core/platform/platform_capabilities.dart';
import '../core/providers/core_providers.dart';
import '../features/backup/data/auto_backup_service.dart';
import '../features/backup/data/backup_service.dart';
import '../features/onboarding/presentation/onboarding_providers.dart';
import '../features/prayer_times/presentation/prayer_providers.dart';
import '../features/privacy_lock/presentation/privacy_lock_providers.dart';
import '../features/widgets_studio/presentation/widget_studio_providers.dart';
import 'router/app_router.dart';
import 'theme/wird_theme.dart';

/// Fetches Android 12+ Material You primary accent color (null on older devices or iOS).
final materialYouSeedProvider = FutureProvider<int?>((ref) {
  if (!PlatformCapabilities.currentSupportsMaterialYou) {
    return Future<int?>.value();
  }
  return ref.watch(wirdPlatformBridgeProvider).getMaterialYouSeedColor();
});

/// Root widget configuring full Arabic RTL localization, dynamic UI font
/// scaling, Light/Dark theming, deep-link routing, and declarative navigation.
class WirdApp extends ConsumerStatefulWidget {
  const WirdApp({super.key});

  @override
  ConsumerState<WirdApp> createState() => _WirdAppState();
}

class _WirdAppState extends ConsumerState<WirdApp> with WidgetsBindingObserver {
  late final GoRouter _router;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _router = createAppRouter();
    final bridge = ref.read(wirdPlatformBridgeProvider);
    final notifications = ref.read(adhanNotificationServiceProvider);
    bridge.setDeepLinkHandler(_openDeepLink);
    notifications.setNotificationTapHandler(_openDeepLink);

    WidgetsBinding.instance.addPostFrameCallback((_) {
      unawaited(_consumeInitialRoute());
      if (PlatformCapabilities.currentSupportsHomeWidgets) {
        unawaited(syncExtraWidgetsFromWidgetRef(ref));
      }
      if (!ref.read(onboardingCompletedProvider)) {
        _router.go(AppRoutes.onboarding);
      }
      unawaited(_runScheduledAutoBackupIfDue());
    });
  }

  Future<void> _runScheduledAutoBackupIfDue() async {
    try {
      final prefs = ref.read(sharedPreferencesProvider);
      final db = ref.read(appDatabaseProvider);
      final service = AutoBackupService(
        backupService: BackupService(db: db, prefs: prefs),
        prefs: prefs,
      );
      await service.runIfDue();
    } on Object {
      // Never disturb startup if auto-backup fails silently.
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final now = DateTime.now();
    final lockNotifier = ref.read(privacyLockProvider.notifier);
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden) {
      lockNotifier.markBackgrounded(now);
    } else if (state == AppLifecycleState.resumed) {
      lockNotifier.handleResumed(now);
      if (PlatformCapabilities.currentIsIOS) {
        unawaited(
          ref.read(prayerTimesProvider.notifier).rescheduleNotifications(),
        );
      }
    }
  }

  Future<void> _consumeInitialRoute() async {
    final bridgeRoute = await ref
        .read(wirdPlatformBridgeProvider)
        .takeLaunchRoute();
    if (!mounted) {
      return;
    }
    if (bridgeRoute != null) {
      _openDeepLink(bridgeRoute);
      return;
    }
    final notifRoute = await ref
        .read(adhanNotificationServiceProvider)
        .takeLaunchRoute();
    if (!mounted || notifRoute == null) {
      return;
    }
    _openDeepLink(notifRoute);
  }

  void _openDeepLink(String route) {
    if (!mounted || !route.startsWith('/')) {
      return;
    }
    const tabRoots = <String>{
      AppRoutes.home,
      AppRoutes.quran,
      AppRoutes.prayerTimes,
      AppRoutes.adhkar,
      AppRoutes.settings,
    };
    if (tabRoots.contains(route)) {
      _router.go(route);
    } else {
      unawaited(_router.push(route));
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _router.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final themeModePref = ref.watch(
      userPreferencesProvider.select((prefs) => prefs.themeMode),
    );
    final themePalette = ref.watch(
      userPreferencesProvider.select((prefs) => prefs.themePalette),
    );
    final useDynamicColor = ref.watch(
      userPreferencesProvider.select((prefs) => prefs.useDynamicColor),
    );
    final dynamicSeedArgb = useDynamicColor
        ? ref.watch(materialYouSeedProvider).asData?.value
        : null;
    final dynamicSeed = dynamicSeedArgb == null ? null : Color(dynamicSeedArgb);
    final uiFontScale = ref.watch(
      userPreferencesProvider.select((prefs) => prefs.uiFontScale),
    );

    return MaterialApp.router(
      title: AppConstants.appName,
      debugShowCheckedModeBanner: false,
      routerConfig: _router,
      locale: const Locale('ar'),
      supportedLocales: const <Locale>[Locale('ar')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      themeMode: WirdTheme.toFlutterThemeMode(themeModePref),
      theme: WirdTheme.light(themePalette, dynamicSeed),
      darkTheme: WirdTheme.dark(themePalette, dynamicSeed),
      builder: (context, child) {
        final mediaQuery = MediaQuery.of(context);
        final effectiveScale = (mediaQuery.textScaler.scale(1.0) * uiFontScale)
            .clamp(AppConstants.minUiFontScale, AppConstants.maxUiFontScale);
        return Directionality(
          textDirection: TextDirection.rtl,
          child: MediaQuery(
            data: mediaQuery.copyWith(
              textScaler: TextScaler.linear(effectiveScale),
            ),
            child: child ?? const SizedBox.shrink(),
          ),
        );
      },
    );
  }
}
