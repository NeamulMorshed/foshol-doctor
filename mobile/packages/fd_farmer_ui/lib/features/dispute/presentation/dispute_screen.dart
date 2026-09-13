import 'package:fd_ui_kit/fd_ui_kit.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../src/app/ask_a_person.dart';
import '../../../src/app/router.dart';
import '../../../src/app/ui_keys.dart';

// After "এটা ঠিক না": the objection is noted, and a person is offered now (plan §2.1;
// phase-2b decision P2b-10). Nothing here says it was sent: Phase 2c routes disputes.
class DisputeScreen extends ConsumerWidget {
  const DisputeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) => SpokenScreen(
    lines: const [UiKeys.disputeNoted],
    body: ListView(
      children: [
        const FasolCard(
          icon: Icons.edit_note,
          speak: [UiKeys.disputeNoted],
          child: SpokenText(UiKeys.disputeNoted, speakOnTap: true),
        ),
        const SizedBox(height: FasolSize.actionGap),
        BigButton(
          key: const Key('ask-person'),
          textKey: UiKeys.resultAskPerson,
          icon: Icons.call,
          onPressed: () => askAPerson(ref),
        ),
        const SizedBox(height: FasolSize.gap),
        BigButton(
          key: const Key('new-photo'),
          textKey: UiKeys.disputeNewPhoto,
          icon: Icons.photo_camera,
          primary: false,
          onPressed: () => context.pushReplacement(Routes.capture),
        ),
        const SizedBox(height: FasolSize.gap),
        BigButton(
          key: const Key('describe-instead'),
          textKey: UiKeys.startDescribe,
          icon: Icons.list_alt,
          primary: false,
          onPressed: () => context.pushReplacement(Routes.describe),
        ),
        const SizedBox(height: FasolSize.gap),
        BigButton(
          key: const Key('go-home'),
          textKey: UiKeys.goHome,
          icon: Icons.home_outlined,
          primary: false,
          onPressed: () => context.go(Routes.home),
        ),
      ],
    ),
  );
}
