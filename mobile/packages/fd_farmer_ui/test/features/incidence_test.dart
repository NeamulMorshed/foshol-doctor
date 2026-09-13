import 'package:fd_application/testing.dart';
import 'package:fd_domain/fd_domain.dart';
import 'package:fd_farmer_ui/features/capture/presentation/captured_photo.dart';
import 'package:fd_farmer_ui/fd_farmer_ui.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/harness.dart';

void main() {
  late FakeVoice voice;
  late InMemoryCaseEventStore store;

  setUp(() {
    voice = FakeVoice();
    store = InMemoryCaseEventStore();
  });

  Future<void> reachIncidence(WidgetTester tester) async {
    tallScreen(tester);
    await pumpApp(tester, voice: voice, store: store, copy: resultCopy());
    await go(
      tester,
      Routes.diagnose,
      extra: const CapturedPhoto(path: '/files/evidence/1.jpg', problems: []),
    );
  }

  Future<void> tap(WidgetTester tester, String key) async {
    await tester.tap(find.byKey(Key(key)));
    await tester.pumpAndSettle();
  }

  Map<String, Object?> recorded() => store.all
      .firstWhere((e) => e.type == CaseEventType.incidenceRecorded)
      .payload;

  testWidgets(
    'a "very sure" answer asks about nearby plants, one plant per question',
    (tester) async {
      await reachIncidence(tester);

      expect(location(tester), Routes.incidence);
      expect(
        voice.said,
        containsAllInOrder([UiKeys.incidenceIntro, UiKeys.incidencePlant(1)]),
      );
      await tap(tester, 'incidence-yes');
      expect(voice.said.last, UiKeys.incidencePlant(2));
    },
  );

  // The first answer is never gated (PRD §10.4): a "very sure" first photo comes
  // straight here, so this screen says the answer before it asks about any plant.
  testWidgets(
    'a "very sure" first photo hears and sees the answer before plant 1',
    (tester) async {
      await reachIncidence(tester);

      expect(location(tester), Routes.incidence);
      expect(
        voice.said,
        containsAllInOrder([
          'problem.blb.name',
          UiKeys.bandVerySure,
          UiKeys.incidenceIntro,
          UiKeys.incidencePlant(1),
        ]),
      );
      final name = find.text(bn('problem.blb.name'));
      expect(name, findsOneWidget);
      expect(find.text(bn(UiKeys.bandVerySure)), findsOneWidget);
      expect(
        tester.getTopLeft(name).dy,
        lessThan(tester.getTopLeft(find.text(bn(UiKeys.incidencePlant(1)))).dy),
      );
      expect(voice.said, isNot(contains(UiKeys.provisionalFirstLook)));
    },
  );

  testWidgets('the fourth answer records it and opens the result', (
    tester,
  ) async {
    await reachIncidence(tester);

    for (final key in [
      'incidence-yes',
      'incidence-no',
      'incidence-yes',
      'incidence-yes',
    ]) {
      await tap(tester, key);
    }

    expect(location(tester), Routes.result);
    expect(recorded(), {
      'skipped': false,
      'plants_checked': 4,
      'plants_affected': 3,
    });
  });

  testWidgets('after three plants, "that\'s enough" records three', (
    tester,
  ) async {
    await reachIncidence(tester);
    expect(find.byKey(const Key('incidence-done')), findsNothing);

    for (final key in ['incidence-yes', 'incidence-no', 'incidence-no']) {
      await tap(tester, key);
    }
    await tap(tester, 'incidence-done');

    expect(recorded(), {
      'skipped': false,
      'plants_checked': 3,
      'plants_affected': 1,
    });
  });

  testWidgets('skipping never blocks: the result, with the urgency "monitor"', (
    tester,
  ) async {
    await reachIncidence(tester);

    await tap(tester, 'incidence-skip');

    expect(location(tester), Routes.result);
    expect(recorded(), {'skipped': true});
    expect(voice.said, contains(UiKeys.urgency(Urgency.monitor)));
  });

  testWidgets('a double tap on skip records incidence once (F1)', (
    tester,
  ) async {
    await reachIncidence(tester);

    await tester.tap(find.byKey(const Key('incidence-skip')));
    await tester.tap(
      find.byKey(const Key('incidence-skip')),
      warnIfMissed: false,
    );
    await tester.pumpAndSettle();

    expect(
      store.all.where((e) => e.type == CaseEventType.incidenceRecorded),
      hasLength(1),
    );
  });

  testWidgets('a double tap on an answer counts one plant (F1)', (
    tester,
  ) async {
    await reachIncidence(tester);

    await tester.tap(find.byKey(const Key('incidence-yes')));
    await tester.tap(
      find.byKey(const Key('incidence-yes')),
      warnIfMissed: false,
    );
    await tester.pumpAndSettle();

    expect(voice.said.last, UiKeys.incidencePlant(2));

    for (final key in ['incidence-no', 'incidence-yes', 'incidence-yes']) {
      await tap(tester, key);
    }

    expect(recorded(), {
      'skipped': false,
      'plants_checked': 4,
      'plants_affected': 3,
    });
  });
}
