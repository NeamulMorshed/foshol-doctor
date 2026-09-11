import 'package:fd_application/fd_application.dart';
import 'package:fd_domain/fd_domain.dart';
import 'package:fd_ui_kit/fd_ui_kit.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../src/app/ask_a_person.dart';
import '../../../src/app/providers.dart';
import '../../../src/app/ui_keys.dart';
import 'band.dart';
import 'other_answers.dart';
import 'result_notifier.dart';

// A candidate below this isn't worth naming as "it could also be" (flows §5.4).
const otherPossibilityFloor = 0.1;

class DiagnosisView extends ConsumerWidget {
  const DiagnosisView({super.key, required this.result, required this.problem});

  final ResultState result;
  final ProblemCopy problem;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final inference = result.diagnosis.result;
    final copy = result.copy;
    final treatment = result.treatment;
    final others = [
      for (final c in inference.candidates.skip(1))
        if (c.score >= otherPossibilityFloor &&
            copy.problem(c.problemId) != null)
          copy.problem(c.problemId)!,
    ].take(2).toList();
    final costKey = treatment == null
        ? null
        : treatment.needsPurchase
        ? UiKeys.resultCostPurchase
        : UiKeys.resultCostFree;

    return SpokenScreen(
      // The answer, the plan, the warning, when to act, the cost and the save. The
      // supporting sections play when tapped.
      lines: [
        UiKeys.resultLikely,
        problem.nameKey,
        bandKey(inference.band),
        if (result.diagnosis.lessCertain) UiKeys.resultLessCertain,
        if (treatment != null) ...[
          UiKeys.resultPlan,
          for (final step in treatment.steps) step.key,
          UiKeys.resultDoNot,
          ...treatment.doNotKeys,
          ?treatment.actWithinKey,
          ?costKey,
        ],
        UiKeys.resultSaved,
      ],
      body: ListView(
        children: [
          if (ref.watch(showTestModelMarkerProvider)) const TestModelMarker(),
          const SpokenText(UiKeys.resultLikely, speakOnTap: true),
          SpokenText(
            problem.nameKey,
            style: Theme.of(context).textTheme.headlineMedium,
            speakOnTap: true,
          ),
          const SizedBox(height: 8),
          BandPicture(
            filled: bandDots(inference.band),
            labelKey: bandKey(inference.band),
          ),
          if (result.diagnosis.lessCertain) ...[
            const SizedBox(height: 8),
            const SpokenText(UiKeys.resultLessCertain, speakOnTap: true),
          ],
          if (others.isNotEmpty)
            _Section(
              titleKey: UiKeys.resultAlsoMaybe,
              children: [
                for (final other in others)
                  SpokenText(other.nameKey, speakOnTap: true),
              ],
            ),
          _Section(
            titleKey: UiKeys.resultTypicalSigns,
            children: [
              for (final key in problem.typicalSignsKeys)
                SpokenText(key, speakOnTap: true),
            ],
          ),
          if (problem.lookAlikes.isNotEmpty)
            _Section(
              titleKey: UiKeys.resultRuledOut,
              children: [
                for (final lookAlike in problem.lookAlikes) ...[
                  if (copy.problem(lookAlike.problemId) case final other?)
                    SpokenText(
                      other.nameKey,
                      style: const TextStyle(fontWeight: FontWeight.bold),
                      speakOnTap: true,
                    ),
                  SpokenText(lookAlike.whyKey, speakOnTap: true),
                ],
              ],
            ),
          if (treatment != null) ...[
            _Section(
              titleKey: UiKeys.resultPlan,
              children: [
                for (final (i, step) in treatment.steps.indexed)
                  _StepRow(
                    number: i + 1,
                    step: step,
                    done: result.doneSteps.contains(step.key),
                    onDone: () =>
                        ref.read(resultProvider.notifier).markDone(step.key),
                  ),
              ],
            ),
            // Equal visual weight to the steps: the common wrong instinct, named (PRD §10.8).
            _Section(
              titleKey: UiKeys.resultDoNot,
              warning: true,
              children: [
                for (final key in treatment.doNotKeys)
                  SpokenText(key, speakOnTap: true),
              ],
            ),
            if (treatment.safetyKeys.isNotEmpty)
              _Section(
                titleKey: UiKeys.resultSafety,
                children: [
                  for (final key in treatment.safetyKeys)
                    SpokenText(key, speakOnTap: true),
                ],
              ),
            if (treatment.actWithinKey case final key?)
              _Section(
                icon: Icons.schedule,
                children: [SpokenText(key, speakOnTap: true)],
              ),
            _Section(
              icon: Icons.payments_outlined,
              children: [SpokenText(costKey!, speakOnTap: true)],
            ),
          ],
          const SizedBox(height: 16),
          BigButton(
            key: const Key('ask-person'),
            textKey: UiKeys.resultAskPerson,
            icon: Icons.call,
            onPressed: () => askAPerson(ref),
          ),
          const SizedBox(height: 16),
          const SavedLine(),
        ],
      ),
    );
  }
}

class _Section extends StatelessWidget {
  const _Section({
    this.titleKey,
    this.icon,
    this.warning = false,
    required this.children,
  });

  final String? titleKey;
  final IconData? icon;
  final bool warning;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Card(
      color: warning ? scheme.errorContainer : null,
      margin: const EdgeInsets.only(top: 12),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (icon != null) ...[Icon(icon), const SizedBox(width: 12)],
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 8,
                children: [
                  if (titleKey case final key?)
                    SpokenText(
                      key,
                      style: Theme.of(context).textTheme.titleMedium,
                      speakOnTap: true,
                    ),
                  ...children,
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _StepRow extends StatelessWidget {
  const _StepRow({
    required this.number,
    required this.step,
    required this.done,
    required this.onDone,
  });

  final int number;
  final TreatmentStep step;
  final bool done;
  final VoidCallback onDone;

  @override
  Widget build(BuildContext context) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      CircleAvatar(radius: 16, child: Text(banglaDigits(number))),
      const SizedBox(width: 12),
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SpokenText(step.key, speakOnTap: true),
            if (step.requiresWorkerConfirmation)
              const SpokenText(UiKeys.resultAskWorkerFirst, speakOnTap: true),
          ],
        ),
      ),
      // A gated purchase step waits for the field worker's confirmation (Phase 2).
      if (!step.requiresWorkerConfirmation)
        done
            ? Icon(Icons.check_circle, key: Key('done-mark-${step.key}'))
            : OutlinedButton(
                key: Key('done-${step.key}'),
                onPressed: onDone,
                child: const SpokenText(UiKeys.resultStepDone),
              ),
    ],
  );
}
