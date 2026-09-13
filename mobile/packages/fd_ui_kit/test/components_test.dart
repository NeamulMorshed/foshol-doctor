import 'package:fd_ui_kit/fd_ui_kit.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/fake_voice.dart';

const texts = {
  'k.title': 'এখন কী করবেন',
  'k.body': 'জমির পানি নামিয়ে আনুন',
  'k.pill': '২–৩ দিনের মধ্যে',
  SpokenScreen.repeatKey: 'আবার শুনুন',
};

Future<void> pumpKit(WidgetTester tester, Widget child, {FakeVoice? voice}) =>
    tester.pumpWidget(
      harness(
        Scaffold(
          body: ListView(padding: const EdgeInsets.all(16), children: [child]),
        ),
        voice: voice ?? FakeVoice(),
        texts: texts,
        theme: fasolTheme(),
      ),
    );

void main() {
  group('SpeakButton', () {
    testWidgets('says its lines in order', (tester) async {
      final voice = FakeVoice();
      await pumpKit(
        tester,
        const SpeakButton(lines: ['k.title', 'k.body']),
        voice: voice,
      );

      await tester.tap(find.byType(SpeakButton));
      await tester.pumpAndSettle();

      expect(voice.said, ['k.title', 'k.body']);
    });

    testWidgets('is a 48dp target labelled with its first line', (
      tester,
    ) async {
      await pumpKit(tester, const SpeakButton(lines: ['k.title']));

      expect(
        tester.getSize(find.byType(SpeakButton)).height,
        greaterThanOrEqualTo(FasolSize.tap),
      );
      expect(find.byTooltip('এখন কী করবেন'), findsOneWidget);
    });
  });

  group('FasolCard', () {
    testWidgets('a titled card shows its title and a speaker for its lines', (
      tester,
    ) async {
      final voice = FakeVoice();
      await pumpKit(
        tester,
        const FasolCard(
          titleKey: 'k.title',
          speak: ['k.title', 'k.body'],
          child: SpokenText('k.body'),
        ),
        voice: voice,
      );

      expect(find.text('এখন কী করবেন'), findsOneWidget);
      expect(find.text('জমির পানি নামিয়ে আনুন'), findsOneWidget);
      await tester.tap(find.byType(SpeakButton));
      await tester.pumpAndSettle();
      expect(voice.said, ['k.title', 'k.body']);
    });

    testWidgets('a card with nothing to say has no speaker', (tester) async {
      await pumpKit(tester, const FasolCard(child: SpokenText('k.body')));

      expect(find.byType(SpeakButton), findsNothing);
    });

    testWidgets('the warn tone fills with the warn colour', (tester) async {
      await pumpKit(
        tester,
        const FasolCard(tone: CardTone.warn, child: SpokenText('k.body')),
      );

      final box = tester.widget<DecoratedBox>(
        find
            .descendant(
              of: find.byType(FasolCard),
              matching: find.byType(DecoratedBox),
            )
            .first,
      );
      expect(
        (box.decoration as BoxDecoration).color,
        FasolColors.light.warnSoft,
      );
    });
  });

  group('ChoiceTile', () {
    Container disc(WidgetTester tester) => tester.widget<Container>(
      find
          .descendant(
            of: find.byType(ChoiceTile),
            matching: find.byWidgetPredicate(
              (w) => w is Container && w.decoration is BoxDecoration,
            ),
          )
          .first,
    );

    testWidgets('the default tone is unchanged: the accent disc', (
      tester,
    ) async {
      await pumpKit(
        tester,
        ChoiceTile(
          textKey: 'k.title',
          icon: Icons.place_outlined,
          onTap: () {},
        ),
      );

      expect(
        (disc(tester).decoration as BoxDecoration).color,
        FasolColors.light.accentSoft,
      );
    });

    testWidgets('a warn tile fills its disc with the warn colour', (
      tester,
    ) async {
      await pumpKit(
        tester,
        ChoiceTile(
          textKey: 'k.title',
          icon: Icons.place_outlined,
          onTap: () {},
          tone: ChoiceTileTone.warn,
        ),
      );

      expect(
        (disc(tester).decoration as BoxDecoration).color,
        FasolColors.light.warnSoft,
      );
    });
  });

  group('SpokenText', () {
    testWidgets('with speakOnTap is a button to a screen reader', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      await pumpKit(tester, const SpokenText('k.title', speakOnTap: true));

      expect(
        tester.getSemantics(find.byType(SpokenText)),
        isSemantics(label: 'এখন কী করবেন', isButton: true, hasTapAction: true),
      );
      handle.dispose();
    });

    testWidgets('without speakOnTap is not announced as a button', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      await pumpKit(tester, const SpokenText('k.title'));

      expect(
        tester.getSemantics(find.byType(SpokenText)),
        isNot(isSemantics(isButton: true)),
      );
      handle.dispose();
    });
  });

  testWidgets("StatusPill shows its words in the tone's text colour", (
    tester,
  ) async {
    await pumpKit(
      tester,
      const StatusPill(
        textKey: 'k.pill',
        icon: Icons.schedule,
        tone: PillTone.warn,
      ),
    );

    final text = tester.widget<Text>(find.text('২–৩ দিনের মধ্যে'));
    expect(text.style!.color, FasolColors.light.warnText);
  });

  group('StatusPill with speakOnTap', () {
    const pill = StatusPill(
      textKey: 'k.pill',
      icon: Icons.schedule,
      tone: PillTone.warn,
      speakOnTap: true,
    );

    testWidgets('a tap anywhere on the pill says its line', (tester) async {
      final voice = FakeVoice();
      await pumpKit(tester, pill, voice: voice);

      await tester.tap(find.byIcon(Icons.schedule));
      await tester.pumpAndSettle();

      expect(voice.said, ['k.pill']);
    });

    testWidgets(
      'the tap area is 48dp tall; the pill keeps its size, centred in it',
      (tester) async {
        await pumpKit(tester, pill);

        final area = find.descendant(
          of: find.byType(StatusPill),
          matching: find.byType(GestureDetector),
        );
        final shape = find.descendant(
          of: find.byType(StatusPill),
          matching: find.byType(DecoratedBox),
        );
        final areaBox = tester.getRect(area);
        final shapeBox = tester.getRect(shape);
        expect(areaBox.height, greaterThanOrEqualTo(FasolSize.tap));
        expect(shapeBox.height, lessThan(FasolSize.tap));
        expect(shapeBox.center.dy, closeTo(areaBox.center.dy, 0.5));
      },
    );

    testWidgets('is a button labelled with its line for TalkBack', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      await pumpKit(tester, pill);

      expect(
        tester.getSemantics(find.bySemanticsLabel('২–৩ দিনের মধ্যে')),
        isSemantics(
          label: '২–৩ দিনের মধ্যে',
          isButton: true,
          hasTapAction: true,
        ),
      );
      await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
      await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
      handle.dispose();
    });

    testWidgets('without speakOnTap, a pill is not a tap target', (
      tester,
    ) async {
      final voice = FakeVoice();
      await pumpKit(
        tester,
        const StatusPill(textKey: 'k.pill', icon: Icons.schedule),
        voice: voice,
      );

      await tester.tap(find.byIcon(Icons.schedule), warnIfMissed: false);
      await tester.pumpAndSettle();

      expect(voice.said, isEmpty);
      expect(
        find.descendant(
          of: find.byType(StatusPill),
          matching: find.byType(GestureDetector),
        ),
        findsNothing,
      );
    });
  });

  testWidgets('NumberedStep numbers in Bangla digits', (tester) async {
    await pumpKit(
      tester,
      const NumberedStep(number: 2, child: SpokenText('k.body')),
    );

    expect(find.text('২'), findsOneWidget);
  });

  testWidgets("SpokenScreen's repeat button is labelled from the pack", (
    tester,
  ) async {
    await tester.pumpWidget(
      harness(
        const SpokenScreen(lines: ['k.body'], body: SizedBox()),
        voice: FakeVoice(),
        texts: texts,
        theme: fasolTheme(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byTooltip('আবার শুনুন'), findsOneWidget);
  });

  testWidgets('every kit control is a labelled target of at least 48dp', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await pumpKit(
      tester,
      Column(
        children: [
          const SpeakButton(lines: ['k.title']),
          BigButton(textKey: 'k.title', icon: Icons.check, onPressed: () {}),
          BigButton(
            textKey: 'k.title',
            icon: Icons.close,
            primary: false,
            onPressed: () {},
          ),
          ChoiceTile(
            textKey: 'k.title',
            icon: Icons.place_outlined,
            onTap: () {},
          ),
          const StatusPill(textKey: 'k.pill'),
          const FasolCard(
            tone: CardTone.gold,
            titleKey: 'k.title',
            child: SpokenText('k.body'),
          ),
          const SyncBadge(waiting: 2),
        ],
      ),
    );

    await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
    await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
    handle.dispose();
  });
}
