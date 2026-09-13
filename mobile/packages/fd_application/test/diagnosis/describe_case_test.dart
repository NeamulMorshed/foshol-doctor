import 'package:fd_application/fd_application.dart';
import 'package:fd_application/testing.dart';
import 'package:fd_domain/fd_domain.dart';
import 'package:test/test.dart';

const pack = 'fixture-rice@0.1.0';
const device = DeviceContext(
  organizationId: OrganizationId('01920000-0000-7000-8000-0000000000a1'),
  deviceId: DeviceId('01920000-0000-7000-8000-0000000000d1'),
);
const farmer = FarmerProfile(
  id: ProfileId('01920000-0000-7000-8000-0000000000f1'),
  enteredBy: ProfileRole.farmer,
  language: 'bn',
  unionId: 'fixture-union-1',
  cropId: 'rice',
);
const allYes = {
  'spread_fast': true,
  'neighbours_affected': true,
  'rain_or_flood': true,
};

final describeRules = DescribeRules(
  floor: 0.5,
  fairlySureAt: 0.65,
  symptoms: [
    DescribeSymptom(
      id: 'margin_streaks',
      part: 'leaf',
      scores: {
        'bacterial_leaf_blight': 0.6,
        'brown_spot': 0.15,
        'tungro': 0.15,
        'healthy': 0.1,
      },
    ),
  ],
  questions: [
    DescribeQuestion(
      id: 'spread_fast',
      yes: {'bacterial_leaf_blight': 1.5, 'tungro': 1.3},
      no: {'brown_spot': 1.3, 'healthy': 1.2},
    ),
    DescribeQuestion(
      id: 'neighbours_affected',
      yes: {'bacterial_leaf_blight': 1.3, 'tungro': 1.5, 'brown_spot': 1.2},
      no: {'healthy': 1.5},
    ),
    DescribeQuestion(
      id: 'rain_or_flood',
      yes: {'bacterial_leaf_blight': 1.6},
      no: {'brown_spot': 1.2},
    ),
  ],
);

void main() {
  late InMemoryCaseEventStore store;
  late InMemoryProfileStore profiles;
  late FakeAgronomyRules rules;
  late DescribeCase describe;

  setUp(() async {
    store = InMemoryCaseEventStore();
    profiles = InMemoryProfileStore();
    await profiles.saveActive(farmer);
    rules = FakeAgronomyRules(
      activeVersion: pack,
      packs: {
        pack: CaseRules(
          describe: describeRules,
          problemIds: [
            'bacterial_leaf_blight',
            'brown_spot',
            'tungro',
            'healthy',
            'not_rice_leaf',
          ],
        ),
      },
    );
    final models = InMemoryModelRegistry(
      activeVersion: 'placeholder-0.1.0',
      installed: const {},
    );
    final ids = SequentialIds();
    describe = DescribeCase(
      profiles: profiles,
      ids: ids,
      rules: rules,
      models: models,
      cases: HandleCaseCommand(
        store: store,
        rules: rules,
        models: models,
        clock: FixedClock(DateTime.utc(2026, 9, 28, 8)),
        ids: ids,
        device: device,
      ),
    );
  });

  List<CasePayload> payloads() => [
    for (final e in store.all) const EventCodec().decode(e),
  ];

  test(
    'the answers and a capped answer are recorded together, in a new case',
    () async {
      final outcome = await describe(
        partId: 'leaf',
        symptomId: 'margin_streaks',
        answers: allYes,
      );

      expect(outcome, isA<Described>());
      final result = (outcome as Described).result;
      expect(result.band, ConfidenceBand.fairlySure);
      expect(DescribeScorer.isDescribed(result), isTrue);
      expect(
        result.candidates.map((c) => c.problemId),
        isNot(contains('not_rice_leaf')),
      );
      final events = payloads();
      expect(
        events.first,
        isA<CaseOpened>().having((o) => o.fieldId, 'fieldId', isNotNull),
      );
      expect(events.whereType<ContextAnswered>(), [
        const ContextAnswered.part('leaf'),
        const ContextAnswered.symptom('margin_streaks'),
        const ContextAnswered.question('spread_fast', answer: true),
        const ContextAnswered.question('neighbours_affected', answer: true),
        const ContextAnswered.question('rain_or_flood', answer: true),
      ]);
      expect(events.last, InferenceRecorded(result));
      expect(store.all.map((e) => e.caseId).toSet(), {outcome.caseId});
    },
  );

  test(
    'when no picture matched, the questions are skipped and it abstains',
    () async {
      final outcome =
          await describe(partId: 'leaf', answers: allYes) as Described;

      expect(outcome.result.abstainReason, AbstainReason.belowClassFloor);
      expect(payloads().whereType<ContextAnswered>(), [
        const ContextAnswered.part('leaf'),
        const ContextAnswered.symptom(ContextAnswered.noSymptom),
      ]);
    },
  );

  test(
    "a follow-up's described check is linked to the case it follows",
    () async {
      const earlier = CaseId('01920000-0000-7000-8000-0000000000e1');

      final outcome = await describe(
        partId: 'leaf',
        symptomId: 'margin_streaks',
        answers: allYes,
        followsCaseId: earlier,
      );

      expect(outcome, isA<Described>());
      expect(
        payloads().first,
        isA<CaseOpened>().having(
          (o) => o.followsCaseId,
          'followsCaseId',
          earlier,
        ),
      );
    },
  );

  test('a pack without describe rules says so, and writes nothing', () async {
    rules.packs[pack] = CaseRules();

    final outcome = await describe(partId: 'leaf', symptomId: 'margin_streaks');

    expect(
      outcome,
      isA<DescribeFailed>().having(
        (f) => f.reason,
        'reason',
        DescribeFailure.noDescribeRules,
      ),
    );
    expect(store.all, isEmpty);
  });

  test('without a profile it says so', () async {
    final none = InMemoryProfileStore();
    final outcome = await DescribeCase(
      profiles: none,
      ids: SequentialIds(),
      rules: rules,
      models: InMemoryModelRegistry(
        activeVersion: 'placeholder-0.1.0',
        installed: const {},
      ),
      cases: describe.cases,
    )(partId: 'leaf');

    expect(
      outcome,
      isA<DescribeFailed>().having(
        (f) => f.reason,
        'reason',
        DescribeFailure.noProfile,
      ),
    );
  });
}
