import 'package:fd_ui_kit/fd_ui_kit.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../src/app/providers.dart';
import '../../../src/app/router.dart';
import '../../../src/app/ui_keys.dart';

// Diagnose: a photo, the default and the largest; or describing it without one (row 7;
// phase-2b decision P2b-9). Phase 2c adds the voice note here. A pack without describe
// rules has no describe path, so only the photo is offered.
class StartScreen extends ConsumerWidget {
  const StartScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final canDescribe = ref.watch(activeCopyProvider).describe != null;
    return SpokenScreen(
      lines: const [UiKeys.startQuestion],
      body: ListView(
        children: [
          FasolCard(
            speak: const [UiKeys.startQuestion],
            child: SpokenText(
              UiKeys.startQuestion,
              style: Theme.of(context).textTheme.titleLarge,
              speakOnTap: true,
            ),
          ),
          const SizedBox(height: FasolSize.actionGap),
          BigButton(
            key: const Key('start-photo'),
            textKey: UiKeys.startPhoto,
            icon: Icons.photo_camera,
            onPressed: () => context.pushReplacement(Routes.capture),
          ),
          if (canDescribe) ...[
            const SizedBox(height: FasolSize.gap),
            BigButton(
              key: const Key('start-describe'),
              textKey: UiKeys.startDescribe,
              icon: Icons.list_alt,
              primary: false,
              onPressed: () => context.pushReplacement(Routes.describe),
            ),
          ],
        ],
      ),
    );
  }
}
