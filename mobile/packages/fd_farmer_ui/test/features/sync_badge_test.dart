import 'package:fd_application/testing.dart';
import 'package:fd_farmer_ui/features/capture/presentation/captured_photo.dart';
import 'package:fd_farmer_ui/fd_farmer_ui.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/harness.dart';

void main() {
  testWidgets('nothing waiting: no badge', (tester) async {
    await pumpApp(tester);

    expect(find.byKey(const Key('sync-badge')), findsNothing);
  });

  testWidgets(
    'after a diagnosis Home shows what waits, and a sync is asked for',
    (tester) async {
      final store = InMemoryCaseEventStore();
      final trigger = FakeSyncTrigger();
      tallScreen(tester);
      await pumpApp(
        tester,
        store: store,
        copy: resultCopy(),
        syncTrigger: trigger,
      );

      await go(
        tester,
        Routes.diagnose,
        extra: const CapturedPhoto(path: '/files/evidence/1.jpg', problems: []),
      );
      await settleToResult(tester);
      expect(trigger.calls, 1);

      ProviderScope.containerOf(
        tester.element(find.byType(FasolApp)),
      ).read(routerProvider).go(Routes.home);
      await tester.pump(const Duration(seconds: 16));
      await tester.pumpAndSettle();

      // Seven events (opened, evidence, inference, incidence, presented, treatment, follow-up) and one photo.
      expect(find.text('৮'), findsOneWidget);
    },
  );
}
