import 'package:fd_farmer_ui/fd_farmer_ui.dart';
import 'package:fd_ui_kit/fd_ui_kit.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/harness.dart';

// The prototype's layout, where it differs from Phase 1b's (phase-1c Tasks 4–6).
void main() {
  testWidgets('the diagnose button is a raised circle in the bar', (
    tester,
  ) async {
    await pumpApp(tester);

    final button = tester.widget<FilledButton>(
      find.byKey(const Key('tab-diagnose')),
    );
    expect(button.style!.shape!.resolve(<WidgetState>{}), isA<CircleBorder>());
  });

  testWidgets('home is an all-clear card and a tip card, each with a speaker', (
    tester,
  ) async {
    await pumpApp(tester);

    expect(find.byType(FasolCard), findsNWidgets(2));
    expect(find.byType(SpeakButton), findsNWidgets(2));
    expect(find.byKey(const Key('diagnose-now')), findsOneWidget);
  });

  testWidgets("a home card's speaker says that card's line", (tester) async {
    final voice = FakeVoice();
    await pumpApp(tester, voice: voice);
    voice.said.clear();

    await tester.tap(find.byType(SpeakButton).first);
    await tester.pumpAndSettle();

    expect(voice.said, [UiKeys.homeAllClear]);
  });

  testWidgets('help explains itself on a card', (tester) async {
    await pumpApp(tester);
    await tester.tap(find.byKey(const Key('tab-help')));
    await tester.pumpAndSettle();

    expect(
      find.widgetWithText(FasolCard, bn(UiKeys.helpIntro)),
      findsOneWidget,
    );
  });

  testWidgets('khata says "coming soon" on a quiet card', (tester) async {
    await pumpApp(tester);
    await tester.tap(find.byKey(const Key('tab-khata')));
    await tester.pumpAndSettle();

    expect(tester.widget<FasolCard>(find.byType(FasolCard)).tone, CardTone.alt);
  });
}
