import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../features/capture/presentation/captured_photo.dart';
import '../../features/capture/presentation/capture_screen.dart';
import '../../features/capture/presentation/quality_screen.dart';
import '../../features/coming_soon/presentation/coming_soon_screen.dart';
import '../../features/diagnose/presentation/diagnose_screen.dart';
import '../../features/first_run/presentation/first_run_screen.dart';
import '../../features/help/presentation/help_screen.dart';
import '../../features/home/presentation/home_screen.dart';
import '../../features/shell/presentation/app_shell.dart';
import 'providers.dart';
import 'ui_keys.dart';

abstract final class Routes {
  static const home = '/home';
  static const khata = '/khata';
  static const help = '/help';
  static const me = '/me';
  static const capture = '/capture';
  static const quality = '/capture/quality';
  static const diagnose = '/diagnose';
  static const result = '/result';
  static const firstRun = '/first-run';
}

final routerProvider = Provider<GoRouter>((ref) {
  // Re-run the redirect when first run finishes.
  final refresh = ValueNotifier(0);
  ref.listen(activeProfileProvider, (_, _) => refresh.value++);
  final router = GoRouter(
    initialLocation: Routes.home,
    refreshListenable: refresh,
    redirect: (_, state) {
      final inFirstRun = state.matchedLocation == Routes.firstRun;
      final hasProfile = ref.read(activeProfileProvider) != null;
      return !hasProfile && !inFirstRun ? Routes.firstRun : null;
    },
    routes: [
      GoRoute(path: Routes.firstRun, builder: (_, _) => const FirstRunScreen()),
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
      GoRoute(path: Routes.capture, builder: (_, _) => const CaptureScreen()),
      GoRoute(
        path: Routes.quality,
        builder: (_, state) =>
            QualityScreen(photo: state.extra! as CapturedPhoto),
      ),
      GoRoute(
        path: Routes.diagnose,
        builder: (_, state) =>
            DiagnoseScreen(photo: state.extra! as CapturedPhoto),
      ),
      // Task 10 replaces this with the result screen.
      GoRoute(
        path: Routes.result,
        builder: (_, _) =>
            const ComingSoonScreen(titleKey: UiKeys.resultLikely),
      ),
    ],
  );
  ref.onDispose(() {
    router.dispose();
    refresh.dispose();
  });
  return router;
});
