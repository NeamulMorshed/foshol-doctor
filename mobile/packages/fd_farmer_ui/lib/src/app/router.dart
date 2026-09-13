import 'package:fd_domain/fd_domain.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../features/capture/presentation/captured_photo.dart';
import '../../features/capture/presentation/capture_screen.dart';
import '../../features/capture/presentation/quality_screen.dart';
import '../../features/coming_soon/presentation/coming_soon_screen.dart';
import '../../features/diagnose/presentation/diagnose_screen.dart';
import '../../features/disease/presentation/disease_screen.dart';
import '../../features/disease/presentation/which_disease_screen.dart';
import '../../features/describe/presentation/describe_screen.dart';
import '../../features/dispute/presentation/dispute_screen.dart';
import '../../features/evidence/presentation/provisional_screen.dart';
import '../../features/first_run/presentation/first_run_screen.dart';
import '../../features/follow_up/presentation/follow_up_screen.dart';
import '../../features/gallery/presentation/gallery_screen.dart';
import '../../features/help/presentation/help_screen.dart';
import '../../features/home/presentation/home_screen.dart';
import '../../features/incidence/presentation/incidence_screen.dart';
import '../../features/me/presentation/me_screen.dart';
import '../../features/result/presentation/other_answers.dart';
import '../../features/result/presentation/result_screen.dart';
import '../../features/shell/presentation/app_shell.dart';
import '../../features/start/presentation/start_screen.dart';
import 'providers.dart';
import 'ui_keys.dart';

abstract final class Routes {
  static const home = '/home';
  static const gallery = '/gallery';
  static const meKhata = '/me/khata';
  static const help = '/help';
  static const me = '/me';
  static const capture = '/capture';
  static const quality = '/capture/quality';
  static const diagnose = '/diagnose';
  static const result = '/result';
  static const provisional = '/provisional';
  static const incidence = '/incidence';
  static const firstRun = '/first-run';
  static const which = '/which';
  static const dispute = '/dispute';
  static const otherCrop = '/other-crop';
  static const start = '/start';
  static const describe = '/describe';

  static String disease(String problemId) => '/disease/$problemId';

  static String followUp(CaseId caseId) => '/follow-up/$caseId';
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
                path: Routes.gallery,
                builder: (_, _) => const GalleryScreen(),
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
                builder: (_, _) => const MeScreen(),
                routes: [
                  GoRoute(
                    path: 'khata',
                    builder: (_, _) =>
                        const ComingSoonScreen(titleKey: UiKeys.khataIntro),
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
      GoRoute(
        path: Routes.capture,
        builder: (_, state) =>
            CaptureScreen(request: state.extra as CaptureRequest?),
      ),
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
      GoRoute(path: Routes.result, builder: (_, _) => const ResultScreen()),
      GoRoute(
        path: Routes.provisional,
        builder: (_, state) =>
            ProvisionalScreen(ask: state.extra! as EvidenceAsk),
      ),
      GoRoute(
        path: Routes.incidence,
        builder: (_, _) => const IncidenceScreen(),
      ),
      GoRoute(
        path: '/disease/:problemId',
        builder: (_, state) =>
            DiseaseScreen(problemId: state.pathParameters['problemId']!),
      ),
      GoRoute(
        path: Routes.which,
        builder: (_, state) =>
            WhichDiseaseScreen(problemIds: state.extra! as List<String>),
      ),
      GoRoute(path: Routes.dispute, builder: (_, _) => const DisputeScreen()),
      GoRoute(
        path: Routes.otherCrop,
        builder: (_, _) => const OtherCropScreen(),
      ),
      GoRoute(path: Routes.start, builder: (_, _) => const StartScreen()),
      // The extra, when set, is the case a "no change" follow-up is checking again.
      GoRoute(
        path: Routes.describe,
        builder: (_, state) =>
            DescribeScreen(followsCaseId: state.extra as CaseId?),
      ),
      GoRoute(
        path: '/follow-up/:caseId',
        builder: (_, state) =>
            FollowUpScreen(caseId: CaseId(state.pathParameters['caseId']!)),
      ),
    ],
  );
  ref.onDispose(() {
    router.dispose();
    refresh.dispose();
  });
  return router;
});
