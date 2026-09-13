import 'dart:async';

import 'package:fd_application/fd_application.dart';
import 'package:fd_application/testing.dart';
import 'package:fd_farmer_ui/fd_farmer_ui.dart';
import 'package:fd_ui_kit/fd_ui_kit.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/harness.dart';

Future<void> openHelp(WidgetTester tester) async {
  await tester.tap(find.byKey(const Key('tab-help')));
  await tester.pumpAndSettle();
}

// A DeviceEnrolment whose isEnrolled() never resolves, so Help's intro and call
// centre must render before (and regardless of) that future ever completing.
final class _HangingDeviceEnrolment implements DeviceEnrolment {
  @override
  Future<bool> isEnrolled() => Completer<bool>().future;

  @override
  Future<void> enrol(String code) => Completer<void>().future;
}

void main() {
  testWidgets('an enrolled phone says it is connected', (tester) async {
    await pumpApp(tester, enrolment: FakeDeviceEnrolment(enrolled: true));
    await openHelp(tester);

    expect(find.text(bn(UiKeys.helpConnected)), findsOneWidget);
    expect(find.byKey(const Key('enrolment-code')), findsNothing);
    expect(find.byKey(const Key('call-centre')), findsOneWidget);
  });

  testWidgets('staff connect the phone with a code, and a sync is asked for', (
    tester,
  ) async {
    tallScreen(tester);
    final enrolment = FakeDeviceEnrolment();
    final trigger = FakeSyncTrigger();
    await pumpApp(tester, enrolment: enrolment, syncTrigger: trigger);
    await openHelp(tester);

    await tester.enterText(find.byKey(const Key('enrolment-code')), ' ABC123 ');
    await tester.tap(find.byKey(const Key('connect')));
    await tester.pumpAndSettle();

    expect(enrolment.codes, ['ABC123']);
    expect(find.text(bn(UiKeys.helpConnected)), findsOneWidget);
    expect(trigger.calls, 1);
    expect(find.byKey(const Key('call-centre')), findsOneWidget);
  });

  testWidgets('a refused code says so, and the form stays', (tester) async {
    tallScreen(tester);
    final voice = FakeVoice();
    await pumpApp(
      tester,
      voice: voice,
      enrolment: FakeDeviceEnrolment(refuse: 'unknown enrolment code'),
    );
    await openHelp(tester);

    await tester.enterText(find.byKey(const Key('enrolment-code')), 'WRONG');
    await tester.tap(find.byKey(const Key('connect')));
    await tester.pumpAndSettle();

    expect(voice.said.last, UiKeys.helpConnectFailed);
    expect(find.byKey(const Key('enrolment-code')), findsOneWidget);
    expect(find.byKey(const Key('call-centre')), findsOneWidget);
  });

  testWidgets('a dev build can prefill the code', (tester) async {
    tallScreen(tester);
    await pumpApp(tester, enrolmentCode: 'DEV-CODE');
    await openHelp(tester);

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
      tallScreen(tester);
      final voice = FakeVoice();
      await pumpApp(
        tester,
        voice: voice,
        enrolment: FakeDeviceEnrolment(crash: Exception('keystore gone')),
      );
      await openHelp(tester);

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
      tallScreen(tester);
      await pumpApp(
        tester,
        enrolment: FakeDeviceEnrolment(
          isEnrolledError: Exception('keystore gone'),
        ),
      );
      await openHelp(tester);

      expect(find.byKey(const Key('enrolment-code')), findsOneWidget);
      expect(find.byKey(const Key('connect')), findsOneWidget);
      expect(find.byKey(const Key('call-centre')), findsOneWidget);
    },
  );

  testWidgets(
    'help speaks its intro and shows the call centre before the enrolment '
    'check finishes',
    (tester) async {
      final voice = FakeVoice();
      await pumpApp(tester, voice: voice, enrolment: _HangingDeviceEnrolment());
      await openHelp(tester);

      expect(
        find.widgetWithText(FasolCard, bn(UiKeys.helpIntro)),
        findsOneWidget,
      );
      expect(find.byKey(const Key('call-centre')), findsOneWidget);
      expect(voice.said, contains(UiKeys.helpIntro));
    },
  );

  testWidgets(
    'a successful connect says "connected" once and doesn\'t repeat the intro',
    (tester) async {
      tallScreen(tester);
      final voice = FakeVoice();
      await pumpApp(tester, voice: voice, enrolment: FakeDeviceEnrolment());
      await openHelp(tester);

      await tester.enterText(find.byKey(const Key('enrolment-code')), 'ABC123');
      await tester.tap(find.byKey(const Key('connect')));
      await tester.pumpAndSettle();

      expect(voice.said.where((key) => key == UiKeys.helpIntro).length, 1);
      expect(voice.said.where((key) => key == UiKeys.helpConnected).length, 1);
    },
  );
}
