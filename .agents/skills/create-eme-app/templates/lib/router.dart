import 'package:eme_app_sdk/eme_app_sdk.dart' show authProvider;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'features/auth/login_page.dart';
import 'features/home/home_page.dart';
import 'features/shell/app_shell.dart';

/// Where a signed-in user starts.
const homePath = '/home';

/// Pages behind the login are routes of the [ShellRoute]. The redirect sends
/// signed-out users to the login and brings them back to the page they wanted.
final routerProvider = Provider<GoRouter>((ref) {
  final refresh = ValueNotifier(0);
  ref.listen(authProvider, (_, _) => refresh.value++);
  ref.onDispose(refresh.dispose);

  return GoRouter(
    initialLocation: homePath,
    refreshListenable: refresh,
    redirect: (context, state) {
      const gates = {'/', '/splash', '/login'};
      final auth = ref.read(authProvider);
      final here = state.matchedLocation;
      final from = gates.contains(here)
          ? state.uri.queryParameters['from']
          : state.uri.toString();

      String? gate(String path) => here == path
          ? null
          : Uri(
              path: path,
              queryParameters: from == null ? null : {'from': from},
            ).toString();

      if (auth.isRestoring) return gate('/splash');
      if (!auth.isAuthenticated) return gate('/login');
      if (!gates.contains(here)) return null;
      return from != null && from.startsWith('/') ? from : homePath;
    },
    routes: [
      GoRoute(path: '/splash', builder: (_, _) => const _Splash()),
      GoRoute(path: '/login', builder: (_, _) => const LoginPage()),
      ShellRoute(
        builder: (_, state, child) =>
            AppShell(location: state.matchedLocation, child: child),
        routes: [
          GoRoute(
            path: homePath,
            pageBuilder: (_, _) => const NoTransitionPage(child: HomePage()),
          ),
        ],
      ),
    ],
  );
});

class _Splash extends StatelessWidget {
  const _Splash();

  @override
  Widget build(BuildContext context) =>
      const Scaffold(body: Center(child: CircularProgressIndicator()));
}
