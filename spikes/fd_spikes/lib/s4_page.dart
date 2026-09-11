import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';
import 'package:sqlite3/sqlite3.dart';
import 'package:uuid/uuid.dart';
import 'package:workmanager/workmanager.dart';

// Emulator -> host loopback. On a real phone this is the mac's LAN IP
// (plan: `cd backend && FASOL_ENV=local uv run uvicorn ... --host 0.0.0.0`).
const _backendUrl = 'http://10.0.2.2:8000/v1/sync/push';
const _devDeviceId = '11111111-1111-7111-8111-111111111111';
const _devOrgId = '22222222-2222-7222-8222-222222222222';
const _uuid = Uuid();

@pragma('vm:entry-point')
void s4CallbackDispatcher() {
  Workmanager().executeTask((task, input) async {
    await drainOutbox();
    return true;
  });
}

Future<Database> _openDb() async {
  final dir = await getApplicationDocumentsDirectory();
  final db = sqlite3.open('${dir.path}/s4_outbox.db');
  db.execute('PRAGMA journal_mode=WAL');
  db.execute('PRAGMA busy_timeout=5000');
  db.execute(
    'CREATE TABLE IF NOT EXISTS outbox ('
    'id INTEGER PRIMARY KEY AUTOINCREMENT, event_id TEXT, payload TEXT, sent INTEGER DEFAULT 0)',
  );
  return db;
}

Future<void> seed50() async {
  final db = await _openDb();
  final now = DateTime.now().toUtc();
  for (var i = 0; i < 50; i++) {
    final eventId = _uuid.v7();
    final payload = jsonEncode({
      'event_id': eventId,
      'case_id': _uuid.v7(),
      'profile_id': _uuid.v7(),
      'organization_id': _devOrgId,
      'device_id': _devDeviceId,
      'device_seq': i + 1,
      'type': 'case_opened',
      'schema_version': 1,
      'device_time': now.toIso8601String(),
      'content_version': 'fixture-rice@0.1.0',
      'payload': {'crop_id': 'rice'},
      'payload_sha256': 'a' * 64,
    });
    db.execute('INSERT INTO outbox (event_id, payload, sent) VALUES (?, ?, 0)', [eventId, payload]);
  }
  db.close();
}

// Drains the outbox to the backend. Runs in the WorkManager background
// isolate for periodic drains, and inline for the manual "drain now" button —
// both hit the same on-disk WAL database, which is the thing under test.
Future<int> drainOutbox() async {
  final db = await _openDb();
  final rows = db.select('SELECT id, payload FROM outbox WHERE sent = 0');
  var sent = 0;
  for (final row in rows) {
    final event = jsonDecode(row['payload'] as String) as Map<String, dynamic>;
    try {
      final response = await http.post(
        Uri.parse(_backendUrl),
        headers: {
          'content-type': 'application/json',
          'X-Dev-Device-Id': _devDeviceId,
          'X-Dev-Org-Id': _devOrgId,
        },
        body: jsonEncode({'device_id': _devDeviceId, 'events': [event]}),
      );
      if (response.statusCode == 200) {
        db.execute('UPDATE outbox SET sent = 1 WHERE id = ?', [row['id']]);
        sent++;
      }
    } catch (_) {
      // Network error; row stays unsent for the next drain.
    }
  }
  db.close();
  return sent;
}

Future<_Counts> _counts() async {
  final db = await _openDb();
  final total = db.select('SELECT count(*) AS c FROM outbox').first['c'] as int;
  final sent = db.select('SELECT count(*) AS c FROM outbox WHERE sent = 1').first['c'] as int;
  db.close();
  return _Counts(total: total, sent: sent);
}

class _Counts {
  const _Counts({required this.total, required this.sent});
  final int total;
  final int sent;
}

class S4Page extends StatefulWidget {
  const S4Page({super.key});

  @override
  State<S4Page> createState() => _S4PageState();
}

class _S4PageState extends State<S4Page> {
  _Counts _counts0 = const _Counts(total: 0, sent: 0);
  bool _busy = false;
  String _log = '';

  @override
  void initState() {
    super.initState();
    _refresh();
  }

  Future<void> _refresh() async {
    final c = await _counts();
    if (mounted) setState(() => _counts0 = c);
  }

  Future<void> _seed() async {
    setState(() => _busy = true);
    await seed50();
    await _refresh();
    setState(() => _busy = false);
  }

  Future<void> _drainNow() async {
    setState(() {
      _busy = true;
      _log = 'draining…';
    });
    final sent = await drainOutbox();
    await _refresh();
    setState(() {
      _busy = false;
      _log = 'drain sent $sent this pass';
    });
  }

  Future<void> _registerPeriodic() async {
    await Workmanager().initialize(s4CallbackDispatcher);
    await Workmanager().registerPeriodicTask(
      'outbox',
      'drain-outbox',
      frequency: const Duration(minutes: 15),
      constraints: Constraints(networkType: NetworkType.connected),
    );
    setState(() => _log = 'periodic task registered (15 min minimum interval)');
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('S4 — background sync on the battery-killer OEM')),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('outbox: ${_counts0.sent}/${_counts0.total} sent'),
            const SizedBox(height: 16),
            ElevatedButton(
              onPressed: _busy ? null : _seed,
              child: const Text('Seed 50 events (full outbox, per trial)'),
            ),
            const SizedBox(height: 8),
            ElevatedButton(
              onPressed: _busy ? null : _drainNow,
              child: const Text('Drain now (foreground, functional check)'),
            ),
            const SizedBox(height: 8),
            ElevatedButton(
              onPressed: _busy ? null : _registerPeriodic,
              child: const Text('Register periodic WorkManager drain (15 min)'),
            ),
            const SizedBox(height: 16),
            Text(_log),
            const SizedBox(height: 24),
            const Text(
              'Real trial (plan §11): full outbox, network off, then run one of '
              'swipe-away / reboot / 12h Doze / battery saver, then network on. '
              'Needs the day-1 phones — no emulator option (amendment-02).',
              style: TextStyle(color: Colors.grey),
            ),
          ],
        ),
      ),
    );
  }
}
