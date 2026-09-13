import 'package:fd_domain/fd_domain.dart';
import 'package:test/test.dart';

final margin = EvidenceAsk(
  evidenceType: EvidenceType.lesionMargin,
  promptKey: 'ask.lesion_margin',
  exampleKey: 'photo.blb.2',
  between: {'bacterial_leaf_blight', 'brown_spot'},
);
final anotherLeaf = EvidenceAsk(
  evidenceType: EvidenceType.leafCloseup,
  promptKey: 'ask.leaf_closeup',
  exampleKey: 'photo.blb.1',
);

InferenceResult result(
  List<(String, double)> scores, {
  ConfidenceBand band = ConfidenceBand.fairlySure,
  AbstainReason? abstain,
}) => InferenceResult(
  modelVersion: 'placeholder-0.1.0',
  contentVersion: 'fixture-rice@0.1.0',
  candidates: [for (final (id, score) in scores) Candidate(id, score)],
  band: abstain != null ? ConfidenceBand.dontKnow : band,
  abstainReason: abstain,
  observedSigns: const [],
  evidenceCount: 1,
);

final lookAlike = result([
  ('bacterial_leaf_blight', 0.6),
  ('brown_spot', 0.3),
  ('tungro', 0.1),
]);

EvidencePolicy policy({
  List<EvidenceAsk>? asks,
  EvidenceAsk? defaultAsk,
  int cap = 3,
}) => EvidencePolicy(
  maxExtraAsks: cap,
  asks: asks ?? [margin],
  defaultAsk: defaultAsk,
  namedProblems: {'bacterial_leaf_blight', 'brown_spot', 'tungro'},
);

Matcher asksFor(EvidenceAsk ask) =>
    isA<AskFor>().having((a) => a.ask, 'ask', ask);

Matcher enough(EnoughReason reason) =>
    isA<EnoughEvidence>().having((e) => e.reason, 'reason', reason);

void main() {
  test('asks for the shot that separates the top two candidates', () {
    expect(
      policy().next(result: lookAlike, extraAsks: 0, stopped: false),
      asksFor(margin),
    );
  });

  test('the pair matches in either order', () {
    final flipped = result([
      ('brown_spot', 0.6),
      ('bacterial_leaf_blight', 0.3),
    ]);
    expect(
      policy().next(result: flipped, extraAsks: 0, stopped: false),
      asksFor(margin),
    );
  });

  test('a pair the pack has no ask for falls back to the default ask', () {
    final other = result([('tungro', 0.6), ('brown_spot', 0.3)]);
    expect(
      policy(
        defaultAsk: anotherLeaf,
      ).next(result: other, extraAsks: 0, stopped: false),
      asksFor(anotherLeaf),
    );
    expect(
      policy().next(result: other, extraAsks: 0, stopped: false),
      enough(EnoughReason.noAsk),
    );
  });

  test('"very sure" needs nothing more', () {
    final sure = result([
      ('bacterial_leaf_blight', 0.9),
      ('brown_spot', 0.05),
    ], band: ConfidenceBand.verySure);
    expect(
      policy().next(result: sure, extraAsks: 0, stopped: false),
      enough(EnoughReason.verySure),
    );
  });

  test('the cap ends the loop, and a pack may lower it', () {
    expect(
      policy().next(result: lookAlike, extraAsks: 3, stopped: false),
      enough(EnoughReason.capReached),
    );
    expect(
      policy(cap: 1).next(result: lookAlike, extraAsks: 1, stopped: false),
      enough(EnoughReason.capReached),
    );
  });

  test('the farmer stopping ends it', () {
    expect(
      policy().next(result: lookAlike, extraAsks: 0, stopped: true),
      enough(EnoughReason.stopped),
    );
  });

  test('out of scope never asks', () {
    final notRice = result([
      ('not_rice_leaf', 0.7),
      ('bacterial_leaf_blight', 0.1),
    ], abstain: AbstainReason.outOfScope);
    expect(
      policy(
        defaultAsk: anotherLeaf,
      ).next(result: notRice, extraAsks: 0, stopped: false),
      enough(EnoughReason.outOfScope),
    );
  });

  test('below the floor offers the default ask, or nothing', () {
    final unsure = result([
      ('bacterial_leaf_blight', 0.3),
      ('brown_spot', 0.28),
    ], abstain: AbstainReason.belowClassFloor);
    expect(
      policy(
        defaultAsk: anotherLeaf,
      ).next(result: unsure, extraAsks: 0, stopped: false),
      asksFor(anotherLeaf),
    );
    expect(
      policy().next(result: unsure, extraAsks: 0, stopped: false),
      enough(EnoughReason.noAsk),
    );
  });

  test('healthy, or a label the pack has no content for, asks nothing', () {
    for (final top in ['healthy', 'leaf_blast']) {
      expect(
        policy(defaultAsk: anotherLeaf).next(
          result: result([(top, 0.7), ('brown_spot', 0.2)]),
          extraAsks: 0,
          stopped: false,
        ),
        enough(EnoughReason.notANamedProblem),
        reason: top,
      );
    }
  });

  // Incidence follows only a named answer (phase-2b P2b-6), so the reason must say
  // "not named" even when the cap, a pack's cap of 0, or the farmer stopping ends it.
  test('healthy or an unknown label is "not named", even at the cap', () {
    final healthy = result([('healthy', 0.7), ('brown_spot', 0.2)]);
    final unknown = result([('leaf_blast', 0.7), ('brown_spot', 0.2)]);
    expect(
      policy(cap: 0).next(result: healthy, extraAsks: 0, stopped: false),
      enough(EnoughReason.notANamedProblem),
    );
    for (final top in [healthy, unknown]) {
      expect(
        policy().next(result: top, extraAsks: 3, stopped: false),
        enough(EnoughReason.notANamedProblem),
        reason: top.top.problemId,
      );
      expect(
        policy().next(result: top, extraAsks: 0, stopped: true),
        enough(EnoughReason.notANamedProblem),
        reason: top.top.problemId,
      );
    }
  });

  test('a named answer at the cap is still "cap reached"', () {
    expect(
      policy(cap: 0).next(result: lookAlike, extraAsks: 0, stopped: false),
      enough(EnoughReason.capReached),
    );
  });

  test('an ask names two problems, or none', () {
    expect(
      () => EvidenceAsk(
        evidenceType: EvidenceType.lesionMargin,
        promptKey: 'ask.lesion_margin',
        exampleKey: 'photo.blb.2',
        between: {'brown_spot'},
      ),
      throwsArgumentError,
    );
  });
}
