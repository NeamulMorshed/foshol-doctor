import 'package:fd_application/fd_application.dart';
import 'package:fd_farmer_ui/fd_farmer_ui.dart';
import 'package:fd_ui_kit/fd_ui_kit.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/harness.dart';

const blb = 'bacterial_leaf_blight';

Future<void> openDisease(
  WidgetTester tester,
  String problemId, {
  FakeVoice? voice,
  FakeDialer? dialer,
  PackCopy? copy,
}) async {
  tallScreen(tester);
  await pumpApp(
    tester,
    copy: copy ?? galleryCopy(),
    voice: voice,
    dialer: dialer,
  );
  await go(tester, Routes.disease(problemId));
}

void main() {
  testWidgets(
    'says the name, that pictures matched it, the description, then the number',
    (tester) async {
      final voice = FakeVoice();
      await openDisease(tester, blb, voice: voice);

      expect(
        voice.said,
        containsAllInOrder([
          'problem.blb.name',
          UiKeys.diseaseMatched,
          'problem.blb.description',
          UiKeys.diseaseCallCentre,
        ]),
      );
    },
  );

  testWidgets(
    'the call-centre number sits directly below the description, in Bangla digits',
    (tester) async {
      await openDisease(tester, blb);

      final description = tester.getRect(
        find.byKey(const Key('disease-description')),
      );
      final callCentre = tester.getRect(
        find.byKey(const Key('disease-call-centre')),
      );
      expect(callCentre.top, greaterThan(description.bottom));
      expect(
        callCentre.top - description.bottom,
        lessThanOrEqualTo(FasolSize.gap + 1),
      );
      expect(
        tester.widget<Text>(find.byKey(const Key('call-centre-number'))).data,
        '১৬১২৩',
      );
    },
  );

  testWidgets("calling dials the pack's number", (tester) async {
    final dialer = FakeDialer();
    await openDisease(tester, blb, dialer: dialer);

    await tester.tap(find.byKey(const Key('call-centre')));

    expect(dialer.dialled, ['16123']);
  });

  testWidgets('only free steps show, never a medicine to buy', (tester) async {
    await openDisease(tester, blb);

    expect(find.text(bn('treatment.blb.step.drain')), findsOneWidget);
    expect(find.text(bn('treatment.blb.step.remove')), findsOneWidget);
    expect(find.text(bn('treatment.blb.step.copper')), findsNothing);
    expect(find.text(bn(UiKeys.diseaseMedicine)), findsOneWidget);
  });

  testWidgets('a disease without a treatment still points to the call centre', (
    tester,
  ) async {
    await openDisease(tester, 'brown_spot');

    expect(find.byKey(const Key('disease-first-steps')), findsNothing);
    expect(find.text(bn(UiKeys.diseaseMedicine)), findsOneWidget);
    expect(find.byKey(const Key('call-centre')), findsOneWidget);
  });

  testWidgets("shows the disease's first photo", (tester) async {
    await openDisease(tester, blb);

    expect(find.byKey(ValueKey(photoUri('blb.1'))), findsOneWidget);
  });

  testWidgets('shows no confidence picture: it is not a diagnosis', (
    tester,
  ) async {
    await openDisease(tester, blb);

    expect(find.byType(BandPicture), findsNothing);
  });

  testWidgets('"take a leaf photo" opens the camera', (tester) async {
    await openDisease(tester, blb);

    await tester.tap(find.byKey(const Key('take-photo')));
    await tester.pumpAndSettle();

    expect(location(tester), Routes.capture);
  });

  testWidgets(
    'an unknown disease says nothing was found, and shows none of its sections',
    (tester) async {
      final voice = FakeVoice();
      await openDisease(tester, 'no_such_problem', voice: voice);

      expect(voice.said, contains(UiKeys.galleryEmpty));
      expect(find.byKey(const Key('disease-description')), findsNothing);
      expect(find.byKey(const Key('disease-call-centre')), findsNothing);
      expect(find.byKey(const Key('take-photo')), findsNothing);
    },
  );

  testWidgets('a disease without a description still shows the call centre', (
    tester,
  ) async {
    final copy = testCopy(
      extraKeys: const ['problem.no_description.name'],
      problems: {
        'no_description': ProblemCopy(
          problemId: 'no_description',
          nameKey: 'problem.no_description.name',
          typicalSignsKeys: const [],
          lookAlikes: const [],
        ),
      },
    );
    await openDisease(tester, 'no_description', copy: copy);

    expect(find.byKey(const Key('disease-description')), findsNothing);
    expect(find.byKey(const Key('disease-call-centre')), findsOneWidget);
  });

  testWidgets(
    'a pack with no call centre still shows the free steps and the medicine line',
    (tester) async {
      await openDisease(tester, blb, copy: galleryCopy(callCentre: null));

      expect(find.byKey(const Key('disease-call-centre')), findsNothing);
      expect(find.byKey(const Key('call-centre')), findsNothing);
      expect(find.byKey(const Key('disease-description')), findsOneWidget);
      expect(find.byKey(const Key('disease-first-steps')), findsOneWidget);
      expect(find.text(bn(UiKeys.diseaseMedicine)), findsOneWidget);
    },
  );

  testWidgets('a tie lists only the tied diseases, and opens the one picked', (
    tester,
  ) async {
    final voice = FakeVoice();
    await pumpApp(tester, copy: galleryCopy(), voice: voice);
    await go(tester, Routes.which, extra: const ['tungro', blb]);

    expect(
      voice.said,
      containsAllInOrder([
        UiKeys.galleryWhich,
        'problem.tungro.name',
        'problem.blb.name',
      ]),
    );
    expect(find.byKey(const Key('which-brown_spot')), findsNothing);

    await tester.tap(find.byKey(const Key('which-$blb')));
    await tester.pumpAndSettle();

    expect(location(tester), Routes.disease(blb));
  });
}
