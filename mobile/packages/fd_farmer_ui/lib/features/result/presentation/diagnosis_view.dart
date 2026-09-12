import 'package:fd_application/fd_application.dart';
import 'package:fd_domain/fd_domain.dart';
import 'package:fd_ui_kit/fd_ui_kit.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../src/app/ask_a_person.dart';
import '../../../src/app/providers.dart';
import '../../../src/app/router.dart';
import '../../../src/app/ui_keys.dart';
import 'band.dart';
import 'other_answers.dart';
import 'result_notifier.dart';

// A candidate below this isn't worth naming as "it could also be" (flows §5.4).
const otherPossibilityFloor = 0.1;

// The prototype's confident result: the answer, then a card per section, each with a
// speaker that says it again (phase-1c Task 6).
class DiagnosisView extends ConsumerWidget {
  const DiagnosisView({super.key, required this.result, required this.problem});

  final ResultState result;
  final ProblemCopy problem;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final inference = result.diagnosis.result;
    final described = DescribeScorer.isDescribed(inference);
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
      // supporting sections play when their speaker is tapped.
      lines: [
        UiKeys.resultLikely,
        problem.nameKey,
        bandKey(inference.band),
        if (described) UiKeys.describeLowerCeiling,
        if (result.diagnosis.lessCertain) UiKeys.resultLessCertain,
        if (result.provisional) UiKeys.resultProvisional,
        if (result.incidence case final incidence?) ...[
          if (!incidence.skipped) UiKeys.incidenceSentence(incidence),
          UiKeys.urgency(incidence.urgency),
        ],
        if (treatment != null) ...[
          UiKeys.resultPlan,
          for (final step in treatment.steps) step.key,
          UiKeys.resultDoNot,
          ...treatment.doNotKeys,
          ?treatment.actWithinKey,
          ?costKey,
        ],
        if (result.offerReminders) UiKeys.followUpWillRemind,
        UiKeys.resultSaved,
      ],
      body: ListView(
        children: [
          if (ref.watch(showTestModelMarkerProvider)) ...[
            const TestModelMarker(),
            const SizedBox(height: FasolSize.gap),
          ],
          FasolCard(
            speak: [
              UiKeys.resultLikely,
              problem.nameKey,
              bandKey(inference.band),
            ],
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const SpokenText(
                  UiKeys.resultLikely,
                  textAlign: TextAlign.center,
                  speakOnTap: true,
                ),
                SpokenText(
                  problem.nameKey,
                  style: Theme.of(context).textTheme.headlineMedium,
                  textAlign: TextAlign.center,
                  speakOnTap: true,
                ),
                const SizedBox(height: 8),
                BandPicture(
                  filled: bandDots(inference.band),
                  labelKey: bandKey(inference.band),
                ),
                if (described) ...[
                  const SizedBox(height: 8),
                  const SpokenText(
                    UiKeys.describeLowerCeiling,
                    textAlign: TextAlign.center,
                    speakOnTap: true,
                  ),
                ],
                if (result.diagnosis.lessCertain) ...[
                  const SizedBox(height: 8),
                  const SpokenText(
                    UiKeys.resultLessCertain,
                    textAlign: TextAlign.center,
                    speakOnTap: true,
                  ),
                ],
                if (result.provisional) ...[
                  const SizedBox(height: 8),
                  const SpokenText(
                    UiKeys.resultProvisional,
                    textAlign: TextAlign.center,
                    speakOnTap: true,
                  ),
                ],
              ],
            ),
          ),
          if (described) ...[
            const SizedBox(height: FasolSize.gap),
            BigButton(
              key: const Key('ask-person'),
              textKey: UiKeys.resultAskPerson,
              icon: Icons.call,
              onPressed: () => askAPerson(ref),
            ),
          ],
          if (others.isNotEmpty) ...[
            const SizedBox(height: FasolSize.gap),
            FasolCard(
              tone: CardTone.alt,
              titleKey: UiKeys.resultAlsoMaybe,
              speak: [
                UiKeys.resultAlsoMaybe,
                for (final other in others) other.nameKey,
              ],
              child: _Lines([
                for (final other in others)
                  SpokenText(other.nameKey, speakOnTap: true),
              ]),
            ),
          ],
          if (result.incidence case final incidence?) ...[
            const SizedBox(height: FasolSize.gap),
            FasolCard(
              key: const Key('widespread'),
              titleKey: UiKeys.resultWidespread,
              speak: [
                UiKeys.resultWidespread,
                if (!incidence.skipped) UiKeys.incidenceSentence(incidence),
                UiKeys.urgency(incidence.urgency),
              ],
              child: _Lines([
                if (!incidence.skipped)
                  SpokenText(
                    UiKeys.incidenceSentence(incidence),
                    speakOnTap: true,
                  ),
                StatusPill(
                  textKey: UiKeys.urgency(incidence.urgency),
                  icon: Icons.trending_up,
                  tone: incidence.urgency == Urgency.spreading
                      ? PillTone.warn
                      : PillTone.gold,
                  speakOnTap: true,
                ),
              ]),
            ),
          ],
          const SizedBox(height: FasolSize.gap),
          FasolCard(
            titleKey: UiKeys.resultTypicalSigns,
            speak: [UiKeys.resultTypicalSigns, ...problem.typicalSignsKeys],
            child: _Lines([
              for (final key in problem.typicalSignsKeys)
                SpokenText(key, speakOnTap: true),
            ]),
          ),
          if (problem.lookAlikes.isNotEmpty) ...[
            const SizedBox(height: FasolSize.gap),
            FasolCard(
              titleKey: UiKeys.resultRuledOut,
              speak: [
                UiKeys.resultRuledOut,
                for (final lookAlike in problem.lookAlikes) lookAlike.whyKey,
              ],
              child: _Lines([
                for (final lookAlike in problem.lookAlikes) ...[
                  if (copy.problem(lookAlike.problemId) case final other?)
                    SpokenText(
                      other.nameKey,
                      style: const TextStyle(fontWeight: FontWeight.w600),
                      speakOnTap: true,
                    ),
                  SpokenText(lookAlike.whyKey, speakOnTap: true),
                ],
              ]),
            ),
          ],
          if (treatment != null) ...[
            const SizedBox(height: FasolSize.gap),
            FasolCard(
              titleKey: UiKeys.resultPlan,
              // In the order the card shows it: when to act, the steps, the cost.
              speak: [
                UiKeys.resultPlan,
                if (treatment.actWithinKey case final k?) k,
                for (final step in treatment.steps) step.key,
                costKey!,
              ],
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: FasolSize.gap,
                children: [
                  if (treatment.actWithinKey case final key?)
                    StatusPill(
                      textKey: key,
                      icon: Icons.schedule,
                      tone: PillTone.warn,
                      speakOnTap: true,
                    ),
                  for (final (i, step) in treatment.steps.indexed)
                    _StepRow(
                      number: i + 1,
                      step: step,
                      done: result.doneSteps.contains(step.key),
                      onDone: () =>
                          ref.read(resultProvider.notifier).markDone(step.key),
                    ),
                  StatusPill(
                    textKey: costKey!,
                    icon: Icons.payments_outlined,
                    tone: treatment.needsPurchase
                        ? PillTone.gold
                        : PillTone.accent,
                    speakOnTap: true,
                  ),
                ],
              ),
            ),
            // Equal visual weight to the steps: the common wrong instinct, named
            // (PRD §10.8).
            const SizedBox(height: FasolSize.gap),
            FasolCard(
              tone: CardTone.warn,
              icon: Icons.block,
              titleKey: UiKeys.resultDoNot,
              speak: [UiKeys.resultDoNot, ...treatment.doNotKeys],
              child: _Lines([
                for (final key in treatment.doNotKeys)
                  SpokenText(key, speakOnTap: true),
              ]),
            ),
            if (treatment.safetyKeys.isNotEmpty) ...[
              const SizedBox(height: FasolSize.gap),
              FasolCard(
                tone: CardTone.gold,
                icon: Icons.health_and_safety_outlined,
                titleKey: UiKeys.resultSafety,
                speak: [UiKeys.resultSafety, ...treatment.safetyKeys],
                child: _Lines([
                  for (final key in treatment.safetyKeys)
                    SpokenText(key, speakOnTap: true),
                ]),
              ),
            ],
          ],
          const SizedBox(height: FasolSize.pad),
          if (!described)
            BigButton(
              key: const Key('ask-person'),
              textKey: UiKeys.resultAskPerson,
              icon: Icons.call,
              onPressed: () => askAPerson(ref),
            ),
          const SizedBox(height: FasolSize.gap),
          BigButton(
            key: const Key('not-right'),
            textKey: UiKeys.resultNotRight,
            icon: Icons.feedback_outlined,
            primary: false,
            onPressed: () async {
              if (await ref.read(resultProvider.notifier).dispute() &&
                  context.mounted) {
                context.push(Routes.dispute);
              }
            },
          ),
          if (result.remindCardOpen) ...[
            const SizedBox(height: FasolSize.pad),
            FasolCard(
              key: const Key('remind-card'),
              tone: CardTone.alt,
              icon: Icons.notifications_active_outlined,
              speak: const [UiKeys.followUpWillRemind],
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: FasolSize.gap,
                children: [
                  const SpokenText(UiKeys.followUpWillRemind, speakOnTap: true),
                  BigButton(
                    key: const Key('remind-allow'),
                    textKey: UiKeys.allow,
                    icon: Icons.notifications_active,
                    onPressed: () =>
                        ref.read(resultProvider.notifier).allowReminders(),
                  ),
                  BigButton(
                    key: const Key('remind-not-now'),
                    textKey: UiKeys.notNow,
                    icon: Icons.notifications_off_outlined,
                    primary: false,
                    onPressed: () => ref.read(resultProvider.notifier).notNow(),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: FasolSize.pad),
          const SavedLine(),
        ],
      ),
    );
  }
}

// A card's body: its lines, stacked.
class _Lines extends StatelessWidget {
  const _Lines(this.children);

  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.start,
    spacing: 6,
    children: children,
  );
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
  Widget build(BuildContext context) {
    final c = FasolColors.of(context);
    // A gated purchase step waits for the field worker's confirmation (Phase 2).
    final doneControl = step.requiresWorkerConfirmation
        ? null
        : done
        ? Icon(
            Icons.check_circle,
            key: Key('done-mark-${step.key}'),
            color: c.accent,
            size: 32,
          )
        : OutlinedButton(
            key: Key('done-${step.key}'),
            onPressed: onDone,
            child: const SpokenText(UiKeys.resultStepDone),
          );
    return NumberedStep(
      number: number,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SpokenText(step.key, speakOnTap: true),
          if (step.requiresWorkerConfirmation)
            SpokenText(
              UiKeys.resultAskWorkerFirst,
              style: Theme.of(
                context,
              ).textTheme.bodyMedium?.copyWith(color: c.warnText),
              speakOnTap: true,
            ),
          // Under the step text, not beside it: a beside placement let a long
          // "done" label squeeze the step's Expanded text down to one glyph per
          // line on a narrow phone (ruling R15).
          if (doneControl != null) ...[
            const SizedBox(height: 8),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: doneControl,
            ),
          ],
        ],
      ),
    );
  }
}
