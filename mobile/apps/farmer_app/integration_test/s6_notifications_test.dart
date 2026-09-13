// S6 (phase-2b Task 11, plan §11 / task-11-brief.md Step 5): does a follow-up
// reminder scheduled through the real `flutter_local_notifications` adapter
// actually surface as an OS notification on Android — or does it silently
// vanish, the way an earlier spike found ("the alarm fired and nothing
// showed": spikes/RESULTS.md)?
//
// This drives the production adapter, `PluginNotificationsBackend` +
// `LocalNotifications` (lib/bootstrap/local_notifications.dart), exactly as
// bootstrap.dart wires it — real plugin, real `follow_ups` channel (high
// importance, `ic_stat_follow_up` status icon), real `zonedSchedule` against
// `Asia/Dhaka` — nothing faked. It proves the notification actually posts by
// polling `getActiveNotifications()` (a second `FlutterLocalNotificationsPlugin`
// instance talking to the same native side over the same method channel)
// until one with the scheduled id appears, rather than racing a fixed sleep
// against the OS.
//
// Two entry points in this file:
//
//   1. The default test schedules ~2 minutes out, then polls for up to ~15
//      minutes (generous: the emulator's alarm can be lazy) for the
//      notification to post, and asserts it does. Once it's seen, the test
//      holds for `S6_HOLD_SECONDS` (90 by default) before returning, since
//      `flutter test` uninstalls the app the moment the process exits —
//      this hold is the host's only window to run the manual checks
//      (dumpsys, a screenshot, a tap) this task's report records as evidence.
//
//        cd mobile/apps/farmer_app
//        fvm flutter test integration_test/s6_notifications_test.dart \
//          --flavor dev -d emulator-5554
//
//   2. `--dart-define=S6_SCHEDULE_ONLY=true` runs only the "schedule and
//      return immediately" variant, for the app-not-running path (S6 Step 2):
//      the host takes the app out of the foreground (or lets the test
//      process exit) after this returns, then checks from adb that the
//      notification still posts via `ScheduledNotificationReceiver`.
//
//        fvm flutter test integration_test/s6_notifications_test.dart \
//          --flavor dev -d emulator-5554 \
//          --dart-define=S6_SCHEDULE_ONLY=true
//
// Nothing here seeds a real case — the notification's payload is a case id
// the app doesn't have, which per F8 sends a tap to Home. That's enough to
// prove the tap path reaches the app; the full follow-up screen is the
// owner's phone run (S23).

import 'dart:async';

import 'package:farmer_app/bootstrap/local_notifications.dart';
import 'package:fd_domain/fd_domain.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

const _scheduleOnly = bool.fromEnvironment('S6_SCHEDULE_ONLY');

// How long to keep the process alive (re-polling, informational only) after
// the notification is first seen, before the test method returns. `flutter
// test` uninstalls the app immediately once the process exits, which cancels
// any pending alarms and clears the app's notifications along with it — so
// this window is the only time the host has to run the manual checks
// (dumpsys, a screenshot, a tap) that this task's report records as
// evidence. Override with `--dart-define=S6_HOLD_SECONDS=<n>` if more time is
// needed.
const _holdSeconds = int.fromEnvironment('S6_HOLD_SECONDS', defaultValue: 90);

LocalNotifications _buildNotifications() => LocalNotifications(
  backend: PluginNotificationsBackend(channelName: 'Follow-ups'),
  title: 'S6 test',
  body: 'S6 test body',
);

/// A second plugin instance, purely to read back active notifications. It
/// shares the same underlying method channel as the one inside
/// `PluginNotificationsBackend` (the channel is a top-level const in the
/// plugin package), so it sees whatever the adapter scheduled.
final _inspector = FlutterLocalNotificationsPlugin();

Future<List<ActiveNotification>> _activeNotifications() async =>
    await _inspector
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >()
        ?.getActiveNotifications() ??
    <ActiveNotification>[];

/// Polls for a notification with [id] among the active ones, printing what it
/// sees each time so the run's output tells a story even if it never shows.
Future<ActiveNotification?> _pollForActiveNotification(
  int id, {
  required Duration timeout,
  required Duration interval,
}) async {
  final deadline = DateTime.now().add(timeout);
  while (DateTime.now().isBefore(deadline)) {
    final active = await _activeNotifications();
    // ignore: avoid_print
    print(
      'S6 poll: active notification ids = '
      '${active.map((n) => n.id).toList()}',
    );
    for (final notification in active) {
      if (notification.id == id) return notification;
    }
    await Future<void>.delayed(interval);
  }
  return null;
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  if (_scheduleOnly) {
    testWidgets('S6 (app-not-running path): schedule one reminder and return '
        'immediately, so the host can take the app out of the foreground '
        'before it fires', (tester) async {
      final notifications = _buildNotifications();
      final granted = await notifications.granted();
      // ignore: avoid_print
      print('S6 schedule-only: granted() = $granted');

      const id = 900002;
      final at = DateTime.now().add(const Duration(minutes: 2));
      final scheduled = await notifications.replaceAll([
        FollowUpReminder(
          caseId: const CaseId('s6-app-not-running'),
          notificationId: id,
          at: at,
        ),
      ]);

      // ignore: avoid_print
      print('S6 schedule-only: replaceAll -> $scheduled, fires at $at');
      expect(scheduled, isTrue);
    });
    return;
  }

  testWidgets(
    'S6: a follow-up reminder scheduled through the real adapter actually '
    'posts as an Android notification',
    (tester) async {
      final notifications = _buildNotifications();

      // On API 30, notifications are on by default and this adapter never
      // requests the runtime permission itself outside the F6/F9 ask-once
      // flow — `granted()` should already be true here.
      final granted = await notifications.granted();
      // ignore: avoid_print
      print('S6: granted() = $granted');
      expect(
        granted,
        isTrue,
        reason:
            'On API 30 notifications default to enabled; if this is false '
            'the rest of this test cannot prove anything about delivery.',
      );

      const id = 900001;
      final at = DateTime.now().add(const Duration(minutes: 2));
      final scheduled = await notifications.replaceAll([
        FollowUpReminder(
          caseId: const CaseId('s6-notifications-test'),
          notificationId: id,
          at: at,
        ),
      ]);
      // ignore: avoid_print
      print('S6: replaceAll -> $scheduled, fires at $at (local clock)');
      expect(scheduled, isTrue);

      // Confirm nothing is already active under this id before the alarm
      // fires (would indicate a stale notification from a previous run).
      final before = await _activeNotifications();
      expect(
        before.where((n) => n.id == id),
        isEmpty,
        reason:
            'a leftover notification from a previous run would '
            'invalidate this poll',
      );

      final posted = await _pollForActiveNotification(
        id,
        timeout: const Duration(minutes: 15),
        interval: const Duration(seconds: 10),
      );

      // ignore: avoid_print
      print(
        'S6: posted notification for id $id: '
        'channelId=${posted?.channelId} title=${posted?.title} '
        'body=${posted?.body}',
      );

      expect(
        posted,
        isNotNull,
        reason:
            'S6: no notification with id $id appeared within 15 minutes. '
            'See task-11-report.md for the diagnostic ladder (shade test, '
            'logcat, channel importance, app notification setting).',
      );
      expect(posted!.channelId, 'follow_ups');

      // Manual-inspection window: see the comment on `_holdSeconds` above.
      // Keeps re-checking (informational only) so the log shows whether the
      // notification survives host-side pokes (shade expand/collapse, a tap)
      // during the window, right up until `flutter test` tears the app down.
      if (_holdSeconds > 0) {
        // ignore: avoid_print
        print(
          'S6: holding for $_holdSeconds s for manual inspection '
          '(dumpsys / screenshot / tap) before this process exits and '
          '`flutter test` uninstalls the app...',
        );
        final holdDeadline = DateTime.now().add(
          Duration(seconds: _holdSeconds),
        );
        while (DateTime.now().isBefore(holdDeadline)) {
          final stillActive = await _activeNotifications();
          // ignore: avoid_print
          print(
            'S6 hold: active notification ids = '
            '${stillActive.map((n) => n.id).toList()}',
          );
          await Future<void>.delayed(const Duration(seconds: 10));
        }
      }
    },
    timeout: const Timeout(Duration(minutes: 20)),
  );
}
