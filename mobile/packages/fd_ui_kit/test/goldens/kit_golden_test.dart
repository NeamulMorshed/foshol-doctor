@Tags(['golden'])
library;

import 'package:fd_ui_kit/fd_ui_kit.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/fake_voice.dart';

// Real Bangla, so the image shows the font's conjuncts and vowel signs (P1c-2, P1c-4).
const texts = {
  'k.plan': 'এখন কী করবেন',
  'k.step': 'জমির পানি ২–৩ সেমিতে নামিয়ে আনুন, এখনই ইউরিয়া দেওয়া বন্ধ করুন',
  'k.dont': 'ইউরিয়া বাড়াবেন না — এতে রোগ আরও বেড়ে যায়',
  'k.when': '২–৩ দিনের মধ্যে ব্যবস্থা নিন',
  'k.cost': 'কোনো খরচ নেই',
  'k.sure': 'আমি বেশ নিশ্চিত',
  'k.retake': 'আবার তুলুন',
  'k.farmer': 'আমি নিজেই কৃষক',
};

Widget sheet() => Scaffold(
  body: ListView(
    padding: const EdgeInsets.all(FasolSize.pad),
    children: [
      const BandPicture(filled: 3, labelKey: 'k.sure'),
      const SizedBox(height: FasolSize.gap),
      const FasolCard(
        titleKey: 'k.plan',
        speak: ['k.plan', 'k.step'],
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: FasolSize.gap,
          children: [
            StatusPill(
              textKey: 'k.when',
              icon: Icons.schedule,
              tone: PillTone.warn,
            ),
            NumberedStep(number: 1, child: SpokenText('k.step')),
            StatusPill(
              textKey: 'k.cost',
              icon: Icons.payments_outlined,
              tone: PillTone.accent,
            ),
          ],
        ),
      ),
      const SizedBox(height: FasolSize.gap),
      const FasolCard(
        tone: CardTone.warn,
        titleKey: 'k.plan',
        child: SpokenText('k.dont'),
      ),
      const SizedBox(height: FasolSize.gap),
      const FasolCard(
        tone: CardTone.gold,
        icon: Icons.lightbulb_outline,
        speak: ['k.cost'],
        child: SpokenText('k.cost'),
      ),
      const SizedBox(height: FasolSize.gap),
      const FasolCard(tone: CardTone.alt, child: SpokenText('k.when')),
      const SizedBox(height: FasolSize.gap),
      ChoiceTile(textKey: 'k.farmer', icon: Icons.agriculture, onTap: () {}),
      const SizedBox(height: FasolSize.gap),
      BigButton(textKey: 'k.retake', icon: Icons.replay, onPressed: () {}),
      const SizedBox(height: FasolSize.gap),
      BigButton(
        textKey: 'k.retake',
        icon: Icons.check,
        primary: false,
        onPressed: () {},
      ),
    ],
  ),
);

void main() {
  for (final brightness in Brightness.values) {
    testWidgets('the kit, ${brightness.name}', (tester) async {
      tester.view.physicalSize = const Size(390, 1300);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        harness(
          sheet(),
          voice: FakeVoice(),
          texts: texts,
          theme: fasolTheme(brightness: brightness),
        ),
      );
      await tester.pumpAndSettle();

      await expectLater(
        find.byType(Scaffold),
        matchesGoldenFile('kit_${brightness.name}.png'),
      );
    });
  }
}
