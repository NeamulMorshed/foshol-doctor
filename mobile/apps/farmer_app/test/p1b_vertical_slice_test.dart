import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:fd_application/fd_application.dart';
import 'package:fd_application/testing.dart';
import 'package:fd_content/fd_content.dart';
import 'package:fd_data/fd_data.dart';
import 'package:fd_domain/fd_domain.dart';
import 'package:fd_farmer_ui/fd_farmer_ui.dart';
import 'package:fd_inference/fd_inference.dart';
import 'package:fd_ui_kit/fd_ui_kit.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

// Real adapters wherever a phone doesn't matter. Fakes only at the device's edges and at
// the network.
final class _Camera implements CaptureCamera {
  void Function(LumaFrame frame)? _onFrame;

  @override
  Future<CameraStart> start(void Function(LumaFrame frame) onFrame) async {
    _onFrame = onFrame;
    return CameraStart.started;
  }

  @override
  Widget preview() => const SizedBox();

  @override
  Future<String> takePicture() async => '/cache/raw.jpg';

  @override
  Future<void> stop() async {}

  // A sharp, well-lit, leaf-like frame (a glibc LCG), for the real frame check.
  void frame() {
    var s = 12345;
    _onFrame?.call(
      LumaFrame(
        bytes: Uint8List.fromList([
          for (var i = 0; i < 64 * 64; i++)
            ((s = (s * 1103515245 + 12345) & 0x7fffffff) >> 16) & 0xff,
        ]),
        width: 64,
        height: 64,
        rowStride: 64,
      ),
    );
  }
}

final class _Photos implements EvidencePhotos {
  @override
  Future<int> freeBytes() async => 1 << 30;

  @override
  Future<String> keep(String rawPath) async => '/files/evidence/1.jpg';

  @override
  Future<void> discard(String path) async {}
}

final class _Voice implements Voice {
  final said = <String>[];

  @override
  Future<bool> say(SpokenLine line) async {
    said.add(line.key);
    return true;
  }

  @override
  Future<void> stop() async {}
}

final class _Dialer implements Dialer {
  @override
  Future<void> dial(String number) async {}
}

final class _Trigger implements SyncTrigger {
  var calls = 0;

  @override
  void syncSoon() => calls++;
}

// Each reading is 200 ms after the last, so the coach analyses every frame.
final class _TickingClock implements Clock {
  var _time = DateTime.utc(2026, 9, 28, 8);

  @override
  DateTime now() => _time = _time.add(const Duration(milliseconds: 200));
}

// The network, once it comes back.
final class _Server implements SyncGateway, MediaGateway, PullGateway {
  var _serverSeq = 0;

  @override
  Future<PushResult> push({
    required DeviceId deviceId,
    required List<CaseEvent> events,
  }) async => PushResult(
    accepted: [
      for (final e in events)
        AcceptedEvent(
          eventId: e.eventId,
          serverSeq: ++_serverSeq,
          duplicate: false,
        ),
    ],
    rejected: const [],
  );

  @override
  Future<void> upload(
    PendingMedia media, {
    required Future<void> Function(Uri uploadUrl) onCreated,
  }) => onCreated(Uri.parse('http://tus.test/v1/media/${media.evidenceId}'));

  @override
  Future<PullPage> pull({required int cursor, required int limit}) async =>
      PullPage(
        events: const [],
        nextCursor: cursor,
        hasMore: false,
        serverTime: DateTime.utc(2026, 9, 28, 9),
      );
}

const device = DeviceContext(
  organizationId: OrganizationId('01920000-0000-7000-8000-0000000000a1'),
  deviceId: DeviceId('01920000-0000-7000-8000-0000000000d1'),
);

void main() {
  testWidgets(
    'Phase 1b exit: first run to a written case offline, drained when the network returns',
    (tester) async {
      tester.view.physicalSize = const Size(1080, 5000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      // File IO runs outside the test's fake clock.
      final (shelf, installed) = (await tester.runAsync(() async {
        final shelf = await PackShelf.open([
          DirectoryPackSource(
            Directory('../../packages/fd_content/test/fixtures/baseline'),
          ),
        ], appVersion: '0.1.0');
        Map<String, Object?> asset(String name) =>
            jsonDecode(
                  File('assets/models/placeholder/$name').readAsStringSync(),
                )
                as Map<String, Object?>;
        return (
          shelf,
          InstalledModel(
            model: PlaceholderModel.fromJson(asset('model.json')),
            calibration: Calibration.fromJson(asset('calibration.json')),
          ),
        );
      }))!;
      final db = FasolDatabase.memory();
      addTearDown(db.close);
      final store = DriftCaseEventStore(db);
      final catalogue = PackCatalogue(shelf);
      final copy = (await catalogue.forVersion(catalogue.activeVersion))!;
      final camera = _Camera();
      final voice = _Voice();
      final trigger = _Trigger();

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            catalogueProvider.overrideWithValue(catalogue),
            activeCopyProvider.overrideWithValue(copy),
            voiceProvider.overrideWithValue(voice),
            dialerProvider.overrideWithValue(_Dialer()),
            profileStoreProvider.overrideWithValue(DriftProfileStore(db)),
            idGeneratorProvider.overrideWithValue(UuidV7Ids()),
            initialProfileProvider.overrideWithValue(null),
            mediaQueueProvider.overrideWithValue(store),
            captureCameraProvider.overrideWithValue(camera),
            evidencePhotosProvider.overrideWithValue(_Photos()),
            frameQualityCheckProvider.overrideWithValue(
              const LaplacianFrameCheck(),
            ),
            clockProvider.overrideWithValue(_TickingClock()),
            caseEventStoreProvider.overrideWithValue(store),
            agronomyRulesProvider.overrideWithValue(PackAgronomyRules(shelf)),
            modelRegistryProvider.overrideWithValue(
              StaticModelRegistry(installed),
            ),
            deviceContextProvider.overrideWithValue(device),
            syncBacklogProvider.overrideWithValue(store),
            deviceEnrolmentProvider.overrideWithValue(
              FakeDeviceEnrolment(enrolled: true),
            ),
            syncTriggerProvider.overrideWithValue(trigger),
          ],
          child: const FasolApp(),
        ),
      );
      await tester.pumpAndSettle();

      Future<void> tapLine(String key) async {
        await tester.tap(find.text(copy.line(key)!.text));
        await tester.pumpAndSettle();
      }

      // First run: three taps to the camera.
      await tapLine(UiKeys.firstRunRoleFarmer);
      await tapLine('loc.fixture_union_1');
      await tapLine(UiKeys.allow);

      // Guided capture: a usable frame, then the shutter.
      camera.frame();
      await tester.pump();
      await tester.tap(find.byKey(const Key('shutter')));
      await tester.pumpAndSettle();

      // How widespread: skipped (Phase 2b).
      await tester.tap(find.byKey(const Key('incidence-skip')));
      await tester.pumpAndSettle();

      // The result, spoken, with its plan. Then one step done.
      expect(
        voice.said,
        containsAllInOrder([
          UiKeys.resultLikely,
          'problem.blb.name',
          UiKeys.resultPlan,
          'treatment.blb.step.drain',
          UiKeys.resultSaved,
        ]),
      );
      await tester.tap(find.byKey(const Key('done-treatment.blb.step.drain')));
      await tester.pumpAndSettle();

      // All of it is on the device, waiting. Nothing touched the network.
      expect(
        [for (final e in await store.pending(limit: 50)) e.type],
        [
          CaseEventType.caseOpened,
          CaseEventType.evidenceAdded,
          CaseEventType.inferenceRecorded,
          CaseEventType.incidenceRecorded,
          CaseEventType.diagnosisPresented,
          CaseEventType.treatmentIssued,
          CaseEventType.followUpScheduled,
          CaseEventType.actionTaken,
        ],
      );
      expect(await store.waiting(), 9);
      expect(trigger.calls, greaterThanOrEqualTo(1));

      // The network returns: one pass drains it.
      final server = _Server();
      final report = await SyncNow(
        push: PushPendingEvents(outbox: store, gateway: server, device: device),
        upload: UploadPendingMedia(queue: store, gateway: server),
        pull: ApplyPulledEvents(gateway: server, store: store),
      )();
      expect((report.complete, report.pushed, report.uploaded), (true, 8, 1));
      expect(await store.waiting(), 0);
    },
  );
}
