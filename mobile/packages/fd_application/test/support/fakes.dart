import 'package:fd_application/fd_application.dart';
import 'package:fd_domain/fd_domain.dart';

final class InMemoryCaseEventStore implements CaseEventStore {
  final _events = <CaseEvent>[];
  var _deviceSeq = 0;

  List<CaseEvent> get all => List.unmodifiable(_events);

  @override
  Future<List<CaseEvent>> eventsFor(CaseId caseId) async => orderForProjection([
    for (final e in _events)
      if (e.caseId == caseId) e,
  ], (e) => EventOrderKey(eventId: e.eventId, deviceSeq: e.deviceSeq));

  @override
  Future<List<CaseEvent>> append(List<EventDraft> drafts) async {
    final events = [
      for (final draft in drafts) draft.toEvent(deviceSeq: ++_deviceSeq),
    ];
    _events.addAll(events);
    return events;
  }
}

final class FakeAgronomyRules implements AgronomyRules {
  FakeAgronomyRules({required this.activeVersion, required this.packs});

  @override
  String activeVersion;
  final Map<String, CaseRules> packs;

  @override
  Future<CaseRules?> forVersion(String contentVersion) async =>
      packs[contentVersion];
}

final class FixedClock implements Clock {
  FixedClock(this.time);

  final DateTime time;

  @override
  DateTime now() => time;
}

final class SequentialIds implements IdGenerator {
  var _next = 0;

  @override
  EventId newEventId() => EventId(
    '01920000-0000-7000-8000-${(++_next).toString().padLeft(12, '0')}',
  );
}
