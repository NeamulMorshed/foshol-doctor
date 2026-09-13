import 'package:farmer_app/bootstrap/rebuild_on_resume.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  void background(WidgetTester tester) {
    for (final state in [
      AppLifecycleState.inactive,
      AppLifecycleState.hidden,
      AppLifecycleState.paused,
    ]) {
      tester.binding.handleAppLifecycleStateChanged(state);
    }
  }

  void foreground(WidgetTester tester) {
    for (final state in [
      AppLifecycleState.hidden,
      AppLifecycleState.inactive,
      AppLifecycleState.resumed,
    ]) {
      tester.binding.handleAppLifecycleStateChanged(state);
    }
  }

  // Every app open rebuilds the reminders (plan §3.2): the cold start, and each return.
  testWidgets(
    'rebuilds after the first frame and on every return to the foreground',
    (tester) async {
      var rebuilds = 0;
      await tester.pumpWidget(
        RebuildOnResume(
          rebuild: () async => rebuilds++,
          child: const SizedBox(),
        ),
      );
      await tester.pump();
      expect(rebuilds, 1);

      background(tester);
      await tester.pump();
      expect(rebuilds, 1, reason: 'going away rebuilds nothing');

      foreground(tester);
      await tester.pump();
      expect(rebuilds, 2);

      background(tester);
      foreground(tester);
      await tester.pump();
      expect(rebuilds, 3);
    },
  );

  testWidgets('a rebuild that fails never reaches the app (F9)', (
    tester,
  ) async {
    var rebuilds = 0;
    await tester.pumpWidget(
      RebuildOnResume(
        rebuild: () async {
          rebuilds++;
          throw StateError('store unavailable');
        },
        child: const SizedBox(),
      ),
    );
    await tester.pump();
    background(tester);
    foreground(tester);
    await tester.pump();

    expect(rebuilds, 2);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a rebuild never blocks the app: it is not awaited', (
    tester,
  ) async {
    var started = 0;
    await tester.pumpWidget(
      RebuildOnResume(
        rebuild: () {
          started++;
          return Future<void>.delayed(const Duration(days: 1));
        },
        child: const Text('app', textDirection: TextDirection.ltr),
      ),
    );
    await tester.pump();

    expect(started, 1);
    expect(find.text('app'), findsOneWidget);
    // Let the slow rebuild finish, so no timer outlives the test.
    await tester.pump(const Duration(days: 1));
  });
}
