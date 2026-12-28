import 'package:eme_app_sdk/eme_app_sdk.dart'
    show authProvider, currentUserProvider;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/config.dart';
import '../../core/ph.dart';
import '../../router.dart' show homePath;

/// The app's main sections. Add one here and its route in router.dart; the
/// navigation appears once there are two.
const _sections = [(path: homePath, label: 'Home', icon: Ph.house)];

/// Frame around every signed-in page: title, account menu and navigation.
class AppShell extends ConsumerWidget {
  const AppShell({super.key, required this.location, required this.child});

  final String location;
  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(currentUserProvider);
    final wide = MediaQuery.sizeOf(context).width >= 720;
    final showNavigation = _sections.length > 1;
    final index = _sections.indexWhere((s) => location.startsWith(s.path));
    final selected = index < 0 ? 0 : index;
    void open(int i) => context.go(_sections[i].path);

    return Scaffold(
      appBar: AppBar(
        title: const Text(appTitle),
        actions: [
          PopupMenuButton<void>(
            tooltip: 'Account',
            icon: const Icon(Ph.userCircle),
            itemBuilder: (_) => [
              PopupMenuItem(enabled: false, child: Text(user?.email ?? '')),
              PopupMenuItem(
                onTap: ref.read(authProvider.notifier).logout,
                child: const Text('Sign out'),
              ),
            ],
          ),
        ],
      ),
      body: Row(
        children: [
          if (showNavigation && wide)
            NavigationRail(
              selectedIndex: selected,
              onDestinationSelected: open,
              labelType: NavigationRailLabelType.all,
              destinations: [
                for (final s in _sections)
                  NavigationRailDestination(
                    icon: Icon(s.icon),
                    label: Text(s.label),
                  ),
              ],
            ),
          Expanded(child: child),
        ],
      ),
      bottomNavigationBar: showNavigation && !wide
          ? NavigationBar(
              selectedIndex: selected,
              onDestinationSelected: open,
              destinations: [
                for (final s in _sections)
                  NavigationDestination(icon: Icon(s.icon), label: s.label),
              ],
            )
          : null,
    );
  }
}
