import 'dart:io';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';

// drift without code generation: this adapter owns its SQL and its row mapping
// (amendment-01 rev 2 §3.4). Schema v1 stays open until the week-6 internal release;
// after that every change is a numbered migration.
final class FasolDatabase extends GeneratedDatabase {
  FasolDatabase(super.executor);

  factory FasolDatabase.file(File file) =>
      FasolDatabase(NativeDatabase(file, setup: _configure));

  factory FasolDatabase.memory() =>
      FasolDatabase(NativeDatabase.memory(setup: _configure));

  // Single writer, WAL, and a busy timeout so the sync worker and the UI never fail
  // on a short lock (plan §3.2). In-memory databases ignore WAL.
  static void _configure(dynamic sqlite) {
    sqlite
      ..execute('PRAGMA journal_mode = WAL')
      ..execute('PRAGMA busy_timeout = 5000')
      ..execute('PRAGMA foreign_keys = ON');
  }

  static const _schemaV1 = [
    'CREATE TABLE meta (key TEXT PRIMARY KEY, value TEXT NOT NULL) STRICT',
    '''
    CREATE TABLE case_events (
      event_id   TEXT PRIMARY KEY,
      case_id    TEXT NOT NULL,
      device_id  TEXT NOT NULL,
      device_seq INTEGER NOT NULL,
      server_seq INTEGER UNIQUE,
      envelope   TEXT NOT NULL,
      UNIQUE (device_id, device_seq)
    ) STRICT
    ''',
    'CREATE INDEX case_events_case_id ON case_events (case_id)',
    '''
    CREATE TABLE outbox (
      event_id    TEXT PRIMARY KEY REFERENCES case_events (event_id),
      enqueued_at INTEGER NOT NULL,
      retry_after INTEGER
    ) STRICT
    ''',
    '''
    CREATE TABLE dead_letters (
      event_id    TEXT PRIMARY KEY REFERENCES case_events (event_id),
      reason      TEXT NOT NULL,
      recorded_at INTEGER NOT NULL
    ) STRICT
    ''',
    '''
    CREATE TABLE pulled_raw (
      server_seq INTEGER PRIMARY KEY,
      json       TEXT NOT NULL
    ) STRICT
    ''',
    '''
    CREATE TABLE media_uploads (
      evidence_id TEXT PRIMARY KEY REFERENCES case_events (event_id),
      path        TEXT NOT NULL,
      upload_url  TEXT,
      state       TEXT NOT NULL DEFAULT 'pending'
                  CHECK (state IN ('pending', 'uploaded', 'missing', 'purged')),
      enqueued_at INTEGER NOT NULL
    ) STRICT
    ''',
    '''
    CREATE TABLE profiles (
      profile_id TEXT PRIMARY KEY,
      entered_by TEXT NOT NULL CHECK (entered_by IN ('farmer', 'helper')),
      language   TEXT NOT NULL,
      union_id   TEXT NOT NULL,
      crop_id    TEXT NOT NULL,
      created_at INTEGER NOT NULL
    ) STRICT
    ''',
    '''
    CREATE TABLE fields (
      field_id   TEXT PRIMARY KEY,
      profile_id TEXT NOT NULL REFERENCES profiles (profile_id),
      crop_id    TEXT NOT NULL,
      union_id   TEXT NOT NULL,
      created_at INTEGER NOT NULL
    ) STRICT
    ''',
    'CREATE INDEX fields_profile_id ON fields (profile_id)',
    '''
    CREATE TABLE sync_lease (
      id         INTEGER PRIMARY KEY CHECK (id = 1),
      holder     TEXT NOT NULL,
      expires_at INTEGER NOT NULL
    ) STRICT
    ''',
  ];

  @override
  Iterable<TableInfo<Table, dynamic>> get allTables => const [];

  @override
  int get schemaVersion => 1;

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onCreate: (_) async {
      for (final statement in _schemaV1) {
        await customStatement(statement);
      }
    },
  );
}
