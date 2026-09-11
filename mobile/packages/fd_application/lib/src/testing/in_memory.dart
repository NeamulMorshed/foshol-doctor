import 'package:fd_domain/fd_domain.dart';

import '../cases/ports/case_event_store.dart';
import '../content/ports/agronomy_rules.dart';
import '../diagnosis/ports/model_registry.dart';
import '../shared/ports/clock.dart';
import '../shared/ports/id_generator.dart';
import '../sync/ports/event_outbox.dart';
import '../sync/ports/sync_gateway.dart';

// The event store and its sync outbox in one, as the drift adapter will be (plan §3.2).
final class InMemoryCaseEventStore implements CaseEventStore, EventOutbox {
  final _events = <CaseEvent>[];
  final _serverSeqs = <EventId, int>{};
  final _deadLettered = <RejectedEvent>[];
  var _deviceSeq = 0;

  List<CaseEvent> get all => List.unmodifiable(_events);

  List<RejectedEvent> get deadLettered => List.unmodifiable(_deadLettered);

  int? serverSeqOf(EventId eventId) => _serverSeqs[eventId];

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

  @override
  Future<List<CaseEvent>> pending({required int limit}) async {
    final dead = {for (final r in _deadLettered) r.eventId};
    return [
      for (final e in _events)
        if (!_serverSeqs.containsKey(e.eventId) && !dead.contains(e.eventId)) e,
    ].take(limit).toList();
  }

  @override
  Future<void> markAccepted(List<AcceptedEvent> accepted) async {
    for (final a in accepted) {
      _serverSeqs[a.eventId] = a.serverSeq;
    }
  }

  @override
  Future<void> deadLetter(List<RejectedEvent> rejected) async {
    _deadLettered.addAll(rejected);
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

final class InMemoryModelRegistry implements ModelRegistry {
  InMemoryModelRegistry({required this.activeVersion, required this.installed});

  @override
  String activeVersion;
  final Map<String, InstalledModel> installed;

  @override
  Future<InstalledModel?> forVersion(String modelVersion) async =>
      installed[modelVersion];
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
