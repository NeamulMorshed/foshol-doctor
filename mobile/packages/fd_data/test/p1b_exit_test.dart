@Tags(['integration'])
library;

import 'dart:convert';
import 'dart:io';

import 'package:fd_application/fd_application.dart';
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
  test(
    'Phase 1b exit: an offline diagnosis with its plan syncs, and a signed pack update is staged',
    () async {
      final code = _env['FASOL_ENROLMENT_CODE'];
      final org = _env['FASOL_ORG_ID'];
      final packKey = _env['FASOL_PACK_PUBLIC_KEY'];
      if (code == null || org == null || packKey == null) {
        fail(
          'set FASOL_ORG_ID, FASOL_ENROLMENT_CODE and FASOL_PACK_PUBLIC_KEY '
          '(phase-1b-plan.md Task 15)',
        );
      }
      final device = DeviceContext(
        organizationId: OrganizationId(org),
        deviceId: DeviceId(_uuid.v7()),
      );
      final dir = await Directory.systemTemp.createTemp('fd_p1b_exit');
      addTearDown(() => dir.delete(recursive: true));
      final dbFile = File('${dir.path}/fasol.sqlite');
      final photo = File('${dir.path}/leaf.jpg')
        ..writeAsBytesSync([for (var i = 0; i < 200 * 1024; i++) i % 251]);
      final baseline = DirectoryPackSource(
        Directory('../fd_content/test/fixtures/baseline'),
      );
      final rules = PackAgronomyRules(
        await PackShelf.open([baseline], appVersion: '0.1.0'),
      );
      final models = StaticModelRegistry(
        InstalledModel(
          model: PlaceholderModel.fromJson(
            jsonDecode(
                  File(
                    '../../../contracts/fixtures/v1/placeholder/confident_blb.json',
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

      // 1. Offline: first run, a diagnosis, the result, one step done.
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
      final diagnosed =
          await DiagnosePhoto(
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
              )(imagePath: photo.path)
              as PhotoDiagnosed;
      final shown = await PresentResult(cases: cases, store: store)(
        caseId: diagnosed.caseId,
        profileId: profile.id,
        result: diagnosed.result,
      );
      expect(shown.treatment?.treatmentId, 'blb_standard');
      expect(
        await cases(
          caseId: diagnosed.caseId,
          profileId: profile.id,
          command: const TakeAction(stepKey: 'treatment.blb.step.drain'),
        ),
        isA<CaseUpdated>(),
      );

      // 2. An app restart.
      await db.close();
      db = FasolDatabase.file(dbFile);
      store = DriftCaseEventStore(db);
      addTearDown(db.close);
      expect(await store.waiting(), 8);

      // 3. Enrol, then one sync pass.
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
        AuthSession(
          baseUrl: api,
          httpClient: raw,
          store: credentials,
          key: key,
        ),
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
      expect((report.pushed, report.uploaded), (7, 1));
      expect(await store.waiting(), 0);

      // 4. The signed pack 0.2.0 that CI published reaches the device.
      final packs = Directory('${dir.path}/packs');
      final update = await UpdateContentPack(
        updates: ManifestClient(baseUrl: api, httpClient: authed),
        installer: DirectoryPackInstaller(
          packs,
          publicKey: base64Decode(packKey),
        ),
        appVersion: '0.1.0',
      )();
      expect(
        update,
        isA<PackStaged>().having(
          (s) => s.contentVersion,
          'version',
          'fixture-rice@0.2.0',
        ),
      );
      expect(
        (update as PackStaged).downloadedBytes,
        lessThan(3 * 1024 * 1024),
        reason: 'incremental update budget (PRD §19)',
      );
      final next = await PackShelf.open([
        baseline,
        ...DirectoryPackInstaller.installedPacks(packs),
      ], appVersion: '0.1.0');
      expect(PackAgronomyRules(next).activeVersion, 'fixture-rice@0.2.0');
      expect(
        await PackAgronomyRules(next).forVersion('fixture-rice@0.1.0'),
        isNotNull,
        reason: 'the synced case keeps the pack it opened with',
      );
    },
  );
}
