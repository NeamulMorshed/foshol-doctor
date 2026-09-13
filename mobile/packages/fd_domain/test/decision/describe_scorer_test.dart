import 'package:fd_domain/fd_domain.dart';
import 'package:test/test.dart';

// The fixture pack's rules (content/packs/fixture-rice/describe/rules.yaml, Task 4).
final rules = DescribeRules(
  floor: 0.5,
  fairlySureAt: 0.65,
  symptoms: [
    DescribeSymptom(
      id: 'margin_streaks',
      part: 'leaf',
      scores: {
        'bacterial_leaf_blight': 0.6,
        'brown_spot': 0.15,
        'tungro': 0.15,
        'healthy': 0.1,
      },
    ),
    DescribeSymptom(
      id: 'certain',
      part: 'leaf',
      scores: {'bacterial_leaf_blight': 1.0},
    ),
  ],
  questions: [
    DescribeQuestion(
      id: 'spread_fast',
      yes: {'bacterial_leaf_blight': 1.5, 'tungro': 1.3},
      no: {'brown_spot': 1.3, 'healthy': 1.2},
    ),
    DescribeQuestion(
      id: 'neighbours_affected',
      yes: {'bacterial_leaf_blight': 1.3, 'tungro': 1.5, 'brown_spot': 1.2},
      no: {'healthy': 1.5},
    ),
    DescribeQuestion(
      id: 'rain_or_flood',
      yes: {'bacterial_leaf_blight': 1.6},
      no: {'brown_spot': 1.2},
    ),
  ],
);

final scorer = DescribeScorer(
  rules: rules,
  contentVersion: 'fixture-rice@0.1.0',
  candidateIds: {'bacterial_leaf_blight', 'brown_spot', 'tungro', 'healthy'},
);

const allYes = {
  'spread_fast': true,
  'neighbours_affected': true,
  'rain_or_flood': true,
};
const allNo = {
  'spread_fast': false,
  'neighbours_affected': false,
  'rain_or_flood': false,
};

void main() {
  test('answers that fit one disease reach "fairly sure"', () {
    final r = scorer.score(symptomId: 'margin_streaks', answers: allYes);

    // 0.6·1.5·1.3·1.6 = 1.872 of a total 2.4445.
    expect(r.top.problemId, 'bacterial_leaf_blight');
    expect(r.top.score, closeTo(0.7658, 0.0001));
    expect(r.band, ConfidenceBand.fairlySure);
    expect(r.abstain, isFalse);
  });

  test('a certain rule is still capped at "fairly sure"', () {
    final r = scorer.score(symptomId: 'certain', answers: allYes);

    expect(r.top.score, 1.0);
    expect(r.band, ConfidenceBand.fairlySure);
  });

  test('a weak fit is "unsure"', () {
    final r = scorer.score(symptomId: 'margin_streaks', answers: allNo);

    // 0.6 of a total 1.164.
    expect(r.top.score, closeTo(0.5155, 0.0001));
    expect(r.band, ConfidenceBand.unsure);
  });

  test('when no picture matched, it abstains whatever the answers', () {
    final r = scorer.score(answers: allYes);

    expect(r.abstainReason, AbstainReason.belowClassFloor);
    expect(r.band, ConfidenceBand.dontKnow);
    expect([for (final c in r.candidates) c.score], everyElement(0.25));
    expect(r.evidenceCount, 1);
  });

  test('it says it came from the describe rules, and counts each answer', () {
    final r = scorer.score(symptomId: 'margin_streaks', answers: allYes);

    expect(r.modelVersion, 'describe-rules@fixture-rice@0.1.0');
    expect(DescribeScorer.isDescribed(r), isTrue);
    expect(r.contentVersion, 'fixture-rice@0.1.0');
    expect(r.evidenceCount, 4);
    expect(r.observedSigns, isEmpty);
    expect(
      [for (final c in r.candidates) c.score].reduce((a, b) => a + b),
      closeTo(1, 1e-9),
    );
  });

  test('the floor sits below "fairly sure"', () {
    expect(
      () => DescribeRules(
        floor: 0.7,
        fairlySureAt: 0.65,
        symptoms: rules.symptoms,
        questions: rules.questions,
      ),
      throwsArgumentError,
    );
  });
}
