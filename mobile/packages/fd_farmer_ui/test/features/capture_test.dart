import 'package:fd_domain/fd_domain.dart';
import 'package:fd_farmer_ui/fd_farmer_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/harness.dart';

Future<void> openCamera(WidgetTester tester) async {
  await tester.tap(find.byKey(const Key('diagnose-now')));
  await tester.pumpAndSettle();
  await tester.tap(find.byKey(const Key('start-photo')));
  await tester.pumpAndSettle();
}

// Frames arrive a little apart, as a camera sends them.
Future<void> sendFrame(
  WidgetTester tester,
  FakeCaptureCamera camera,
  MutableClock clock,
) async {
  clock.pass(const Duration(milliseconds: 200));
  camera.frame();
  await tester.pump();
}

bool shutterEnabled(WidgetTester tester) =>
    tester
        .widget<FilledButton>(
          find.descendant(
            of: find.byKey(const Key('shutter')),
            matching: find.byType(FilledButton),
          ),
        )
        .onPressed !=
    null;

void main() {
  late FakeVoice voice;
  late FakeCaptureCamera camera;
  late FakeEvidencePhotos photos;
  late FakeFrameCheck check;
  late MutableClock clock;

  setUp(() {
    voice = FakeVoice();
    camera = FakeCaptureCamera();
    photos = FakeEvidencePhotos();
    check = FakeFrameCheck();
    clock = MutableClock();
  });

  Future<void> pump(WidgetTester tester, {FakeDialer? dialer}) => pumpApp(
    tester,
    voice: voice,
    camera: camera,
    photos: photos,
    frameCheck: check,
    clock: clock,
    dialer: dialer,
  );

  testWidgets('the camera asks for a leaf and waits for a usable frame', (
    tester,
  ) async {
    await pump(tester);
    await openCamera(tester);

    expect(voice.said, contains(UiKeys.captureShowLeaf));
    expect(shutterEnabled(tester), isFalse);

    await sendFrame(tester, camera, clock);

    expect(shutterEnabled(tester), isTrue);
    expect(voice.said.last, UiKeys.captureReady);
  });

  testWidgets('a dark frame gets one spoken correction and no shutter', (
    tester,
  ) async {
    await pump(tester);
    await openCamera(tester);
    check.next = const [QualityProblem.tooDark, QualityProblem.blurry];

    await sendFrame(tester, camera, clock);

    expect(voice.said.last, UiKeys.captureMoreLight);
    expect(find.text(bn(UiKeys.captureMoreLight)), findsOneWidget);
    expect(shutterEnabled(tester), isFalse);
  });

  testWidgets('a usable photo is kept and goes straight to diagnosis', (
    tester,
  ) async {
    await pump(tester);
    await openCamera(tester);
    await sendFrame(tester, camera, clock);

    await tester.tap(find.byKey(const Key('shutter')));
    await tester.pumpAndSettle();

    expect(location(tester), Routes.incidence);
    expect(photos.kept, ['/files/evidence/1.jpg']);
    expect(camera.stops, greaterThanOrEqualTo(1));
  });

  testWidgets(
    'a camera failure stays on the camera with the shutter usable again',
    (tester) async {
      await pump(tester);
      await openCamera(tester);
      await sendFrame(tester, camera, clock);
      camera.takePictureError = StateError('camera error');

      await tester.tap(find.byKey(const Key('shutter')));
      await tester.pumpAndSettle();

      expect(location(tester), Routes.capture);
      expect(shutterEnabled(tester), isTrue);
      expect(voice.said.last, UiKeys.captureReady);
    },
  );

  testWidgets(
    'a keep failure stays on the camera with the shutter usable again',
    (tester) async {
      await pump(tester);
      await openCamera(tester);
      await sendFrame(tester, camera, clock);
      photos.keepError = StateError('compression failed');

      await tester.tap(find.byKey(const Key('shutter')));
      await tester.pumpAndSettle();

      expect(location(tester), Routes.capture);
      expect(shutterEnabled(tester), isTrue);
      expect(photos.kept, isEmpty);
      expect(voice.said.last, UiKeys.captureReady);
    },
  );

  testWidgets(
    'after eight bad seconds the shutter unlocks, and the photo is checked',
    (tester) async {
      await pump(tester);
      await openCamera(tester);
      check.next = const [QualityProblem.blurry];
      await sendFrame(tester, camera, clock);
      clock.pass(const Duration(seconds: 8));
      await sendFrame(tester, camera, clock);
      expect(shutterEnabled(tester), isTrue);

      await tester.tap(find.byKey(const Key('shutter')));
      await tester.pumpAndSettle();

      expect(location(tester), Routes.quality);
      expect(voice.said.last, UiKeys.qualityBlurry);
    },
  );

  Future<void> reachQualityScreen(WidgetTester tester) async {
    await pump(tester);
    await openCamera(tester);
    check.next = const [QualityProblem.blurry];
    await sendFrame(tester, camera, clock);
    clock.pass(const Duration(seconds: 8));
    await sendFrame(tester, camera, clock);
    await tester.tap(find.byKey(const Key('shutter')));
    await tester.pumpAndSettle();
  }

  testWidgets('retake discards the photo and opens the camera again', (
    tester,
  ) async {
    await reachQualityScreen(tester);

    await tester.tap(find.byKey(const Key('retake')));
    await tester.pumpAndSettle();

    expect(photos.discarded, ['/files/evidence/1.jpg']);
    expect(location(tester), Routes.capture);
    expect(camera.starts, 2);
  });

  testWidgets('"use anyway" takes the photo on to diagnosis', (tester) async {
    await reachQualityScreen(tester);

    await tester.tap(find.byKey(const Key('use-anyway')));
    await tester.pumpAndSettle();

    expect(location(tester), Routes.incidence);
    expect(photos.discarded, isEmpty);
  });

  testWidgets(
    'camera denied: what is lost, then the describe path, and a person',
    (tester) async {
      final dialer = FakeDialer();
      camera = FakeCaptureCamera(startsWith: CameraStart.denied);
      await pump(tester, dialer: dialer);
      await openCamera(tester);

      expect(voice.said.last, UiKeys.captureDeniedDescribe);
      await tester.tap(find.byKey(const Key('ask-person')));
      expect(dialer.dialled, ['16123']);
      await tester.tap(find.byKey(const Key('describe-instead')));
      await tester.pumpAndSettle();
      expect(location(tester), Routes.describe);
    },
  );

  // A pack without describe rules has no describe path to offer; nobody is trapped at
  // the camera all the same (flows §5.2): a person, and home.
  testWidgets(
    'without describe rules, a denied camera offers a person and home only',
    (tester) async {
      final dialer = FakeDialer();
      camera = FakeCaptureCamera(startsWith: CameraStart.denied);
      await pumpApp(
        tester,
        voice: voice,
        camera: camera,
        photos: photos,
        frameCheck: check,
        clock: clock,
        dialer: dialer,
        copy: testCopy(withDescribe: false),
      );
      await openCamera(tester);

      expect(voice.said.last, UiKeys.captureCameraDenied);
      expect(find.byKey(const Key('describe-instead')), findsNothing);
      await tester.tap(find.byKey(const Key('ask-person')));
      expect(dialer.dialled, ['16123']);
      await tester.tap(find.text(bn(UiKeys.goHome)));
      await tester.pumpAndSettle();
      expect(location(tester), Routes.home);
    },
  );

  testWidgets(
    'without describe rules, "I can\'t take a photo" offers a person and home',
    (tester) async {
      await pumpApp(
        tester,
        voice: voice,
        camera: camera,
        photos: photos,
        frameCheck: check,
        clock: clock,
        copy: testCopy(withDescribe: false),
      );
      await openCamera(tester);

      await tester.tap(find.byKey(const Key('cant-take-photo')));
      await tester.pumpAndSettle();

      expect(location(tester), Routes.capture);
      expect(voice.said.last, UiKeys.captureCameraDenied);
      expect(camera.stops, greaterThanOrEqualTo(1));
      expect(find.byKey(const Key('describe-instead')), findsNothing);
      expect(find.byKey(const Key('ask-person')), findsOneWidget);
      expect(find.text(bn(UiKeys.goHome)), findsOneWidget);
    },
  );

  testWidgets(
    'low storage warns before the camera; clearing sent photos opens it',
    (tester) async {
      photos.free = 1024 * 1024;
      await pump(tester);
      await openCamera(tester);

      expect(voice.said.last, UiKeys.captureStorageLow);
      expect(camera.starts, 0);

      await tester.tap(find.byKey(const Key('clear-sent')));
      await tester.pumpAndSettle();

      expect(camera.starts, 1);
    },
  );

  testWidgets(
    '"I can\'t take a photo" is always there, and leads to the describe path',
    (tester) async {
      await pump(tester);
      await openCamera(tester);

      await tester.tap(find.byKey(const Key('cant-take-photo')));
      await tester.pumpAndSettle();

      expect(location(tester), Routes.describe);
    },
  );
}
