import 'package:fd_domain/fd_domain.dart';

import '../ports/case_event_store.dart';

// This farmer's khata: their cases, newest first (flows §15; row 19).
final class ListCases {
  const ListCases({required this.store, this.codec = const EventCodec()});
  final CaseEventStore store;
  final EventCodec codec;

  Future<List<CaseSummary>> call(ProfileId profileId) async => [
    for (final c in CaseHistory.fromEvents(
      await store.eventsOfTypes(CaseHistory.eventTypes),
      codec: codec,
    ))
      if (c.profileId == profileId) c,
  ];
}
