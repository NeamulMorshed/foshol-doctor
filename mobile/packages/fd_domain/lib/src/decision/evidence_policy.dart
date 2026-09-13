import '../evidence/evidence.dart';
import 'inference_result.dart';

// The model class for a healthy plant (plan §7), like Calibration's out-of-scope id.
const healthyProblemId = 'healthy';

// One extra photo the engine can ask for, with the pack's words for it and a picture of
// the shot (plan §3.2 step 4; flows §5.5). An ask without a pair is the pack's default.
final class EvidenceAsk {
  EvidenceAsk({
    required this.evidenceType,
    required this.promptKey,
    required this.exampleKey,
    Set<String> between = const {},
  }) : between = Set.unmodifiable(between) {
    if (between.isNotEmpty && between.length != 2) {
      throw ArgumentError.value(between, 'between', 'must name two problems');
    }
  }

  final EvidenceType evidenceType;
  final String promptKey;

  // An images.lock key: the example photograph shown with the ask.
  final String exampleKey;

  // The two look-alikes this shot tells apart; empty for the default ask.
  final Set<String> between;

  @override
  bool operator ==(Object other) =>
      other is EvidenceAsk &&
      other.evidenceType == evidenceType &&
      other.promptKey == promptKey &&
      other.exampleKey == exampleKey &&
      other.between.length == between.length &&
      other.between.containsAll(between);

  @override
  int get hashCode => Object.hash(
    evidenceType,
    promptKey,
    exampleKey,
    Object.hashAllUnordered(between),
  );

  @override
  String toString() => 'EvidenceAsk(${evidenceType.wire}, $between)';
}

sealed class NextEvidence {
  const NextEvidence();
}

final class AskFor extends NextEvidence {
  const AskFor(this.ask);

  final EvidenceAsk ask;
}

final class EnoughEvidence extends NextEvidence {
  const EnoughEvidence(this.reason);

  final EnoughReason reason;
}

enum EnoughReason {
  verySure,
  stopped,
  capReached,
  noAsk,
  outOfScope,
  notANamedProblem,
}

// Whether one more photo would help, and which one (PRD §10.5; phase-2b P2b-4). The cap
// is the case's: at most 3 extra asks for a farmer (CaseRules).
final class EvidencePolicy {
  EvidencePolicy({
    required this.maxExtraAsks,
    List<EvidenceAsk> asks = const [],
    this.defaultAsk,
    required Set<String> namedProblems,
  }) : asks = List.unmodifiable(asks),
       namedProblems = Set.unmodifiable(namedProblems);

  final int maxExtraAsks;
  final List<EvidenceAsk> asks;
  final EvidenceAsk? defaultAsk;

  // Problems the pack has content for; never healthy or out of scope.
  final Set<String> namedProblems;

  NextEvidence next({
    required InferenceResult result,
    required int extraAsks,
    required bool stopped,
  }) {
    if (result.abstainReason == AbstainReason.outOfScope) {
      return const EnoughEvidence(EnoughReason.outOfScope);
    }
    final belowFloor = result.abstainReason == AbstainReason.belowClassFloor;
    // Healthy, or a label with no content, is "not named" before the cap or the farmer
    // stopping: incidence follows only a named answer (phase-2b P2b-6).
    if (!belowFloor && !namedProblems.contains(result.top.problemId)) {
      return const EnoughEvidence(EnoughReason.notANamedProblem);
    }
    if (stopped) return const EnoughEvidence(EnoughReason.stopped);
    if (extraAsks >= maxExtraAsks) {
      return const EnoughEvidence(EnoughReason.capReached);
    }
    // Below the floor there's no pair worth separating: a plain second look.
    if (belowFloor) return _orDefault();
    if (result.band == ConfidenceBand.verySure) {
      return const EnoughEvidence(EnoughReason.verySure);
    }
    if (result.candidates.length > 1) {
      final pair = {result.top.problemId, result.candidates[1].problemId};
      for (final ask in asks) {
        if (ask.between.length == 2 && ask.between.containsAll(pair)) {
          return AskFor(ask);
        }
      }
    }
    return _orDefault();
  }

  NextEvidence _orDefault() => switch (defaultAsk) {
    final ask? => AskFor(ask),
    null => const EnoughEvidence(EnoughReason.noAsk),
  };
}
