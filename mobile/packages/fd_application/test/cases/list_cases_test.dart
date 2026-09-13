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
  test("lists only this farmer's cases, newest first", () async {
    final store = InMemoryCaseEventStore();
    final ids = SequentialIds();
    HandleCaseCommand cases(DateTime now) => HandleCaseCommand(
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
      ids: ids,
      device: const DeviceContext(
        organizationId: OrganizationId('01920000-0000-7000-8000-0000000000a1'),
        deviceId: DeviceId('01920000-0000-7000-8000-0000000000d1'),
      ),
    );

    // The farmer's older, closed case.
    await cases(DateTime.utc(2026, 9, 28, 8))(
      caseId: const CaseId('01920000-0000-7000-8000-0000000000c1'),
      profileId: farmer,
      command: const OpenCase(cropId: 'rice', unionId: 'u1'),
    );
    await cases(DateTime.utc(2026, 9, 28, 8))(
      caseId: const CaseId('01920000-0000-7000-8000-0000000000c1'),
      profileId: farmer,
      command: PresentDiagnosis(
        problemId: 'bacterial_leaf_blight',
        band: ConfidenceBand.verySure,
        presentedAt: DateTime.utc(2026, 9, 28, 8),
      ),
    );
    await cases(DateTime.utc(2026, 9, 28, 8))(
      caseId: const CaseId('01920000-0000-7000-8000-0000000000c1'),
      profileId: farmer,
      command: const CloseCase(),
    );

    // The farmer's newer, still-open case.
    await cases(DateTime.utc(2026, 9, 30, 8))(
      caseId: const CaseId('01920000-0000-7000-8000-0000000000c2'),
      profileId: farmer,
      command: const OpenCase(cropId: 'rice', unionId: 'u1'),
    );
    await cases(DateTime.utc(2026, 9, 30, 8))(
      caseId: const CaseId('01920000-0000-7000-8000-0000000000c2'),
      profileId: farmer,
      command: PresentDiagnosis(
        problemId: 'blast',
        band: ConfidenceBand.fairlySure,
        presentedAt: DateTime.utc(2026, 9, 30, 8),
      ),
    );

    // The neighbour's case, which must not show up in the farmer's khata.
    await cases(DateTime.utc(2026, 9, 29, 8))(
      caseId: const CaseId('01920000-0000-7000-8000-0000000000c3'),
      profileId: neighbour,
      command: const OpenCase(cropId: 'rice', unionId: 'u1'),
    );
    await cases(DateTime.utc(2026, 9, 29, 8))(
      caseId: const CaseId('01920000-0000-7000-8000-0000000000c3'),
      profileId: neighbour,
      command: PresentDiagnosis(
        problemId: 'bacterial_leaf_blight',
        band: ConfidenceBand.verySure,
        presentedAt: DateTime.utc(2026, 9, 29, 8),
      ),
    );

    final khata = await ListCases(store: store)(farmer);

    expect(
      [for (final c in khata) c.caseId],
      [
        const CaseId('01920000-0000-7000-8000-0000000000c2'),
        const CaseId('01920000-0000-7000-8000-0000000000c1'),
      ],
    );
    expect(khata[0].problemId, 'blast');
    expect(khata[0].closed, isFalse);
    expect(khata[1].problemId, 'bacterial_leaf_blight');
    expect(khata[1].closed, isTrue);
  });
}
