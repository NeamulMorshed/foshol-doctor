import 'package:fd_application/testing.dart';
import 'package:fd_domain/fd_domain.dart';
import 'package:fd_farmer_ui/features/capture/presentation/capture_screen.dart';
import 'package:fd_farmer_ui/features/capture/presentation/captured_photo.dart';
import 'package:fd_farmer_ui/fd_farmer_ui.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/harness.dart';

void main() {
  late FakeVoice voice;
  late FakeDialer dialer;
  late InMemoryCaseEventStore store;

  setUp(() {
    voice = FakeVoice();
    dialer = FakeDialer();
    store = InMemoryCaseEventStore();
  });

  Future<void> start(
    WidgetTester tester,
    List<Map<String, double>> answers,
  ) async {
    tallScreen(tester);
    await pumpApp(
      tester,
      voice: voice,
      dialer: dialer,
      store: store,
      copy: resultCopy(),
      models: testModelsInTurn(answers),
    );
    await go(
      tester,
      Routes.diagnose,
      extra: const CapturedPhoto(path: '/files/evidence/1.jpg', problems: []),
    );
  }

  Future<void> retake(WidgetTester tester) async {
    await tester.tap(find.byKey(const Key('try-again')));
    await tester.pumpAndSettle();
    final request = tester
        .widget<CaptureScreen>(find.byType(CaptureScreen))
        .request;
    await go(
      tester,
      Routes.diagnose,
      extra: CapturedPhoto(
        path: '/files/evidence/2.jpg',
        problems: const [],
        request: request,
      ),
    );
  }

  testWidgets(
    'not a rice leaf: take it again in the same case, another crop, or a person',
    (tester) async {
      await start(tester, [notRiceScores]);

      expect(voice.said, contains(UiKeys.resultNotRice));
      for (final key in ['try-again', 'other-crop', 'ask-person']) {
        expect(find.byKey(Key(key)), findsOneWidget, reason: key);
      }
      await tester.tap(find.byKey(const Key('try-again')));
      await tester.pumpAndSettle();
      final request = tester
          .widget<CaptureScreen>(find.byType(CaptureScreen))
          .request!;
      expect(request.caseId, store.all.first.caseId);
      expect(request.ask, isNull);
    },
  );

  testWidgets(
    'another crop says what this app knows, and offers the call centre',
    (tester) async {
      await start(tester, [notRiceScores]);

      await tester.tap(find.byKey(const Key('other-crop')));
      await tester.pumpAndSettle();

      expect(location(tester), Routes.otherCrop);
      expect(voice.said.last, UiKeys.oosOnlyRice);
      await tester.tap(find.byKey(const Key('ask-person')));
      expect(dialer.dialled, ['16123']);
    },
  );

  testWidgets(
    'a second out-of-scope answer in the case leads with a person (row 19)',
    (tester) async {
      await start(tester, [notRiceScores, notRiceScores]);

      await retake(tester);

      expect(voice.said.last, UiKeys.oosSecond);
      expect(
        tester.getTopLeft(find.byKey(const Key('ask-person'))).dy,
        lessThan(tester.getTopLeft(find.byKey(const Key('try-again'))).dy),
      );
      final outOfScope = [
        for (final e in store.all)
          if (e.type == CaseEventType.inferenceRecorded &&
              e.payload['abstain_reason'] == 'out_of_scope')
            e.caseId,
      ];
      expect(outOfScope, hasLength(2));
      expect(outOfScope.toSet(), hasLength(1), reason: 'the same case');
    },
  );

  testWidgets(
    'a good photo after "not a rice leaf" is answered on its own (P2b-19)',
    (tester) async {
      await start(tester, [notRiceScores, confidentBlb]);

      await retake(tester);

      expect(location(tester), Routes.incidence);
    },
  );
}
