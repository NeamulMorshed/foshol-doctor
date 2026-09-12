import 'dart:async';

import 'package:fd_application/fd_application.dart';
import 'package:fd_application/testing.dart';
import 'package:fd_domain/fd_domain.dart';
import 'package:test/test.dart';

const pack = 'fixture-rice@0.1.0';
const profileId = ProfileId('01920000-0000-7000-8000-0000000000f1');
const caseA = CaseId('01920000-0000-7000-8000-0000000000c1');
const caseB = CaseId('01920000-0000-7000-8000-0000000000c2');
final blb = TreatmentTemplate(
  treatmentId: 'blb_standard',
  problemId: 'bacterial_leaf_blight',
  steps: const [
    TreatmentStep(key: 'treatment.blb.step.drain', kind: StepKind.free),
  ],
  doNotKeys: const ['treatment.blb.do_not.urea'],
  followUpDays: 3,
);

// Holds its first replaceAll until released, as a slow platform call would.
final class HeldScheduler implements ReminderScheduler {
  final release = Completer<void>();
  final scheduled = <FollowUpReminder>[];
  var calls = 0;

  @override
  Future<bool> replaceAll(List<FollowUpReminder> reminders) async {
    if (++calls == 1) await release.future;
    scheduled
      ..clear()
      ..addAll(reminders);
    return true;
  }
}

void main() {
  late InMemoryCaseEventStore store;
  late HandleCaseCommand cases;
  final now = DateTime.utc(2026, 9, 28, 8);

  setUp(() {
    store = InMemoryCaseEventStore();
    cases = HandleCaseCommand(
      store: store,
      rules: FakeAgronomyRules(
        activeVersion: pack,
        packs: {
          pack: CaseRules(treatments: [blb]),
        },
      ),
      models: InMemoryModelRegistry(
        activeVersion: 'placeholder-0.1.0',
        installed: const {},
      ),
      clock: FixedClock(now),
      ids: SequentialIds(),
      device: const DeviceContext(
        organizationId: OrganizationId('01920000-0000-7000-8000-0000000000a1'),
        deviceId: DeviceId('01920000-0000-7000-8000-0000000000d1'),
      ),
    );
  });

  Future<void> treated(CaseId caseId) async {
    for (final command in [
      const OpenCase(cropId: 'rice', unionId: 'u1'),
      PresentDiagnosis(
        problemId: 'bacterial_leaf_blight',
        band: ConfidenceBand.verySure,
        presentedAt: now,
      ),
    ]) {
      await cases(caseId: caseId, profileId: profileId, command: command);
    }
  }

  test('schedules the due-day notification and its one reminder', () async {
    await treated(caseA);
    final scheduler = FakeReminderScheduler();

    final outcome = await RebuildReminders(
      store: store,
      scheduler: scheduler,
      clock: FixedClock(now),
    )();

    expect(outcome, isA<RemindersRebuilt>().having((r) => r.count, 'count', 2));
    expect(
      [for (final r in scheduler.scheduled) r.at],
      [DateTime.utc(2026, 10, 1, 3), DateTime.utc(2026, 10, 3, 3)],
    );
    expect(
      [for (final r in scheduler.scheduled) r.notificationId],
      [
        FollowUpPolicy.notificationId(caseA, 0),
        FollowUpPolicy.notificationId(caseA, 1),
      ],
    );
  });

  test('an answered follow-up has none left', () async {
    await treated(caseA);
    await cases(
      caseId: caseA,
      profileId: profileId,
      command: const RecordOutcome(Outcome.worse),
    );
    final scheduler = FakeReminderScheduler();

    await RebuildReminders(
      store: store,
      scheduler: scheduler,
      clock: FixedClock(now),
    )();

    expect(scheduler.scheduled, isEmpty);
    expect(
      scheduler.calls,
      1,
      reason: 'an empty set still cancels what was scheduled',
    );
  });

  test('a scheduler that fails is an outcome, not a crash (F9)', () async {
    await treated(caseA);

    final outcome = await RebuildReminders(
      store: store,
      scheduler: FakeReminderScheduler(fails: true),
      clock: FixedClock(now),
    )();

    expect(outcome, isA<RemindersUnavailable>());
  });

  test('two rebuilds at once end with every reminder scheduled (F7)', () async {
    await treated(caseA);
    final scheduler = HeldScheduler();
    final rebuild = RebuildReminders(
      store: store,
      scheduler: scheduler,
      clock: FixedClock(now),
    );

    final first = rebuild();
    await Future<void>.delayed(Duration.zero);
    await treated(caseB);
    final second = rebuild();
    scheduler.release.complete();
    await Future.wait([first, second]);

    expect({for (final r in scheduler.scheduled) r.caseId}, {caseA, caseB});
  });
}
