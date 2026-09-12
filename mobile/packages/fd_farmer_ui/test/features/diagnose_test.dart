import 'package:fd_application/testing.dart';
import 'package:fd_domain/fd_domain.dart';
import 'package:fd_farmer_ui/features/capture/presentation/captured_photo.dart';
import 'package:fd_farmer_ui/fd_farmer_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/harness.dart';

const photo = CapturedPhoto(path: '/files/evidence/1.jpg', problems: []);

void main() {
  testWidgets('a kept photo is diagnosed, written down, and the result opens', (
    tester,
  ) async {
    final store = InMemoryCaseEventStore();
    await pumpApp(tester, store: store);

    await go(tester, Routes.diagnose, extra: photo);

    expect(location(tester), Routes.result);
    expect(
      [for (final e in store.all) e.type],
      [
        CaseEventType.caseOpened,
        CaseEventType.evidenceAdded,
        CaseEventType.inferenceRecorded,
        // The result screen presents the diagnosis on entry (Task 10).
        CaseEventType.diagnosisPresented,
        CaseEventType.treatmentIssued,
        CaseEventType.followUpScheduled,
      ],
    );
  });

  testWidgets('it says it is looking while the model runs', (tester) async {
    final voice = FakeVoice();
    await pumpApp(tester, voice: voice);

    await go(tester, Routes.diagnose, extra: photo);

    expect(voice.said, contains(UiKeys.diagnoseLooking));
  });

  testWidgets('without a model pack it says so and offers a way on', (
    tester,
  ) async {
    await pumpApp(
      tester,
      models: InMemoryModelRegistry(
        activeVersion: 'placeholder-0.1.0',
        installed: const {},
      ),
    );

    await go(tester, Routes.diagnose, extra: photo);

    expect(location(tester), Routes.diagnose);
    expect(find.text(bn(UiKeys.diagnoseFailed)), findsWidgets);
    expect(find.text(bn(UiKeys.resultTryAgain)), findsOneWidget);
    expect(find.text(bn(UiKeys.resultAskPerson)), findsOneWidget);
  });

  testWidgets('the time from a kept photo to its answer is reported', (
    tester,
  ) async {
    final telemetry = FakeTelemetry();
    await pumpApp(tester, telemetry: telemetry);

    await go(tester, Routes.diagnose, extra: photo);

    expect(telemetry.times, hasLength(1));
  });
}
