@Tags(['integration'])
library;

import 'dart:convert';
import 'dart:io';

import 'package:fd_application/fd_application.dart';
import 'package:fd_application/testing.dart';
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
const pack = 'fixture-rice@0.1.0';
const _uuid = Uuid();

// Real UUIDv7 ids: event ids are global on the server, so every run needs fresh ones.
final class UuidIds implements IdGenerator {
  @override
  EventId newEventId() => EventId(_uuid.v7());
}

void main() {
  test(
    'Phase 1a exit: an offline case survives a restart, then syncs through an enrolled device',
    () async {
      final code = _env['FASOL_ENROLMENT_CODE'];
      final org = _env['FASOL_ORG_ID'];
      if (code == null || org == null) {
        fail(
          'set FASOL_ORG_ID and FASOL_ENROLMENT_CODE (phase-1a-plan.md Task 14)',
        );
      }
      final device = DeviceContext(
        organizationId: OrganizationId(org),
        deviceId: DeviceId(_uuid.v7()),
      );
      final caseId = CaseId(_uuid.v7());
      final profileId = ProfileId(_uuid.v7());
      final dir = await Directory.systemTemp.createTemp('fd_p1a_exit');
      addTearDown(() => dir.delete(recursive: true));
      final dbFile = File('${dir.path}/fasol.sqlite');
      final photo = File('${dir.path}/leaf.jpg')
        ..writeAsBytesSync([for (var i = 0; i < 300 * 1024; i++) i % 251]);

      final placeholder = PlaceholderModel.fromJson(
        jsonDecode(
              File(
                '../../../contracts/fixtures/v1/placeholder/confident_blb.json',
              ).readAsStringSync(),
            )
            as Map<String, Object?>,
      );
      final rules = FakeAgronomyRules(
        activeVersion: pack,
        packs: {
          pack: CaseRules(modelEligible: {EvidenceType.leafCloseup}),
        },
      );
      final models = InMemoryModelRegistry(
        activeVersion: placeholder.modelVersion,
        installed: {
          placeholder.modelVersion: InstalledModel(
            model: placeholder,
            calibration: const Calibration(
              temperature: 1,
              defaultFloor: 0.5,
              verySureAt: 0.85,
              fairlySureAt: 0.65,
            ),
          ),
        },
      );
      final clock = FixedClock(DateTime.now().toUtc());
      final ids = UuidIds();

      // 1. Offline: nothing below touches the network.
      var db = FasolDatabase.file(dbFile);
      var store = DriftCaseEventStore(db);
      expect(
        await HandleCaseCommand(
          store: store,
          rules: rules,
          models: models,
          clock: clock,
          ids: ids,
          device: device,
        )(
          caseId: caseId,
          profileId: profileId,
          command: const OpenCase(cropId: 'rice', unionId: 'fixture-union'),
        ),
        isA<CaseUpdated>(),
      );
      expect(
        await RecordConsent(
          store: store,
          rules: rules,
          clock: clock,
          ids: ids,
          device: device,
        )(
          profileId: profileId,
          command: const GrantConsent(consentTextVersion: 'bn-2026-09-v1'),
        ),
        isA<ConsentRecorded>(),
      );
      expect(
        await DiagnoseEvidence(
          store: store,
          rules: rules,
          models: models,
          clock: clock,
          ids: ids,
          device: device,
        )(
          caseId: caseId,
          profileId: profileId,
          imagePath: photo.path,
          evidenceType: EvidenceType.leafCloseup,
        ),
        isA<Diagnosed>().having((d) => d.result.abstain, 'abstain', isFalse),
      );

      // 2. An app restart.
      await db.close();
      db = FasolDatabase.file(dbFile);
      store = DriftCaseEventStore(db);
      addTearDown(db.close);
      expect(await store.pending(limit: 10), hasLength(4));
      expect(await store.pendingMedia(limit: 10), hasLength(1));

      // 3. Enrolment with a real P-256 key.
      final raw = http.Client();
      addTearDown(raw.close);
      final key = EcdsaP256TestKey();
      final credentials = InMemoryCredentialStore();
      await credentials.write(
        await EnrolmentClient(baseUrl: api, httpClient: raw).enrol(
          device: device,
          key: key,
          enrolmentCode: code,
          integrityToken: 'local-dev',
        ),
      );
      final session = AuthSession(
        baseUrl: api,
        httpClient: raw,
        store: credentials,
        key: key,
      );
      final authed = AuthenticatedClient(raw, session);
      final pushClient = SyncPushClient(
        baseUrl: api,
        httpClient: authed,
        authHeaders: const {},
      );
      SyncNow syncNow() => SyncNow(
        push: PushPendingEvents(
          outbox: store,
          gateway: pushClient,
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
      );

      // 4. One sync pass: metadata, then the photo, then pull.
      final first = await syncNow()();
      expect(first.complete, isTrue, reason: first.unavailable);
      expect(
        (first.pushed, first.deadLettered, first.uploaded, first.pulled),
        (4, 0, 1, 0),
      );
      expect(await store.pending(limit: 10), isEmpty);
      expect(await store.pendingMedia(limit: 10), isEmpty);
      final upload = await db
          .customSelect('SELECT upload_url FROM media_uploads')
          .getSingle();
      final head = await authed.head(
        Uri.parse(upload.read<String>('upload_url')),
        headers: {'Tus-Resumable': '1.0.0'},
      );
      expect(head.headers['upload-offset'], '${photo.lengthSync()}');

      // 5. A refresh signed with the device key, then a pass with nothing left to do.
      await session.refresh();
      final second = await syncNow()();
      expect((second.complete, second.pushed, second.uploaded), (true, 0, 0));

      // 6. Idempotent: the same events again are all duplicates.
      final again = await pushClient.push(
        deviceId: device.deviceId,
        events: await store.eventsFor(caseId),
      );
      expect([
        for (final a in again.accepted) a.duplicate,
      ], everyElement(isTrue));
      expect(again.rejected, isEmpty);
    },
  );
}
