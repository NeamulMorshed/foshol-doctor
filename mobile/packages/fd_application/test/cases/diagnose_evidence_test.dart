import 'package:fd_application/fd_application.dart';
import 'package:fd_application/testing.dart';
import 'package:fd_domain/fd_domain.dart';
import 'package:test/test.dart';

import '../support/fakes.dart';

const caseId = CaseId('01920000-0000-7000-8000-0000000000c1');
const profileId = ProfileId('01920000-0000-7000-8000-0000000000f1');
const device = DeviceContext(
  organizationId: OrganizationId('01920000-0000-7000-8000-0000000000a1'),
  deviceId: DeviceId('01920000-0000-7000-8000-0000000000d1'),
);
const pack = 'fixture-rice@0.1.0';
const modelV1 = 'placeholder-0.1.0';
const modelV2 = 'placeholder-0.2.0';
const calibration = Calibration(
  temperature: 1,
  defaultFloor: 0.5,
  verySureAt: 0.85,
  fairlySureAt: 0.65,
);
const blight = {
  'bacterial_leaf_blight': 0.9,
  'brown_spot': 0.05,
  'tungro': 0.03,
  'healthy': 0.01,
  'not_rice_leaf': 0.01,
};
const brownSpot = {
  'brown_spot': 0.9,
  'bacterial_leaf_blight': 0.05,
  'tungro': 0.03,
  'healthy': 0.01,
  'not_rice_leaf': 0.01,
};
const notRice = {
  'not_rice_leaf': 0.7,
  'bacterial_leaf_blight': 0.1,
  'brown_spot': 0.1,
  'tungro': 0.05,
  'healthy': 0.05,
};
const lookAlike = {
  'bacterial_leaf_blight': 0.6,
  'brown_spot': 0.3,
  'tungro': 0.05,
  'healthy': 0.03,
  'not_rice_leaf': 0.02,
};
const sharp = {
  'bacterial_leaf_blight': 0.95,
  'brown_spot': 0.02,
  'tungro': 0.01,
  'healthy': 0.01,
  'not_rice_leaf': 0.01,
};

void main() {
  late InMemoryCaseEventStore store;
  late FakeAgronomyRules rules;
  late InMemoryModelRegistry models;
  late ScriptedModel v1;
  late HandleCaseCommand handle;
  late DiagnoseEvidence diagnose;

  setUp(() {
    store = InMemoryCaseEventStore();
    rules = FakeAgronomyRules(
      activeVersion: pack,
      packs: {
        pack: CaseRules(
          modelEligible: {EvidenceType.leafCloseup, EvidenceType.lesionMargin},
        ),
      },
    );
    v1 = ScriptedModel(modelV1, blight);
    models = InMemoryModelRegistry(
      activeVersion: modelV1,
      installed: {
        modelV1: InstalledModel(model: v1, calibration: calibration),
        modelV2: InstalledModel(
          model: ScriptedModel(modelV2, brownSpot),
          calibration: calibration,
        ),
      },
    );
    final clock = FixedClock(DateTime.utc(2026, 9, 10, 8));
    final ids = SequentialIds();
    handle = HandleCaseCommand(
      store: store,
      rules: rules,
      models: models,
      clock: clock,
      ids: ids,
      device: device,
    );
    diagnose = DiagnoseEvidence(
      store: store,
      rules: rules,
      models: models,
      clock: clock,
      ids: ids,
      device: device,
    );
  });

  Future<CaseOutcome> openCase() => handle(
    caseId: caseId,
    profileId: profileId,
    command: const OpenCase(cropId: 'rice', unionId: 'u1'),
  );

  Future<DiagnoseOutcome> shoot(EvidenceType type) => diagnose(
    caseId: caseId,
    profileId: profileId,
    imagePath: 'leaf.jpg',
    evidenceType: type,
  );

  test(
    'an eligible photo is scored, decided and recorded on the case versions',
    () async {
      await openCase();

      final outcome = await shoot(EvidenceType.leafCloseup);

      expect(outcome, isA<Diagnosed>());
      final diagnosed = outcome as Diagnosed;
      expect(diagnosed.result.band, ConfidenceBand.verySure);
      expect(diagnosed.result.top.problemId, 'bacterial_leaf_blight');
      expect(
        [for (final e in diagnosed.events) e.type],
        [CaseEventType.evidenceAdded, CaseEventType.inferenceRecorded],
      );
      expect(diagnosed.events.last.payload, diagnosed.result.toJson());
      for (final event in diagnosed.events) {
        expect(event.contentVersion, pack);
        expect(event.modelVersion, modelV1);
      }
      expect(store.all.skip(1).toList(), diagnosed.events);
    },
  );

  test(
    'the case keeps the model it opened with after a newer one becomes active',
    () async {
      await openCase();
      models.activeVersion = modelV2;

      final outcome = await shoot(EvidenceType.leafCloseup) as Diagnosed;

      expect(outcome.result.modelVersion, modelV1);
      expect(outcome.result.top.problemId, 'bacterial_leaf_blight');
    },
  );

  test('the calibration comes from the same model pack as the model', () async {
    const strict = Calibration(
      temperature: 1,
      defaultFloor: 0.95,
      verySureAt: 0.98,
      fairlySureAt: 0.96,
    );
    models.installed[modelV1] = InstalledModel(model: v1, calibration: strict);
    await openCase();

    final outcome = await shoot(EvidenceType.leafCloseup) as Diagnosed;

    expect(outcome.result.abstainReason, AbstainReason.belowClassFloor);
  });

  test('the model sees the case crop and the evidence type', () async {
    await openCase();

    await shoot(EvidenceType.lesionMargin);

    expect(v1.inputs.single.cropId, 'rice');
    expect(v1.inputs.single.evidenceType, EvidenceType.lesionMargin);
  });

  test(
    'evidence the pack does not mark model-eligible is recorded, not scored',
    () async {
      await openCase();

      final outcome = await shoot(EvidenceType.wholePlant);

      expect(outcome, isA<EvidenceRecorded>());
      expect(
        [for (final e in (outcome as EvidenceRecorded).events) e.type],
        [CaseEventType.evidenceAdded],
      );
      expect(v1.inputs, isEmpty);
    },
  );

  test('a case that is not open takes no evidence', () async {
    final outcome = await shoot(EvidenceType.leafCloseup);

    expect(
      outcome,
      isA<DiagnoseRejected>().having(
        (o) => o.reason,
        'reason',
        CaseRejection.notOpen,
      ),
    );
    expect(store.all, isEmpty);
    expect(v1.inputs, isEmpty);
  });

  test(
    'a model pack missing from the device is an outcome, not a crash',
    () async {
      await openCase();
      models.installed.remove(modelV1);

      final outcome = await shoot(EvidenceType.leafCloseup);

      expect(
        outcome,
        isA<DiagnosisNeedsModelPack>().having(
          (o) => o.modelVersion,
          'modelVersion',
          modelV1,
        ),
      );
      expect(store.all, hasLength(1));
    },
  );

  test(
    'a content pack missing from the device is an outcome, not a crash',
    () async {
      await openCase();
      rules.packs.remove(pack);

      final outcome = await shoot(EvidenceType.leafCloseup);

      expect(
        outcome,
        isA<DiagnosisNeedsContentPack>().having(
          (o) => o.contentVersion,
          'contentVersion',
          pack,
        ),
      );
      expect(store.all, hasLength(1));
    },
  );

  void answerInTurn(List<Map<String, double>> answers) {
    models.installed[modelV1] = InstalledModel(
      model: SequencedModel(modelV1, answers),
      calibration: calibration,
    );
  }

  test(
    'each photo keeps its raw scores, and later photos are decided together',
    () async {
      answerInTurn([lookAlike, sharp]);
      await openCase();

      await shoot(EvidenceType.leafCloseup);
      final second = await shoot(EvidenceType.lesionMargin) as Diagnosed;

      expect(second.result.evidenceCount, 2);
      expect(second.result.band, ConfidenceBand.verySure);
      final added = [
        for (final e in store.all)
          if (e.type == CaseEventType.evidenceAdded)
            const EventCodec().decode(e) as EvidenceAdded,
      ];
      expect(
        [for (final a in added) a.modelScores!.scores],
        [lookAlike, sharp],
      );
    },
  );

  test('a decision never scores an earlier photo again (F3)', () async {
    final model = SequencedModel(modelV1, [lookAlike, sharp]);
    models.installed[modelV1] = InstalledModel(
      model: model,
      calibration: calibration,
    );
    await openCase();

    await shoot(EvidenceType.leafCloseup);
    await shoot(EvidenceType.lesionMargin);

    expect(model.inputs, hasLength(2));
  });

  test(
    'a photo that is not a rice leaf does not pull the next answer out of scope',
    () async {
      answerInTurn([notRice, blight]);
      await openCase();

      final first = await shoot(EvidenceType.leafCloseup) as Diagnosed;
      final second = await shoot(EvidenceType.leafCloseup) as Diagnosed;

      expect(first.result.abstainReason, AbstainReason.outOfScope);
      expect(second.result.abstainReason, isNull);
      expect(second.result.top.problemId, 'bacterial_leaf_blight');
    },
  );

  test('a kept low-quality photo is stored with its weight', () async {
    await openCase();

    await diagnose(
      caseId: caseId,
      profileId: profileId,
      imagePath: 'leaf.jpg',
      evidenceType: EvidenceType.leafCloseup,
      qualityWeight: 0.5,
    );

    final added =
        const EventCodec().decode(
              store.all.firstWhere(
                (e) => e.type == CaseEventType.evidenceAdded,
              ),
            )
            as EvidenceAdded;
    expect(added.qualityWeight, 0.5);
  });
}
