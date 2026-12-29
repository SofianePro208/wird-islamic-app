import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../features/quran/presentation/quran_mini_player.dart';
import '../../features/senior_mode/presentation/senior_home_screen.dart';
import '../../features/senior_mode/presentation/senior_mode_providers.dart';
import '../theme/wird_theme.dart';

/// Persistent bottom-navigation shell preserving tab state across RTL branches.
/// Automatically simplifies into the high-contrast Senior Mode when enabled.
class AppShell extends ConsumerWidget {
  const AppShell({super.key, required this.navigationShell});

  final StatefulNavigationShell navigationShell;

  void _onDestinationSelected(int index) {
    navigationShell.goBranch(
      index,
      initialLocation: index == navigationShell.currentIndex,
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ext = context.wirdColors;
    final isSenior = ref.watch(seniorModeProvider);

    if (isSenior && navigationShell.currentIndex == 0) {
      return const SeniorHomeScreen();
    }

    if (isSenior) {
      return Scaffold(
        body: navigationShell,
        bottomNavigationBar: SafeArea(
          top: false,
          child: Container(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.surface,
              border: Border(
                top: BorderSide(
                  color: Theme.of(context).colorScheme.primary,
                  width: 1.5,
                ),
              ),
            ),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 56),
              child: FilledButton.icon(
                onPressed: () => navigationShell.goBranch(0),
                icon: const Icon(Icons.home_rounded, size: 26),
                label: const Text(
                  'العودة إلى الرئيسية',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
                ),
              ),
            ),
          ),
        ),
      );
    }

    return Scaffold(
      body: navigationShell,
      bottomNavigationBar: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const SafeArea(top: false, bottom: false, child: QuranMiniPlayer()),
          DecoratedBox(
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.surfaceContainerLowest,
              border: Border(
                top: BorderSide(
                  color: ext.cardBorder.withValues(alpha: 0.45),
                  width: 0.7,
                ),
              ),
            ),
            child: SafeArea(
              top: false,
              child: NavigationBar(
                selectedIndex: navigationShell.currentIndex,
                onDestinationSelected: _onDestinationSelected,
                destinations: const <NavigationDestination>[
                  NavigationDestination(
                    icon: Icon(Icons.home_outlined),
                    selectedIcon: Icon(Icons.home_rounded),
                    label: 'الرئيسية',
                  ),
                  NavigationDestination(
                    icon: Icon(Icons.menu_book_outlined),
                    selectedIcon: Icon(Icons.menu_book_rounded),
                    label: 'القرآن',
                  ),
                  NavigationDestination(
                    icon: Icon(Icons.access_time_outlined),
                    selectedIcon: Icon(Icons.access_time_filled_rounded),
                    label: 'الصلاة',
                  ),
                  NavigationDestination(
                    icon: Icon(Icons.auto_awesome_outlined),
                    selectedIcon: Icon(Icons.auto_awesome_rounded),
                    label: 'الأذكار',
                  ),
                  NavigationDestination(
                    icon: Icon(Icons.settings_outlined),
                    selectedIcon: Icon(Icons.settings_rounded),
                    label: 'الإعدادات',
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
