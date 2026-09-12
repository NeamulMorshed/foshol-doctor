import 'package:fd_ui_kit/fd_ui_kit.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/fake_voice.dart';

void main() {
  testWidgets(
    'three dots, one filled per band step, with words and no number',
    (tester) async {
      await tester.pumpWidget(
        harness(
          const BandPicture(filled: 2, labelKey: 'ui.band.fairly_sure'),
          voice: FakeVoice(),
          texts: {'ui.band.fairly_sure': 'মোটামুটি নিশ্চিত'},
        ),
      );

      expect(find.byIcon(Icons.circle), findsNWidgets(2));
      expect(find.byIcon(Icons.circle_outlined), findsNWidgets(1));
      expect(find.text('মোটামুটি নিশ্চিত'), findsOneWidget);
      expect(find.textContaining('%'), findsNothing);
    },
  );
}
