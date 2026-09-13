import 'package:fd_application/testing.dart';
import 'package:fd_domain/fd_domain.dart';
import 'package:fd_farmer_ui/features/capture/presentation/captured_photo.dart';
import 'package:fd_farmer_ui/fd_farmer_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/harness.dart';

// Every screen state meets the tap-target floors (48dp, labelled) with Flutter's
// guidelines (reconciliation C10, phase-1c decision P1c-8). Semantics are on before the
// screen is reached, so the guidelines see the real tree. The 4.5:1 text-contrast floor
// is enforced exactly on the colour tokens instead, by fd_ui_kit's tokens_test and
// theme_test: textContrastGuideline samples rendered pixels and fails on
// anti-aliasing — it failed every screen state on Linux CI and gave false positives on
// macOS, for text that is provably 4.5:1+ by the tokens themselves.
Future<void> expectFloorsAfter(
  WidgetTester tester,
  Future<void> Function() reach,
) async {
  final handle = tester.ensureSemantics();
  await reach();
  await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
  await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
  handle.dispose();
}

void main() {
  testWidgets(
    'first run',
    (tester) =>
        expectFloorsAfter(tester, () => pumpApp(tester, firstRun: true)),
  );

  testWidgets(
    'home',
    (tester) => expectFloorsAfter(tester, () => pumpApp(tester)),
  );

  for (final tab in ['tab-gallery', 'tab-help', 'tab-khata']) {
    testWidgets(
      tab,
      (tester) => expectFloorsAfter(tester, () async {
        await pumpApp(tester);
        await tester.tap(find.byKey(Key(tab)));
        await tester.pumpAndSettle();
      }),
    );
  }

  testWidgets(
    'the camera',
    (tester) => expectFloorsAfter(tester, () async {
      await pumpApp(tester);
      await tester.tap(find.byKey(const Key('diagnose-now')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('start-photo')));
      await tester.pumpAndSettle();
    }),
  );

  testWidgets(
    'the Diagnose choice',
    (tester) => expectFloorsAfter(tester, () async {
      await pumpApp(tester);
      await tester.tap(find.byKey(const Key('diagnose-now')));
      await tester.pumpAndSettle();
    }),
  );

  testWidgets(
    'the Diagnose choice, a pack with no describe rules',
    (tester) => expectFloorsAfter(tester, () async {
      await pumpApp(tester, copy: testCopy(withDescribe: false));
      await tester.tap(find.byKey(const Key('diagnose-now')));
      await tester.pumpAndSettle();
    }),
  );

  for (final taps in [
    <String>[],
    ['part-leaf'],
    ['part-leaf', 'symptom-margin_streaks'],
  ]) {
    testWidgets(
      'the describe path after ${taps.length} answers',
      (tester) => expectFloorsAfter(tester, () async {
        tallScreen(tester);
        await pumpApp(tester);
        await go(tester, Routes.describe);
        for (final key in taps) {
          await tester.tap(find.byKey(Key(key)));
          await tester.pumpAndSettle();
        }
      }),
    );
  }

  testWidgets(
    'a described result, capped at "fairly sure" and led by a person',
    (tester) => expectFloorsAfter(tester, () async {
      tallScreen(tester);
      await pumpApp(tester, copy: resultCopy());
      await go(tester, Routes.describe);
      for (final key in [
        'part-leaf',
        'symptom-margin_streaks',
        'answer-yes',
        'answer-yes',
        'answer-yes',
      ]) {
        await tester.tap(find.byKey(Key(key)));
        await tester.pumpAndSettle();
      }
    }),
  );

  testWidgets(
    'the quality check',
    (tester) => expectFloorsAfter(tester, () async {
      await pumpApp(tester);
      await go(
        tester,
        Routes.quality,
        extra: const CapturedPhoto(
          path: '/files/evidence/1.jpg',
          problems: [QualityProblem.blurry],
        ),
      );
    }),
  );

  testWidgets(
    'camera denied, a pack with no describe rules',
    (tester) => expectFloorsAfter(tester, () async {
      await pumpApp(
        tester,
        copy: testCopy(withDescribe: false),
        camera: FakeCaptureCamera(startsWith: CameraStart.denied),
      );
      await tester.tap(find.byKey(const Key('diagnose-now')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('start-photo')));
      await tester.pumpAndSettle();
    }),
  );

  testWidgets(
    'storage low',
    (tester) => expectFloorsAfter(tester, () async {
      await pumpApp(tester, photos: FakeEvidencePhotos(free: 0));
      await tester.tap(find.byKey(const Key('diagnose-now')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('start-photo')));
      await tester.pumpAndSettle();
    }),
  );

  for (final (name, scores) in [
    ('a confident result', confidentBlb),
    ('a result with a look-alike', lookAlikeScores),
    ('not sure', belowFloorScores),
    ('not a rice leaf', notRiceScores),
    ('healthy', healthyScores),
  ]) {
    testWidgets(
      name,
      (tester) => expectFloorsAfter(tester, () async {
        tallScreen(tester);
        await pumpApp(tester, copy: resultCopy(), models: testModels(scores));
        await go(
          tester,
          Routes.diagnose,
          extra: const CapturedPhoto(
            path: '/files/evidence/1.jpg',
            problems: [],
          ),
        );
        await settleToResult(tester);
      }),
    );
  }

  testWidgets(
    'the provisional answer and its ask',
    (tester) => expectFloorsAfter(tester, () async {
      tallScreen(tester);
      await pumpApp(
        tester,
        copy: resultCopy(),
        models: testModels(lookAlikeScores),
      );
      await go(
        tester,
        Routes.diagnose,
        extra: const CapturedPhoto(path: '/files/evidence/1.jpg', problems: []),
      );
    }),
  );

  testWidgets(
    'incidence',
    (tester) => expectFloorsAfter(tester, () async {
      tallScreen(tester);
      await pumpApp(tester, copy: resultCopy());
      await go(
        tester,
        Routes.diagnose,
        extra: const CapturedPhoto(path: '/files/evidence/1.jpg', problems: []),
      );
    }),
  );

  for (final problemId in ['bacterial_leaf_blight', 'brown_spot']) {
    testWidgets(
      'the disease details page, $problemId',
      (tester) => expectFloorsAfter(tester, () async {
        tallScreen(tester);
        await pumpApp(tester, copy: galleryCopy());
        await go(tester, Routes.disease(problemId));
      }),
    );
  }

  testWidgets(
    'the disease details page, an unknown problem',
    (tester) => expectFloorsAfter(tester, () async {
      tallScreen(tester);
      await pumpApp(tester, copy: galleryCopy());
      await go(tester, Routes.disease('no_such_problem'));
    }),
  );

  testWidgets(
    'the which-disease chooser',
    (tester) => expectFloorsAfter(tester, () async {
      await pumpApp(tester, copy: galleryCopy());
      await go(
        tester,
        Routes.which,
        extra: const ['tungro', 'bacterial_leaf_blight'],
      );
    }),
  );

  testWidgets(
    'the gallery, empty',
    (tester) => expectFloorsAfter(tester, () async {
      await pumpApp(tester);
      await tester.tap(find.byKey(const Key('tab-gallery')));
      await tester.pumpAndSettle();
    }),
  );

  testWidgets(
    'the gallery, three photos marked',
    (tester) => expectFloorsAfter(tester, () async {
      await pumpApp(tester, copy: galleryCopy());
      await tester.tap(find.byKey(const Key('tab-gallery')));
      await tester.pumpAndSettle();
      for (final key in [
        'gallery-mark',
        'gallery-next',
        'gallery-mark',
        'gallery-next',
        'gallery-mark',
      ]) {
        await tester.tap(find.byKey(Key(key)));
        await tester.pumpAndSettle();
      }
    }),
  );

  for (final (name, scores) in [
    ('not a rice leaf, the second time', notRiceScores),
  ]) {
    testWidgets(
      name,
      (tester) => expectFloorsAfter(tester, () async {
        tallScreen(tester);
        final store = InMemoryCaseEventStore();
        await pumpApp(
          tester,
          store: store,
          copy: resultCopy(),
          models: testModels(scores),
        );
        await go(
          tester,
          Routes.diagnose,
          extra: const CapturedPhoto(
            path: '/files/evidence/1.jpg',
            problems: [],
          ),
        );
        await go(
          tester,
          Routes.diagnose,
          extra: CapturedPhoto(
            path: '/files/evidence/2.jpg',
            problems: const [],
            request: CaptureRequest(caseId: store.all.first.caseId),
          ),
        );
      }),
    );
  }

  testWidgets(
    'the dispute screen',
    (tester) => expectFloorsAfter(tester, () async {
      tallScreen(tester);
      await pumpApp(tester, copy: resultCopy());
      await go(tester, Routes.dispute);
    }),
  );

  testWidgets(
    'not sure, once the case has asked three times (the try-again fallback)',
    (tester) => expectFloorsAfter(tester, () async {
      tallScreen(tester);
      final store = InMemoryCaseEventStore();
      await pumpApp(
        tester,
        store: store,
        copy: resultCopy(),
        models: testModels(belowFloorScores),
      );
      await go(
        tester,
        Routes.diagnose,
        extra: const CapturedPhoto(path: '/files/evidence/1.jpg', problems: []),
      );
      final caseId = store.all.first.caseId;
      for (var ask = 1; ask <= 3; ask++) {
        await tester.tap(find.byKey(const Key('one-more-photo')));
        await tester.pumpAndSettle();
        await go(
          tester,
          Routes.diagnose,
          extra: CapturedPhoto(
            path: '/files/evidence/${ask + 1}.jpg',
            problems: const [],
            request: CaptureRequest(caseId: caseId, ask: testLeafAsk),
          ),
        );
      }
    }),
  );

  testWidgets(
    'the other crop screen',
    (tester) => expectFloorsAfter(tester, () async {
      tallScreen(tester);
      await pumpApp(tester, copy: resultCopy());
      await go(tester, Routes.otherCrop);
    }),
  );

  for (final outcome in [null, ...Outcome.values]) {
    testWidgets(
      'the follow-up, ${outcome?.wire ?? 'asking'}',
      (tester) => expectFloorsAfter(tester, () async {
        tallScreen(tester);
        final store = InMemoryCaseEventStore();
        final ids = SequentialIds();
        final caseId = await treatedCase(
          store,
          ids,
          DateTime.utc(2026, 9, 28, 8),
        );
        await pumpApp(tester, store: store, ids: ids, copy: resultCopy());
        await go(tester, Routes.followUp(caseId));
        if (outcome != null) {
          await tester.tap(find.byKey(Key('outcome-${outcome.wire}')));
          await tester.pumpAndSettle();
        }
      }),
    );
  }

  testWidgets(
    'home with a follow-up due',
    (tester) => expectFloorsAfter(tester, () async {
      final store = InMemoryCaseEventStore();
      final ids = SequentialIds();
      await treatedCase(store, ids, DateTime.utc(2026, 9, 28, 8));
      await pumpApp(
        tester,
        store: store,
        ids: ids,
        clock: MutableClock()..time = DateTime.utc(2026, 10, 1, 3),
      );
    }),
  );

  testWidgets(
    'the result with a reminder card asking to allow',
    (tester) => expectFloorsAfter(tester, () async {
      tallScreen(tester);
      await pumpApp(tester, copy: resultCopy());
      await go(
        tester,
        Routes.diagnose,
        extra: const CapturedPhoto(path: '/files/evidence/1.jpg', problems: []),
      );
      await settleToResult(tester);
    }),
  );

  testWidgets(
    'khata with cases',
    (tester) => expectFloorsAfter(tester, () async {
      tallScreen(tester);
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
    }),
  );
}
