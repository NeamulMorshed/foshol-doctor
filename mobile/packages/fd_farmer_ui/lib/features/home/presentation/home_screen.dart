import 'package:fd_ui_kit/fd_ui_kit.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../src/app/router.dart';
import '../../../src/app/ui_keys.dart';
import '../../shell/presentation/sync_status_badge.dart';

// Home answers "is there anything I need to do now, and if not, how do I start?"
// (flows §4). Phase 1 is its empty state: a spoken sentence, one tip, and Diagnose
// (IA §3.3). Phase 3 adds the ranked cards above the button.
class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) => SpokenScreen(
    lines: const [UiKeys.homeAllClear, UiKeys.homeTip],
    actions: const [SyncStatusBadge()],
    body: ListView(
      children: [
        FasolCard(
          tone: CardTone.accent,
          icon: Icons.check_circle_outline,
          speak: const [UiKeys.homeAllClear],
          child: SpokenText(
            UiKeys.homeAllClear,
            style: Theme.of(context).textTheme.titleMedium,
            speakOnTap: true,
          ),
        ),
        const SizedBox(height: FasolSize.gap),
        const FasolCard(
          tone: CardTone.alt,
          icon: Icons.lightbulb_outline,
          speak: [UiKeys.homeTip],
          child: SpokenText(UiKeys.homeTip, speakOnTap: true),
        ),
        const SizedBox(height: 20),
        BigButton(
          key: const Key('diagnose-now'),
          textKey: UiKeys.homeDiagnoseNow,
          icon: Icons.photo_camera,
          onPressed: () => context.push(Routes.capture),
        ),
      ],
    ),
  );
}
