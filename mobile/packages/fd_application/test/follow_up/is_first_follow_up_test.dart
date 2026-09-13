import 'package:fd_application/fd_application.dart';
import 'package:fd_application/testing.dart';
import 'package:fd_domain/fd_domain.dart';
import 'package:test/test.dart';

const pack = 'fixture-rice@0.1.0';
const farmer = ProfileId('01920000-0000-7000-8000-0000000000f1');
const first = CaseId('01920000-0000-7000-8000-0000000000c1');
const second = CaseId('01920000-0000-7000-8000-0000000000c2');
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
  late InMemoryCaseEventStore store;
  late HandleCaseCommand cases;
  late IsFirstFollowUp isFirst;

  setUp(() {
    store = InMemoryCaseEventStore();
    final presented = DateTime.utc(2026, 9, 28, 8);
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
      clock: FixedClock(presented),
      ids: SequentialIds(),
      device: const DeviceContext(
        organizationId: OrganizationId('01920000-0000-7000-8000-0000000000a1'),
        deviceId: DeviceId('01920000-0000-7000-8000-0000000000d1'),
      ),
    );
    isFirst = IsFirstFollowUp(store: store);
  });

  // Opens the case and presents a treated answer: one follow-up scheduled.
  Future<void> treat(CaseId caseId) async {
    for (final command in [
      const OpenCase(cropId: 'rice', unionId: 'u1'),
      PresentDiagnosis(
        problemId: 'bacterial_leaf_blight',
        band: ConfidenceBand.verySure,
        presentedAt: DateTime.utc(2026, 9, 28, 8),
      ),
    ]) {
      await cases(caseId: caseId, profileId: farmer, command: command);
    }
  }

  test("the phone's first follow-up is the first", () async {
    await treat(first);

    expect(await isFirst(first), isTrue);
  });

  test("a later case's follow-up is not the first", () async {
    await treat(first);
    await treat(second);

    expect(await isFirst(second), isFalse);
    expect(
      await isFirst(first),
      isFalse,
      reason: 'another case has one scheduled too',
    );
  });

  test('with no follow-up anywhere yet, it would be the first', () async {
    expect(await isFirst(first), isTrue);
  });
}
