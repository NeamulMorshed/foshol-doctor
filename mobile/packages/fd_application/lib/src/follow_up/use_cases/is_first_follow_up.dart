import 'package:fd_domain/fd_domain.dart';

import '../../cases/ports/case_event_store.dart';

// Whether a case's follow-up is the first this phone has scheduled: the result screen
// offers reminders only then (phase-2b decision P2b-14). Read from the events, so
// nothing new is stored; a farmer who said "not now" keeps the Home card (F6).
final class IsFirstFollowUp {
  const IsFirstFollowUp({required this.store});

  final CaseEventStore store;

  Future<bool> call(CaseId caseId) async => !(await store.eventsOfTypes({
    CaseEventType.followUpScheduled,
  })).any((e) => e.caseId != caseId);
}
