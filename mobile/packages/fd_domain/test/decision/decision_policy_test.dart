import 'dart:convert';
import 'dart:io';

import 'package:fd_domain/fd_domain.dart';
import 'package:test/test.dart';

const _calibration = Calibration(
  temperature: 1,
  defaultFloor: 0.5,
  verySureAt: 0.85,
  fairlySureAt: 0.65,
);

const confident = {
  'bacterial_leaf_blight': 0.9,
  'brown_spot': 0.05,
  'tungro': 0.03,
  'healthy': 0.01,
  'not_rice_leaf': 0.01,
};
const lookalike = {
  'bacterial_leaf_blight': 0.4,
  'brown_spot': 0.35,
  'tungro': 0.15,
  'healthy': 0.05,
  'not_rice_leaf': 0.05,
};
const notRice = {
  'not_rice_leaf': 0.7,
  'bacterial_leaf_blight': 0.1,
  'brown_spot': 0.1,
  'tungro': 0.05,
  'healthy': 0.05,
};
const firstLook = {
  'bacterial_leaf_blight': 0.6,
  'brown_spot': 0.3,
  'tungro': 0.05,
  'healthy': 0.03,
  'not_rice_leaf': 0.02,
};
const sharpMargin = {
  'bacterial_leaf_blight': 0.95,
  'brown_spot': 0.02,
  'tungro': 0.01,
  'healthy': 0.01,
  'not_rice_leaf': 0.01,
};
const disagrees = {
  'brown_spot': 0.9,
  'bacterial_leaf_blight': 0.05,
  'tungro': 0.02,
  'healthy': 0.02,
  'not_rice_leaf': 0.01,
};

ScoredEvidence shot(
  Map<String, double> scores, {
  EvidenceType type = EvidenceType.leafCloseup,
  String version = 'placeholder-0.1.0',
  double weight = 1,
}) => ScoredEvidence(
  evidenceType: type,
  scores: ModelScores(modelVersion: version, scores: scores),
  qualityWeight: weight,
);

DecisionPolicy policy([Calibration calibration = _calibration]) =>
    DecisionPolicy(
      calibration: calibration,
      modelEligible: const {
        EvidenceType.leafCloseup,
        EvidenceType.lesionMargin,
      },
      contentVersion: 'fixture-rice@0.1.0',
    );

void main() {
  test(
    'a confident single leaf is very sure and matches the contract fixture',
    () {
      final result = policy().decide([shot(confident)]);
      final fixture =
          jsonDecode(
                File(
                  '../../../contracts/fixtures/v1/inference/valid/confident.json',
                ).readAsStringSync(),
              )
              as Map<String, Object?>;

      expect(result.band, ConfidenceBand.verySure);
      expect(result.abstain, isFalse);
      expect(result.top.problemId, 'bacterial_leaf_blight');
      expect(result.top.score, closeTo(0.9, 1e-9));

      final json = result.toJson();
      expect(json.keys.toSet(), fixture.keys.toSet());
      expect(json['band'], fixture['band']);
      expect(json['abstain_reason'], fixture['abstain_reason']);
      expect(
        [for (final c in json['candidates']! as List) (c as Map)['problem_id']],
        [
          for (final c in fixture['candidates']! as List)
            (c as Map)['problem_id'],
        ],
      );
    },
  );

  test('a top candidate below its class floor abstains', () {
    final result = policy().decide([shot(lookalike)]);
    expect(result.abstainReason, AbstainReason.belowClassFloor);
    expect(result.band, ConfidenceBand.dontKnow);
  });

  test('a per-class floor overrides the default floor', () {
    const lenient = Calibration(
      temperature: 1,
      defaultFloor: 0.5,
      verySureAt: 0.85,
      fairlySureAt: 0.65,
      classFloors: {'bacterial_leaf_blight': 0.3},
    );
    final result = policy(lenient).decide([shot(lookalike)]);
    expect(result.abstain, isFalse);
    expect(result.band, ConfidenceBand.unsure);
  });

  test('"not a rice leaf" on top is out of scope, never a diagnosis', () {
    final result = policy().decide([shot(notRice)]);
    expect(result.abstainReason, AbstainReason.outOfScope);
    expect(result.band, ConfidenceBand.dontKnow);
  });

  test('evidence types the pack marks ineligible are ignored', () {
    final result = policy().decide([
      shot(confident),
      shot(disagrees, type: EvidenceType.fieldWide),
    ]);
    expect(result.evidenceCount, 1);
    expect(result.top.score, closeTo(0.9, 1e-9));
  });

  test('scores from two model versions are never combined', () {
    expect(
      () => policy().decide([
        shot(confident),
        shot(confident, version: 'rice-v1.0.0'),
      ]),
      throwsStateError,
    );
  });

  test('a decisive follow-up shot raises certainty', () {
    final one = policy().decide([shot(firstLook)]);
    final two = policy().decide([
      shot(firstLook),
      shot(sharpMargin, type: EvidenceType.lesionMargin),
    ]);
    expect(one.top.score, closeTo(0.6, 1e-9));
    expect(two.top.problemId, 'bacterial_leaf_blight');
    expect(two.top.score, greaterThan(0.8));
  });

  test('contradicting evidence lowers the original leader', () {
    final two = policy().decide([shot(firstLook), shot(disagrees)]);
    final blight = two.candidates.firstWhere(
      (c) => c.problemId == 'bacterial_leaf_blight',
    );
    expect(blight.score, lessThan(0.6));
  });

  test('a low-quality image carries less weight', () {
    final result = policy().decide([
      shot(confident),
      shot(disagrees, weight: 0.1),
    ]);
    expect(result.top.problemId, 'bacterial_leaf_blight');
  });

  test('a temperature above 1 flattens confidence', () {
    const flat = Calibration(
      temperature: 2,
      defaultFloor: 0.5,
      verySureAt: 0.85,
      fairlySureAt: 0.65,
    );
    expect(policy(flat).decide([shot(confident)]).top.score, lessThan(0.9));
  });

  test('deciding with no eligible evidence is an error', () {
    expect(
      () => policy().decide([shot(confident, type: EvidenceType.fieldWide)]),
      throwsArgumentError,
    );
  });

  group('deciding a case (phase-2b P2b-19)', () {
    final policy = DecisionPolicy(
      calibration: _calibration,
      modelEligible: {EvidenceType.leafCloseup, EvidenceType.lesionMargin},
      contentVersion: 'fixture-rice@0.1.0',
    );

    test('combines every photo of rice', () {
      final photos = [
        shot(firstLook),
        shot(sharpMargin, type: EvidenceType.lesionMargin),
      ];

      final result = policy.decideCase(photos);

      expect(result.evidenceCount, 2);
      expect(result.top.score, policy.decide(photos).top.score);
    });

    test('a photo that is not a rice leaf leaves the combination', () {
      final result = policy.decideCase([shot(notRice), shot(confident)]);

      expect(result.abstainReason, isNull);
      expect(result.top.problemId, 'bacterial_leaf_blight');
      expect(result.evidenceCount, 1);
    });

    test(
      'a newest photo that is not a rice leaf is out of scope on its own',
      () {
        final result = policy.decideCase([shot(confident), shot(notRice)]);

        expect(result.abstainReason, AbstainReason.outOfScope);
        expect(result.evidenceCount, 1);
      },
    );
  });
}
