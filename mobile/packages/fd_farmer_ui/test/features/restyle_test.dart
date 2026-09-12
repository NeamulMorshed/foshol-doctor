import 'package:fd_domain/fd_domain.dart';
import 'package:fd_farmer_ui/features/capture/presentation/captured_photo.dart';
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

  testWidgets('my khata says "coming soon" on a quiet card', (tester) async {
    await pumpApp(tester);
    await tester.tap(find.byKey(const Key('tab-me')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('me-khata')));
    await tester.pumpAndSettle();

    expect(tester.widget<FasolCard>(find.byType(FasolCard)).tone, CardTone.alt);
  });

  testWidgets('the shutter is a round camera button, labelled for TalkBack', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await pumpApp(tester);
    await tester.tap(find.byKey(const Key('diagnose-now')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('start-photo')));
    await tester.pumpAndSettle();

    final shutter = tester.widget<FilledButton>(
      find.descendant(
        of: find.byKey(const Key('shutter')),
        matching: find.byType(FilledButton),
      ),
    );
    expect(shutter.style!.shape!.resolve(<WidgetState>{}), isA<CircleBorder>());
    expect(find.bySemanticsLabel(bn(UiKeys.captureShutter)), findsOneWidget);
    handle.dispose();
  });

  testWidgets('the quality check names the problem on a warning card', (
    tester,
  ) async {
    await pumpApp(tester);
    await go(
      tester,
      Routes.quality,
      extra: const CapturedPhoto(
        path: '/files/evidence/1.jpg',
        problems: [QualityProblem.blurry],
      ),
    );

    expect(
      tester.widget<FasolCard>(find.byType(FasolCard)).tone,
      CardTone.warn,
    );
  });

  const photo = CapturedPhoto(path: '/files/evidence/1.jpg', problems: []);

  Finder titled(String titleKey) =>
      find.byWidgetPredicate((w) => w is FasolCard && w.titleKey == titleKey);

  Future<void> result(
    WidgetTester tester, {
    Map<String, double> scores = confidentBlb,
    FakeVoice? voice,
  }) async {
    tallScreen(tester);
    await pumpApp(
      tester,
      voice: voice,
      copy: resultCopy(),
      models: testModels(scores),
    );
    await go(tester, Routes.diagnose, extra: photo);
    await settleToResult(tester);
  }

  testWidgets(
    'the result: a plan card with steps and pills, and a do-not card of equal weight',
    (tester) async {
      await result(tester);

      expect(
        tester.widget<FasolCard>(titled(UiKeys.resultPlan)).tone,
        CardTone.plain,
      );
      expect(
        tester.widget<FasolCard>(titled(UiKeys.resultDoNot)).tone,
        CardTone.warn,
      );
      expect(find.byType(NumberedStep), findsNWidgets(3));
      expect(
        find.widgetWithText(StatusPill, bn('treatment.blb.act_within')),
        findsOneWidget,
      );
      expect(
        find.widgetWithText(StatusPill, bn(UiKeys.resultCostPurchase)),
        findsOneWidget,
      );
    },
  );

  testWidgets("a result card's speaker says that section again", (
    tester,
  ) async {
    final voice = FakeVoice();
    await result(tester, voice: voice);
    voice.said.clear();

    await tester.tap(
      find.descendant(
        of: titled(UiKeys.resultDoNot),
        matching: find.byType(SpeakButton),
      ),
    );
    await tester.pumpAndSettle();

    expect(voice.said, [UiKeys.resultDoNot, 'treatment.blb.do_not.urea']);
  });

  testWidgets('tapping the act-within pill says when to act', (tester) async {
    final voice = FakeVoice();
    await result(tester, voice: voice);
    voice.said.clear();

    await tester.tap(find.text(bn('treatment.blb.act_within')));
    await tester.pumpAndSettle();

    expect(voice.said, ['treatment.blb.act_within']);
  });

  testWidgets(
    "the plan card's speaker says the card in the order it shows it",
    (tester) async {
      final voice = FakeVoice();
      await result(tester, voice: voice);
      voice.said.clear();

      await tester.tap(
        find.descendant(
          of: titled(UiKeys.resultPlan),
          matching: find.byType(SpeakButton),
        ),
      );
      await tester.pumpAndSettle();

      expect(voice.said, [
        UiKeys.resultPlan,
        'treatment.blb.act_within',
        'treatment.blb.step.drain',
        'treatment.blb.step.remove',
        'treatment.blb.step.copper',
        UiKeys.resultCostPurchase,
      ]);
    },
  );

  testWidgets('"not sure" is one quiet card, with no plan', (tester) async {
    await result(tester, scores: belowFloorScores);

    // The band card is quiet; task 8 adds a second card ("what to ask a
    // person") alongside it, so only the first is asserted here.
    expect(
      tester.widget<FasolCard>(find.byType(FasolCard).first).tone,
      CardTone.alt,
    );
    expect(find.byType(NumberedStep), findsNothing);
  });

  testWidgets('a look-alike behind the top answer shows an "also maybe" card', (
    tester,
  ) async {
    await result(tester, scores: lookAlikeScores);

    expect(titled(UiKeys.resultAlsoMaybe), findsOneWidget);
  });

  testWidgets(
    'a treatment step\'s "done" control sits under the step text, not '
    'beside it, so a long label never squeezes the step onto one glyph per '
    'line (ruling R15)',
    (tester) async {
      await result(tester);

      final stepBottom = tester
          .getBottomLeft(find.text(bn('treatment.blb.step.drain')))
          .dy;
      final doneTop = tester
          .getTopLeft(find.byKey(const Key('done-treatment.blb.step.drain')))
          .dy;

      expect(doneTop, greaterThan(stepBottom));
    },
  );
}
