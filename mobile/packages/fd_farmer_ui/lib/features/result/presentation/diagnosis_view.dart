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

// The prototype's confident result: the answer, then a card per section, each with a
// speaker that says it again (phase-1c Task 6).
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
      // supporting sections play when their speaker is tapped.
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
                const _TapLine(UiKeys.resultLikely),
                _TapLine(
                  problem.nameKey,
                  style: Theme.of(context).textTheme.headlineMedium,
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 8),
                BandPicture(
                  filled: bandDots(inference.band),
                  labelKey: bandKey(inference.band),
                ),
                if (result.diagnosis.lessCertain) ...[
                  const SizedBox(height: 8),
                  const _TapLine(
                    UiKeys.resultLessCertain,
                    textAlign: TextAlign.center,
                  ),
                ],
              ],
            ),
          ),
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
                for (final other in others) _TapLine(other.nameKey),
              ]),
            ),
          ],
          const SizedBox(height: FasolSize.gap),
          FasolCard(
            titleKey: UiKeys.resultTypicalSigns,
            speak: [UiKeys.resultTypicalSigns, ...problem.typicalSignsKeys],
            child: _Lines([
              for (final key in problem.typicalSignsKeys) _TapLine(key),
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
                    _TapLine(
                      other.nameKey,
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                  _TapLine(lookAlike.whyKey),
                ],
              ]),
            ),
          ],
          if (treatment != null) ...[
            const SizedBox(height: FasolSize.gap),
            FasolCard(
              titleKey: UiKeys.resultPlan,
              speak: [
                UiKeys.resultPlan,
                for (final step in treatment.steps) step.key,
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
                for (final key in treatment.doNotKeys) _TapLine(key),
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
                  for (final key in treatment.safetyKeys) _TapLine(key),
                ]),
              ),
            ],
          ],
          const SizedBox(height: FasolSize.pad),
          BigButton(
            key: const Key('ask-person'),
            textKey: UiKeys.resultAskPerson,
            icon: Icons.call,
            onPressed: () => askAPerson(ref),
          ),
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

// A spoken line that repeats itself when tapped, sized to the 48dp Android tap-target
// floor (P1c-8) on its own — several of these can share a card (typical signs, do-not,
// ruled-out, plan steps), so each needs its own compliant target, not just a merged one
// with its neighbours. The minimum height is given to an outer gesture box, with the
// text aligned inside it at its own natural size: growing the text's own render box
// instead (as fd_ui_kit's SpokenText.speakOnTap does, correctly, for its single-line,
// single-tap cards) would pad it with blank space that the contrast-guideline's colour
// sampling then reads as most of the line, failing contrast that the true glyph colour
// passes easily.
class _TapLine extends StatelessWidget {
  const _TapLine(this.textKey, {this.style, this.textAlign});

  final String textKey;
  final TextStyle? style;
  final TextAlign? textAlign;

  @override
  Widget build(BuildContext context) {
    final scope = SpokenScope.of(context);
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => scope.voice.say(scope.line(textKey)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: FasolSize.tap),
        child: Align(
          alignment: AlignmentDirectional.centerStart,
          child: SpokenText(textKey, style: style, textAlign: textAlign),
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
  Widget build(BuildContext context) {
    final c = FasolColors.of(context);
    return NumberedStep(
      number: number,
      // A gated purchase step waits for the field worker's confirmation (Phase 2).
      trailing: step.requiresWorkerConfirmation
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
            ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _TapLine(step.key),
          if (step.requiresWorkerConfirmation)
            _TapLine(
              UiKeys.resultAskWorkerFirst,
              style: Theme.of(
                context,
              ).textTheme.bodyLarge?.copyWith(color: c.warnText),
            ),
        ],
      ),
    );
  }
}
