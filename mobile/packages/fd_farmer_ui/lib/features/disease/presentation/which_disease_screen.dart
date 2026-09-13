import 'package:fd_ui_kit/fd_ui_kit.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../src/app/providers.dart';
import '../../../src/app/router.dart';
import '../../../src/app/ui_keys.dart';

// The marks point to more than one disease equally (amendment-04 G3): the farmer picks.
// Only the tied diseases are listed, first-marked first, and their names are spoken.
class WhichDiseaseScreen extends ConsumerWidget {
  const WhichDiseaseScreen({super.key, required this.problemIds});

  final List<String> problemIds;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final copy = ref.watch(activeCopyProvider);
    final problems = [for (final id in problemIds) ?copy.problem(id)];
    return SpokenScreen(
      lines: [UiKeys.galleryWhich, for (final p in problems) p.nameKey],
      body: ListView(
        children: [
          FasolCard(
            icon: Icons.help_outline,
            speak: const [UiKeys.galleryWhich],
            child: SpokenText(
              UiKeys.galleryWhich,
              style: Theme.of(context).textTheme.headlineSmall,
              speakOnTap: true,
            ),
          ),
          const SizedBox(height: FasolSize.gap),
          for (final problem in problems)
            ChoiceTile(
              key: Key('which-${problem.problemId}'),
              textKey: problem.nameKey,
              icon: Icons.eco_outlined,
              onTap: () => context.push(Routes.disease(problem.problemId)),
            ),
        ],
      ),
    );
  }
}
