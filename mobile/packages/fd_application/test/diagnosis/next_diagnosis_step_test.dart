import 'package:fd_application/fd_application.dart';
import 'package:fd_application/testing.dart';
import 'package:fd_domain/fd_domain.dart';
import 'package:test/test.dart';

import '../support/fakes.dart';

const pack = 'fixture-rice@0.1.0';
const modelVersion = 'placeholder-0.1.0';
const caseId = CaseId('01920000-0000-7000-8000-0000000000c1');
const profileId = ProfileId('01920000-0000-7000-8000-0000000000f1');
const device = DeviceContext(
  organizationId: OrganizationId('01920000-0000-7000-8000-0000000000a1'),
  deviceId: DeviceId('01920000-0000-7000-8000-0000000000d1'),
);
const calibration = Calibration(
  temperature: 1,
  defaultFloor: 0.5,
  verySureAt: 0.85,
  fairlySureAt: 0.65,
);

final margin = EvidenceAsk(
  evidenceType: EvidenceType.lesionMargin,
  promptKey: 'ask.lesion_margin',
  exampleKey: 'photo.blb.2',
  between: {'bacterial_leaf_blight', 'brown_spot'},
);
final anotherLeaf = EvidenceAsk(
  evidenceType: EvidenceType.leafCloseup,
  promptKey: 'ask.leaf_closeup',
  exampleKey: 'photo.blb.1',
);

const lookAlike = {
  'bacterial_leaf_blight': 0.6,
  'brown_spot': 0.3,
  'tungro': 0.05,
  'healthy': 0.03,
  'not_rice_leaf': 0.02,
};
// With lookAlike, the combined answer is BLB at 0.852: "very sure".
const sharp = {
  'bacterial_leaf_blight': 0.95,
  'brown_spot': 0.02,
  'tungro': 0.01,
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
const belowFloor = {
  'bacterial_leaf_blight': 0.3,
  'brown_spot': 0.28,
  'tungro': 0.22,
  'healthy': 0.12,
  'not_rice_leaf': 0.08,
};
const healthy = {
  'healthy': 0.92,
  'bacterial_leaf_blight': 0.04,
  'brown_spot': 0.02,
  'tungro': 0.01,
  'not_rice_leaf': 0.01,
};

void main() {
  late HandleCaseCommand handle;
  late DiagnoseEvidence diagnose;
  late NextDiagnosisStep next;

  void world(List<Map<String, double>> answers, {int cap = 3}) {
    final store = InMemoryCaseEventStore();
    final rules = FakeAgronomyRules(
      activeVersion: pack,
      packs: {
        pack: CaseRules(
          maxExtraAsks: cap,
          modelEligible: {EvidenceType.leafCloseup, EvidenceType.lesionMargin},
          asks: [margin],
          defaultAsk: anotherLeaf,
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
      activeVersion: modelVersion,
      installed: {
        modelVersion: InstalledModel(
          model: SequencedModel(modelVersion, answers),
          calibration: calibration,
        ),
      },
    );
    final clock = FixedClock(DateTime.utc(2026, 9, 28, 8));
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
    next = NextDiagnosisStep(
      read: ReadCase(store: store, rules: rules, models: models),
      models: models,
    );
  }

  Future<CaseOutcome> command(CaseCommand c) =>
      handle(caseId: caseId, profileId: profileId, command: c);

  Future<void> openAndShoot([
    EvidenceType type = EvidenceType.leafCloseup,
  ]) async {
    await command(const OpenCase(cropId: 'rice', unionId: 'u1'));
    await diagnose(
      caseId: caseId,
      profileId: profileId,
      imagePath: 'leaf.jpg',
      evidenceType: type,
    );
  }

  Matcher showsResult({EvidenceAsk? moreAsk}) =>
      isA<ShowResult>().having((s) => s.moreAsk, 'moreAsk', moreAsk);

  test(
    'a look-alike asks for the shot that separates them (rows 13–14)',
    () async {
      world([lookAlike]);
      await openAndShoot();

      expect(
        await next(caseId),
        isA<AskForMore>().having((a) => a.ask, 'ask', margin),
      );
    },
  );

  test('the asked-for photo settles it, then incidence (row 16)', () async {
    world([lookAlike, sharp]);
    await openAndShoot();
    await command(
      const RequestEvidence(evidenceType: EvidenceType.lesionMargin),
    );
    await diagnose(
      caseId: caseId,
      profileId: profileId,
      imagePath: 'margin.jpg',
      evidenceType: EvidenceType.lesionMargin,
    );

    expect(await next(caseId), isA<CheckIncidence>());
  });

  test('"থাক" goes on to incidence', () async {
    world([lookAlike]);
    await openAndShoot();
    await command(
      const RequestEvidence(evidenceType: EvidenceType.lesionMargin),
    );
    await command(const SkipEvidence());

    expect(await next(caseId), isA<CheckIncidence>());
  });

  test('once incidence is recorded, the result', () async {
    world([sharp]);
    await openAndShoot();
    expect(await next(caseId), isA<CheckIncidence>());

    await command(const RecordIncidence(Incidence.skipped()));

    expect(await next(caseId), showsResult());
  });

  test(
    'below the floor: the result, with one more photo while the case can ask',
    () async {
      world([belowFloor]);
      await openAndShoot();
      expect(await next(caseId), showsResult(moreAsk: anotherLeaf));

      for (final type in [
        EvidenceType.lesionMargin,
        EvidenceType.leafCloseup,
        EvidenceType.wholePlant,
      ]) {
        await command(RequestEvidence(evidenceType: type));
      }

      expect(await next(caseId), showsResult());
    },
  );

  test('out of scope and healthy go straight to the result', () async {
    for (final scores in [notRice, healthy]) {
      world([scores]);
      await openAndShoot();
      expect(await next(caseId), showsResult(), reason: '$scores');
    }
  });

  // Incidence is asked only after a named answer (phase-2b P2b-6).
  test('healthy never goes to incidence, even with a cap of 0', () async {
    world([healthy], cap: 0);
    await openAndShoot();
    expect(await next(caseId), showsResult());
  });

  test('healthy never goes to incidence once the cap is reached', () async {
    world([healthy]);
    await openAndShoot();
    for (final type in [
      EvidenceType.lesionMargin,
      EvidenceType.leafCloseup,
      EvidenceType.wholePlant,
    ]) {
      await command(RequestEvidence(evidenceType: type));
    }
    expect(await next(caseId), showsResult());
  });

  test('a label the pack has no content for never goes to incidence', () async {
    world([
      {
        'leaf_blast': 0.9,
        'bacterial_leaf_blight': 0.04,
        'brown_spot': 0.03,
        'healthy': 0.02,
        'not_rice_leaf': 0.01,
      },
    ], cap: 0);
    await openAndShoot();
    expect(await next(caseId), showsResult());
  });

  test('a named answer at the cap still goes to incidence', () async {
    world([lookAlike], cap: 0);
    await openAndShoot();
    expect(await next(caseId), isA<CheckIncidence>());
  });

  test('a describe-path answer goes straight to the result', () async {
    world([sharp]);
    await command(const OpenCase(cropId: 'rice', unionId: 'u1'));
    await command(
      RecordInference(
        InferenceResult(
          modelVersion: 'describe-rules@$pack',
          contentVersion: pack,
          candidates: const [Candidate('bacterial_leaf_blight', 0.7)],
          band: ConfidenceBand.fairlySure,
          abstainReason: null,
          observedSigns: const [],
          evidenceCount: 4,
        ),
      ),
    );

    expect(await next(caseId), showsResult());
  });
}
