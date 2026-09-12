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

  Future<void> confidentResult(WidgetTester tester) async {
    tallScreen(tester);
    await pumpApp(
      tester,
      voice: voice,
      dialer: dialer,
      store: store,
      copy: resultCopy(),
    );
    await go(
      tester,
      Routes.diagnose,
      extra: const CapturedPhoto(path: '/files/evidence/1.jpg', problems: []),
    );
    await settleToResult(tester);
  }

  testWidgets(
    '"এটা ঠিক না" records a dispute about what the farmer was shown',
    (tester) async {
      await confidentResult(tester);

      await tester.tap(find.byKey(const Key('not-right')));
      await tester.pumpAndSettle();

      expect(location(tester), Routes.dispute);
      expect(voice.said.last, UiKeys.disputeNoted);
      final dispute = store.all.last;
      expect(dispute.type, CaseEventType.disputeRaised);
      expect(dispute.payload, {
        'problem_id': 'bacterial_leaf_blight',
        'band': 'very_sure',
      });
    },
  );

  testWidgets('the dispute screen offers a person, then a new check', (
    tester,
  ) async {
    await confidentResult(tester);
    await tester.tap(find.byKey(const Key('not-right')));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('ask-person')));
    expect(dialer.dialled, ['16123']);
    await tester.tap(find.byKey(const Key('new-photo')));
    await tester.pumpAndSettle();
    expect(location(tester), Routes.capture);
    expect(
      tester.widget<CaptureScreen>(find.byType(CaptureScreen)).request,
      isNull,
    );
  });

  testWidgets('a double tap records one dispute (F1)', (tester) async {
    await confidentResult(tester);

    await tester.tap(find.byKey(const Key('not-right')));
    await tester.tap(find.byKey(const Key('not-right')), warnIfMissed: false);
    await tester.pumpAndSettle();

    expect(
      store.all.where((e) => e.type == CaseEventType.disputeRaised),
      hasLength(1),
    );
  });
}
