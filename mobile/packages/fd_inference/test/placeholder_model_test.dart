import 'dart:convert';
import 'dart:io';

import 'package:fd_application/fd_application.dart';
import 'package:fd_domain/fd_domain.dart';
import 'package:fd_inference/fd_inference.dart';
import 'package:test/test.dart';

PlaceholderModel load(String name) => PlaceholderModel.fromJson(
  jsonDecode(
        File(
          '../../../contracts/fixtures/v1/placeholder/$name',
        ).readAsStringSync(),
      )
      as Map<String, Object?>,
);

const input = ModelInput(
  imagePath: 'unused.jpg',
  cropId: 'rice',
  evidenceType: EvidenceType.leafCloseup,
);

const policy = DecisionPolicy(
  calibration: Calibration(
    temperature: 1,
    defaultFloor: 0.5,
    verySureAt: 0.85,
    fairlySureAt: 0.65,
  ),
  modelEligible: {EvidenceType.leafCloseup, EvidenceType.lesionMargin},
  contentVersion: 'fixture-rice@0.1.0',
);

void main() {
  test('replays its script in order and stamps its model version', () async {
    final model = load('lookalike_then_margin.json');
    final first = await model.score(input);
    final second = await model.score(input);
    expect(first.modelVersion, 'placeholder-0.1.0');
    expect(first.scores['bacterial_leaf_blight'], 0.6);
    expect(second.scores['bacterial_leaf_blight'], 0.95);
  });

  test('wraps around when the script runs out', () async {
    final model = load('confident_blb.json');
    await model.score(input);
    expect((await model.score(input)).scores['bacterial_leaf_blight'], 0.9);
  });

  test('an empty script is rejected at construction', () {
    expect(
      () =>
          PlaceholderModel(modelVersion: 'placeholder-0.1.0', script: const []),
      throwsArgumentError,
    );
  });

  test(
    'each placeholder fixture drives DecisionPolicy to its intended outcome',
    () async {
      Future<InferenceResult> run(String name, int shots) async {
        final model = load(name);
        return policy.decide([
          for (var i = 0; i < shots; i++)
            ScoredEvidence(
              evidenceType: i == 0
                  ? EvidenceType.leafCloseup
                  : EvidenceType.lesionMargin,
              scores: await model.score(input),
            ),
        ]);
      }

      expect(
        (await run('confident_blb.json', 1)).band,
        ConfidenceBand.verySure,
      );
      expect(
        (await run('lookalike_then_margin.json', 2)).top.score,
        greaterThan(0.8),
      );
      expect(
        (await run('out_of_scope.json', 1)).abstainReason,
        AbstainReason.outOfScope,
      );
    },
  );
}
