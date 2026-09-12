import 'package:fd_farmer_ui/fd_farmer_ui.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/harness.dart';

void main() {
  testWidgets('home speaks the all-clear, then the tip, on entry', (
    tester,
  ) async {
    final voice = FakeVoice();
    await pumpApp(tester, voice: voice);

    expect(voice.said, [UiKeys.homeAllClear, UiKeys.homeTip]);
    expect(find.text(bn(UiKeys.homeDiagnoseNow)), findsOneWidget);
  });

  testWidgets('Diagnose Now asks how to show the plant', (tester) async {
    await pumpApp(tester);

    await tester.tap(find.byKey(const Key('diagnose-now')));
    await tester.pumpAndSettle();

    expect(location(tester), Routes.start);
  });
}
