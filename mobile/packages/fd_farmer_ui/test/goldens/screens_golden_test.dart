@Tags(['golden'])
library;

import 'package:fd_application/testing.dart';
import 'package:fd_domain/fd_domain.dart';
import 'package:fd_farmer_ui/features/capture/presentation/captured_photo.dart';
import 'package:fd_farmer_ui/fd_farmer_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/harness.dart';

// Every screen state Phase 1 has, as a 390dp-wide phone shows it (phase-1c decision
// P1c-4). The text is the harness's "bn:<key>" copy: these images guard layout, colour
// and type. The kit golden guards real Bangla.
const photo = CapturedPhoto(path: '/files/evidence/1.jpg', problems: []);

void phone(
  WidgetTester tester, {
  double height = 844,
  Brightness brightness = Brightness.light,
}) {
  tester.view.physicalSize = Size(390, height);
  tester.view.devicePixelRatio = 1;
  tester.platformDispatcher.platformBrightnessTestValue = brightness;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
}

Future<void> snap(WidgetTester tester, String name) =>
    expectLater(find.byType(FasolApp), matchesGoldenFile('$name.png'));

Future<void> result(WidgetTester tester, Map<String, double> scores) async {
  await pumpApp(tester, copy: resultCopy(), models: testModels(scores));
  await go(tester, Routes.diagnose, extra: photo);
  await settleToResult(tester);
}

void main() {
  testWidgets('first run', (tester) async {
    phone(tester);
    await pumpApp(tester, firstRun: true);
    await snap(tester, 'first_run_role');
  });

  for (final brightness in Brightness.values) {
    testWidgets('home, ${brightness.name}', (tester) async {
      phone(tester, brightness: brightness);
      await pumpApp(tester);
      await snap(tester, 'home_${brightness.name}');
    });
  }

  for (final (name, tab) in [
    ('gallery_empty', 'tab-gallery'),
    ('help', 'tab-help'),
    ('khata_empty', 'tab-khata'),
  ]) {
    testWidgets(name, (tester) async {
      phone(tester);
      await pumpApp(tester);
      await tester.tap(find.byKey(Key(tab)));
      await tester.pumpAndSettle();
      await snap(tester, name);
    });
  }

  testWidgets('camera', (tester) async {
    phone(tester);
    await pumpApp(tester);
    await tester.tap(find.byKey(const Key('diagnose-now')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('start-photo')));
    await tester.pumpAndSettle();
    await snap(tester, 'camera');
  });

  testWidgets('storage low', (tester) async {
    phone(tester);
    await pumpApp(tester, photos: FakeEvidencePhotos(free: 0));
    await tester.tap(find.byKey(const Key('diagnose-now')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('start-photo')));
    await tester.pumpAndSettle();
    await snap(tester, 'storage_low');
  });

  testWidgets('quality check', (tester) async {
    phone(tester);
    await pumpApp(tester);
    await go(
      tester,
      Routes.quality,
      extra: const CapturedPhoto(
        path: '/files/evidence/1.jpg',
        problems: [QualityProblem.blurry],
      ),
    );
    // The photo path doesn't exist: let the real file read fail, so the image is the
    // error placeholder every time, not sometimes blank.
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 100)),
    );
    await tester.pumpAndSettle();
    await snap(tester, 'quality_blurry');
  });

  for (final brightness in Brightness.values) {
    testWidgets('result, confident, ${brightness.name}', (tester) async {
      phone(tester, height: 2600, brightness: brightness);
      await result(tester, confidentBlb);
      await snap(tester, 'result_confident_${brightness.name}');
    });
  }

  for (final (name, scores) in [
    ('result_not_sure', belowFloorScores),
    ('result_not_rice', notRiceScores),
    ('result_healthy', healthyScores),
  ]) {
    testWidgets(name, (tester) async {
      phone(tester);
      await result(tester, scores);
      await snap(tester, name);
    });
  }

  testWidgets('gallery', (tester) async {
    phone(tester);
    await pumpApp(tester, copy: galleryCopy());
    await tester.tap(find.byKey(const Key('tab-gallery')));
    await tester.pumpAndSettle();
    await snap(tester, 'gallery');
  });

  testWidgets('gallery, three photos marked', (tester) async {
    phone(tester);
    await pumpApp(tester, copy: galleryCopy());
    await tester.tap(find.byKey(const Key('tab-gallery')));
    await tester.pumpAndSettle();
    for (final key in [
      'gallery-mark',
      'gallery-next',
      'gallery-next',
      'gallery-next',
      'gallery-mark',
      'gallery-next',
      'gallery-mark',
    ]) {
      await tester.tap(find.byKey(Key(key)));
      await tester.pumpAndSettle();
    }
    await snap(tester, 'gallery_ready');
  });

  testWidgets('disease details', (tester) async {
    phone(tester, height: 1700);
    await pumpApp(tester, copy: galleryCopy());
    await go(tester, Routes.disease('bacterial_leaf_blight'));
    await snap(tester, 'disease');
  });

  testWidgets('which disease', (tester) async {
    phone(tester);
    await pumpApp(tester, copy: galleryCopy());
    await go(
      tester,
      Routes.which,
      extra: const ['tungro', 'bacterial_leaf_blight', 'brown_spot'],
    );
    await snap(tester, 'which');
  });

  Future<void> tapAll(WidgetTester tester, List<String> keys) async {
    for (final key in keys) {
      await tester.tap(find.byKey(Key(key)));
      await tester.pumpAndSettle();
    }
  }

  testWidgets('the provisional answer and its ask', (tester) async {
    phone(tester, height: 1500);
    await pumpApp(
      tester,
      copy: resultCopy(),
      models: testModels(lookAlikeScores),
    );
    await go(tester, Routes.diagnose, extra: photo);
    await snap(tester, 'provisional');
  });

  testWidgets('incidence, the first plant', (tester) async {
    phone(tester);
    await pumpApp(tester, copy: resultCopy());
    await go(tester, Routes.diagnose, extra: photo);
    await snap(tester, 'incidence');
  });

  testWidgets('result, spreading', (tester) async {
    phone(tester, height: 2800);
    await pumpApp(tester, copy: resultCopy());
    await go(tester, Routes.diagnose, extra: photo);
    await tapAll(tester, [
      'incidence-yes',
      'incidence-yes',
      'incidence-yes',
      'incidence-no',
    ]);
    await snap(tester, 'result_widespread');
  });

  testWidgets('result, provisional', (tester) async {
    phone(tester, height: 2600);
    await pumpApp(
      tester,
      copy: resultCopy(),
      models: testModels(lookAlikeScores),
    );
    await go(tester, Routes.diagnose, extra: photo);
    await tapAll(tester, ['ask-enough', 'incidence-skip']);
    await snap(tester, 'result_provisional');
  });

  testWidgets('not a rice leaf, the second time', (tester) async {
    phone(tester);
    final store = InMemoryCaseEventStore();
    await pumpApp(
      tester,
      store: store,
      copy: resultCopy(),
      models: testModels(notRiceScores),
    );
    await go(tester, Routes.diagnose, extra: photo);
    await go(
      tester,
      Routes.diagnose,
      extra: CapturedPhoto(
        path: '/files/evidence/2.jpg',
        problems: const [],
        request: CaptureRequest(caseId: store.all.first.caseId),
      ),
    );
    await snap(tester, 'result_not_rice_second');
  });

  for (final (name, route) in [
    ('other_crop', Routes.otherCrop),
    ('dispute', Routes.dispute),
    ('start', Routes.start),
  ]) {
    testWidgets(name, (tester) async {
      phone(tester);
      await pumpApp(tester, copy: resultCopy());
      await go(tester, route);
      await snap(tester, name);
    });
  }

  for (final (name, taps) in [
    ('describe_part', <String>[]),
    ('describe_symptom', ['part-leaf']),
    ('describe_question', ['part-leaf', 'symptom-margin_streaks']),
  ]) {
    testWidgets(name, (tester) async {
      phone(tester, height: 1700);
      await pumpApp(tester, copy: resultCopy());
      await go(tester, Routes.describe);
      await tapAll(tester, taps);
      await snap(tester, name);
    });
  }

  testWidgets('result, described', (tester) async {
    phone(tester, height: 2800);
    await pumpApp(tester, copy: resultCopy());
    await go(tester, Routes.describe);
    await tapAll(tester, [
      'part-leaf',
      'symptom-margin_streaks',
      'answer-yes',
      'answer-yes',
      'answer-yes',
    ]);
    await snap(tester, 'result_described');
  });

  for (final (name, taps) in [
    ('follow_up', <String>[]),
    ('follow_up_worse', ['outcome-worse']),
  ]) {
    testWidgets(name, (tester) async {
      phone(tester);
      final store = InMemoryCaseEventStore();
      final ids = SequentialIds();
      final caseId = await treatedCase(
        store,
        ids,
        DateTime.utc(2026, 9, 28, 8),
      );
      await pumpApp(tester, store: store, ids: ids, copy: resultCopy());
      await go(tester, Routes.followUp(caseId));
      await tapAll(tester, taps);
      await snap(tester, name);
    });
  }

  testWidgets('home with a follow-up due', (tester) async {
    phone(tester);
    final store = InMemoryCaseEventStore();
    final ids = SequentialIds();
    await treatedCase(store, ids, DateTime.utc(2026, 9, 28, 8));
    await pumpApp(
      tester,
      store: store,
      ids: ids,
      clock: MutableClock()..time = DateTime.utc(2026, 10, 1, 3),
    );
    await snap(tester, 'home_follow_up');
  });

  testWidgets('khata', (tester) async {
    phone(tester);
    final store = InMemoryCaseEventStore();
    final ids = SequentialIds();
    final blbCaseId = await treatedCase(
      store,
      ids,
      DateTime.utc(2026, 9, 20, 8),
    );
    await closeCase(store, ids, blbCaseId, DateTime.utc(2026, 9, 21, 8));
    await abstainedCase(
      store,
      ids,
      DateTime.utc(2026, 9, 25, 8),
      reason: AbstainReason.belowClassFloor,
    );
    await abstainedCase(
      store,
      ids,
      DateTime.utc(2026, 9, 28, 8),
      reason: AbstainReason.outOfScope,
    );
    await pumpApp(tester, store: store, ids: ids, copy: resultCopy());
    await tester.tap(find.byKey(const Key('tab-khata')));
    await tester.pumpAndSettle();
    await snap(tester, 'khata');
  });
}
