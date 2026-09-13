import 'package:fd_application/fd_application.dart';
import 'package:fd_application/testing.dart';
import 'package:fd_domain/fd_domain.dart';
import 'package:fd_farmer_ui/fd_farmer_ui.dart';
import 'package:fd_ui_kit/fd_ui_kit.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/harness.dart';

Future<void> openKhata(WidgetTester tester, {FakeVoice? voice}) async {
  await pumpApp(tester, voice: voice);
  await tester.tap(find.byKey(const Key('tab-khata')));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets(
    'empty khata speaks intro and empty; the diagnose button goes to start',
    (tester) async {
      final voice = FakeVoice();
      await openKhata(tester, voice: voice);

      expect(voice.said.sublist(voice.said.length - 2), [
        UiKeys.khataIntro,
        UiKeys.khataEmpty,
      ]);
      expect(find.byKey(const Key('khata-empty')), findsOneWidget);
      expect(find.byKey(const Key('khata-diagnose')), findsOneWidget);

      await tester.tap(find.byKey(const Key('khata-diagnose')));
      await tester.pumpAndSettle();
      expect(location(tester), Routes.start);
    },
  );

  testWidgets(
    'three cases render three rows newest first, with the right titles, '
    'bands and pills; the intro is spoken once',
    (tester) async {
      tallScreen(tester);
      final store = InMemoryCaseEventStore();
      final ids = SequentialIds();
      final blbAt = DateTime.utc(2026, 9, 20, 8);
      final notSureAt = DateTime.utc(2026, 9, 25, 8);
      final notRiceAt = DateTime.utc(2026, 9, 28, 8);

      final blbCaseId = await treatedCase(store, ids, blbAt);
      await closeCase(store, ids, blbCaseId, blbAt);
      final notSureCaseId = await abstainedCase(
        store,
        ids,
        notSureAt,
        reason: AbstainReason.belowClassFloor,
      );
      final notRiceCaseId = await abstainedCase(
        store,
        ids,
        notRiceAt,
        reason: AbstainReason.outOfScope,
      );

      final voice = FakeVoice();
      await pumpApp(
        tester,
        voice: voice,
        store: store,
        ids: ids,
        copy: resultCopy(),
      );
      await tester.tap(find.byKey(const Key('tab-khata')));
      await tester.pumpAndSettle();

      expect(voice.said.where((key) => key == UiKeys.khataIntro).length, 1);

      final rowKeys = [
        Key('khata-row-$notRiceCaseId'),
        Key('khata-row-$notSureCaseId'),
        Key('khata-row-$blbCaseId'),
      ];
      for (final key in rowKeys) {
        expect(find.byKey(key), findsOneWidget);
      }
      // Newest first: not-rice (28th), not-sure (25th), BLB (20th) — top to bottom.
      final dys = [
        for (final key in rowKeys) tester.getTopLeft(find.byKey(key)).dy,
      ];
      expect(dys[0], lessThan(dys[1]));
      expect(dys[1], lessThan(dys[2]));

      // BLB row: named, verySure, closed.
      expect(
        find.descendant(
          of: find.byKey(Key('khata-row-$blbCaseId')),
          matching: find.text(bn('problem.blb.name')),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byKey(Key('khata-row-$blbCaseId')),
          matching: find.text(bn(UiKeys.bandVerySure)),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byKey(Key('khata-row-$blbCaseId')),
          matching: find.text(bn(UiKeys.khataClosed)),
        ),
        findsOneWidget,
      );

      // Not-sure row: null problemId, not out of scope, open.
      expect(
        find.descendant(
          of: find.byKey(Key('khata-row-$notSureCaseId')),
          matching: find.text(bn(UiKeys.khataNotSure)),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byKey(Key('khata-row-$notSureCaseId')),
          matching: find.text(bn(UiKeys.khataOpen)),
        ),
        findsOneWidget,
      );

      // Not-rice row: null problemId, out of scope, open.
      expect(
        find.descendant(
          of: find.byKey(Key('khata-row-$notRiceCaseId')),
          matching: find.text(bn(UiKeys.khataNotRice)),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byKey(Key('khata-row-$notRiceCaseId')),
          matching: find.text(bn(UiKeys.khataOpen)),
        ),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    'tapping the named row opens its disease page; tapping the not-sure '
    'row goes nowhere',
    (tester) async {
      final store = InMemoryCaseEventStore();
      final ids = SequentialIds();
      final at = DateTime.utc(2026, 9, 20, 8);
      final blbCaseId = await treatedCase(store, ids, at);
      final notSureCaseId = await abstainedCase(
        store,
        ids,
        at.add(const Duration(days: 1)),
        reason: AbstainReason.belowClassFloor,
      );

      await pumpApp(tester, store: store, ids: ids, copy: resultCopy());
      await tester.tap(find.byKey(const Key('tab-khata')));
      await tester.pumpAndSettle();

      // Tapping the not-sure row's body has no tap target at all: nothing pushed.
      await tester.tap(find.byKey(Key('khata-row-$notSureCaseId')));
      await tester.pumpAndSettle();
      expect(location(tester), Routes.khata);

      await tester.tap(find.byKey(Key('khata-row-$blbCaseId')));
      await tester.pumpAndSettle();
      expect(location(tester), Routes.disease('bacterial_leaf_blight'));
    },
  );

  testWidgets(
    "a row's header speaker repeats its words; on a not-sure row that's "
    'the only control (nothing to navigate to), on a named row it speaks '
    "without navigating (the row's own body does that)",
    (tester) async {
      final store = InMemoryCaseEventStore();
      final ids = SequentialIds();
      final at = DateTime.utc(2026, 9, 20, 8);
      final blbCaseId = await treatedCase(store, ids, at);
      final notSureCaseId = await abstainedCase(
        store,
        ids,
        at.add(const Duration(days: 1)),
        reason: AbstainReason.belowClassFloor,
      );

      final voice = FakeVoice();
      await pumpApp(
        tester,
        voice: voice,
        store: store,
        ids: ids,
        copy: resultCopy(),
      );
      await tester.tap(find.byKey(const Key('tab-khata')));
      await tester.pumpAndSettle();
      voice.said.clear();

      await tester.tap(
        find.descendant(
          of: find.byKey(Key('khata-row-$notSureCaseId')),
          matching: find.byType(SpeakButton),
        ),
      );
      await tester.pumpAndSettle();
      expect(voice.said, [
        UiKeys.khataNotSure,
        UiKeys.bandDontKnow,
        UiKeys.khataOpen,
      ]);
      expect(location(tester), Routes.khata);

      voice.said.clear();
      await tester.tap(
        find.descendant(
          of: find.byKey(Key('khata-row-$blbCaseId')),
          matching: find.byType(SpeakButton),
        ),
      );
      await tester.pumpAndSettle();
      expect(voice.said, [
        'problem.blb.name',
        UiKeys.bandVerySure,
        UiKeys.khataOpen,
      ]);
      expect(location(tester), Routes.khata);
    },
  );

  testWidgets('a case presented as healthy shows the "healthy" title', (
    tester,
  ) async {
    final store = InMemoryCaseEventStore();
    final ids = SequentialIds();
    final at = DateTime.utc(2026, 9, 20, 8);
    final cases = HandleCaseCommand(
      store: store,
      rules: testRules(),
      models: testModels(),
      clock: FixedClock(at),
      ids: ids,
      device: testDevice,
    );
    final caseId = ids.newCaseId();
    for (final command in [
      const OpenCase(cropId: 'rice', unionId: 'fixture-union-1'),
      PresentDiagnosis(
        problemId: healthyProblemId,
        band: ConfidenceBand.verySure,
        presentedAt: at,
      ),
    ]) {
      await cases(caseId: caseId, profileId: testProfile.id, command: command);
    }

    await pumpApp(tester, store: store, ids: ids, copy: resultCopy());
    await tester.tap(find.byKey(const Key('tab-khata')));
    await tester.pumpAndSettle();

    expect(
      find.descendant(
        of: find.byKey(Key('khata-row-$caseId')),
        matching: find.text(bn(UiKeys.khataHealthy)),
      ),
      findsOneWidget,
    );
  });

  testWidgets('a neighbour profile\'s case is not listed', (tester) async {
    final store = InMemoryCaseEventStore();
    final ids = SequentialIds();
    const neighbourId = ProfileId('01920000-0000-7000-8000-0000000000f2');
    final cases = HandleCaseCommand(
      store: store,
      rules: testRules(),
      models: testModels(),
      clock: FixedClock(DateTime.utc(2026, 9, 20, 8)),
      ids: ids,
      device: testDevice,
    );
    final neighbourCaseId = ids.newCaseId();
    for (final command in [
      const OpenCase(cropId: 'rice', unionId: 'fixture-union-1'),
      PresentDiagnosis(
        problemId: 'bacterial_leaf_blight',
        band: ConfidenceBand.verySure,
        presentedAt: DateTime.utc(2026, 9, 20, 8),
      ),
    ]) {
      await cases(
        caseId: neighbourCaseId,
        profileId: neighbourId,
        command: command,
      );
    }

    await pumpApp(tester, store: store, ids: ids, copy: resultCopy());
    await tester.tap(find.byKey(const Key('tab-khata')));
    await tester.pumpAndSettle();

    expect(find.byKey(Key('khata-row-$neighbourCaseId')), findsNothing);
    expect(find.byKey(const Key('khata-empty')), findsOneWidget);
  });

  testWidgets(
    'the store throwing on a read shows the empty state, no error (F9)',
    (tester) async {
      await pumpApp(tester, caseEventStore: const FailingCaseEventStore());
      await tester.tap(find.byKey(const Key('tab-khata')));
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.byKey(const Key('khata-empty')), findsOneWidget);
    },
  );

  testWidgets(
    'a problemId the active pack doesn\'t know shows the "not sure" title (F4)',
    (tester) async {
      final store = InMemoryCaseEventStore();
      final ids = SequentialIds();
      final at = DateTime.utc(2026, 9, 20, 8);
      final cases = HandleCaseCommand(
        store: store,
        rules: testRules(),
        models: testModels(),
        clock: FixedClock(at),
        ids: ids,
        device: testDevice,
      );
      final caseId = ids.newCaseId();
      for (final command in [
        const OpenCase(cropId: 'rice', unionId: 'fixture-union-1'),
        PresentDiagnosis(
          problemId: 'a_pack_no_longer_names',
          band: ConfidenceBand.fairlySure,
          presentedAt: at,
        ),
      ]) {
        await cases(
          caseId: caseId,
          profileId: testProfile.id,
          command: command,
        );
      }

      // The default testCopy() defines no problems at all.
      await pumpApp(tester, store: store, ids: ids);
      await tester.tap(find.byKey(const Key('tab-khata')));
      await tester.pumpAndSettle();

      expect(
        find.descendant(
          of: find.byKey(Key('khata-row-$caseId')),
          matching: find.text(bn(UiKeys.khataNotSure)),
        ),
        findsOneWidget,
      );
    },
  );
}
