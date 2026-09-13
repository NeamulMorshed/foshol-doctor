import 'dart:math' as math;

import '../evidence/evidence.dart';
import 'calibration.dart';
import 'inference_result.dart';

final class DecisionPolicy {
  const DecisionPolicy({
    required this.calibration,
    required this.modelEligible,
    required this.contentVersion,
  });

  static const _epsilon = 1e-6;

  final Calibration calibration;
  final Set<EvidenceType> modelEligible;
  final String contentVersion;

  InferenceResult decide(List<ScoredEvidence> evidence) {
    final eligible = [
      for (final e in evidence)
        if (modelEligible.contains(e.evidenceType)) e,
    ];
    if (eligible.isEmpty) {
      throw ArgumentError('no model-eligible evidence to decide on');
    }
    final versions = {for (final e in eligible) e.scores.modelVersion};
    if (versions.length > 1) {
      throw StateError('cannot combine scores from model versions $versions');
    }

    final totalWeight = eligible.fold<double>(
      0,
      (sum, e) => sum + e.qualityWeight,
    );
    final classes = eligible.first.scores.scores.keys;
    final meanLogProb = {
      for (final c in classes)
        c:
            eligible.fold<double>(
              0,
              (sum, e) =>
                  sum +
                  e.qualityWeight *
                      math.log(math.max(e.scores.scores[c] ?? 0, _epsilon)),
            ) /
            totalWeight,
    };
    final calibrated = _softmax(meanLogProb, calibration.temperature);
    final candidates =
        [
          for (final entry in calibrated.entries)
            Candidate(entry.key, entry.value),
        ]..sort((a, b) {
          final byScore = b.score.compareTo(a.score);
          return byScore != 0 ? byScore : a.problemId.compareTo(b.problemId);
        });

    final top = candidates.first;
    final AbstainReason? reason;
    if (top.problemId == calibration.outOfScopeId) {
      reason = AbstainReason.outOfScope;
    } else if (top.score < calibration.floorFor(top.problemId)) {
      reason = AbstainReason.belowClassFloor;
    } else {
      reason = null;
    }

    return InferenceResult(
      modelVersion: versions.single,
      contentVersion: contentVersion,
      candidates: candidates,
      band: reason != null ? ConfidenceBand.dontKnow : _band(top.score),
      abstainReason: reason,
      observedSigns: {
        for (final e in eligible) ...e.scores.observedSigns,
      }.toList(),
      evidenceCount: eligible.length,
    );
  }

  // A case's decision over all its scored photos. A photo that is itself "not a rice
  // leaf" never joins the combination: when the newest photo is one, the case is out of
  // scope on that photo alone; otherwise only the photos of rice count (phase-2b P2b-19).
  InferenceResult decideCase(List<ScoredEvidence> evidence) {
    final eligible = [
      for (final e in evidence)
        if (modelEligible.contains(e.evidenceType)) e,
    ];
    if (eligible.isEmpty) {
      throw ArgumentError('no model-eligible evidence to decide on');
    }
    final newest = decide([eligible.last]);
    if (newest.abstainReason == AbstainReason.outOfScope) return newest;
    return decide([
      for (final e in eligible)
        if (decide([e]).abstainReason != AbstainReason.outOfScope) e,
    ]);
  }

  ConfidenceBand _band(double score) {
    if (score >= calibration.verySureAt) return ConfidenceBand.verySure;
    if (score >= calibration.fairlySureAt) return ConfidenceBand.fairlySure;
    return ConfidenceBand.unsure;
  }

  static Map<String, double> _softmax(
    Map<String, double> logits,
    double temperature,
  ) {
    final maxLogit = logits.values.reduce((a, b) => math.max(a, b));
    final exps = {
      for (final e in logits.entries)
        e.key: math.exp((e.value - maxLogit) / temperature),
    };
    final sum = exps.values.fold<double>(0, (s, v) => s + v);
    return {for (final e in exps.entries) e.key: e.value / sum};
  }
}
