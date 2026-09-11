import 'package:fd_ui_kit/fd_ui_kit.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../src/app/router.dart';
import '../../../src/app/ui_keys.dart';
import '../../shell/presentation/sync_status_badge.dart';

// Home answers "is there anything I need to do now, and if not, how do I start?"
// (flows §4). Phase 1 is its empty state; Phase 3 adds the ranked cards.
class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) => SpokenScreen(
    lines: const [UiKeys.homeAllClear, UiKeys.homeTip],
    actions: const [SyncStatusBadge()],
    body: ListView(
      children: [
        BigButton(
          key: const Key('diagnose-now'),
          textKey: UiKeys.homeDiagnoseNow,
          icon: Icons.photo_camera,
          onPressed: () => context.push(Routes.capture),
        ),
        const SizedBox(height: 24),
        const Card(
          child: Padding(
            padding: EdgeInsets.all(16),
            child: SpokenText(UiKeys.homeAllClear, speakOnTap: true),
          ),
        ),
        const Card(
          child: Padding(
            padding: EdgeInsets.all(16),
            child: Row(
              children: [
                Icon(Icons.lightbulb_outline),
                SizedBox(width: 12),
                Expanded(child: SpokenText(UiKeys.homeTip, speakOnTap: true)),
              ],
            ),
          ),
        ),
      ],
    ),
  );
}
