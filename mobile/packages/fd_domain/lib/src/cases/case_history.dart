import '../decision/inference_result.dart';
import '../events/case_event.dart';
import '../events/case_event_type.dart';
import '../events/case_payload.dart';
import '../events/event_codec.dart';
import '../ids.dart';

// One line of the farmer's khata: a case as its events say it went (amendment-04 G1
// reversed 2026-09-13: khata is every diagnosis, automatically).
final class CaseSummary {
  const CaseSummary({
    required this.caseId,
    required this.profileId,
    required this.openedAt,
    required this.problemId,
    required this.band,
    required this.closed,
    required this.outOfScope,
    this.followsCaseId,
  });

  final CaseId caseId;
  final ProfileId profileId;
  // The case_opened event's device_time.
  final DateTime openedAt;
  // The LAST diagnosis the farmer was shown; null when the app abstained ("not sure").
  final String? problemId;
  final ConfidenceBand band;
  final bool closed;
  // Whether the case's LATEST inference_recorded abstained because the photo wasn't a
  // rice leaf (task K4 amendment): a null problemId alone can't tell "not rice" from
  // "not sure" apart, since PresentResult writes null for every abstain reason.
  final bool outOfScope;
  // The case this one re-checks (phase-2b P2b-12), from case_opened.
  final CaseId? followsCaseId;

  @override
  bool operator ==(Object other) =>
      other is CaseSummary &&
      other.caseId == caseId &&
      other.profileId == profileId &&
      other.openedAt == openedAt &&
      other.problemId == problemId &&
      other.band == band &&
      other.closed == closed &&
      other.outOfScope == outOfScope &&
      other.followsCaseId == followsCaseId;

  @override
  int get hashCode => Object.hash(
    caseId,
    profileId,
    openedAt,
    problemId,
    band,
    closed,
    outOfScope,
    followsCaseId,
  );

  @override
  String toString() =>
      'CaseSummary($caseId, $problemId, ${band.wire}, closed: $closed, '
      'outOfScope: $outOfScope)';
}

// Every case with at least one presented diagnosis: the farmer's khata (flows §15).
abstract final class CaseHistory {
  // The event types the projection reads.
  static const eventTypes = {
    CaseEventType.caseOpened,
    CaseEventType.inferenceRecorded,
    CaseEventType.diagnosisPresented,
    CaseEventType.caseClosed,
  };

  // Every case with at least one presented diagnosis, newest first (by openedAt, then
  // by the case_opened event's deviceSeq descending for a tie). A case with a
  // case_opened but no diagnosis_presented is left out: there's nothing honest to
  // show for it yet.
  static List<CaseSummary> fromEvents(
    List<CaseEvent> events, {
    EventCodec codec = const EventCodec(),
  }) {
    final byCase = <CaseId, List<CaseEvent>>{};
    for (final event in events) {
      (byCase[event.caseId] ??= []).add(event);
    }
    final rows = [
      for (final MapEntry(key: caseId, value: caseEvents) in byCase.entries)
        ?_case(caseId, caseEvents, codec),
    ]..sort(_newestFirst);
    return [for (final (summary, _) in rows) summary];
  }

  static int _newestFirst((CaseSummary, int) a, (CaseSummary, int) b) {
    final byDate = b.$1.openedAt.compareTo(a.$1.openedAt);
    return byDate != 0 ? byDate : b.$2.compareTo(a.$2);
  }

  static (CaseSummary, int)? _case(
    CaseId caseId,
    List<CaseEvent> events,
    EventCodec codec,
  ) {
    CaseOpened? opened;
    CaseEvent? openedEvent;
    DiagnosisPresented? presented;
    InferenceRecorded? latestInference;
    var closed = false;
    for (final event in events) {
      switch (codec.decode(event)) {
        case final CaseOpened payload:
          opened = payload;
          openedEvent = event;
        case final InferenceRecorded payload:
          latestInference = payload;
        case final DiagnosisPresented payload:
          presented = payload;
        case CaseClosed():
          closed = true;
        default:
          break;
      }
    }
    if (opened == null || openedEvent == null || presented == null) {
      return null;
    }
    return (
      CaseSummary(
        caseId: caseId,
        profileId: openedEvent.profileId,
        openedAt: openedEvent.deviceTime,
        problemId: presented.problemId,
        band: presented.band,
        closed: closed,
        outOfScope:
            latestInference?.result.abstainReason == AbstainReason.outOfScope,
        followsCaseId: opened.followsCaseId,
      ),
      openedEvent.deviceSeq,
    );
  }
}
