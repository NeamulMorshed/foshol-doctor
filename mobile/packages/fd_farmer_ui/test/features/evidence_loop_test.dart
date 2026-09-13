import 'package:fd_application/testing.dart';
import 'package:fd_domain/fd_domain.dart';
import 'package:fd_farmer_ui/features/capture/presentation/capture_screen.dart';
import 'package:fd_farmer_ui/features/capture/presentation/captured_photo.dart';
import 'package:fd_farmer_ui/features/evidence/presentation/certainty_bar.dart';
import 'package:fd_farmer_ui/features/evidence/presentation/provisional_screen.dart';
import 'package:fd_farmer_ui/fd_farmer_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/harness.dart';

const photo = CapturedPhoto(path: '/files/evidence/1.jpg', problems: []);

// The fixture pack's words for the provisional screen (content/packs/fixture-rice/
// strings/bn.yaml) — BLB's name and the lesion-margin ask are the screen's longest.
final _packWords = {
  'problem.blb.name': 'ব্যাকটেরিয়াল লিফ ব্লাইট',
  UiKeys.bandUnsure: 'পুরো নিশ্চিত নই',
  UiKeys.provisionalFirstLook: 'প্রথম দেখায় মনে হচ্ছে',
  UiKeys.askOneMore: 'আরেকটা ছবি পেলে আরও নিশ্চিত হতে পারি',
  UiKeys.askExample: 'এমন একটা ছবি',
  UiKeys.askTake: 'এই ছবিটা তুলুন',
  UiKeys.askEnough: 'থাক, এখনই বলুন',
  'ask.lesion_margin':
      'দাগের কিনারা কাছ থেকে দেখান, যেখানে সবুজ অংশ আর দাগ মিলেছে',
};

void main() {
  late FakeVoice voice;
  late InMemoryCaseEventStore store;

  setUp(() {
    voice = FakeVoice();
    store = InMemoryCaseEventStore();
  });

  Future<void> start(
    WidgetTester tester,
    List<Map<String, double>> answers,
  ) async {
    tallScreen(tester);
    await pumpApp(
      tester,
      voice: voice,
      store: store,
      copy: resultCopy(),
      models: testModelsInTurn(answers),
    );
    await go(tester, Routes.diagnose, extra: photo);
  }

  List<CaseEventType> types() => [for (final e in store.all) e.type];

  Future<void> secondPhoto(WidgetTester tester, EvidenceAsk ask) => go(
    tester,
    Routes.diagnose,
    extra: CapturedPhoto(
      path: '/files/evidence/2.jpg',
      problems: const [],
      request: CaptureRequest(caseId: store.all.first.caseId, ask: ask),
    ),
  );

  testWidgets(
    'a look-alike shows the first answer at once, and asks for one shot',
    (tester) async {
      await start(tester, [lookAlikeScores]);

      expect(location(tester), Routes.provisional);
      expect(
        voice.said,
        containsAllInOrder([
          UiKeys.provisionalFirstLook,
          'problem.blb.name',
          UiKeys.bandUnsure,
          UiKeys.askOneMore,
          'ask.lesion_margin',
        ]),
      );
      expect(find.byKey(ValueKey(photoUri('blb.2'))), findsOneWidget);
      expect(types().last, CaseEventType.evidenceRequested);
      expect(find.textContaining('%'), findsNothing);
    },
  );

  testWidgets(
    '"take this photo" opens the camera for that shot, in the same case',
    (tester) async {
      await start(tester, [lookAlikeScores]);

      await tester.tap(find.byKey(const Key('ask-take')));
      await tester.pumpAndSettle();

      expect(location(tester), Routes.capture);
      final request = tester
          .widget<CaptureScreen>(find.byType(CaptureScreen))
          .request!;
      expect(request.caseId, store.all.first.caseId);
      expect(request.evidenceType, EvidenceType.lesionMargin);
      expect(voice.said.last, 'ask.lesion_margin');
      expect(find.byKey(const Key('ask-example')), findsOneWidget);
    },
  );

  testWidgets(
    'the second photo is decided with the first, then incidence, then the result',
    (tester) async {
      await start(tester, [lookAlikeScores, sharpScores]);
      final caseId = store.all.first.caseId;

      await secondPhoto(tester, testMarginAsk);
      expect(location(tester), Routes.incidence);
      for (final key in [
        'incidence-yes',
        'incidence-yes',
        'incidence-yes',
        'incidence-no',
      ]) {
        await tester.tap(find.byKey(Key(key)));
        await tester.pumpAndSettle();
      }

      expect(location(tester), Routes.result);
      expect(
        voice.said,
        containsAllInOrder([
          UiKeys.bandVerySure,
          'ui.incidence.3_of_4',
          UiKeys.urgency(Urgency.spreading),
        ]),
      );
      expect(find.byKey(const Key('widespread')), findsOneWidget);
      expect({for (final e in store.all) e.caseId}, {caseId});
      expect(
        types(),
        containsAllInOrder([
          CaseEventType.evidenceRequested,
          CaseEventType.evidenceAdded,
          CaseEventType.inferenceRecorded,
          CaseEventType.incidenceRecorded,
          CaseEventType.diagnosisPresented,
        ]),
      );
    },
  );

  testWidgets(
    '"থাক" stops the loop: incidence, then a result labelled provisional',
    (tester) async {
      await start(tester, [lookAlikeScores]);

      await tester.tap(find.byKey(const Key('ask-enough')));
      await tester.pumpAndSettle();
      expect(location(tester), Routes.incidence);
      await tester.tap(find.byKey(const Key('incidence-skip')));
      await tester.pumpAndSettle();

      expect(location(tester), Routes.result);
      expect(
        voice.said,
        containsAll([
          UiKeys.resultProvisional,
          UiKeys.urgency(Urgency.monitor),
        ]),
      );
      expect(types(), contains(CaseEventType.evidenceSkipped));
    },
  );

  testWidgets('the loop never asks a fourth time (PRD §10.5)', (tester) async {
    await start(tester, [lookAlikeScores]);

    for (var ask = 1; ask <= 3; ask++) {
      expect(location(tester), Routes.provisional, reason: 'ask $ask');
      await secondPhoto(tester, testMarginAsk);
    }

    expect(location(tester), Routes.incidence);
    expect(
      types().where((t) => t == CaseEventType.evidenceRequested),
      hasLength(3),
    );
  });

  // pushReplacement mutates GoRouter's state synchronously, so a double tap on
  // "take this photo" always collapses to one CaptureScreen whether or not the _busy
  // guard exists (a second push can't render before the first replaces the tree). The
  // guard itself (F1) is checked directly: after one tap and a single frame (no
  // settle), the button that was tapped must already be disabled.
  testWidgets('"take this photo" disables itself after one tap (F1)', (
    tester,
  ) async {
    await start(tester, [lookAlikeScores]);

    await tester.tap(find.byKey(const Key('ask-take')));
    await tester.pump();

    final button = tester.widget<ButtonStyleButton>(
      find.descendant(
        of: find.byKey(const Key('ask-take')),
        matching: find.byWidgetPredicate((w) => w is ButtonStyleButton),
      ),
    );
    expect(button.onPressed, isNull);
  });

  testWidgets('"থাক" disables itself after one tap (F1)', (tester) async {
    await start(tester, [lookAlikeScores]);

    await tester.tap(find.byKey(const Key('ask-enough')));
    await tester.pump();

    final button = tester.widget<ButtonStyleButton>(
      find.descendant(
        of: find.byKey(const Key('ask-enough')),
        matching: find.byWidgetPredicate((w) => w is ButtonStyleButton),
      ),
    );
    expect(button.onPressed, isNull);
  });

  // Showing the ask records it (F1). A "থাক" tapped before that record lands would skip
  // an ask the case doesn't have yet, so both ask buttons wait for it.
  testWidgets('the ask buttons wait until the ask is recorded', (tester) async {
    tallScreen(tester);
    await pumpApp(
      tester,
      voice: voice,
      store: store,
      copy: resultCopy(),
      models: testModelsInTurn([lookAlikeScores]),
    );
    ProviderScope.containerOf(
      tester.element(find.byType(FasolApp)),
    ).read(routerProvider).push(Routes.diagnose, extra: photo);
    // Frame by frame, to stop on the provisional screen's first frame: its ask record
    // starts in initState and lands after that frame is built. The in-memory store
    // records within that frame's microtasks; a phone's database takes many frames. The
    // incoming route is offstage for its first frame (MaterialApp's HeroController
    // measures it), so the finders look offstage too.
    final provisional = find.byType(ProvisionalScreen, skipOffstage: false);
    for (var i = 0; i < 200; i++) {
      if (provisional.evaluate().isNotEmpty) break;
      await tester.pump(const Duration(milliseconds: 16));
    }
    expect(provisional, findsOneWidget);

    VoidCallback? pressed(String key) => tester
        .widget<ButtonStyleButton>(
          find.descendant(
            of: find.byKey(Key(key), skipOffstage: false),
            matching: find.byWidgetPredicate(
              (w) => w is ButtonStyleButton,
              skipOffstage: false,
            ),
            skipOffstage: false,
          ),
        )
        .onPressed;
    expect(pressed('ask-enough'), isNull);
    expect(pressed('ask-take'), isNull);

    await tester.pumpAndSettle();

    expect(types().last, CaseEventType.evidenceRequested);
    expect(pressed('ask-enough'), isNotNull);
    expect(pressed('ask-take'), isNotNull);
  });

  testWidgets('the certainty bar gives TalkBack a word, never a number', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await start(tester, [lookAlikeScores]);

    final semantics = tester.getSemantics(find.byType(CertaintyBar));
    expect(semantics.label, bn(UiKeys.askCertainty));
    expect(semantics.value, isEmpty);
    handle.dispose();
  });

  // A 360x640dp phone with a 24dp status bar and a 48dp 3-button nav bar: the primary
  // answer ("take this photo") must show without scrolling (the fold rule; A2). "থাক"
  // (the decline) is allowed one short scroll below it — the same allowance the
  // incidence screen's skip has. Measured with the pack's own Bangla, since BLB's name
  // and the lesion-margin ask are this screen's longest words.
  testWidgets(
    'on a small phone "take this photo" shows without scrolling; "থাক" follows it',
    (tester) async {
      tester.view.physicalSize = const Size(360, 640);
      tester.view.devicePixelRatio = 1;
      tester.view.padding = const FakeViewPadding(top: 24, bottom: 48);
      tester.view.viewPadding = const FakeViewPadding(top: 24, bottom: 48);
      addTearDown(tester.view.reset);
      await pumpApp(
        tester,
        voice: voice,
        store: store,
        copy: resultCopy(texts: _packWords),
        models: testModelsInTurn([lookAlikeScores]),
      );
      await go(tester, Routes.diagnose, extra: photo);

      expect(location(tester), Routes.provisional);
      final list = tester.getRect(find.byType(ListView));
      final askTake = find.byKey(const Key('ask-take'));
      expect(askTake, findsOneWidget);
      final askTakeRect = tester.getRect(askTake);
      expect(
        askTakeRect.top >= list.top && askTakeRect.bottom <= list.bottom,
        isTrue,
        reason: 'ask-take: $askTakeRect, list $list',
      );

      final askEnough = find.byKey(
        const Key('ask-enough'),
        skipOffstage: false,
      );
      expect(askEnough, findsOneWidget);
      final askEnoughRect = tester.getRect(askEnough);
      expect(
        askEnoughRect.top,
        greaterThan(askTakeRect.bottom),
        reason: 'ask-enough should sit below ask-take',
      );
    },
  );
}
