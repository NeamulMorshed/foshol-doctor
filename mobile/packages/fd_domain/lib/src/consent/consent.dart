import '../events/case_payload.dart';

enum ConsentStatus { none, granted, withdrawn }

sealed class ConsentCommand {
  const ConsentCommand();
}

final class GrantConsent extends ConsentCommand {
  const GrantConsent({required this.consentTextVersion});

  final String consentTextVersion;

  @override
  String toString() => 'GrantConsent($consentTextVersion)';
}

final class WithdrawConsent extends ConsentCommand {
  const WithdrawConsent();

  @override
  String toString() => 'WithdrawConsent()';
}

enum ConsentRejection {
  withdrawnIsFinal,
  alreadyGranted,
  notGranted,
  alreadyWithdrawn,
}

sealed class ConsentDecision {
  const ConsentDecision();
}

final class ConsentAccepted extends ConsentDecision {
  const ConsentAccepted(this.event);

  final CasePayload event;
}

final class ConsentRejected extends ConsentDecision {
  const ConsentRejected(this.reason);

  final ConsentRejection reason;
}

// A profile's consent stream. Order-free on purpose: no clock, skew or sync order can
// bring consent back after a withdrawal (plan global constraints; decision P1a-4).
abstract final class ConsentRules {
  static ConsentStatus statusOf(Iterable<CasePayload> events) {
    var granted = false;
    for (final event in events) {
      if (event is ConsentWithdrawn) return ConsentStatus.withdrawn;
      if (event is ConsentGranted) granted = true;
    }
    return granted ? ConsentStatus.granted : ConsentStatus.none;
  }

  static ConsentDecision decide(ConsentCommand command, ConsentStatus status) =>
      switch ((command, status)) {
        (GrantConsent c, ConsentStatus.none) => ConsentAccepted(
          ConsentGranted(consentTextVersion: c.consentTextVersion),
        ),
        (GrantConsent(), ConsentStatus.granted) => const ConsentRejected(
          ConsentRejection.alreadyGranted,
        ),
        (GrantConsent(), ConsentStatus.withdrawn) => const ConsentRejected(
          ConsentRejection.withdrawnIsFinal,
        ),
        (WithdrawConsent(), ConsentStatus.granted) => const ConsentAccepted(
          ConsentWithdrawn(),
        ),
        (WithdrawConsent(), ConsentStatus.none) => const ConsentRejected(
          ConsentRejection.notGranted,
        ),
        (WithdrawConsent(), ConsentStatus.withdrawn) => const ConsentRejected(
          ConsentRejection.alreadyWithdrawn,
        ),
      };
}
