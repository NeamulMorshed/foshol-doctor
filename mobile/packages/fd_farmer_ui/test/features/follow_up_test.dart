import 'package:fd_application/testing.dart';
import 'package:fd_domain/fd_domain.dart';
import 'package:fd_farmer_ui/features/capture/presentation/capture_screen.dart';
import 'package:fd_farmer_ui/features/capture/presentation/captured_photo.dart';
import 'package:fd_farmer_ui/features/follow_up/presentation/follow_up_screen.dart';
import 'package:fd_farmer_ui/fd_farmer_ui.dart';
import 'package:fd_ui_kit/fd_ui_kit.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/harness.dart';

// Presented at 08:00 UTC on 28 September: due on 1 October, from midnight in Dhaka.
final presented = DateTime.utc(2026, 9, 28, 8);
final dueDay = DateTime.utc(2026, 10, 1, 3);

void main() {
  late FakeVoice voice;
  late FakeDialer dialer;
  late InMemoryCaseEventStore store;
  late SequentialIds ids;
  late MutableClock clock;
  late FakeReminderScheduler reminders;

  setUp(() {
    voice = FakeVoice();
    dialer = FakeDialer();
    store = InMemoryCaseEventStore();
    ids = SequentialIds();
    clock = MutableClock()..time = dueDay;
    reminders = FakeReminderScheduler();
  });

  Future<CaseId> pumpWithFollowUp(
    WidgetTester tester, {
    FakeFollowUpTaps? taps,
  }) async {
    final caseId = await treatedCase(store, ids, presented);
    tallScreen(tester);
    await pumpApp(
      tester,
      voice: voice,
      dialer: dialer,
      store: store,
      ids: ids,
      clock: clock,
      copy: resultCopy(),
      reminders: reminders,
      followUpTaps: taps,
    );
    return caseId;
  }

  Future<void> tap(WidgetTester tester, String key) async {
    await tester.tap(find.byKey(Key(key)));
    await tester.pumpAndSettle();
  }

  List<CaseEventType> types(CaseId caseId) => [
    for (final e in store.all)
      if (e.caseId == caseId) e.type,
  ];

  testWidgets(
    'a due follow-up leads Home, and opens its question (rows 5, 24)',
    (tester) async {
      final caseId = await pumpWithFollowUp(tester);

      expect(find.byKey(const Key('follow-up-card')), findsOneWidget);
      expect(voice.said.first, UiKeys.homeFollowUpDue);
      await tap(tester, 'follow-up-open');

      expect(location(tester), Routes.followUp(caseId));
      expect(voice.said.last, UiKeys.followUpQuestion);
      for (final outcome in Outcome.values) {
        expect(find.byKey(Key('outcome-${outcome.wire}')), findsOneWidget);
      }
    },
  );

  testWidgets('before its day there is no card', (tester) async {
    clock.time = DateTime.utc(2026, 9, 30, 17);
    await pumpWithFollowUp(tester);

    expect(find.byKey(const Key('follow-up-card')), findsNothing);
  });

  testWidgets(
    '"worse" is recorded, the case stays open, and a person comes first (row 25)',
    (tester) async {
      final caseId = await pumpWithFollowUp(tester);
      await go(tester, Routes.followUp(caseId));

      await tap(tester, 'outcome-worse');

      expect(voice.said.last, UiKeys.outcomeResponse(Outcome.worse));
      expect(types(caseId).last, CaseEventType.outcomeRecorded);
      expect(types(caseId), isNot(contains(CaseEventType.caseClosed)));
      await tester.tap(find.byKey(const Key('ask-person')));
      expect(dialer.dialled, ['16123']);
      expect(reminders.calls, greaterThanOrEqualTo(1));
      expect(
        reminders.scheduled,
        isEmpty,
        reason: 'an answered follow-up has no reminders',
      );
    },
  );

  testWidgets('"resolved" and "improving" close the case', (tester) async {
    for (final outcome in [Outcome.resolved, Outcome.improving]) {
      store = InMemoryCaseEventStore();
      final caseId = await pumpWithFollowUp(tester);
      await go(tester, Routes.followUp(caseId));

      await tap(tester, 'outcome-${outcome.wire}');

      expect(
        types(caseId).last,
        CaseEventType.caseClosed,
        reason: outcome.wire,
      );
      expect(voice.said.last, UiKeys.outcomeResponse(outcome));
    }
  });

  testWidgets(
    '"no change" closes it and starts a new photo check linked to it',
    (tester) async {
      final caseId = await pumpWithFollowUp(tester);
      await go(tester, Routes.followUp(caseId));
      await tap(tester, 'outcome-no_change');

      await tap(tester, 'take-photo');
      final request = tester
          .widget<CaptureScreen>(find.byType(CaptureScreen))
          .request!;
      expect(request.followsCaseId, caseId);
      expect(request.caseId, isNull);
      await go(
        tester,
        Routes.diagnose,
        extra: CapturedPhoto(
          path: '/files/evidence/2.jpg',
          problems: const [],
          request: request,
        ),
      );

      expect(types(caseId).last, CaseEventType.caseClosed);
      final opened = store.all.lastWhere(
        (e) => e.type == CaseEventType.caseOpened,
      );
      expect(opened.caseId, isNot(caseId));
      expect(opened.payload['follows_case_id'], caseId);
    },
  );

  testWidgets(
    '"no change", then no photo: the described check is still linked to it',
    (tester) async {
      final caseId = await pumpWithFollowUp(tester);
      await go(tester, Routes.followUp(caseId));
      await tap(tester, 'outcome-no_change');
      await tap(tester, 'take-photo');

      await tap(tester, 'cant-take-photo');
      expect(location(tester), Routes.describe);
      for (final key in [
        'part-leaf',
        'symptom-margin_streaks',
        'answer-yes',
        'answer-yes',
        'answer-yes',
      ]) {
        await tap(tester, key);
      }

      expect(location(tester), Routes.result);
      final opened = store.all.lastWhere(
        (e) => e.type == CaseEventType.caseOpened,
      );
      expect(opened.caseId, isNot(caseId));
      expect(opened.payload['follows_case_id'], caseId);
    },
  );

  testWidgets('an answered follow-up opens Home instead (F8)', (tester) async {
    final caseId = await pumpWithFollowUp(tester);
    await go(tester, Routes.followUp(caseId));
    await tap(tester, 'outcome-resolved');

    await go(tester, Routes.followUp(caseId));

    expect(location(tester), Routes.home);
  });

  testWidgets('a notification for a closed case opens Home instead (F8)', (
    tester,
  ) async {
    // "Worse" leaves the case open but answered; a follow-up notification tapped
    // afterwards must not reopen the question (F8 covers closed OR answered).
    final caseId = await pumpWithFollowUp(tester);
    await go(tester, Routes.followUp(caseId));
    await tap(tester, 'outcome-improving');
    expect(types(caseId).last, CaseEventType.caseClosed);

    await go(tester, Routes.followUp(caseId));

    expect(location(tester), Routes.home);
  });

  testWidgets('an unknown case id opens Home instead (F8, F9)', (tester) async {
    await pumpWithFollowUp(tester);

    await go(
      tester,
      Routes.followUp(const CaseId('01920000-0000-7000-8000-00000000ee00')),
    );

    expect(location(tester), Routes.home);
  });

  testWidgets('a double tap records one outcome (F1)', (tester) async {
    final caseId = await pumpWithFollowUp(tester);
    await go(tester, Routes.followUp(caseId));

    await tester.tap(find.byKey(const Key('outcome-worse')));
    await tester.tap(
      find.byKey(const Key('outcome-worse')),
      warnIfMissed: false,
    );
    await tester.pumpAndSettle();

    expect(
      types(caseId).where((t) => t == CaseEventType.outcomeRecorded),
      hasLength(1),
    );
  });

  // The test above taps the same button twice: two sequentially-awaited
  // `tester.tap()` calls fully drain each other's microtasks in this harness, so it
  // can pass even with the guard removed (the decider's own outcomeAlreadyRecorded
  // rejection masks a missing guard). This test calls the two tiles' onTap directly,
  // back to back with no await between, to force real concurrency, and picks two
  // DIFFERENT outcomes so a missing guard would record "resolved" (the second tap)
  // instead of "worse" (the first) — proving the guard itself, not just the decider.
  testWidgets('a double tap on two different answers keeps the first (F1)', (
    tester,
  ) async {
    final caseId = await pumpWithFollowUp(tester);
    await go(tester, Routes.followUp(caseId));

    final tiles = tester
        .widgetList<ChoiceTile>(find.byType(ChoiceTile))
        .toList();
    ChoiceTile tileFor(Outcome o) =>
        tiles.firstWhere((t) => t.key == Key('outcome-${o.wire}'));
    tileFor(Outcome.worse).onTap();
    tileFor(Outcome.resolved).onTap();
    await tester.pumpAndSettle();

    final recorded = store.all.where(
      (e) => e.caseId == caseId && e.type == CaseEventType.outcomeRecorded,
    );
    expect(recorded, hasLength(1));
    expect(recorded.single.payload['outcome'], Outcome.worse.wire);
  });

  testWidgets('a double tap on the follow-up card opens once (F1)', (
    tester,
  ) async {
    await pumpWithFollowUp(tester);

    await tester.tap(find.byKey(const Key('follow-up-open')));
    final button = find.descendant(
      of: find.byKey(const Key('follow-up-open')),
      matching: find.byWidgetPredicate((w) => w is ButtonStyleButton),
    );
    await tester.pump();

    expect(tester.widget<ButtonStyleButton>(button).onPressed, isNull);
  });

  testWidgets('a tapped notification opens its follow-up', (tester) async {
    final taps = FakeFollowUpTaps();
    final caseId = await pumpWithFollowUp(tester, taps: taps);

    taps.tap(caseId);
    await tester.pumpAndSettle();

    expect(location(tester), Routes.followUp(caseId));
  });

  testWidgets('a notification that launched the app opens its follow-up', (
    tester,
  ) async {
    final caseId = await treatedCase(store, ids, presented);
    await pumpApp(
      tester,
      store: store,
      ids: ids,
      clock: clock,
      copy: resultCopy(),
      followUpTaps: FakeFollowUpTaps(launched: caseId),
    );

    expect(location(tester), Routes.followUp(caseId));
  });

  testWidgets(
    'a notification that both launched the app and taps again opens once (F1)',
    (tester) async {
      final caseId = await treatedCase(store, ids, presented);
      final taps = FakeFollowUpTaps(launched: caseId);
      await pumpApp(
        tester,
        store: store,
        ids: ids,
        clock: clock,
        copy: resultCopy(),
        followUpTaps: taps,
      );
      expect(location(tester), Routes.followUp(caseId));

      // The same case's notification is repeated on `taps` — a real implementation
      // isn't guaranteed to deliver the launch tap through only one channel, and a
      // repeated tap on the same notification arrives on `taps` again either way.
      taps.tap(caseId);
      await tester.pumpAndSettle();

      expect(
        find.byType(FollowUpScreen, skipOffstage: false),
        findsOneWidget,
        reason: 'one FollowUpScreen in the stack, not two',
      );
    },
  );

  testWidgets('the first treatment asks, once, to allow reminders (P2b-14)', (
    tester,
  ) async {
    final permission = FakeNotificationPermission();
    tallScreen(tester);
    await pumpApp(
      tester,
      voice: voice,
      store: store,
      copy: resultCopy(),
      reminders: reminders,
      permission: permission,
    );
    await go(
      tester,
      Routes.diagnose,
      extra: const CapturedPhoto(path: '/files/evidence/1.jpg', problems: []),
    );
    await settleToResult(tester);

    expect(voice.said, contains(UiKeys.followUpWillRemind));
    expect(reminders.scheduled, hasLength(2));
    await tap(tester, 'remind-allow');

    expect(permission.requests, 1);
    expect(find.byKey(const Key('remind-card')), findsNothing);
  });

  // Asked the first time a follow-up is scheduled (P2b-14), not at every treatment: a
  // farmer who said "not now" keeps the Home card (F6).
  testWidgets(
    "a later case's treatment asks nothing once another case has a follow-up",
    (tester) async {
      await treatedCase(store, ids, presented);
      final permission = FakeNotificationPermission();
      tallScreen(tester);
      await pumpApp(
        tester,
        voice: voice,
        store: store,
        ids: ids,
        copy: resultCopy(),
        reminders: reminders,
        permission: permission,
      );
      await go(
        tester,
        Routes.diagnose,
        extra: const CapturedPhoto(path: '/files/evidence/1.jpg', problems: []),
      );
      await settleToResult(tester);

      expect(location(tester), Routes.result);
      expect(
        store.all.where((e) => e.type == CaseEventType.followUpScheduled),
        hasLength(2),
        reason: 'this case scheduled its own follow-up',
      );
      expect(find.byKey(const Key('remind-card')), findsNothing);
      expect(voice.said, isNot(contains(UiKeys.followUpWillRemind)));
      expect(permission.requests, 0);
    },
  );

  testWidgets('with reminders already allowed, nothing is asked', (
    tester,
  ) async {
    tallScreen(tester);
    await pumpApp(
      tester,
      copy: resultCopy(),
      permission: FakeNotificationPermission(isGranted: true),
    );
    await go(
      tester,
      Routes.diagnose,
      extra: const CapturedPhoto(path: '/files/evidence/1.jpg', problems: []),
    );
    await settleToResult(tester);

    expect(find.byKey(const Key('remind-card')), findsNothing);
  });

  testWidgets('"not now" dismisses the reminder card without asking (F1)', (
    tester,
  ) async {
    tallScreen(tester);
    final permission = FakeNotificationPermission();
    await pumpApp(
      tester,
      copy: resultCopy(),
      reminders: reminders,
      permission: permission,
    );
    await go(
      tester,
      Routes.diagnose,
      extra: const CapturedPhoto(path: '/files/evidence/1.jpg', problems: []),
    );
    await settleToResult(tester);

    await tap(tester, 'remind-not-now');

    expect(permission.requests, 0);
    expect(find.byKey(const Key('remind-card')), findsNothing);
  });

  testWidgets('a double tap on "allow" requests permission once (F1)', (
    tester,
  ) async {
    tallScreen(tester);
    final permission = FakeNotificationPermission();
    await pumpApp(
      tester,
      copy: resultCopy(),
      reminders: reminders,
      permission: permission,
    );
    await go(
      tester,
      Routes.diagnose,
      extra: const CapturedPhoto(path: '/files/evidence/1.jpg', problems: []),
    );
    await settleToResult(tester);

    await tester.tap(find.byKey(const Key('remind-allow')));
    await tester.tap(
      find.byKey(const Key('remind-allow')),
      warnIfMissed: false,
    );
    await tester.pumpAndSettle();

    expect(permission.requests, 1);
  });

  testWidgets('allowing reminders survives a failed permission request (F9)', (
    tester,
  ) async {
    tallScreen(tester);
    final permission = FakeNotificationPermission()
      ..requestError = StateError('permission plugin crashed');
    await pumpApp(
      tester,
      copy: resultCopy(),
      reminders: reminders,
      permission: permission,
    );
    await go(
      tester,
      Routes.diagnose,
      extra: const CapturedPhoto(path: '/files/evidence/1.jpg', problems: []),
    );
    await settleToResult(tester);

    await tap(tester, 'remind-allow');

    expect(permission.requests, 1);
    expect(find.byKey(const Key('remind-card')), findsNothing);
    // The result screen is still usable: nothing thrown to it, other actions remain.
    expect(location(tester), Routes.result);
    expect(find.byKey(const Key('not-right')), findsOneWidget);
  });
}
