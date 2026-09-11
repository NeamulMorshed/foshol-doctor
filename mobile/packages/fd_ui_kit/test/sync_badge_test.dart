import 'package:fd_ui_kit/fd_ui_kit.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/fake_voice.dart';

void main() {
  testWidgets('hidden when nothing waits', (tester) async {
    await tester.pumpWidget(
      harness(const SyncBadge(waiting: 0), voice: FakeVoice()),
    );

    expect(find.byKey(const Key('sync-badge')), findsNothing);
  });

  testWidgets('counts in Bangla digits, and a tap says why', (tester) async {
    final voice = FakeVoice();
    await tester.pumpWidget(harness(const SyncBadge(waiting: 3), voice: voice));

    expect(find.text('৩'), findsOneWidget);
    await tester.tap(find.byKey(const Key('sync-badge')));
    expect(voice.said, ['ui.sync.waiting']);
  });
}
