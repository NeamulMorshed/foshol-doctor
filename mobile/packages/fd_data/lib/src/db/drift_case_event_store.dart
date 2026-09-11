import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:fd_application/fd_application.dart';
import 'package:fd_domain/fd_domain.dart';

import 'fasol_database.dart';

// CaseEventStore and its sync outbox in one database, so an event and its outbox row
// commit together (plan §3.2). Rows keep the contract envelope as JSON; the columns
// beside it exist only for lookups and ordering.
final class DriftCaseEventStore implements CaseEventStore, EventOutbox {
  DriftCaseEventStore(this._db, {DateTime Function()? now})
    : _now = now ?? DateTime.now;

  final FasolDatabase _db;
  final DateTime Function() _now;

  @override
  Future<List<CaseEvent>> eventsFor(CaseId caseId) async {
    final rows = await _db
        .customSelect(
          'SELECT envelope, server_seq FROM case_events WHERE case_id = ?',
          variables: [Variable.withString(caseId)],
        )
        .get();
    final events = [
      for (final row in rows)
        (
          _decode(row.read<String>('envelope')),
          row.readNullable<int>('server_seq'),
        ),
    ];
    return [
      for (final (event, _) in orderForProjection(
        events,
        (e) => EventOrderKey(
          eventId: e.$1.eventId,
          deviceSeq: e.$1.deviceSeq,
          serverSeq: e.$2,
        ),
      ))
        event,
    ];
  }

  @override
  Future<List<CaseEvent>> append(
    List<EventDraft> drafts,
  ) => _db.transaction(() async {
    var seq = await _lastDeviceSeq();
    final events = [for (final d in drafts) d.toEvent(deviceSeq: ++seq)];
    final enqueuedAt = _now().millisecondsSinceEpoch;
    for (final event in events) {
      await _db.customStatement(
        'INSERT INTO case_events (event_id, case_id, device_id, device_seq, envelope) '
        'VALUES (?, ?, ?, ?, ?)',
        [
          event.eventId,
          event.caseId,
          event.deviceId,
          event.deviceSeq,
          jsonEncode(event.toEnvelopeJson()),
        ],
      );
      await _db.customStatement(
        'INSERT INTO outbox (event_id, enqueued_at) VALUES (?, ?)',
        [event.eventId, enqueuedAt],
      );
    }
    await _db.customStatement(
      "INSERT INTO meta (key, value) VALUES ('device_seq', ?) "
      'ON CONFLICT (key) DO UPDATE SET value = excluded.value',
      ['$seq'],
    );
    return events;
  });

  @override
  Future<List<CaseEvent>> pending({required int limit}) async {
    final rows = await _db
        .customSelect(
          'SELECT e.envelope FROM outbox o JOIN case_events e USING (event_id) '
          'ORDER BY e.device_seq LIMIT ?',
          variables: [Variable.withInt(limit)],
        )
        .get();
    return [for (final row in rows) _decode(row.read<String>('envelope'))];
  }

  @override
  Future<void> markAccepted(List<AcceptedEvent> accepted) =>
      _db.transaction(() async {
        for (final a in accepted) {
          await _db.customStatement(
            'UPDATE case_events SET server_seq = ? WHERE event_id = ?',
            [a.serverSeq, a.eventId],
          );
          await _db.customStatement('DELETE FROM outbox WHERE event_id = ?', [
            a.eventId,
          ]);
        }
      });

  @override
  Future<void> deadLetter(
    List<RejectedEvent> rejected,
  ) => _db.transaction(() async {
    final recordedAt = _now().millisecondsSinceEpoch;
    for (final r in rejected) {
      await _db.customStatement(
        'INSERT INTO dead_letters (event_id, reason, recorded_at) VALUES (?, ?, ?) '
        'ON CONFLICT (event_id) DO NOTHING',
        [r.eventId, r.reason, recordedAt],
      );
      await _db.customStatement('DELETE FROM outbox WHERE event_id = ?', [
        r.eventId,
      ]);
    }
  });

  Future<int> _lastDeviceSeq() async {
    final row = await _db
        .customSelect("SELECT value FROM meta WHERE key = 'device_seq'")
        .getSingleOrNull();
    return row == null ? 0 : int.parse(row.read<String>('value'));
  }

  static CaseEvent _decode(String envelope) =>
      CaseEvent.fromJson(jsonDecode(envelope) as Map<String, Object?>);
}
