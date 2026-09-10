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

final class _UuidV7Ids implements IdGenerator {
  @override
  EventId newEventId() => EventId(const Uuid().v7());
}

final class _SystemClock implements Clock {
  @override
  DateTime now() => DateTime.now().toUtc();
}

void main() {
  test(
    'Phase 0 exit: a placeholder-scored case reaches the backend, idempotently',
    () async {
      final baseUrl = Uri.parse(
        Platform.environment['FASOL_API_URL'] ?? 'http://localhost:8000',
      );
      const uuid = Uuid();
      const contentVersion = 'fixture-rice@0.1.0';
      final device = DeviceContext(
        organizationId: OrganizationId(uuid.v7()),
        deviceId: DeviceId(uuid.v7()),
      );
      final caseId = CaseId(uuid.v7());
      final profileId = ProfileId(uuid.v7());

      final model = PlaceholderModel.fromJson(
        jsonDecode(
              File(
                '../../../contracts/fixtures/v1/placeholder/confident_blb.json',
              ).readAsStringSync(),
            )
            as Map<String, Object?>,
      );
      final store = InMemoryCaseEventStore();
      final rules = FakeAgronomyRules(
        activeVersion: contentVersion,
        packs: {
          contentVersion: CaseRules(
            modelEligible: {
              EvidenceType.leafCloseup,
              EvidenceType.lesionMargin,
            },
          ),
        },
      );
      final models = InMemoryModelRegistry(
        activeVersion: model.modelVersion,
        installed: {
          model.modelVersion: InstalledModel(
            model: model,
            calibration: const Calibration(
              temperature: 1,
              defaultFloor: 0.5,
              verySureAt: 0.85,
              fairlySureAt: 0.65,
            ),
          ),
        },
      );
      final ids = _UuidV7Ids();
      final clock = _SystemClock();
      final client = SyncPushClient(
        baseUrl: baseUrl,
        httpClient: http.Client(),
        authHeaders: {
          'X-Dev-Device-Id': device.deviceId,
          'X-Dev-Org-Id': device.organizationId,
        },
      );

      final handle = HandleCaseCommand(
        store: store,
        rules: rules,
        models: models,
        clock: clock,
        ids: ids,
        device: device,
      );
      final diagnose = DiagnoseEvidence(
        store: store,
        rules: rules,
        models: models,
        clock: clock,
        ids: ids,
        device: device,
      );
      final push = PushPendingEvents(
        outbox: store,
        gateway: client,
        device: device,
      );

      // 1–3: build a case, score it with the placeholder, decide with DecisionPolicy.
      expect(
        await handle(
          caseId: caseId,
          profileId: profileId,
          command: const OpenCase(cropId: 'rice', unionId: 'fixture-union'),
        ),
        isA<CaseUpdated>(),
      );
      final diagnosed = await diagnose(
        caseId: caseId,
        profileId: profileId,
        imagePath: 'leaf.jpg',
        evidenceType: EvidenceType.leafCloseup,
      );
      expect(
        diagnosed,
        isA<Diagnosed>().having(
          (d) => d.result.band,
          'band',
          ConfidenceBand.verySure,
        ),
      );

      // 4: push the events to the real local backend.
      final pushed = await push();
      expect(
        pushed,
        isA<Pushed>()
            .having((p) => p.accepted, 'accepted', 3)
            .having((p) => p.deadLettered, 'deadLettered', 0)
            .having((p) => p.retryLater, 'retryLater', 0),
      );
      expect(await store.pending(limit: 200), isEmpty);
      expect(await push(), isA<NothingToPush>());

      // 5: a lost acknowledgement. Pushing the same events again returns duplicates with the
      // same server_seq the device already recorded.
      final again = await client.push(
        deviceId: device.deviceId,
        events: store.all,
      );
      expect(again.rejected, isEmpty);
      expect([
        for (final a in again.accepted) a.duplicate,
      ], everyElement(isTrue));
      expect(
        [for (final a in again.accepted) a.serverSeq],
        [for (final e in store.all) store.serverSeqOf(e.eventId)],
      );
    },
  );
}
