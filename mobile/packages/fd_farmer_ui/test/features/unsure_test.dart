import 'package:fd_application/testing.dart';
import 'package:fd_domain/fd_domain.dart';
import 'package:fd_farmer_ui/features/capture/presentation/capture_screen.dart';
import 'package:fd_farmer_ui/features/capture/presentation/captured_photo.dart';
import 'package:fd_farmer_ui/fd_farmer_ui.dart';
import 'package:flutter/material.dart';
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

  Future<void> belowTheFloor(WidgetTester tester) async {
    tallScreen(tester);
    await pumpApp(
      tester,
      voice: voice,
      dialer: dialer,
      store: store,
      copy: resultCopy(),
      models: testModels(belowFloorScores),
    );
    await go(
      tester,
      Routes.diagnose,
      extra: const CapturedPhoto(path: '/files/evidence/1.jpg', problems: []),
    );
  }

  testWidgets(
    '"not sure": no ranked list, what to ask a person, and a person first',
    (tester) async {
      await belowTheFloor(tester);

      expect(
        voice.said,
        containsAllInOrder([UiKeys.resultNotSure, UiKeys.unsureWhatToAsk]),
      );
      expect(find.text(bn('problem.blb.name')), findsNothing);
      expect(find.text(bn('problem.brown_spot.name')), findsNothing);
      expect(
        tester.getTopLeft(find.byKey(const Key('ask-person'))).dy,
        lessThan(tester.getTopLeft(find.byKey(const Key('one-more-photo'))).dy),
      );
      await tester.tap(find.byKey(const Key('ask-person')));
      expect(dialer.dialled, ['16123']);
    },
  );

  testWidgets('one more photo asks for the default shot, in the same case', (
    tester,
  ) async {
    await belowTheFloor(tester);

    await tester.tap(find.byKey(const Key('one-more-photo')));
    await tester.pumpAndSettle();

    expect(location(tester), Routes.capture);
    final request = tester
        .widget<CaptureScreen>(find.byType(CaptureScreen))
        .request!;
    expect(request.caseId, store.all.first.caseId);
    expect(request.ask, testLeafAsk);
    expect(store.all.last.type, CaseEventType.evidenceRequested);
  });

  testWidgets('"one more photo" disables itself after one tap (F1)', (
    tester,
  ) async {
    await belowTheFloor(tester);

    await tester.tap(find.byKey(const Key('one-more-photo')));
    await tester.pump();

    final button = tester.widget<ButtonStyleButton>(
      find.descendant(
        of: find.byKey(const Key('one-more-photo')),
        matching: find.byWidgetPredicate((w) => w is ButtonStyleButton),
      ),
    );
    expect(button.onPressed, isNull);
  });

  testWidgets(
    'once the case has asked three times, a new check is offered instead',
    (tester) async {
      await belowTheFloor(tester);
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

      expect(find.byKey(const Key('one-more-photo')), findsNothing);
      expect(find.byKey(const Key('try-again')), findsOneWidget);
    },
  );

  testWidgets('"not sure" is never disputed: there is no named answer', (
    tester,
  ) async {
    await belowTheFloor(tester);

    expect(find.byKey(const Key('not-right')), findsNothing);
  });
}
