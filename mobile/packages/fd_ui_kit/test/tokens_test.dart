import 'package:fd_ui_kit/fd_ui_kit.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

// Every text-on-fill pair the kit uses (reconciliation C10: at least 4.5:1).
List<(String, Color, Color)> textPairs(FasolColors c) => [
  ('ink on ground', c.ink, c.ground),
  ('ink on surface', c.ink, c.surface),
  ('ink on surfaceAlt', c.ink, c.surfaceAlt),
  ('inkSoft on ground', c.inkSoft, c.ground),
  ('inkSoft on surface', c.inkSoft, c.surface),
  ('inkSoft on surfaceAlt', c.inkSoft, c.surfaceAlt),
  ('onAccent on accent', c.onAccent, c.accent),
  ('accentStrong on accentSoft', c.accentStrong, c.accentSoft),
  ('accentStrong on surface', c.accentStrong, c.surface),
  ('goldText on goldSoft', c.goldText, c.goldSoft),
  ('onGold on gold', c.onGold, c.gold),
  ('warnText on warnSoft', c.warnText, c.warnSoft),
  ('ink on accentSoft', c.ink, c.accentSoft),
  ('ink on goldSoft', c.ink, c.goldSoft),
  ('ink on warnSoft', c.ink, c.warnSoft),
  ('warnText on surface', c.warnText, c.surface),
  ('warnText on ground', c.warnText, c.ground),
  ('accentStrong on ground', c.accentStrong, c.ground),
  ('inkSoft on accentSoft', c.inkSoft, c.accentSoft),
  ('inkSoft on goldSoft', c.inkSoft, c.goldSoft),
  ('inkSoft on warnSoft', c.inkSoft, c.warnSoft),
];

void main() {
  for (final (name, colors) in [
    ('light', FasolColors.light),
    ('dark', FasolColors.dark),
  ]) {
    for (final (pair, fg, bg) in textPairs(colors)) {
      test('$name: $pair is at least 4.5:1', () {
        expect(contrastRatio(fg, bg), greaterThanOrEqualTo(4.5));
      });
    }
  }

  test("the prototype's faint grey is too light for text (P1c-1)", () {
    expect(
      contrastRatio(FasolColors.light.faint, FasolColors.light.ground),
      lessThan(4.5),
    );
  });

  test('black on white is 21:1', () {
    expect(contrastRatio(Colors.black, Colors.white), closeTo(21, 0.01));
  });

  test('the touch-target floors match reconciliation C10', () {
    expect(FasolSize.tap, 48);
    expect(FasolSize.primaryTap, 56);
  });
}
