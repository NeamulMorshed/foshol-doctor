import '../events/case_payload.dart';
import '../evidence/evidence.dart';
import 'case_rules.dart';

enum CaseStatus { notOpened, open, closed }

final class CaseState {
  const CaseState({
    this.status = CaseStatus.notOpened,
    this.evidenceCount = 0,
    this.extraAsks = 0,
  });

  final CaseStatus status;
  final int evidenceCount;
  final int extraAsks;

  CaseState copyWith({
    CaseStatus? status,
    int? evidenceCount,
    int? extraAsks,
  }) => CaseState(
    status: status ?? this.status,
    evidenceCount: evidenceCount ?? this.evidenceCount,
    extraAsks: extraAsks ?? this.extraAsks,
  );
}

sealed class CaseCommand {
  const CaseCommand();
}

final class OpenCase extends CaseCommand {
  const OpenCase({required this.cropId, required this.unionId});

  final String cropId;
  final String unionId;
}

final class AddEvidence extends CaseCommand {
  const AddEvidence({required this.evidenceType});

  final EvidenceType evidenceType;
}

final class RequestEvidence extends CaseCommand {
  const RequestEvidence({required this.evidenceType});

  final EvidenceType evidenceType;
}

final class CloseCase extends CaseCommand {
  const CloseCase();
}

enum CaseRejection { alreadyOpened, notOpen, closed, extraAskCapReached }

sealed class CaseDecision {
  const CaseDecision();
}

final class CaseAccepted extends CaseDecision {
  const CaseAccepted(this.events);

  final List<CasePayload> events;
}

final class CaseRejected extends CaseDecision {
  const CaseRejected(this.reason);

  final CaseRejection reason;
}

// The case aggregate as a pure decider: replay past events into state, then
// decide which new events a command produces (amendment-01 rev 2 §3.6).
abstract final class CaseDecider {
  static CaseState evolve(CaseState state, CasePayload event) =>
      switch (event) {
        CaseOpened() => state.copyWith(status: CaseStatus.open),
        EvidenceAdded() => state.copyWith(
          evidenceCount: state.evidenceCount + 1,
        ),
        EvidenceRequested() => state.copyWith(extraAsks: state.extraAsks + 1),
        CaseClosed() => state.copyWith(status: CaseStatus.closed),
        ConsentGranted() || ConsentWithdrawn() => state,
        UntypedPayload() => state,
      };

  static CaseState replay(Iterable<CasePayload> events) =>
      events.fold(const CaseState(), evolve);

  static CaseDecision decide(
    CaseCommand command,
    CaseState state,
    CaseRules rules,
  ) => switch ((command, state.status)) {
    (OpenCase c, CaseStatus.notOpened) => CaseAccepted([
      CaseOpened(cropId: c.cropId, unionId: c.unionId),
    ]),
    (OpenCase(), _) => const CaseRejected(CaseRejection.alreadyOpened),
    (_, CaseStatus.notOpened) => const CaseRejected(CaseRejection.notOpen),
    (_, CaseStatus.closed) => const CaseRejected(CaseRejection.closed),
    (AddEvidence c, _) => CaseAccepted([
      EvidenceAdded(evidenceType: c.evidenceType),
    ]),
    (RequestEvidence(), _) when state.extraAsks >= rules.maxExtraAsks =>
      const CaseRejected(CaseRejection.extraAskCapReached),
    (RequestEvidence c, _) => CaseAccepted([
      EvidenceRequested(evidenceType: c.evidenceType),
    ]),
    (CloseCase(), _) => const CaseAccepted([CaseClosed()]),
  };
}
