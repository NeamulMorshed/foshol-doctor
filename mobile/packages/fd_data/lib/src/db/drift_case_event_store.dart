import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart';
import 'package:fd_application/fd_application.dart';
import 'package:fd_domain/fd_domain.dart';

import 'fasol_database.dart';

// CaseEventStore and its sync outbox in one database, so an event and its outbox row
// commit together (plan §3.2). Rows keep the contract envelope as JSON; the columns
// beside it exist only for lookups and ordering.
final class DriftCaseEventStore
    implements
        CaseEventStore,
        EventOutbox,
        PulledEventStore,
        MediaQueue,
        SyncBacklog {
  DriftCaseEventStore(this._db, {DateTime Function()? now})
    : _now = now ?? DateTime.now;

  final FasolDatabase _db;
  final DateTime Function() _now;

  @override
  Future<List<CaseEvent>> eventsFor(CaseId caseId) => _ordered(
    'SELECT envelope, server_seq FROM case_events WHERE case_id = ?',
    [Variable.withString(caseId)],
  );

  // The type lives inside the envelope; SQLite's JSON functions read it, so schema v1
  // needs no new column (phase-2b decision P2b-16).
  @override
  Future<List<CaseEvent>> eventsOfTypes(Set<CaseEventType> types) async {
    if (types.isEmpty) return const [];
    final wires = [for (final t in types) t.wire];
    return _ordered(
      'SELECT envelope, server_seq FROM case_events '
      "WHERE json_extract(envelope, '\$.type') IN "
      '(${List.filled(wires.length, '?').join(', ')})',
      [for (final w in wires) Variable.withString(w)],
    );
  }

  Future<List<CaseEvent>> _ordered(String sql, List<Variable> variables) async {
    final rows = await _db.customSelect(sql, variables: variables).get();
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
    for (final (i, event) in events.indexed) {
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
      if (drafts[i].mediaPath case final path?) {
        await _db.customStatement(
          'INSERT INTO media_uploads (evidence_id, path, enqueued_at) VALUES (?, ?, ?)',
          [event.eventId, path, enqueuedAt],
        );
      }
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
          'WHERE o.retry_after IS NULL OR o.retry_after <= ? '
          'ORDER BY e.device_seq LIMIT ?',
          variables: [
            Variable.withInt(_now().millisecondsSinceEpoch),
            Variable.withInt(limit),
          ],
        )
        .get();
    return [for (final row in rows) _decode(row.read<String>('envelope'))];
  }

  @override
  Future<void> defer(List<RejectedEvent> rejected, Duration delay) =>
      _db.transaction(() async {
        final retryAfter = _now().add(delay).millisecondsSinceEpoch;
        for (final r in rejected) {
          await _db.customStatement(
            'UPDATE outbox SET retry_after = ? WHERE event_id = ?',
            [retryAfter, r.eventId],
          );
        }
      });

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

  @override
  Future<int> pullCursor() async {
    final row = await _db
        .customSelect("SELECT value FROM meta WHERE key = 'pull_cursor'")
        .getSingleOrNull();
    return row == null ? 0 : int.parse(row.read<String>('value'));
  }

  @override
  Future<void> applyPage({
    required List<(CaseEvent, int)> events,
    required List<PulledEvent> raw,
    required int nextCursor,
  }) => _db.transaction(() async {
    await _storePulled(events);
    for (final r in raw) {
      await _db.customStatement(
        'INSERT OR REPLACE INTO pulled_raw (server_seq, json) VALUES (?, ?)',
        [r.serverSeq, jsonEncode(r.json)],
      );
    }
    await _db.customStatement(
      "INSERT INTO meta (key, value) VALUES ('pull_cursor', ?) "
      'ON CONFLICT (key) DO UPDATE SET value = excluded.value',
      ['$nextCursor'],
    );
  });

  @override
  Future<List<PulledEvent>> rawEvents() async {
    final rows = await _db
        .customSelect(
          'SELECT server_seq, json FROM pulled_raw ORDER BY server_seq',
        )
        .get();
    return [
      for (final row in rows)
        PulledEvent(
          serverSeq: row.read<int>('server_seq'),
          json: jsonDecode(row.read<String>('json')) as Map<String, Object?>,
        ),
    ];
  }

  @override
  Future<void> promoteRaw(List<(CaseEvent, int)> events) =>
      _db.transaction(() async {
        await _storePulled(events);
        for (final (_, serverSeq) in events) {
          await _db.customStatement(
            'DELETE FROM pulled_raw WHERE server_seq = ?',
            [serverSeq],
          );
        }
      });

  // Stores the clean envelope; server_seq and received_at live beside it.
  Future<void> _storePulled(List<(CaseEvent, int)> events) async {
    for (final (event, serverSeq) in events) {
      await _db.customStatement(
        'INSERT INTO case_events '
        '(event_id, case_id, device_id, device_seq, server_seq, envelope) '
        'VALUES (?, ?, ?, ?, ?, ?) '
        'ON CONFLICT (event_id) DO UPDATE SET server_seq = excluded.server_seq',
        [
          event.eventId,
          event.caseId,
          event.deviceId,
          event.deviceSeq,
          serverSeq,
          jsonEncode(event.toEnvelopeJson()),
        ],
      );
    }
  }

  Future<int> _lastDeviceSeq() async {
    final row = await _db
        .customSelect("SELECT value FROM meta WHERE key = 'device_seq'")
        .getSingleOrNull();
    return row == null ? 0 : int.parse(row.read<String>('value'));
  }

  static CaseEvent _decode(String envelope) =>
      CaseEvent.fromJson(jsonDecode(envelope) as Map<String, Object?>);

  @override
  Future<List<PendingMedia>> pendingMedia({required int limit}) async {
    final rows = await _db
        .customSelect(
          "SELECT evidence_id, path, upload_url FROM media_uploads WHERE state = 'pending' "
          'ORDER BY rowid LIMIT ?',
          variables: [Variable.withInt(limit)],
        )
        .get();
    return [
      for (final row in rows)
        PendingMedia(
          evidenceId: EventId(row.read<String>('evidence_id')),
          path: row.read<String>('path'),
          uploadUrl: switch (row.readNullable<String>('upload_url')) {
            final url? => Uri.parse(url),
            null => null,
          },
        ),
    ];
  }

  @override
  Future<void> rememberUploadUrl(EventId evidenceId, Uri uploadUrl) =>
      _db.customStatement(
        'UPDATE media_uploads SET upload_url = ? WHERE evidence_id = ?',
        ['$uploadUrl', evidenceId],
      );

  @override
  Future<void> markUploaded(EventId evidenceId) =>
      _setMediaState(evidenceId, 'uploaded');

  @override
  Future<void> markMissing(EventId evidenceId) =>
      _setMediaState(evidenceId, 'missing');

  @override
  Future<int> purgeUploadedFiles() async {
    final rows = await _db
        .customSelect(
          "SELECT evidence_id, path FROM media_uploads WHERE state = 'uploaded'",
        )
        .get();
    var purged = 0;
    for (final row in rows) {
      final file = File(row.read<String>('path'));
      try {
        if (await file.exists()) await file.delete();
      } on FileSystemException {
        // Couldn't delete an existing file (permissions, I/O, a race): leave this
        // row as 'uploaded' for a later purge, and carry on with the rest of the
        // batch rather than aborting it.
        continue;
      }
      // Already missing is fine — purge it anyway; its row is the record now.
      await _setMediaState(EventId(row.read<String>('evidence_id')), 'purged');
      purged++;
    }
    return purged;
  }

  Future<void> _setMediaState(EventId evidenceId, String state) =>
      _db.customStatement(
        'UPDATE media_uploads SET state = ? WHERE evidence_id = ?',
        [state, evidenceId],
      );

  @override
  Future<int> waiting() async {
    final row = await _db
        .customSelect(
          'SELECT (SELECT count(*) FROM outbox) + '
          "(SELECT count(*) FROM media_uploads WHERE state = 'pending') AS waiting",
        )
        .getSingle();
    return row.read<int>('waiting');
  }
}
