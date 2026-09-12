import 'package:fd_ui_kit/fd_ui_kit.dart';
import 'package:flutter/material.dart';

import '../../../src/app/ui_keys.dart';

// Labelled and spoken, never placeholder data (flows §15).
class ComingSoonScreen extends StatelessWidget {
  const ComingSoonScreen({super.key, required this.titleKey});

  final String titleKey;

  @override
  Widget build(BuildContext context) => SpokenScreen(
    lines: [titleKey, UiKeys.comingSoon],
    body: ListView(
      children: [
        FasolCard(
          tone: CardTone.alt,
          icon: Icons.hourglass_empty,
          titleKey: titleKey,
          speak: [titleKey, UiKeys.comingSoon],
          child: const SpokenText(UiKeys.comingSoon, speakOnTap: true),
        ),
      ],
    ),
  );
}
