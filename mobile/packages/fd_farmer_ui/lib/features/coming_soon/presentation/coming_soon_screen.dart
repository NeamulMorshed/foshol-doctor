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
    body: Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SpokenText(
            titleKey,
            style: Theme.of(context).textTheme.headlineSmall,
          ),
          const SizedBox(height: 12),
          const SpokenText(UiKeys.comingSoon, speakOnTap: true),
        ],
      ),
    ),
  );
}
