import 'package:fd_domain/fd_domain.dart';
import 'package:test/test.dart';

void main() {
  test('defaults to the farmer cap of three extra asks', () {
    expect(CaseRules().maxExtraAsks, 3);
  });

  test('a pack may lower the cap', () {
    expect(CaseRules(maxExtraAsks: 1).maxExtraAsks, 1);
  });

  test('a pack can never raise the cap', () {
    expect(CaseRules(maxExtraAsks: 5).maxExtraAsks, 3);
  });

  test('a negative cap is an error', () {
    expect(() => CaseRules(maxExtraAsks: -1), throwsArgumentError);
  });

  test('without a pack setting, no evidence type is model-eligible', () {
    expect(CaseRules().modelEligible, isEmpty);
  });

  test('carries the evidence types the pack marks model-eligible', () {
    expect(CaseRules(modelEligible: {EvidenceType.leafCloseup}).modelEligible, {
      EvidenceType.leafCloseup,
    });
  });

  final margin = EvidenceAsk(
    evidenceType: EvidenceType.lesionMargin,
    promptKey: 'ask.lesion_margin',
    exampleKey: 'photo.blb.2',
    between: {'bacterial_leaf_blight', 'brown_spot'},
  );

  test('an ask must be for evidence the model scores', () {
    expect(
      () =>
          CaseRules(modelEligible: {EvidenceType.leafCloseup}, asks: [margin]),
      throwsArgumentError,
    );
  });

  test(
    'the evidence policy names each pack problem but healthy and out of scope',
    () {
      final rules = CaseRules(
        modelEligible: {EvidenceType.leafCloseup, EvidenceType.lesionMargin},
        asks: [margin],
        problemIds: [
          'bacterial_leaf_blight',
          'brown_spot',
          'healthy',
          'not_rice_leaf',
        ],
        maxExtraAsks: 2,
      );

      final policy = rules.evidencePolicy(outOfScopeId: 'not_rice_leaf');

      expect(policy.namedProblems, {'bacterial_leaf_blight', 'brown_spot'});
      expect(policy.maxExtraAsks, 2);
      expect(policy.asks, [margin]);
    },
  );
}
