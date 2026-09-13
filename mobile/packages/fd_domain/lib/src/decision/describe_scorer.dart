import 'inference_result.dart';

final class DescribeSymptom {
  DescribeSymptom({
    required this.id,
    required this.part,
    required Map<String, double> scores,
  }) : scores = Map.unmodifiable(scores);

  final String id;
  final String part;

  // The candidates' scores when this picture is the closest match.
  final Map<String, double> scores;
}

final class DescribeQuestion {
  DescribeQuestion({
    required this.id,
    Map<String, double> yes = const {},
    Map<String, double> no = const {},
  }) : yes = Map.unmodifiable(yes),
       no = Map.unmodifiable(no);

  final String id;

  // Each answer multiplies the named candidates' scores; the others keep theirs.
  final Map<String, double> yes;
  final Map<String, double> no;
}

// The describe path's rules from the case's pack (describe/rules.yaml, plan §4.4).
final class DescribeRules {
  DescribeRules({
    required this.floor,
    required this.fairlySureAt,
    required List<DescribeSymptom> symptoms,
    required List<DescribeQuestion> questions,
  }) : symptoms = List.unmodifiable(symptoms),
       questions = List.unmodifiable(questions) {
    if (floor >= fairlySureAt) {
      throw ArgumentError(
        'floor ($floor) must be below fairly_sure_at ($fairlySureAt)',
      );
    }
    if (questions.isEmpty) {
      throw ArgumentError.value(questions, 'questions', 'must not be empty');
    }
  }

  final double floor;
  final double fairlySureAt;
  final List<DescribeSymptom> symptoms;
  final List<DescribeQuestion> questions;

  DescribeSymptom? symptom(String id) {
    for (final s in symptoms) {
      if (s.id == id) return s;
    }
    return null;
  }
}

// The describe path's rule scorer (plan §3.2): the matched picture's scores, multiplied
// by each yes/no answer, normalised. Its band never goes above "fairly sure" (plan §2.1
// row 12). No matching picture means no guess: it abstains (phase-2b P2b-9).
final class DescribeScorer {
  DescribeScorer({
    required this.rules,
    required this.contentVersion,
    required Set<String> candidateIds,
  }) : candidateIds = Set.unmodifiable(candidateIds);

  static const _prefix = 'describe-rules@';

  static bool isDescribed(InferenceResult result) =>
      result.modelVersion.startsWith(_prefix);

  final DescribeRules rules;
  final String contentVersion;

  // The pack's problems, without the out-of-scope class: a description is of a rice
  // plant by definition.
  final Set<String> candidateIds;

  InferenceResult score({
    String? symptomId,
    Map<String, bool> answers = const {},
  }) {
    final base = symptomId == null ? null : rules.symptom(symptomId)?.scores;
    var scores = {
      for (final id in candidateIds) id: base == null ? 1.0 : (base[id] ?? 0.0),
    };
    if (base != null) {
      for (final question in rules.questions) {
        final answer = answers[question.id];
        if (answer == null) continue;
        final factors = answer ? question.yes : question.no;
        scores = {
          for (final MapEntry(key: id, value: score) in scores.entries)
            id: score * (factors[id] ?? 1.0),
        };
      }
    }
    var total = scores.values.fold<double>(0, (sum, s) => sum + s);
    if (total <= 0) {
      scores = {for (final id in candidateIds) id: 1.0};
      total = candidateIds.length.toDouble();
    }
    final candidates =
        [
          for (final MapEntry(key: id, value: score) in scores.entries)
            Candidate(id, score / total),
        ]..sort((a, b) {
          final byScore = b.score.compareTo(a.score);
          return byScore != 0 ? byScore : a.problemId.compareTo(b.problemId);
        });
    final top = candidates.first;
    final abstain = top.score < rules.floor;
    return InferenceResult(
      modelVersion: '$_prefix$contentVersion',
      contentVersion: contentVersion,
      candidates: candidates,
      band: abstain
          ? ConfidenceBand.dontKnow
          : top.score >= rules.fairlySureAt
          ? ConfidenceBand.fairlySure
          : ConfidenceBand.unsure,
      abstainReason: abstain ? AbstainReason.belowClassFloor : null,
      observedSigns: const [],
      // The picture answer counts, matched or not: the contract needs at least one.
      evidenceCount: 1 + (base == null ? 0 : answers.length),
    );
  }
}
