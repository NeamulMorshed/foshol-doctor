import 'dart:typed_data';

import 'package:fd_application/fd_application.dart';
import 'package:fd_application/testing.dart';
import 'package:fd_domain/fd_domain.dart';
import 'package:fd_farmer_ui/fd_farmer_ui.dart';
import 'package:fd_ui_kit/fd_ui_kit.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

final class FakeVoice implements Voice {
  final said = <String>[];

  @override
  Future<bool> say(SpokenLine line) async {
    said.add(line.key);
    return true;
  }

  @override
  Future<void> stop() async {}
}

final class FakeDialer implements Dialer {
  final dialled = <String>[];

  @override
  Future<void> dial(String number) async => dialled.add(number);
}

final class FakeCaptureCamera implements CaptureCamera {
  FakeCaptureCamera({this.startsWith = CameraStart.started});

  final CameraStart startsWith;
  void Function(LumaFrame frame)? _onFrame;
  var starts = 0;
  var stops = 0;
  var pictures = 0;

  // Set to make the next takePicture() fail, as a real camera occasionally does.
  Object? takePictureError;

  @override
  Future<CameraStart> start(void Function(LumaFrame frame) onFrame) async {
    starts++;
    _onFrame = onFrame;
    return startsWith;
  }

  @override
  Widget preview() => const SizedBox(key: Key('fake-preview'));

  @override
  Future<String> takePicture() async {
    if (takePictureError case final error?) throw error;
    return '/cache/raw-${++pictures}.jpg';
  }

  @override
  Future<void> stop() async => stops++;

  // Sends one frame to the screen; FakeFrameCheck decides what's wrong with it.
  void frame() => _onFrame?.call(
    LumaFrame(bytes: Uint8List(16), width: 4, height: 4, rowStride: 4),
  );
}

final class FakeEvidencePhotos implements EvidencePhotos {
  FakeEvidencePhotos({this.free = 1 << 30});

  int free;
  final kept = <String>[];
  final discarded = <String>[];

  // Set to make the next keep() fail, as a compression failure would.
  Object? keepError;

  @override
  Future<int> freeBytes() async => free;

  @override
  Future<String> keep(String rawPath) async {
    if (keepError case final error?) throw error;
    final path = '/files/evidence/${kept.length + 1}.jpg';
    kept.add(path);
    return path;
  }

  @override
  Future<void> discard(String path) async => discarded.add(path);
}

final class FakeFrameCheck implements FrameQualityCheck {
  List<QualityProblem> next = const [];

  @override
  List<QualityProblem> problems({
    required Uint8List luma,
    required int width,
    required int height,
    required int rowStride,
  }) => next;
}

final class MutableClock implements Clock {
  DateTime time = DateTime.utc(2026, 9, 28, 8);

  @override
  DateTime now() => time;

  void pass(Duration d) => time = time.add(d);
}

const testPackKeys = [
  'loc.fixture_district',
  'loc.fixture_upazila',
  'loc.fixture_union_1',
  'loc.fixture_union_2',
];

// Every line's text is "bn:<key>", so tests find copy without knowing Bangla.
PackCopy testCopy({
  List<String> extraKeys = const [],
  Map<String, ProblemCopy> problems = const {},
}) => PackCopy(
  contentVersion: 'fixture-rice@0.1.0',
  language: 'bn',
  callCentre: '16123',
  districts: [
    Place(
      id: 'fixture-district',
      nameKey: 'loc.fixture_district',
      children: [
        Place(
          id: 'fixture-upazila',
          nameKey: 'loc.fixture_upazila',
          children: [
            Place(id: 'fixture-union-1', nameKey: 'loc.fixture_union_1'),
            Place(id: 'fixture-union-2', nameKey: 'loc.fixture_union_2'),
          ],
        ),
      ],
    ),
  ],
  lines: {
    for (final key in [...UiKeys.all, ...testPackKeys, ...extraKeys])
      key: CopyLine(key: key, text: 'bn:$key'),
  },
  problems: problems,
);

const testProfile = FarmerProfile(
  id: ProfileId('01920000-0000-7000-8000-0000000000f1'),
  enteredBy: ProfileRole.farmer,
  language: 'bn',
  unionId: 'fixture-union-1',
  cropId: 'rice',
);

Future<void> pumpApp(
  WidgetTester tester, {
  FakeVoice? voice,
  FakeDialer? dialer,
  PackCopy? copy,
  bool firstRun = false,
  InMemoryProfileStore? profiles,
  SequentialIds? ids,
  InMemoryCaseEventStore? store,
  FakeCaptureCamera? camera,
  FakeEvidencePhotos? photos,
  FakeFrameCheck? frameCheck,
  MutableClock? clock,
}) async {
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        activeCopyProvider.overrideWithValue(copy ?? testCopy()),
        voiceProvider.overrideWithValue(voice ?? FakeVoice()),
        dialerProvider.overrideWithValue(dialer ?? FakeDialer()),
        profileStoreProvider.overrideWithValue(
          profiles ?? InMemoryProfileStore(),
        ),
        idGeneratorProvider.overrideWithValue(ids ?? SequentialIds()),
        initialProfileProvider.overrideWithValue(firstRun ? null : testProfile),
        mediaQueueProvider.overrideWithValue(store ?? InMemoryCaseEventStore()),
        captureCameraProvider.overrideWithValue(camera ?? FakeCaptureCamera()),
        evidencePhotosProvider.overrideWithValue(
          photos ?? FakeEvidencePhotos(),
        ),
        frameQualityCheckProvider.overrideWithValue(
          frameCheck ?? FakeFrameCheck(),
        ),
        clockProvider.overrideWithValue(clock ?? MutableClock()),
      ],
      child: const FasolApp(),
    ),
  );
  await tester.pumpAndSettle();
}

// go_router 17.5.0's `RouteMatchList.uri` deliberately excludes `ImperativeRouteMatch`
// entries (its own doc comment: "This uri only reflects RouteMatch that are not
// ImperativeRouteMatch"), so a `context.push` (Diagnose, from Home or the bar) never
// shows up in `.uri.path` — it would always read back as the branch left behind. Read
// the pushed route's own location when the top match is imperative, matching the
// drill-down go_router's own `GoRouteInformationParser.restoreRouteInformation` uses.
String location(WidgetTester tester) {
  final configuration = ProviderScope.containerOf(
    tester.element(find.byType(FasolApp)),
  ).read(routerProvider).routerDelegate.currentConfiguration;
  final last = configuration.matches.last;
  return last is ImperativeRouteMatch
      ? last.matchedLocation
      : configuration.uri.path;
}

String bn(String key) => 'bn:$key';
