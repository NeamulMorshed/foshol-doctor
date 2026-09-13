import 'package:fd_application/testing.dart';
import 'package:fd_farmer_ui/fd_farmer_ui.dart';
import 'package:fd_ui_kit/fd_ui_kit.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/harness.dart';

Future<void> openMe(WidgetTester tester) async {
  await tester.tap(find.byKey(const Key('tab-me')));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('an enrolled phone says it is connected', (tester) async {
    await pumpApp(tester, enrolment: FakeDeviceEnrolment(enrolled: true));
    await openMe(tester);

    expect(find.text(bn(UiKeys.helpConnected)), findsOneWidget);
    expect(find.byKey(const Key('enrolment-code')), findsNothing);
  });

  testWidgets('staff connect the phone with a code, and a sync is asked for', (
    tester,
  ) async {
    final enrolment = FakeDeviceEnrolment();
    final trigger = FakeSyncTrigger();
    await pumpApp(tester, enrolment: enrolment, syncTrigger: trigger);
    await openMe(tester);

    await tester.enterText(find.byKey(const Key('enrolment-code')), ' ABC123 ');
    await tester.tap(find.byKey(const Key('connect')));
    await tester.pumpAndSettle();

    expect(enrolment.codes, ['ABC123']);
    expect(find.text(bn(UiKeys.helpConnected)), findsOneWidget);
    expect(trigger.calls, 1);
  });

  testWidgets('a refused code says so, and the form stays', (tester) async {
    final voice = FakeVoice();
    await pumpApp(
      tester,
      voice: voice,
      enrolment: FakeDeviceEnrolment(refuse: 'unknown enrolment code'),
    );
    await openMe(tester);

    await tester.enterText(find.byKey(const Key('enrolment-code')), 'WRONG');
    await tester.tap(find.byKey(const Key('connect')));
    await tester.pumpAndSettle();

    expect(voice.said.last, UiKeys.helpConnectFailed);
    expect(find.byKey(const Key('enrolment-code')), findsOneWidget);
  });

  testWidgets('a dev build can prefill the code', (tester) async {
    await pumpApp(tester, enrolmentCode: 'DEV-CODE');
    await openMe(tester);

    expect(
      tester
          .widget<TextField>(find.byKey(const Key('enrolment-code')))
          .controller!
          .text,
      'DEV-CODE',
    );
  });

  testWidgets(
    'a connect that throws unexpectedly leaves the button usable, and says unavailable',
    (tester) async {
      final voice = FakeVoice();
      await pumpApp(
        tester,
        voice: voice,
        enrolment: FakeDeviceEnrolment(crash: Exception('keystore gone')),
      );
      await openMe(tester);

      await tester.enterText(find.byKey(const Key('enrolment-code')), 'ABC123');
      await tester.tap(find.byKey(const Key('connect')));
      await tester.pumpAndSettle();

      expect(voice.said.last, UiKeys.helpConnectFailed);
      expect(
        tester.widget<BigButton>(find.byKey(const Key('connect'))).onPressed,
        isNotNull,
      );
    },
  );

  testWidgets(
    'isEnrolled() failing shows the connect form, not a blank screen',
    (tester) async {
      await pumpApp(
        tester,
        enrolment: FakeDeviceEnrolment(
          isEnrolledError: Exception('keystore gone'),
        ),
      );
      await openMe(tester);

      expect(find.byKey(const Key('enrolment-code')), findsOneWidget);
      expect(find.byKey(const Key('connect')), findsOneWidget);
    },
  );

  testWidgets('my khata is labelled, and says it is coming soon', (
    tester,
  ) async {
    final voice = FakeVoice();
    await pumpApp(tester, voice: voice);
    await openMe(tester);

    await tester.tap(find.byKey(const Key('me-khata')));
    await tester.pumpAndSettle();

    expect(location(tester), Routes.meKhata);
    expect(
      voice.said,
      containsAllInOrder([UiKeys.khataIntro, UiKeys.comingSoon]),
    );
  });
}
