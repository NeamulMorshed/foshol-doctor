import 'package:farmer_app/bootstrap/local_notifications.dart';
import 'package:fd_domain/fd_domain.dart';
import 'package:flutter_test/flutter_test.dart';

final class FakeBackend implements NotificationsBackend {
  FakeBackend({
    this.fails = false,
    this.launch,
    this.initFailures = 0,
    this.failing = const {},
  });

  final bool fails;
  final String? launch;

  // The first [initFailures] initialize() calls throw, like a plugin not ready yet.
  int initFailures;

  // Plugin calls that throw even though initialize() succeeded.
  final Set<String> failing;
  var initialized = 0;
  void Function(String? payload)? onTap;
  final calls = <String>[];
  final scheduled =
      <({int id, DateTime at, String title, String body, String payload})>[];

  void _maybeFail([String? call]) {
    if (fails) throw StateError('plugin unavailable');
    if (failing.contains(call)) throw StateError('$call failed');
  }

  @override
  Future<void> initialize(void Function(String? payload) onTap) async {
    initialized++;
    if (initFailures > 0) {
      initFailures--;
      throw StateError('plugin not ready');
    }
    _maybeFail();
    this.onTap = onTap;
  }

  @override
  Future<void> cancelAll() async {
    _maybeFail('cancelAll');
    calls.add('cancelAll');
    scheduled.clear();
  }

  @override
  Future<void> schedule({
    required int id,
    required DateTime at,
    required String title,
    required String body,
    required String payload,
  }) async {
    _maybeFail('schedule');
    calls.add('schedule');
    scheduled.add((id: id, at: at, title: title, body: body, payload: payload));
  }

  @override
  Future<bool> enabled() async {
    _maybeFail('enabled');
    return true;
  }

  @override
  Future<bool> request() async {
    _maybeFail('request');
    return true;
  }

  @override
  Future<String?> launchPayload() async {
    _maybeFail('launchPayload');
    return launch;
  }
}

const caseId = CaseId('01920000-0000-7000-8000-0000000000c1');

void main() {
  final reminder = FollowUpReminder(
    caseId: caseId,
    notificationId: 42,
    at: DateTime.utc(2026, 10, 1, 3),
  );

  LocalNotifications notifications(FakeBackend backend) =>
      LocalNotifications(backend: backend, title: 'title', body: 'body');

  test(
    'replaces every notification: cancel, then one per reminder, with its case',
    () async {
      final backend = FakeBackend();

      expect(await notifications(backend).replaceAll([reminder]), isTrue);

      expect(backend.calls, ['cancelAll', 'schedule']);
      expect(backend.scheduled.single, (
        id: 42,
        at: reminder.at,
        title: 'title',
        body: 'body',
        payload: caseId,
      ));
    },
  );

  test(
    'a plugin that throws is reported as false, never thrown (F9)',
    () async {
      final local = notifications(FakeBackend(fails: true));

      expect(await local.replaceAll([reminder]), isFalse);
      expect(await local.granted(), isFalse);
      expect(await local.request(), isFalse);
      expect(await local.launchedWith(), isNull);
    },
  );

  // The case above fails at initialize(), so it never reaches the per-call guards; each
  // of these gets past initialize() and has one later plugin call throw.
  for (final call in [
    'cancelAll',
    'schedule',
    'enabled',
    'request',
    'launchPayload',
  ]) {
    test(
      'after a good init, a throwing $call is false or null, never thrown (F9)',
      () async {
        final backend = FakeBackend(failing: {call}, launch: caseId);
        final local = notifications(backend);

        final replaced = await local.replaceAll([reminder]);
        final granted = await local.granted();
        final requested = await local.request();
        final launched = await local.launchedWith();

        expect(backend.initialized, 1);
        expect(
          replaced,
          call == 'cancelAll' || call == 'schedule' ? isFalse : isTrue,
        );
        expect(granted, call == 'enabled' ? isFalse : isTrue);
        expect(requested, call == 'request' ? isFalse : isTrue);
        expect(launched, call == 'launchPayload' ? isNull : caseId);
      },
    );
  }

  test('a failed init is tried again on the next call, not kept', () async {
    final backend = FakeBackend(initFailures: 1);
    final local = notifications(backend);

    expect(await local.granted(), isFalse);
    expect(await local.granted(), isTrue);
    expect(backend.initialized, 2);
  });

  test('the plugin is initialised once', () async {
    final backend = FakeBackend();
    final local = notifications(backend);

    await local.replaceAll([]);
    await local.granted();

    expect(backend.initialized, 1);
  });

  test(
    'a tap with a case reaches the taps stream; an empty one does not',
    () async {
      final backend = FakeBackend();
      final local = notifications(backend);
      final taps = <CaseId>[];
      local.taps.listen(taps.add);
      await local.granted();

      backend.onTap!(caseId);
      backend.onTap!('');
      backend.onTap!(null);
      await Future<void>.delayed(Duration.zero);

      expect(taps, [caseId]);
    },
  );

  test('the notification that launched the app names its case', () async {
    expect(
      await notifications(FakeBackend(launch: caseId)).launchedWith(),
      caseId,
    );
    expect(await notifications(FakeBackend()).launchedWith(), isNull);
  });
}
