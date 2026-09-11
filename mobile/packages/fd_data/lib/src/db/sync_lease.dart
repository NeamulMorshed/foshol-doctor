import 'package:drift/drift.dart';

import 'fasol_database.dart';

// Serializes sync passes across WorkManager's engines (Task 11 review, finding 1):
// the periodic and one-off tasks can become eligible together, each spinning up its own
// FlutterEngine and its own AuthSession. AuthSession single-flights a refresh only within
// one instance, and a refresh token is single-use — a losing pass's reuse revokes the
// whole token family and unenrols the device. This lease, held in the shared SQLite
// file, keeps only one pass running at a time.
final class SyncLease {
  SyncLease(this._db, {DateTime Function()? now}) : _now = now ?? DateTime.now;

  // WorkManager's own per-run cap: a pass that crashed mid-run can never block sync
  // for longer than this.
  static const ttl = Duration(minutes: 10);

  final FasolDatabase _db;
  final DateTime Function() _now;

  // One atomic statement: under WAL, reading the lease and then writing it in a
  // deferred transaction can hit SQLITE_BUSY_SNAPSHOT, which busy_timeout does not
  // retry. The affected-row count is the only source of truth for who now holds it —
  // the WHERE clause suppresses the update (and the insert never happens, since the
  // row already exists) when another holder's lease has not yet expired.
  Future<bool> acquire(String holder) async {
    final nowMs = _now().toUtc().millisecondsSinceEpoch;
    final expiresAt = nowMs + ttl.inMilliseconds;
    final changed = await _db.customUpdate(
      'INSERT INTO sync_lease (id, holder, expires_at) VALUES (1, ?, ?) '
      'ON CONFLICT (id) DO UPDATE SET holder = excluded.holder, '
      'expires_at = excluded.expires_at '
      'WHERE sync_lease.expires_at <= ?',
      variables: [
        Variable.withString(holder),
        Variable.withInt(expiresAt),
        Variable.withInt(nowMs),
      ],
      updateKind: UpdateKind.insert,
    );
    return changed > 0;
  }

  // Only the current holder can release its own lease; a stale or wrong caller's
  // release is a no-op, so it can never clear another pass's lease out from under it.
  Future<void> release(String holder) => _db.customStatement(
    'DELETE FROM sync_lease WHERE id = 1 AND holder = ?',
    [holder],
  );
}
