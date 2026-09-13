import 'package:fd_application/fd_application.dart';
import 'package:fd_application/testing.dart';
import 'package:fd_domain/fd_domain.dart';
import 'package:test/test.dart';

const caseId = CaseId('01920000-0000-7000-8000-0000000000c1');
const profileId = ProfileId('01920000-0000-7000-8000-0000000000f1');
const device = DeviceContext(
  organizationId: OrganizationId('01920000-0000-7000-8000-0000000000a1'),
  deviceId: DeviceId('01920000-0000-7000-8000-0000000000d1'),
);
const packV1 = 'fixture-rice@0.1.0';
const packV2 = 'fixture-rice@0.2.0';
const modelV1 = 'placeholder-0.1.0';
const modelV2 = 'placeholder-0.2.0';
final now = DateTime.utc(2026, 9, 10, 8);

const openCase = OpenCase(cropId: 'rice', unionId: 'u1');
const requestMargin = RequestEvidence(evidenceType: EvidenceType.lesionMargin);

void main() {
  late InMemoryCaseEventStore store;
  late FakeAgronomyRules rules;
  late InMemoryModelRegistry models;
  late HandleCaseCommand handle;

  setUp(() {
    store = InMemoryCaseEventStore();
    rules = FakeAgronomyRules(
      activeVersion: packV1,
      packs: {packV1: CaseRules(maxExtraAsks: 1), packV2: CaseRules()},
    );
    models = InMemoryModelRegistry(activeVersion: modelV1, installed: {});
    handle = HandleCaseCommand(
      store: store,
      rules: rules,
      models: models,
      clock: FixedClock(now),
      ids: SequentialIds(),
      device: device,
    );
  });

  Future<CaseOutcome> run(CaseCommand command) =>
      handle(caseId: caseId, profileId: profileId, command: command);

  test('opening a case appends case_opened on the active pack', () async {
    final outcome = await run(openCase);

    expect(outcome, isA<CaseUpdated>());
    final event = store.all.single;
    expect(event.type, CaseEventType.caseOpened);
    expect(event.caseId, caseId);
    expect(event.profileId, profileId);
    expect(event.organizationId, device.organizationId);
    expect(event.deviceId, device.deviceId);
    expect(event.deviceTime, now);
    expect(event.contentVersion, packV1);
    expect(event.payload, {'crop_id': 'rice', 'union_id': 'u1'});
    expect(event.payloadSha256, canonicalSha256(event.payload));
    expect((outcome as CaseUpdated).events, [event]);
  });

  test('opening a case pins the active model version (plan §3.2)', () async {
    await run(openCase);

    expect(store.all.single.modelVersion, modelV1);
  });

  test('later events stay pinned to the pack the case opened with', () async {
    await run(openCase);
    rules.activeVersion = packV2;

    await run(requestMargin);

    expect(store.all.last.contentVersion, packV1);
  });

  test('later events keep the model version the case opened with', () async {
    await run(openCase);
    models.activeVersion = modelV2;

    await run(requestMargin);

    expect(store.all.last.modelVersion, modelV1);
  });

  test('the pinned pack decides, not the active one', () async {
    await run(openCase);
    await run(requestMargin);
    // packV2 allows three asks; the pack the case opened with allows one.
    rules.activeVersion = packV2;

    // A different evidence type: the still-outstanding lesionMargin ask would
    // otherwise be deduped by the evidence loop (F1) before the cap is even checked.
    final outcome = await run(
      const RequestEvidence(evidenceType: EvidenceType.wholePlant),
    );

    expect(
      outcome,
      isA<CaseCommandRejected>().having(
        (o) => o.reason,
        'reason',
        CaseRejection.extraAskCapReached,
      ),
    );
    expect(store.all, hasLength(2));
  });

  test('a rejected command appends nothing', () async {
    final outcome = await run(requestMargin);

    expect(
      outcome,
      isA<CaseCommandRejected>().having(
        (o) => o.reason,
        'reason',
        CaseRejection.notOpen,
      ),
    );
    expect(store.all, isEmpty);
  });

  test('a pack missing from the device is an outcome, not a crash', () async {
    rules.activeVersion = 'fixture-rice@9.9.9';

    final outcome = await run(openCase);

    expect(
      outcome,
      isA<ContentPackMissing>().having(
        (o) => o.contentVersion,
        'contentVersion',
        'fixture-rice@9.9.9',
      ),
    );
    expect(store.all, isEmpty);
  });
}
