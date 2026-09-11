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
}
