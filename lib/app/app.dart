import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../core/constants/app_constants.dart';
import '../core/providers/core_providers.dart';
import 'router/app_router.dart';
import 'theme/wird_theme.dart';

/// Root widget configuring full Arabic RTL localization, dynamic UI font
/// scaling, Light/Dark theming, and declarative routing.
class WirdApp extends ConsumerStatefulWidget {
  const WirdApp({super.key});

  @override
  ConsumerState<WirdApp> createState() => _WirdAppState();
}

class _WirdAppState extends ConsumerState<WirdApp> {
  late final GoRouter _router;

  @override
  void initState() {
    super.initState();
    _router = createAppRouter();
  }

  @override
  void dispose() {
    _router.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final themeModePref = ref.watch(
      userPreferencesProvider.select((prefs) => prefs.themeMode),
    );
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
      theme: WirdTheme.light(),
      darkTheme: WirdTheme.dark(),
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
