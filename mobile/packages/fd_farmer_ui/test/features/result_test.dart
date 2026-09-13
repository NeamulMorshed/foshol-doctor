import 'package:fd_application/testing.dart';
import 'package:fd_domain/fd_domain.dart';
import 'package:fd_farmer_ui/features/capture/presentation/captured_photo.dart';
import 'package:fd_farmer_ui/fd_farmer_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/harness.dart';

const photo = CapturedPhoto(path: '/files/evidence/1.jpg', problems: []);
const drain = 'treatment.blb.step.drain';
const copper = 'treatment.blb.step.copper';

const lookAlike = {
  'bacterial_leaf_blight': 0.55,
  'brown_spot': 0.35,
  'tungro': 0.05,
  'healthy': 0.03,
  'not_rice_leaf': 0.02,
};
const belowFloor = {
  'bacterial_leaf_blight': 0.3,
  'brown_spot': 0.28,
  'tungro': 0.22,
  'healthy': 0.12,
  'not_rice_leaf': 0.08,
};
const notRice = {
  'not_rice_leaf': 0.7,
  'bacterial_leaf_blight': 0.1,
  'brown_spot': 0.1,
  'tungro': 0.05,
  'healthy': 0.05,
};
const healthy = {
  'healthy': 0.92,
  'bacterial_leaf_blight': 0.04,
  'brown_spot': 0.02,
  'tungro': 0.01,
  'not_rice_leaf': 0.01,
};

void main() {
  late FakeVoice voice;
  late FakeDialer dialer;
  late InMemoryCaseEventStore store;

  setUp(() {
    voice = FakeVoice();
    dialer = FakeDialer();
    store = InMemoryCaseEventStore();
  });

  Future<void> diagnose(
    WidgetTester tester, {
    Map<String, double> scores = confidentBlb,
    bool showTestModel = false,
  }) async {
    tallScreen(tester);
    await pumpApp(
      tester,
      voice: voice,
      dialer: dialer,
      store: store,
      copy: resultCopy(),
      models: testModels(scores),
      showTestModel: showTestModel,
    );
    await go(tester, Routes.diagnose, extra: photo);
    await settleToResult(tester);
  }

  List<CaseEventType> types() => [for (final e in store.all) e.type];

  testWidgets('a confident answer is spoken with its plan, and saved', (
    tester,
  ) async {
    await diagnose(tester);

    expect(location(tester), Routes.result);
    expect(
      voice.said,
      containsAllInOrder([
        UiKeys.resultLikely,
        'problem.blb.name',
        UiKeys.bandVerySure,
        UiKeys.resultPlan,
        drain,
        UiKeys.resultDoNot,
        'treatment.blb.do_not.urea',
        'treatment.blb.act_within',
        UiKeys.resultCostPurchase,
        UiKeys.resultSaved,
      ]),
    );
    expect(find.byIcon(Icons.circle), findsNWidgets(3));
    expect(
      types(),
      containsAllInOrder([
        CaseEventType.diagnosisPresented,
        CaseEventType.treatmentIssued,
      ]),
    );
  });

  testWidgets(
    'free steps have "done"; the gated purchase step names the worker',
    (tester) async {
      await diagnose(tester);

      expect(find.byKey(const Key('done-$drain')), findsOneWidget);
      expect(find.byKey(const Key('done-$copper')), findsNothing);
      expect(find.text(bn(UiKeys.resultAskWorkerFirst)), findsOneWidget);
    },
  );

  testWidgets('"done" records action_taken and shows the step done', (
    tester,
  ) async {
    await diagnose(tester);

    await tester.tap(find.byKey(const Key('done-$drain')));
    await tester.pumpAndSettle();

    expect(types().last, CaseEventType.actionTaken);
    expect(find.byKey(const Key('done-mark-$drain')), findsOneWidget);
    expect(find.byKey(const Key('done-$drain')), findsNothing);
  });

  testWidgets('a look-alike is named as another possibility, with no numbers', (
    tester,
  ) async {
    await diagnose(tester, scores: lookAlike);

    expect(voice.said, contains(UiKeys.bandUnsure));
    expect(find.text(bn(UiKeys.resultAlsoMaybe)), findsOneWidget);
    expect(find.text(bn('problem.brown_spot.name')), findsWidgets);
    expect(find.textContaining('%'), findsNothing);
  });

  testWidgets('what was ruled out, and why, plays when tapped', (tester) async {
    await diagnose(tester);

    await tester.tap(find.text(bn('problem.blb.ruled_out.brown_spot')));

    expect(voice.said.last, 'problem.blb.ruled_out.brown_spot');
    expect(find.text(bn('problem.blb.sign.margin')), findsOneWidget);
  });

  testWidgets('below the floor: "not sure", no ranked list, a person to ask', (
    tester,
  ) async {
    await diagnose(tester, scores: belowFloor);

    expect(voice.said, contains(UiKeys.resultNotSure));
    expect(find.text(bn('problem.blb.name')), findsNothing);
    await tester.tap(find.byKey(const Key('ask-person')));
    expect(dialer.dialled, ['16123']);
    expect(types(), isNot(contains(CaseEventType.treatmentIssued)));
  });

  testWidgets('not a rice leaf: says so and offers another photo', (
    tester,
  ) async {
    await diagnose(tester, scores: notRice);

    expect(voice.said, contains(UiKeys.resultNotRice));
    await tester.tap(find.byKey(const Key('try-again')));
    await tester.pumpAndSettle();
    expect(location(tester), Routes.capture);
  });

  testWidgets('a healthy leaf gets no treatment, and still a person to ask', (
    tester,
  ) async {
    await diagnose(tester, scores: healthy);

    expect(voice.said, contains(UiKeys.resultHealthy));
    expect(find.byKey(const Key('ask-person')), findsOneWidget);
    expect(types(), isNot(contains(CaseEventType.treatmentIssued)));
  });

  testWidgets('"ask a person" is on the confident result too', (tester) async {
    await diagnose(tester);

    await tester.tap(find.byKey(const Key('ask-person')));

    expect(dialer.dialled, ['16123']);
  });

  testWidgets('dev and staging mark the answer as a test model', (
    tester,
  ) async {
    await diagnose(tester, showTestModel: true);

    expect(find.text(bn(UiKeys.testModel)), findsOneWidget);
  });
}
