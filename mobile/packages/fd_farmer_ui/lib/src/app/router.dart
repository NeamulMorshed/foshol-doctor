import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../features/coming_soon/presentation/coming_soon_screen.dart';
import '../../features/help/presentation/help_screen.dart';
import '../../features/home/presentation/home_screen.dart';
import '../../features/shell/presentation/app_shell.dart';
import 'ui_keys.dart';

abstract final class Routes {
  static const home = '/home';
  static const khata = '/khata';
  static const help = '/help';
  static const me = '/me';
  static const capture = '/capture';
}

final routerProvider = Provider<GoRouter>((ref) {
  final router = GoRouter(
    initialLocation: Routes.home,
    routes: [
      StatefulShellRoute.indexedStack(
        builder: (_, _, shell) => AppShell(shell: shell),
        branches: [
          StatefulShellBranch(
            routes: [
              GoRoute(path: Routes.home, builder: (_, _) => const HomeScreen()),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: Routes.khata,
                builder: (_, _) =>
                    const ComingSoonScreen(titleKey: UiKeys.navKhata),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(path: Routes.help, builder: (_, _) => const HelpScreen()),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: Routes.me,
                builder: (_, _) =>
                    const ComingSoonScreen(titleKey: UiKeys.navMe),
              ),
            ],
          ),
        ],
      ),
      // Task 8 replaces this with guided capture.
      GoRoute(
        path: Routes.capture,
        builder: (_, _) => const ComingSoonScreen(titleKey: UiKeys.navDiagnose),
      ),
    ],
  );
  ref.onDispose(router.dispose);
  return router;
});
