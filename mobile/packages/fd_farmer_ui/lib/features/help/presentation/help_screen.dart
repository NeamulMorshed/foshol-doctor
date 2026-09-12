import 'package:fd_ui_kit/fd_ui_kit.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../src/app/ask_a_person.dart';
import '../../../src/app/providers.dart';
import '../../../src/app/ui_keys.dart';

class HelpScreen extends ConsumerWidget {
  const HelpScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final hasNumber = ref.watch(activeCopyProvider).callCentre != null;
    return SpokenScreen(
      lines: const [UiKeys.helpIntro],
      body: ListView(
        children: [
          const FasolCard(
            icon: Icons.support_agent,
            speak: [UiKeys.helpIntro],
            child: SpokenText(UiKeys.helpIntro, speakOnTap: true),
          ),
          const SizedBox(height: 20),
          if (hasNumber)
            BigButton(
              key: const Key('call-centre'),
              textKey: UiKeys.helpCallCentre,
              icon: Icons.call,
              onPressed: () => askAPerson(ref),
            ),
        ],
      ),
    );
  }
}
