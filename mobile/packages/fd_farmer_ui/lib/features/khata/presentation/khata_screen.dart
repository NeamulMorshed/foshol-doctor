import 'package:fd_ui_kit/fd_ui_kit.dart';
import 'package:flutter/material.dart';

import '../../../src/app/ui_keys.dart';

// Khata is every diagnosis, automatically (amendment-04 G1 reversed 2026-09-13). This is
// a placeholder: K4 replaces the body with the real case-history list.
class KhataScreen extends StatelessWidget {
  const KhataScreen({super.key});

  @override
  Widget build(BuildContext context) => SpokenScreen(
    lines: const [UiKeys.khataIntro],
    body: ListView(
      children: const [
        FasolCard(
          tone: CardTone.alt,
          icon: Icons.menu_book_outlined,
          speak: [UiKeys.khataEmpty],
          child: SpokenText(UiKeys.khataEmpty, speakOnTap: true),
        ),
      ],
    ),
  );
}
