import 'package:fd_ui_kit/fd_ui_kit.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../src/app/ask_a_person.dart';
import '../../../src/app/providers.dart';
import '../../../src/app/router.dart';
import '../../../src/app/ui_keys.dart';

// "I'm not sure what this is." No ranked list below the floor: a hedged wrong answer
// is still a wrong answer (flows §5.9).
class NotSureView extends ConsumerWidget {
  const NotSureView({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) => SpokenScreen(
    lines: const [UiKeys.resultNotSure, UiKeys.resultSaved],
    body: ListView(
      children: [
        if (ref.watch(showTestModelMarkerProvider)) const TestModelMarker(),
        const BandPicture(filled: 0, labelKey: UiKeys.bandDontKnow),
        const SizedBox(height: 16),
        SpokenText(
          UiKeys.resultNotSure,
          style: Theme.of(context).textTheme.headlineSmall,
          speakOnTap: true,
        ),
        const SizedBox(height: 24),
        BigButton(
          key: const Key('ask-person'),
          textKey: UiKeys.resultAskPerson,
          icon: Icons.call,
          onPressed: () => askAPerson(ref),
        ),
        const SizedBox(height: 12),
        BigButton(
          key: const Key('try-again'),
          textKey: UiKeys.resultTryAgain,
          icon: Icons.photo_camera,
          primary: false,
          onPressed: () => context.pushReplacement(Routes.capture),
        ),
        const SizedBox(height: 16),
        const SavedLine(),
      ],
    ),
  );
}

// "This doesn't look like a rice leaf." Never guess (flows §5.10).
class NotRiceView extends ConsumerWidget {
  const NotRiceView({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) => SpokenScreen(
    lines: const [UiKeys.resultNotRice],
    body: ListView(
      children: [
        if (ref.watch(showTestModelMarkerProvider)) const TestModelMarker(),
        SpokenText(
          UiKeys.resultNotRice,
          style: Theme.of(context).textTheme.headlineSmall,
          speakOnTap: true,
        ),
        const SizedBox(height: 24),
        BigButton(
          key: const Key('try-again'),
          textKey: UiKeys.resultTryAgain,
          icon: Icons.photo_camera,
          onPressed: () => context.pushReplacement(Routes.capture),
        ),
        const SizedBox(height: 12),
        BigButton(
          key: const Key('ask-person'),
          textKey: UiKeys.resultAskPerson,
          icon: Icons.call,
          primary: false,
          onPressed: () => askAPerson(ref),
        ),
      ],
    ),
  );
}

class HealthyView extends ConsumerWidget {
  const HealthyView({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) => SpokenScreen(
    lines: const [UiKeys.resultHealthy, UiKeys.resultSaved],
    body: ListView(
      children: [
        if (ref.watch(showTestModelMarkerProvider)) const TestModelMarker(),
        const Icon(Icons.eco_outlined, size: 72),
        SpokenText(
          UiKeys.resultHealthy,
          style: Theme.of(context).textTheme.headlineSmall,
          textAlign: TextAlign.center,
          speakOnTap: true,
        ),
        const SizedBox(height: 24),
        BigButton(
          key: const Key('ask-person'),
          textKey: UiKeys.resultAskPerson,
          icon: Icons.call,
          primary: false,
          onPressed: () => askAPerson(ref),
        ),
        const SizedBox(height: 12),
        BigButton(
          key: const Key('go-home'),
          textKey: UiKeys.goHome,
          icon: Icons.home_outlined,
          onPressed: () => context.go(Routes.home),
        ),
        const SizedBox(height: 16),
        const SavedLine(),
      ],
    ),
  );
}

class TestModelMarker extends StatelessWidget {
  const TestModelMarker({super.key});

  @override
  Widget build(BuildContext context) => Card(
    color: Theme.of(context).colorScheme.tertiaryContainer,
    child: const Padding(
      padding: EdgeInsets.all(12),
      child: Row(
        children: [
          Icon(Icons.science_outlined),
          SizedBox(width: 8),
          Expanded(child: SpokenText(UiKeys.testModel)),
        ],
      ),
    ),
  );
}

// "Written in your field's khata" (PRD §10.7, part 12): quiet, at the bottom.
class SavedLine extends StatelessWidget {
  const SavedLine({super.key});

  @override
  Widget build(BuildContext context) => const Row(
    children: [
      Icon(Icons.check_circle_outline),
      SizedBox(width: 8),
      Expanded(child: SpokenText(UiKeys.resultSaved, speakOnTap: true)),
    ],
  );
}
