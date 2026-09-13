import 'package:fd_application/testing.dart';
import 'package:fd_domain/fd_domain.dart';
import 'package:fd_farmer_ui/features/capture/presentation/captured_photo.dart';
import 'package:fd_farmer_ui/fd_farmer_ui.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/harness.dart';

void main() {
  late FakeVoice voice;
  late InMemoryCaseEventStore store;

  setUp(() {
    voice = FakeVoice();
    store = InMemoryCaseEventStore();
  });

  Future<void> tap(WidgetTester tester, String key) async {
    await tester.tap(find.byKey(Key(key)));
    await tester.pumpAndSettle();
  }

  Future<void> openDescribe(WidgetTester tester) async {
    tallScreen(tester);
    await pumpApp(tester, voice: voice, store: store, copy: resultCopy());
    await tap(tester, 'tab-diagnose');
    await tap(tester, 'start-describe');
  }

  List<CaseEventType> types() => [for (final e in store.all) e.type];

  testWidgets(
    'Diagnose offers a photo first and largest, then describing it (row 7)',
    (tester) async {
      await pumpApp(tester, voice: voice);

      await tap(tester, 'tab-diagnose');

      expect(location(tester), Routes.start);
      expect(voice.said.last, UiKeys.startQuestion);
      final photo = tester.getRect(find.byKey(const Key('start-photo')));
      final describe = tester.getRect(find.byKey(const Key('start-describe')));
      expect(photo.top, lessThan(describe.top));
      await tap(tester, 'start-photo');
      expect(location(tester), Routes.capture);
    },
  );

  testWidgets('a pack with no describe rules offers only the photo', (
    tester,
  ) async {
    await pumpApp(tester, voice: voice, copy: testCopy(withDescribe: false));

    await tap(tester, 'tab-diagnose');

    expect(location(tester), Routes.start);
    expect(voice.said.last, UiKeys.startQuestion);
    expect(find.byKey(const Key('start-photo')), findsOneWidget);
    expect(find.byKey(const Key('start-describe')), findsNothing);
  });

  testWidgets(
    'part, symptom, three questions, then an answer capped at "fairly sure"',
    (tester) async {
      await openDescribe(tester);

      expect(voice.said.last, UiKeys.describePart);
      await tap(tester, 'part-leaf');
      expect(voice.said.last, UiKeys.describeSymptom);
      expect(
        find.byKey(const Key('symptom-stunted')),
        findsNothing,
        reason: 'a whole-plant symptom',
      );
      await tap(tester, 'symptom-margin_streaks');
      expect(voice.said.last, 'describe.q.spread_fast');
      for (var i = 0; i < 3; i++) {
        await tap(tester, 'answer-yes');
      }

      expect(location(tester), Routes.result);
      expect(
        voice.said,
        containsAllInOrder([
          UiKeys.resultLikely,
          'problem.blb.name',
          UiKeys.bandFairlySure,
          UiKeys.describeLowerCeiling,
        ]),
      );
      expect(
        tester.getTopLeft(find.byKey(const Key('ask-person'))).dy,
        lessThan(tester.getTopLeft(find.text(bn(UiKeys.resultPlan))).dy),
        reason: 'a person comes first on a described answer',
      );
      expect(types(), [
        CaseEventType.caseOpened,
        CaseEventType.contextAnswered,
        CaseEventType.contextAnswered,
        CaseEventType.contextAnswered,
        CaseEventType.contextAnswered,
        CaseEventType.contextAnswered,
        CaseEventType.inferenceRecorded,
        CaseEventType.diagnosisPresented,
        CaseEventType.treatmentIssued,
        CaseEventType.followUpScheduled,
      ]);
    },
  );

  testWidgets('none of the pictures: no questions, and "not sure"', (
    tester,
  ) async {
    await openDescribe(tester);

    await tap(tester, 'part-leaf');
    await tap(tester, 'symptom-none');

    expect(location(tester), Routes.result);
    expect(voice.said, contains(UiKeys.resultNotSure));
    expect(types(), isNot(contains(CaseEventType.treatmentIssued)));
    expect(
      types().where((t) => t == CaseEventType.contextAnswered),
      hasLength(2),
    );
  });

  testWidgets('a double tap on the last answer describes once (F1)', (
    tester,
  ) async {
    await openDescribe(tester);
    await tap(tester, 'part-leaf');
    await tap(tester, 'symptom-margin_streaks');
    await tap(tester, 'answer-no');
    await tap(tester, 'answer-no');

    await tester.tap(find.byKey(const Key('answer-no')));
    await tester.tap(find.byKey(const Key('answer-no')), warnIfMissed: false);
    await tester.pumpAndSettle();

    expect(types().where((t) => t == CaseEventType.caseOpened), hasLength(1));
  });

  testWidgets(
    'a stale double tap on the first question records its first answer, '
    'then asks the second (F1)',
    (tester) async {
      await openDescribe(tester);
      await tap(tester, 'part-leaf');
      await tap(tester, 'symptom-margin_streaks');
      expect(voice.said.last, 'describe.q.spread_fast');

      // A stale second tap for a question already answered must be ignored,
      // not overwrite the first answer (the multi-step F1 lesson): "yes" sticks
      // even though a "no" lands for the same, still-unrebuilt question screen.
      await tester.tap(find.byKey(const Key('answer-yes')));
      await tester.tap(find.byKey(const Key('answer-no')), warnIfMissed: false);
      await tester.pumpAndSettle();

      expect(voice.said.last, 'describe.q.neighbours_affected');

      await tap(tester, 'answer-yes');
      await tap(tester, 'answer-yes');

      expect(location(tester), Routes.result);
      final answered = store.all
          .where((e) => e.type == CaseEventType.contextAnswered)
          .toList();
      expect(answered, hasLength(5));
      expect(
        answered
            .firstWhere((e) => e.payload['id'] == 'spread_fast')
            .payload['answer'],
        isTrue,
        reason: 'the stale second (no) tap must not overwrite the first (yes)',
      );
    },
  );

  testWidgets('"not sure" offers describing it instead', (tester) async {
    tallScreen(tester);
    await pumpApp(
      tester,
      copy: resultCopy(),
      models: testModels(belowFloorScores),
    );
    await go(
      tester,
      Routes.diagnose,
      extra: const CapturedPhoto(path: '/files/evidence/1.jpg', problems: []),
    );

    await tap(tester, 'describe-instead');

    expect(location(tester), Routes.describe);
  });
}
