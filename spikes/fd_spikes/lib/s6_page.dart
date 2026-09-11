import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:path_provider/path_provider.dart';
import 'package:sqlite3/sqlite3.dart';
import 'package:timezone/data/latest.dart' as tz;
import 'package:timezone/timezone.dart' as tz;

final _notifications = FlutterLocalNotificationsPlugin();
var _tzReady = false;

Future<void> _ensureInit() async {
  if (_tzReady) return;
  tz.initializeTimeZones();
  const androidSettings = AndroidInitializationSettings('@mipmap/ic_launcher');
  await _notifications.initialize(settings: const InitializationSettings(android: androidSettings));
  _tzReady = true;
}

Future<Database> _openDb() async {
  final dir = await getApplicationDocumentsDirectory();
  final db = sqlite3.open('${dir.path}/s6_follow_ups.db');
  db.execute(
    'CREATE TABLE IF NOT EXISTS follow_ups ('
    'id INTEGER PRIMARY KEY AUTOINCREMENT, note TEXT, due_at TEXT, notification_id INTEGER)',
  );
  return db;
}

// Re-schedules every stored follow-up. Called on every app open (plan §11:
// "re-schedules from it every time the app opens"), since a reboot or an
// OEM's aggressive app-kill can drop the OS-level alarm without touching
// this table.
Future<void> rescheduleAllFollowUps() async {
  await _ensureInit();
  final db = await _openDb();
  final rows = db.select('SELECT id, note, due_at, notification_id FROM follow_ups');
  for (final row in rows) {
    final dueAt = DateTime.parse(row['due_at'] as String);
    if (dueAt.isAfter(DateTime.now())) {
      await _schedule(
        notificationId: row['notification_id'] as int,
        note: row['note'] as String,
        dueAt: dueAt,
      );
    }
  }
  db.close();
}

Future<void> _schedule({required int notificationId, required String note, required DateTime dueAt}) async {
  await _notifications.zonedSchedule(
    id: notificationId,
    title: 'Follow-up due',
    body: note,
    scheduledDate: tz.TZDateTime.from(dueAt, tz.local),
    notificationDetails: const NotificationDetails(
      android: AndroidNotificationDetails('follow_ups', 'Follow-up reminders'),
    ),
    androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
  );
}

Future<int> scheduleFollowUp({required String note, required Duration delay}) async {
  await _ensureInit();
  final db = await _openDb();
  final notificationId = DateTime.now().millisecondsSinceEpoch.remainder(1 << 31);
  final dueAt = DateTime.now().add(delay);
  db.execute(
    'INSERT INTO follow_ups (note, due_at, notification_id) VALUES (?, ?, ?)',
    [note, dueAt.toIso8601String(), notificationId],
  );
  db.close();
  await _schedule(notificationId: notificationId, note: note, dueAt: dueAt);
  return notificationId;
}

// The "Due follow-ups" screen: the fallback for check 4 (notification
// permission denied) — the reminder still shows here even if the OS
// notification never fires.
Future<List<Map<String, Object?>>> dueFollowUps() async {
  final db = await _openDb();
  final rows = db
      .select('SELECT note, due_at FROM follow_ups WHERE due_at <= ? ORDER BY due_at', [
        DateTime.now().toIso8601String(),
      ])
      .map((r) => {'note': r['note'], 'due_at': r['due_at']})
      .toList();
  db.close();
  return rows;
}

class S6Page extends StatefulWidget {
  const S6Page({super.key});

  @override
  State<S6Page> createState() => _S6PageState();
}

class _S6PageState extends State<S6Page> {
  List<Map<String, Object?>> _due = [];
  String _log = '';

  @override
  void initState() {
    super.initState();
    rescheduleAllFollowUps();
    _refresh();
  }

  Future<void> _refresh() async {
    final due = await dueFollowUps();
    if (mounted) setState(() => _due = due);
  }

  Future<void> _scheduleQuick() async {
    final id = await scheduleFollowUp(note: 'Check on the rice case', delay: const Duration(seconds: 10));
    setState(() => _log = 'scheduled notification id $id, due in 10s (functional check; plan calls for +3 days)');
    await Future<void>.delayed(const Duration(seconds: 11));
    await _refresh();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('S6 — follow-up reminders survive the real world')),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ElevatedButton(
              onPressed: _scheduleQuick,
              child: const Text('Schedule a reminder (10s, functional check)'),
            ),
            const SizedBox(height: 8),
            Text(_log),
            const SizedBox(height: 24),
            const Text('Due follow-ups (fallback screen):'),
            for (final f in _due) Text('${f['due_at']}: ${f['note']}'),
            const SizedBox(height: 24),
            const Text(
              'Real trial (plan §11): schedule at +3 days, then reboot / OEM '
              'swipe-kill / clock-forward 3 days, expect the notification within '
              '15 min on 3/3 phones. Needs the day-1 phones — no emulator option '
              '(amendment-02).',
              style: TextStyle(color: Colors.grey),
            ),
          ],
        ),
      ),
    );
  }
}
