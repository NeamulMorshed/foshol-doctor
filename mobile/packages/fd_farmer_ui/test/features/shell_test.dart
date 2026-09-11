import 'package:fd_farmer_ui/fd_farmer_ui.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/harness.dart';

void main() {
  testWidgets('the bar has Home, Khata, Diagnose, Help and Me', (tester) async {
    await pumpApp(tester);

    for (final tab in [
      'tab-home',
      'tab-khata',
      'tab-diagnose',
      'tab-help',
      'tab-me',
    ]) {
      expect(find.byKey(Key(tab)), findsOneWidget, reason: tab);
    }
  });

  testWidgets('Diagnose in the bar opens the camera, not a tab', (
    tester,
  ) async {
    await pumpApp(tester);

    await tester.tap(find.byKey(const Key('tab-diagnose')));
    await tester.pumpAndSettle();

    expect(location(tester), Routes.capture);
  });

  testWidgets('Help dials the call centre from the pack', (tester) async {
    final dialer = FakeDialer();
    await pumpApp(tester, dialer: dialer);

    await tester.tap(find.byKey(const Key('tab-help')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('call-centre')));

    expect(dialer.dialled, ['16123']);
  });

  testWidgets('Khata is labelled, and says it is coming soon', (tester) async {
    final voice = FakeVoice();
    await pumpApp(tester, voice: voice);

    await tester.tap(find.byKey(const Key('tab-khata')));
    await tester.pumpAndSettle();

    expect(location(tester), Routes.khata);
    expect(
      voice.said,
      containsAllInOrder([UiKeys.navKhata, UiKeys.comingSoon]),
    );
  });
}
