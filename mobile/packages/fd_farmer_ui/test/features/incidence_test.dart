import 'package:fd_application/testing.dart';
import 'package:fd_domain/fd_domain.dart';
import 'package:fd_farmer_ui/features/capture/presentation/captured_photo.dart';
import 'package:fd_farmer_ui/fd_farmer_ui.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/harness.dart';

// The fixture pack's words for this screen (content/packs/fixture-rice/strings/bn.yaml).
final _packWords = {
  'problem.blb.name': 'ব্যাকটেরিয়াল লিফ ব্লাইট',
  UiKeys.bandVerySure: 'খুব নিশ্চিত',
  UiKeys.incidenceIntro:
      'আরও তিন-চারটি গাছ দেখান, তাহলে বলতে পারব কতদূর ছড়িয়েছে।',
  UiKeys.incidencePlant(1): 'প্রথম গাছ: এতেও কি একই দাগ আছে?',
  UiKeys.incidencePlant(2): 'দ্বিতীয় গাছ: এতেও কি একই দাগ আছে?',
  UiKeys.incidenceYes: 'হ্যাঁ, আছে',
  UiKeys.incidenceNo: 'না, নেই',
  UiKeys.incidenceSkip: 'গাছ দেখাব না',
};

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

  // A 360x640dp phone with a 24dp status bar and a 48dp 3-button nav bar: the answer
  // card above the question mustn't push either answer below the fold, on any plant
  // (the list starts at the top again for each plant). Measured with the harness's
  // stand-in words, and with the fixture pack's own Bangla for this screen (BLB's name
  // is the pack's longest).
  for (final (words, copy) in [
    ("the harness's words", resultCopy()),
    ("the pack's Bangla", resultCopy(texts: _packWords)),
  ]) {
    testWidgets(
      'on a small phone both answers show without scrolling ($words)',
      (tester) async {
        tester.view.physicalSize = const Size(360, 640);
        tester.view.devicePixelRatio = 1;
        tester.view.padding = const FakeViewPadding(top: 24, bottom: 48);
        tester.view.viewPadding = const FakeViewPadding(top: 24, bottom: 48);
        addTearDown(tester.view.reset);
        await pumpApp(tester, voice: voice, store: store, copy: copy);
        await go(
          tester,
          Routes.diagnose,
          extra: const CapturedPhoto(
            path: '/files/evidence/1.jpg',
            problems: [],
          ),
        );
        expect(location(tester), Routes.incidence);

        void expectBothAnswersShow(int plant) {
          final list = tester.getRect(find.byType(ListView));
          for (final key in ['incidence-yes', 'incidence-no']) {
            final answer = find.byKey(Key(key));
            expect(answer, findsOneWidget, reason: '$key, plant $plant');
            final rect = tester.getRect(answer);
            expect(
              rect.top >= list.top && rect.bottom <= list.bottom,
              isTrue,
              reason: '$key, plant $plant: $rect, list $list',
            );
          }
        }

        expect(find.byKey(const Key('answer-card')), findsOneWidget);
        expectBothAnswersShow(1);
        await tester.tap(find.byKey(const Key('incidence-yes')));
        await tester.pumpAndSettle();
        expect(voice.said.last, UiKeys.incidencePlant(2));
        expectBothAnswersShow(2);
      },
    );
  }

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
