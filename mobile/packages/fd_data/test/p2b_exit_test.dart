@Tags(['integration'])
library;

import 'dart:convert';
import 'dart:io';

import 'package:fd_application/fd_application.dart';
import 'package:fd_application/testing.dart';
import 'package:fd_content/fd_content.dart';
import 'package:fd_data/fd_data.dart';
import 'package:fd_domain/fd_domain.dart';
import 'package:fd_inference/fd_inference.dart';
import 'package:http/http.dart' as http;
import 'package:test/test.dart';
import 'package:uuid/uuid.dart';

import 'support/ecdsa_p256_key.dart';

final _env = Platform.environment;
final api = Uri.parse(_env['FASOL_API_URL'] ?? 'http://localhost:8000');
final tus = Uri.parse(
  _env['FASOL_TUS_URL'] ?? 'http://localhost:1080/v1/media/',
);
const _uuid = Uuid();

void main() {
  test('Phase 2b exit: a two-photo case with incidence, a dispute and a "worse" follow-up, '
      'and a described case, all offline, all sync', () async {
    final code = _env['FASOL_ENROLMENT_CODE'];
    final org = _env['FASOL_ORG_ID'];
    if (code == null || org == null) {
      fail(
        'set FASOL_ORG_ID and FASOL_ENROLMENT_CODE (phase-2b-plan.md Task 12)',
      );
    }
    final device = DeviceContext(
      organizationId: OrganizationId(org),
      deviceId: DeviceId(_uuid.v7()),
    );
    final dir = await Directory.systemTemp.createTemp('fd_p2b_exit');
    addTearDown(() => dir.delete(recursive: true));
    final dbFile = File('${dir.path}/fasol.sqlite');
    File photo(String name) =>
        File('${dir.path}/$name')
          ..writeAsBytesSync([for (var i = 0; i < 200 * 1024; i++) i % 251]);
    final leaf = photo('leaf.jpg');
    final margin = photo('margin.jpg');
    final rules = PackAgronomyRules(
      await PackShelf.open([
        DirectoryPackSource(Directory('../fd_content/test/fixtures/baseline')),
      ], appVersion: '0.1.0'),
    );
    // A look-alike, then a lesion margin that settles it (contracts/fixtures).
    final models = StaticModelRegistry(
      InstalledModel(
        model: PlaceholderModel.fromJson(
          jsonDecode(
                File(
                  '../../../contracts/fixtures/v1/placeholder/lookalike_then_margin.json',
                ).readAsStringSync(),
              )
              as Map<String, Object?>,
        ),
        calibration: const Calibration(
          temperature: 1,
          defaultFloor: 0.5,
          verySureAt: 0.85,
          fairlySureAt: 0.65,
        ),
      ),
    );
    final ids = UuidV7Ids();
    const clock = SystemClock();

    var db = FasolDatabase.file(dbFile);
    var store = DriftCaseEventStore(db);
    final profiles = DriftProfileStore(db);
    final cases = HandleCaseCommand(
      store: store,
      rules: rules,
      models: models,
      clock: clock,
      ids: ids,
      device: device,
    );
    final profile = await CompleteFirstRun(profiles: profiles, ids: ids)(
      role: ProfileRole.farmer,
      language: 'bn',
      unionId: 'fixture-union-1',
      cropId: 'rice',
    );
    final diagnosePhoto = DiagnosePhoto(
      profiles: profiles,
      ids: ids,
      cases: cases,
      diagnose: DiagnoseEvidence(
        store: store,
        rules: rules,
        models: models,
        clock: clock,
        ids: ids,
        device: device,
      ),
    );
    final next = NextDiagnosisStep(
      read: ReadCase(store: store, rules: rules, models: models),
      models: models,
    );
    Future<void> command(CaseId caseId, CaseCommand c) async => expect(
      await cases(caseId: caseId, profileId: profile.id, command: c),
      isA<CaseUpdated>(),
    );

    // 1. Offline: the first answer asks for the lesion margin; the second photo settles it.
    final first = await diagnosePhoto(imagePath: leaf.path) as PhotoDiagnosed;
    final caseId = first.caseId;
    final ask = (await next(caseId) as AskForMore).ask;
    expect(ask.evidenceType, EvidenceType.lesionMargin);
    await command(caseId, RequestEvidence(evidenceType: ask.evidenceType));
    final second =
        await diagnosePhoto(
              imagePath: margin.path,
              evidenceType: ask.evidenceType,
              caseId: caseId,
            )
            as PhotoDiagnosed;
    expect(second.result.band, ConfidenceBand.verySure);
    expect(second.result.evidenceCount, 2);
    expect(await next(caseId), isA<CheckIncidence>());
    await command(caseId, RecordIncidence(Incidence(checked: 4, affected: 3)));
    final shown = await PresentResult(cases: cases, store: store)(
      caseId: caseId,
      profileId: profile.id,
      result: second.result,
    );
    expect(shown.newFollowUp, isNotNull);
    await command(caseId, const RaiseDispute());

    // 2. The follow-up: two reminders, then none once it's answered.
    final scheduler = FakeReminderScheduler();
    final rebuild = RebuildReminders(
      store: store,
      scheduler: scheduler,
      clock: clock,
    );
    expect(
      await rebuild(),
      isA<RemindersRebuilt>().having((r) => r.count, 'count', 2),
    );
    await command(caseId, const RecordOutcome(Outcome.worse));
    expect(
      await rebuild(),
      isA<RemindersRebuilt>().having((r) => r.count, 'count', 0),
    );

    // 3. A described case: capped at "fairly sure".
    final described =
        await DescribeCase(
              profiles: profiles,
              ids: ids,
              cases: cases,
              rules: rules,
              models: models,
            )(
              partId: 'leaf',
              symptomId: 'margin_streaks',
              answers: const {
                'spread_fast': true,
                'neighbours_affected': true,
                'rain_or_flood': true,
              },
            )
            as Described;
    expect(described.result.band, ConfidenceBand.fairlySure);

    // 4. An app restart: 19 events and 2 photos wait.
    await db.close();
    db = FasolDatabase.file(dbFile);
    store = DriftCaseEventStore(db);
    addTearDown(db.close);
    expect(await store.waiting(), 21);

    // 5. Enrol, then one sync pass drains it.
    final raw = http.Client();
    addTearDown(raw.close);
    final key = EcdsaP256TestKey();
    final credentials = InMemoryCredentialStore();
    await DeviceEnrolmentService(
      client: EnrolmentClient(baseUrl: api, httpClient: raw),
      key: key,
      store: credentials,
      device: device,
      integrityToken: 'local-dev',
    ).enrol(code);
    final authed = AuthenticatedClient(
      raw,
      AuthSession(baseUrl: api, httpClient: raw, store: credentials, key: key),
    );
    final report = await SyncNow(
      push: PushPendingEvents(
        outbox: store,
        gateway: SyncPushClient(
          baseUrl: api,
          httpClient: authed,
          authHeaders: const {},
        ),
        device: device,
      ),
      upload: UploadPendingMedia(
        queue: store,
        gateway: TusClient(endpoint: tus, httpClient: authed),
      ),
      pull: ApplyPulledEvents(
        gateway: SyncPullClient(baseUrl: api, httpClient: authed),
        store: store,
      ),
    )();
    expect(report.complete, isTrue, reason: report.unavailable);
    expect((report.pushed, report.uploaded), (19, 2));
    expect(await store.waiting(), 0);

    // 6. Every Phase 2b type made the trip.
    final synced = {
      for (final e in await store.eventsFor(caseId)) e.type,
      for (final e in await store.eventsFor(described.caseId)) e.type,
    };
    expect(
      synced,
      containsAll([
        CaseEventType.evidenceRequested,
        CaseEventType.incidenceRecorded,
        CaseEventType.disputeRaised,
        CaseEventType.followUpScheduled,
        CaseEventType.outcomeRecorded,
        CaseEventType.contextAnswered,
        CaseEventType.inferenceRecorded,
      ]),
    );
  });
}
