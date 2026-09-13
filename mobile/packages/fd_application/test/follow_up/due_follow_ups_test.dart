import 'package:fd_application/fd_application.dart';
import 'package:fd_application/testing.dart';
import 'package:fd_domain/fd_domain.dart';
import 'package:test/test.dart';

const pack = 'fixture-rice@0.1.0';
const farmer = ProfileId('01920000-0000-7000-8000-0000000000f1');
const neighbour = ProfileId('01920000-0000-7000-8000-0000000000f2');
final blb = TreatmentTemplate(
  treatmentId: 'blb_standard',
  problemId: 'bacterial_leaf_blight',
  steps: const [
    TreatmentStep(key: 'treatment.blb.step.drain', kind: StepKind.free),
  ],
  doNotKeys: const ['treatment.blb.do_not.urea'],
  followUpDays: 3,
);

void main() {
  test("lists only this farmer's follow-ups, from their day", () async {
    final store = InMemoryCaseEventStore();
    final presented = DateTime.utc(2026, 9, 28, 8);
    final cases = HandleCaseCommand(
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
      clock: FixedClock(presented),
      ids: SequentialIds(),
      device: const DeviceContext(
        organizationId: OrganizationId('01920000-0000-7000-8000-0000000000a1'),
        deviceId: DeviceId('01920000-0000-7000-8000-0000000000d1'),
      ),
    );
    for (final (caseId, profile) in [
      (const CaseId('01920000-0000-7000-8000-0000000000c1'), farmer),
      (const CaseId('01920000-0000-7000-8000-0000000000c2'), neighbour),
    ]) {
      await cases(
        caseId: caseId,
        profileId: profile,
        command: const OpenCase(cropId: 'rice', unionId: 'u1'),
      );
      await cases(
        caseId: caseId,
        profileId: profile,
        command: PresentDiagnosis(
          problemId: 'bacterial_leaf_blight',
          band: ConfidenceBand.verySure,
          presentedAt: presented,
        ),
      );
    }

    final before = await DueFollowUps(
      store: store,
      clock: FixedClock(DateTime.utc(2026, 9, 30, 17)),
    )(farmer);
    final onTheDay = await DueFollowUps(
      store: store,
      clock: FixedClock(DateTime.utc(2026, 10, 1, 3)),
    )(farmer);

    expect(before, isEmpty);
    expect(
      [for (final c in onTheDay) c.caseId],
      [const CaseId('01920000-0000-7000-8000-0000000000c1')],
    );
  });
}
