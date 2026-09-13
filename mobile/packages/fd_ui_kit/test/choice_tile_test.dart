import 'package:fd_ui_kit/fd_ui_kit.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/fake_voice.dart';

void main() {
  testWidgets(
    'the picture variant shows its picture and words, and one tap answers once',
    (tester) async {
      var taps = 0;
      await tester.pumpWidget(
        harness(
          ChoiceTile.picture(
            textKey: 'k.symptom',
            picture: const SizedBox(
              key: Key('the-picture'),
              width: 100,
              height: 100,
            ),
            onTap: () => taps++,
          ),
          voice: FakeVoice(),
          texts: {'k.symptom': 'গোড়ায় দাগ'},
        ),
      );

      expect(find.byKey(const Key('the-picture')), findsOneWidget);
      expect(find.text('গোড়ায় দাগ'), findsOneWidget);

      await tester.tap(find.byType(ChoiceTile));
      await tester.pumpAndSettle();

      expect(taps, 1);
    },
  );
}
