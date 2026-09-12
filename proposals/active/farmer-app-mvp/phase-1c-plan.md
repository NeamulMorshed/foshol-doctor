# Phase 1c — Design foundations: Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** The 8 screens Phase 1 built look and feel like the prototype: its palette, a bundled Bangla font, readable text and big touch targets. The next phases then build on tested kit components instead of one-off styling, and the formal Phase 1 exit on the cheapest phone runs on this UI.

**Status:** approved by the owner, 2026-09-12, with the font changed to Noto Sans Bengali. Executed subagent-driven.

**Architecture:** Restyle through the kit first. `fd_ui_kit` gets colour and size tokens, a two-brightness theme, the bundled font, four new components (`FasolCard`, `SpeakButton`, `StatusPill`, `NumberedStep`), and restyled versions of its existing widgets. Screens in `fd_farmer_ui` change only where the prototype's layout differs from today: the bottom bar, Home's cards, the result's sections, and the camera's shutter. Golden tests (Linux only) and Flutter's accessibility guidelines lock the result in. No logic, contract, copy key or voice line changes.

**Tech Stack:** Flutter 3.41.7 / Dart 3.11.5 (fvm). No new package dependency. Adds font assets: Noto Sans Bengali Regular and SemiBold, static and unhinted (SIL OFL 1.1), from `github.com/notofonts/notofonts.github.io`; the licence text from `github.com/google/fonts` `ofl/notosansbengali`. CI adds `actions/upload-artifact` v4.6.2, pinned to `ea165f8d65b6e75b540449e92b4886f43607fa02`.

**Spec:**
- `amendment-03-ux-track-and-connectivity.md` §5 (approved 2026-09-12).
- `docs/ux/reconciliation.md` §2 rows 3, 5, 8, 8b, 13, 17, 20, 26, 28, 32; §3 C3, C10, C11, C16; §4.
- `docs/ux/reference/fasol-doctor-prototype.html`: the `:root` tokens, `.card`, `.btn`, `.pill`, `.spk`, `.stepnum`, `.bottomnav`, `.viewfinder`, `.shutter`.
- `plan.md` §9 (Definition of Done) and the Global constraints.

## Where things stand (2026-09-12)

| Item | State | Effect on 1c |
|---|---|---|
| Phase 1a and 1b | merged to `main` at `4231175` | 1c restyles what they built |
| PR #18 (UX references, amendment-03) | open, CI green | 1c's spec. Merge it before 1c's first commit |
| PRs #14, #15 | drafts, rebased on `main`, CI green except the advisory review gate | No overlap with 1c (backend and contracts only) |
| Theme | one seed colour and three font sizes (`fd_ui_kit/lib/src/theme.dart`) | replaced in Task 1 |
| Fonts | none bundled; text renders in the phone's default font | Task 2 |
| Golden tests | none exist; CI's mobile job runs format, analyze, tests and the raw-string check | Task 2 adds a `goldens` job |
| A6 (cheapest phones) | not bought | the phone checks run on the owner's Galaxy S23; the formal exit waits for A6, as in 1b |

## Global Constraints

Inherited from `plan.md`, `phase-1b-plan.md` and amendment-03 (every one applies). The ones this phase touches:
- **No user-facing literal** in `fd_farmer_ui/lib/features/**`. Every word comes through `SpokenText(key)`; the raw-string check enforces it.
- **Every screen is a `SpokenScreen`.** Its lines, and their order, don't change in this phase: the result test checks the spoken order.
- **Widget keys the tests use stay:** `repeat`, `sound-unavailable`, `sync-badge`, `tab-home`, `tab-khata`, `tab-diagnose`, `tab-help`, `tab-me`, `diagnose-now`, `shutter`, `retake`, `use-anyway`, `clear-sent`, `continue-anyway`, `cant-take-photo`, `ask-person`, `try-again`, `go-home`, `call-centre`, `enrolment-code`, `connect`, `done-<step>`, `done-mark-<step>`.
- **Confidence is a picture plus words, never a number.**
- **Offline-first.** Nothing in this phase touches the network.
- **Vault rules:** Claude never auto-commits. Each "Commit" step is run by an engineer, or by Claude only after explicit approval in that session.
- **Commits:** Conventional Commits; scopes `app` (mobile) and `infra` (CI). `ci` is not an allowed scope.

New in Phase 1c:
- **Style comes from `fd_ui_kit` only.** Screens use `FasolColors.of(context)`, `FasolSize`, the theme's text styles and the kit's components. No hex colour, and no font size below the theme's, in `fd_farmer_ui`.
- **Accessibility floors** (reconciliation C10): touch targets ≥ 48dp, the main action ≥ 56dp, body text ≥ 16sp, text contrast ≥ 4.5:1. Tests enforce all four.
- **No new copy keys.** Prototype elements that need new words (Home's pill labels, the greeting) arrive with the features that own them.

## Decisions this plan makes (owner to confirm at approval)

| # | Decision | Why |
|---|---|---|
| P1c-1 | **Tokens are the prototype's palette plus two text colours:** `goldText` `#7A4F0C` and `warnText` `#9A3826` (light). The prototype's `--ink-faint` (`#8B9280`) is never used for text. | Measured: gold on gold-soft 2.91, warn on warn-soft 4.21 and faint on the ground 3.01, all below 4.5:1. The new colours reach 5.76 and 5.41. The dark palette passes as it is, except faint. |
| P1c-2 | **Font: Noto Sans Bengali, Regular and SemiBold** (the owner's choice, 2026-09-12): the Noto project's static, unhinted files, 207 KB together, bundled in `fd_ui_kit`. | The owner's choice. Static files rather than Google Fonts' variable font (464 KB), because in Flutter `FontWeight` alone doesn't select a weight inside a variable font. Unhinted rather than the hinted Google Fonts build (484 KB), because Android barely uses hinting. Headings use SemiBold at a larger size. |
| P1c-3 | **Confidence shows 3 dots:** `very_sure` 3, `fairly_sure` 2, `unsure` 1, `dont_know` 0 (with its words). | Reconciliation C3 and the prototype. Today's 4 dots leave a position no band ever fills. |
| P1c-4 | **Golden tests run on Linux only,** tagged `golden`. Locally, run `flutter test -x golden`. CI's new `goldens` job runs them; when they fail, it uploads the new images as `goldens-proposed`. An engineer looks at them and commits them. Tests load the real font and the Material icons. | Pixel output differs between macOS and Linux. The artifact route needs no Docker image and never commits by itself. |
| P1c-5 | **The theme ships light and dark** (`ThemeMode.system`). Light is what most phones default to. | Reconciliation C16. Both palettes pass the contrast test. |
| P1c-6 | **The shutter is a 76dp round button with an icon,** with no word on it. The capture line is still spoken on entry, and TalkBack reads the shutter's label. | The prototype's camera. A camera icon reads without literacy. |
| P1c-7 | **Speaker buttons join the repeat button.** Cards carry a `SpeakButton` that says that card's lines. `SpokenText(speakOnTap: true)` stays as well. | The prototype puts a speaker beside every block. An explicit speaker is discoverable; a tappable sentence isn't. |
| P1c-8 | **Floors use Flutter's own guidelines** (`androidTapTargetGuideline`, `labeledTapTargetGuideline`, `textContrastGuideline`) in a widget test for every screen state. | Standard, maintained checks instead of custom ones. |

## File Structure

```
mobile/packages/fd_ui_kit/
  fonts/{NotoSansBengali-Regular.ttf, NotoSansBengali-SemiBold.ttf, OFL.txt, SHA256SUMS}   # T2
  pubspec.yaml                          fonts + the licence asset                    # T2
  dart_test.yaml                        the golden tag                               # T2
  lib/fd_ui_kit.dart                    exports                                      # T1, T2, T3
  lib/testing.dart                      loadFasolFonts (tests only)                  # T2
  lib/src/tokens.dart                   FasolColors, FasolSize, contrastRatio       # T1
  lib/src/theme.dart                    fasolTheme({brightness})                     # T1
  lib/src/licences.dart                 registerFontLicences                         # T2
  lib/src/{fasol_card,speak_button,status_pill,numbered_step}.dart                  # T3
  lib/src/{band_picture,big_button,choice_tile,spoken_screen,sync_badge}.dart       # T3 restyle
  test/{tokens,theme,fonts,licences,components}_test.dart                           # T1–T3
  test/band_picture_test.dart           3 dots                                       # T3
  test/support/fake_voice.dart          harness gains a theme                        # T3
  test/flutter_test_config.dart         loads the fonts                              # T2
  test/goldens/kit_golden_test.dart  kit_{light,dark}.png                           # T3, T7
mobile/packages/fd_farmer_ui/
  dart_test.yaml  test/flutter_test_config.dart                                      # T2
  lib/src/app/fasol_app.dart            darkTheme                                    # T1
  lib/features/shell/presentation/app_shell.dart                                     # T4
  lib/features/{home,help,me,coming_soon,first_run}/presentation/*_screen.dart       # T4
  lib/features/capture/presentation/{capture,quality}_screen.dart                    # T5
  lib/features/diagnose/presentation/diagnose_screen.dart                            # T5
  lib/features/result/presentation/band.dart                                         # T3
  lib/features/result/presentation/{diagnosis_view,other_answers}.dart               # T6
  test/features/result_test.dart        3 dots                                       # T3
  test/features/{restyle,floors}_test.dart                                           # T4–T6
  test/goldens/screens_golden_test.dart  *.png                                       # T7
mobile/apps/farmer_app/lib/main.dart    registerFontLicences()                       # T2
.github/workflows/ci.yml                goldens job; the mobile job skips goldens    # T2
.gitignore                              golden failure images                        # T2
docs/ux/reconciliation.md  proposals/active/farmer-app-mvp/status.yaml  Project_Status.md   # T7
```

## Task order and parallelism

```
T1 tokens + theme ─► T2 fonts + goldens ─► T3 kit components ─┬─► T4 shell, Home, Help, Me, first run ─┐
                                                              ├─► T5 capture, quality, diagnose ──────┼─► T7 goldens + exit
                                                              └─► T6 result ──────────────────────────┘
```

- **Solo order:** T1, T2, T3, T4, T5, T6, T7.
- T4, T5 and T6 touch different screens and can run in parallel after T3. Each one adds its cases to `restyle_test.dart` and `floors_test.dart` inside `main()`, so a parallel run merges with no conflict beyond adjacent insertions.

---

### Task 1: tokens and a two-brightness theme

The prototype's palette becomes code, with the two text colours P1c-1 adds, and a contrast test that fails if any text-on-fill pair drops below 4.5:1. `fasolTheme()` becomes a full Material 3 theme built from those tokens, in light and dark.

**Files:**
- Create: `mobile/packages/fd_ui_kit/lib/src/tokens.dart`
- Modify:
  - `mobile/packages/fd_ui_kit/lib/src/theme.dart` (replace)
  - `mobile/packages/fd_ui_kit/lib/fd_ui_kit.dart`
  - `mobile/packages/fd_farmer_ui/lib/src/app/fasol_app.dart`
- Test: `mobile/packages/fd_ui_kit/test/{tokens,theme}_test.dart`

**Interfaces:**
- Consumes: nothing new.
- Produces (exported from `package:fd_ui_kit/fd_ui_kit.dart`):
  - `final class FasolColors` with fields `ground, surface, surfaceAlt, ink, inkSoft, faint, border, accent, accentStrong, accentSoft, onAccent, gold, goldSoft, goldText, warn, warnSoft, warnText` (all `Color`); `static const light`, `static const dark`; `static FasolColors of(BuildContext)`
  - `abstract final class FasolSize` with `tap = 48`, `primaryTap = 56`, `bigButton = 64`, `cardRadius = 18`, `buttonRadius = 14`, `pad = 16`, `gap = 12` (all `double`)
  - `double contrastRatio(Color a, Color b)`
  - `const fasolFontFamily = 'NotoSansBengali'`; `ThemeData fasolTheme({Brightness brightness = Brightness.light})`

- [ ] **Step 1: Write the failing tests**

`mobile/packages/fd_ui_kit/test/tokens_test.dart`:

```dart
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
  ('warnText on warnSoft', c.warnText, c.warnSoft),
  ('ink on accentSoft', c.ink, c.accentSoft),
  ('ink on goldSoft', c.ink, c.goldSoft),
  ('ink on warnSoft', c.ink, c.warnSoft),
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
```

`mobile/packages/fd_ui_kit/test/theme_test.dart`:

```dart
import 'package:fd_ui_kit/fd_ui_kit.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

double minHeight(ButtonStyle? style) =>
    style!.minimumSize!.resolve(<WidgetState>{})!.height;

void main() {
  test('light: the prototype ground behind screens, its green as primary', () {
    final theme = fasolTheme();
    expect(theme.brightness, Brightness.light);
    expect(theme.scaffoldBackgroundColor, FasolColors.light.ground);
    expect(theme.colorScheme.primary, FasolColors.light.accent);
    expect(theme.colorScheme.onSurface, FasolColors.light.ink);
  });

  test('dark uses the dark palette', () {
    final theme = fasolTheme(brightness: Brightness.dark);
    expect(theme.brightness, Brightness.dark);
    expect(theme.scaffoldBackgroundColor, FasolColors.dark.ground);
    expect(theme.colorScheme.primary, FasolColors.dark.accent);
  });

  test('text is the bundled font, and body text is 16sp or more', () {
    final text = fasolTheme().textTheme;
    for (final style in [
      text.headlineMedium,
      text.titleMedium,
      text.bodyLarge,
      text.bodyMedium,
      text.bodySmall,
      text.labelLarge,
    ]) {
      expect(style!.fontFamily, 'packages/fd_ui_kit/$fasolFontFamily');
    }
    for (final style in [text.bodyLarge, text.bodyMedium, text.bodySmall]) {
      expect(style!.fontSize, greaterThanOrEqualTo(16));
    }
  });

  test('buttons are at least 48dp; the filled one 56dp', () {
    final theme = fasolTheme();
    expect(minHeight(theme.filledButtonTheme.style), greaterThanOrEqualTo(56));
    expect(minHeight(theme.outlinedButtonTheme.style), greaterThanOrEqualTo(48));
    expect(minHeight(theme.textButtonTheme.style), greaterThanOrEqualTo(48));
  });

  test('text on the warn colour is readable in both brightnesses', () {
    for (final brightness in Brightness.values) {
      final scheme = fasolTheme(brightness: brightness).colorScheme;
      expect(contrastRatio(scheme.onError, scheme.error), greaterThanOrEqualTo(4.5));
    }
  });
}
```

- [ ] **Step 2: Run them to see them fail**

Run: `cd mobile/packages/fd_ui_kit && fvm flutter test test/tokens_test.dart test/theme_test.dart`
Expected: FAIL to compile: `FasolColors`, `contrastRatio`, `FasolSize` and `fasolFontFamily` aren't defined, and `fasolTheme` takes no `brightness`.

- [ ] **Step 3: Write the tokens**

`mobile/packages/fd_ui_kit/lib/src/tokens.dart`:

```dart
import 'package:flutter/material.dart';

// The prototype's palette (docs/ux/reference/fasol-doctor-prototype.html, :root), plus
// two text colours it lacked: its gold and warn fail 4.5:1 as text on their own soft
// fills (phase-1c decision P1c-1). [faint] is for borders and disabled icons, never text.
@immutable
final class FasolColors {
  const FasolColors({
    required this.ground,
    required this.surface,
    required this.surfaceAlt,
    required this.ink,
    required this.inkSoft,
    required this.faint,
    required this.border,
    required this.accent,
    required this.accentStrong,
    required this.accentSoft,
    required this.onAccent,
    required this.gold,
    required this.goldSoft,
    required this.goldText,
    required this.warn,
    required this.warnSoft,
    required this.warnText,
  });

  final Color ground;
  final Color surface;
  final Color surfaceAlt;
  final Color ink;
  final Color inkSoft;
  final Color faint;
  final Color border;
  final Color accent;
  final Color accentStrong;
  final Color accentSoft;
  final Color onAccent;
  final Color gold;
  final Color goldSoft;
  final Color goldText;
  final Color warn;
  final Color warnSoft;
  final Color warnText;

  static const light = FasolColors(
    ground: Color(0xFFFBF7EC),
    surface: Color(0xFFFFFFFF),
    surfaceAlt: Color(0xFFF1E8D3),
    ink: Color(0xFF22301C),
    inkSoft: Color(0xFF5B6350),
    faint: Color(0xFF8B9280),
    border: Color(0xFFE3D6B8),
    accent: Color(0xFF2F7D46),
    accentStrong: Color(0xFF1F5C34),
    accentSoft: Color(0xFFDCEEDD),
    onAccent: Color(0xFFFBF7EC),
    gold: Color(0xFFB87A1A),
    goldSoft: Color(0xFFF6E6C0),
    goldText: Color(0xFF7A4F0C),
    warn: Color(0xFFB5432E),
    warnSoft: Color(0xFFF5DCD1),
    warnText: Color(0xFF9A3826),
  );

  static const dark = FasolColors(
    ground: Color(0xFF141C10),
    surface: Color(0xFF1C2517),
    surfaceAlt: Color(0xFF22301C),
    ink: Color(0xFFECE7D6),
    inkSoft: Color(0xFFA9B29B),
    faint: Color(0xFF727B67),
    border: Color(0xFF31402A),
    accent: Color(0xFF5FBE6C),
    accentStrong: Color(0xFF82D68B),
    accentSoft: Color(0xFF213A26),
    onAccent: Color(0xFF0E140C),
    gold: Color(0xFFE0A83D),
    goldSoft: Color(0xFF3B2E12),
    goldText: Color(0xFFE0A83D),
    warn: Color(0xFFE0806A),
    warnSoft: Color(0xFF3C201A),
    warnText: Color(0xFFE0806A),
  );

  static FasolColors of(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark ? dark : light;
}

// Sizes the whole app shares. The touch targets are reconciliation C10's floors.
abstract final class FasolSize {
  static const tap = 48.0;
  static const primaryTap = 56.0;
  static const bigButton = 64.0;
  static const cardRadius = 18.0;
  static const buttonRadius = 14.0;
  static const pad = 16.0;
  static const gap = 12.0;
}

// The WCAG 2.x contrast ratio between two opaque colours.
double contrastRatio(Color a, Color b) {
  final la = a.computeLuminance();
  final lb = b.computeLuminance();
  final hi = la > lb ? la : lb;
  final lo = la > lb ? lb : la;
  return (hi + 0.05) / (lo + 0.05);
}
```

- [ ] **Step 4: Write the theme**

Replace `mobile/packages/fd_ui_kit/lib/src/theme.dart`:

```dart
import 'package:flutter/material.dart';

import 'tokens.dart';

// The kit's bundled Bangla font (phase-1c decision P1c-2).
const fasolFontFamily = 'NotoSansBengali';

// Large type and big touch targets for first-time smartphone users, in the prototype's
// palette (amendment-03 §5). Body text never goes below 16sp (reconciliation C10).
ThemeData fasolTheme({Brightness brightness = Brightness.light}) {
  final c = brightness == Brightness.dark
      ? FasolColors.dark
      : FasolColors.light;
  final scheme = ColorScheme(
    brightness: brightness,
    primary: c.accent,
    onPrimary: c.onAccent,
    primaryContainer: c.accentSoft,
    onPrimaryContainer: c.accentStrong,
    secondary: c.accentStrong,
    onSecondary: c.onAccent,
    tertiary: c.gold,
    onTertiary: c.ink,
    tertiaryContainer: c.goldSoft,
    onTertiaryContainer: c.goldText,
    error: c.warn,
    onError: brightness == Brightness.dark ? c.ground : c.surface,
    errorContainer: c.warnSoft,
    onErrorContainer: c.warnText,
    surface: c.surface,
    onSurface: c.ink,
    onSurfaceVariant: c.inkSoft,
    surfaceContainerLowest: c.surface,
    surfaceContainerLow: c.ground,
    surfaceContainer: c.surface,
    surfaceContainerHigh: c.surfaceAlt,
    surfaceContainerHighest: c.surfaceAlt,
    outline: c.border,
    outlineVariant: c.border,
  );
  final base = ThemeData(
    colorScheme: scheme,
    fontFamily: fasolFontFamily,
    package: 'fd_ui_kit',
    scaffoldBackgroundColor: c.ground,
  );
  final t = base.textTheme;
  // Room above and below for Bangla conjuncts and vowel signs.
  const body = TextStyle(height: 1.45);
  final text = t.copyWith(
    headlineMedium: t.headlineMedium?.copyWith(
      fontSize: 26,
      fontWeight: FontWeight.w600,
      height: 1.3,
    ),
    headlineSmall: t.headlineSmall?.copyWith(
      fontSize: 22,
      fontWeight: FontWeight.w600,
      height: 1.35,
    ),
    titleLarge: t.titleLarge?.copyWith(
      fontSize: 20,
      fontWeight: FontWeight.w600,
      height: 1.4,
    ),
    titleMedium: t.titleMedium?.copyWith(
      fontSize: 18,
      fontWeight: FontWeight.w600,
      height: 1.4,
    ),
    bodyLarge: t.bodyLarge?.merge(body).copyWith(fontSize: 18),
    bodyMedium: t.bodyMedium?.merge(body).copyWith(fontSize: 16),
    bodySmall: t.bodySmall?.merge(body).copyWith(fontSize: 16, color: c.inkSoft),
    labelLarge: t.labelLarge?.copyWith(fontSize: 17, fontWeight: FontWeight.w600),
    labelMedium: t.labelMedium?.copyWith(fontSize: 15, fontWeight: FontWeight.w600),
    labelSmall: t.labelSmall?.copyWith(fontSize: 14, fontWeight: FontWeight.w600),
  );
  final buttonShape = RoundedRectangleBorder(
    borderRadius: BorderRadius.circular(FasolSize.buttonRadius),
  );
  return base.copyWith(
    textTheme: text,
    appBarTheme: AppBarTheme(
      backgroundColor: c.ground,
      foregroundColor: c.ink,
      elevation: 0,
      scrolledUnderElevation: 0,
    ),
    cardTheme: CardThemeData(
      color: c.surface,
      elevation: 0,
      margin: const EdgeInsets.symmetric(vertical: 6),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(FasolSize.cardRadius),
        side: BorderSide(color: c.border),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size(FasolSize.tap, FasolSize.primaryTap),
        shape: buttonShape,
        textStyle: text.labelLarge,
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(FasolSize.tap, FasolSize.tap),
        shape: buttonShape,
        foregroundColor: c.ink,
        side: BorderSide(color: c.border, width: 1.5),
        textStyle: text.labelLarge,
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        minimumSize: const Size(FasolSize.tap, FasolSize.tap),
        foregroundColor: c.accentStrong,
        textStyle: text.labelLarge,
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: c.surface,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(FasolSize.buttonRadius),
        borderSide: BorderSide(color: c.border),
      ),
    ),
    progressIndicatorTheme: ProgressIndicatorThemeData(
      color: c.accent,
      linearTrackColor: c.accentSoft,
    ),
    dividerTheme: DividerThemeData(color: c.border),
  );
}
```

In `mobile/packages/fd_ui_kit/lib/fd_ui_kit.dart`, add after `export 'src/theme.dart';`:

```dart
export 'src/tokens.dart';
```

- [ ] **Step 5: Run the tests to see them pass**

Run: `cd mobile/packages/fd_ui_kit && fvm flutter test test/tokens_test.dart test/theme_test.dart`
Expected: PASS, 34 tests (14 pairs × 2 brightnesses, plus 3 other token tests, plus 5 theme tests).

- [ ] **Step 6: Give the app its dark theme**

In `mobile/packages/fd_farmer_ui/lib/src/app/fasol_app.dart`, replace `theme: fasolTheme(),` with:

```dart
      theme: fasolTheme(),
      darkTheme: fasolTheme(brightness: Brightness.dark),
```

Run: `cd mobile/packages/fd_farmer_ui && fvm flutter test && cd ../fd_ui_kit && fvm flutter test`
Expected: PASS, every existing test. Nothing asserts the old seed colour.

- [ ] **Step 7: Commit**

```bash
git add mobile/packages/fd_ui_kit/lib/src/tokens.dart mobile/packages/fd_ui_kit/lib/src/theme.dart \
  mobile/packages/fd_ui_kit/lib/fd_ui_kit.dart mobile/packages/fd_ui_kit/test/tokens_test.dart \
  mobile/packages/fd_ui_kit/test/theme_test.dart mobile/packages/fd_farmer_ui/lib/src/app/fasol_app.dart
git commit -m "feat(app): the prototype's palette as tokens, and a light and dark theme"
```

---

### Task 2: the bundled font, its licence, and golden-test plumbing

Noto Sans Bengali joins the kit, with its licence on the app's licence page. Tests learn to load the real font and the Material icons, so golden images show real glyphs. CI gets a `goldens` job that proposes new baselines when they change, and the ordinary mobile job skips golden tests.

**Files:**
- Create:
  - `mobile/packages/fd_ui_kit/fonts/{NotoSansBengali-Regular.ttf, NotoSansBengali-SemiBold.ttf, OFL.txt, SHA256SUMS}`
  - `mobile/packages/fd_ui_kit/lib/testing.dart`
  - `mobile/packages/fd_ui_kit/lib/src/licences.dart`
  - `mobile/packages/{fd_ui_kit,fd_farmer_ui}/dart_test.yaml`
  - `mobile/packages/{fd_ui_kit,fd_farmer_ui}/test/flutter_test_config.dart`
- Modify:
  - `mobile/packages/fd_ui_kit/pubspec.yaml`
  - `mobile/packages/fd_ui_kit/lib/fd_ui_kit.dart`
  - `mobile/apps/farmer_app/lib/main.dart`
  - `.github/workflows/ci.yml`
  - `.gitignore`
- Test: `mobile/packages/fd_ui_kit/test/{fonts,licences}_test.dart`

**Interfaces:**
- Consumes: `fasolFontFamily` (Task 1).
- Produces:
  - `const fontLicenceAsset = 'packages/fd_ui_kit/fonts/OFL.txt'`; `void registerFontLicences([AssetBundle? bundle])` (exported)
  - `Future<void> loadFasolFonts({required String kitRoot})` in `package:fd_ui_kit/testing.dart` (not exported from the main library)
  - The `golden` test tag in `fd_ui_kit` and `fd_farmer_ui`; CI job `goldens`; CI artifact `goldens-proposed`

- [ ] **Step 1: Download the font and record its checksums**

Noto Sans Bengali, the owner's choice (P1c-2): the Noto project's static, unhinted Regular and SemiBold, with the licence text from the Google Fonts repository.

```bash
cd mobile/packages/fd_ui_kit && mkdir -p fonts
noto=https://raw.githubusercontent.com/notofonts/notofonts.github.io/main/fonts/NotoSansBengali/unhinted/ttf
for f in NotoSansBengali-Regular.ttf NotoSansBengali-SemiBold.ttf; do
  curl -fsSL -o "fonts/$f" "$noto/$f"
done
curl -fsSL -o fonts/OFL.txt https://raw.githubusercontent.com/google/fonts/main/ofl/notosansbengali/OFL.txt
ls -l fonts
(cd fonts && shasum -a 256 NotoSansBengali-Regular.ttf NotoSansBengali-SemiBold.ttf OFL.txt > SHA256SUMS)
cat fonts/SHA256SUMS
```

Expected: `NotoSansBengali-Regular.ttf` is 103704 bytes and `NotoSansBengali-SemiBold.ttf` 103024 bytes (the sizes `github.com/notofonts/notofonts.github.io` reported on 2026-09-12). If either size differs, stop: the upstream file changed, so review it before shipping it.

- [ ] **Step 2: Write the failing tests**

`mobile/packages/fd_ui_kit/test/fonts_test.dart`:

```dart
import 'dart:io';

import 'package:fd_ui_kit/testing.dart';
import 'package:flutter_test/flutter_test.dart';

// The bundled font is the one the plan measured (phase-1c decision P1c-2).
void main() {
  test('both weights are bundled at the measured sizes', () {
    expect(File('fonts/NotoSansBengali-Regular.ttf').lengthSync(), 103704);
    expect(File('fonts/NotoSansBengali-SemiBold.ttf').lengthSync(), 103024);
    expect(File('fonts/OFL.txt').readAsStringSync(), contains('SIL OPEN FONT LICENSE'));
  });

  testWidgets('tests can load the real font and the icons', (tester) async {
    await loadFasolFonts(kitRoot: '.');
  });
}
```

`mobile/packages/fd_ui_kit/test/licences_test.dart`:

```dart
import 'dart:convert';

import 'package:fd_ui_kit/fd_ui_kit.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

final class _Bundle extends CachingAssetBundle {
  @override
  Future<ByteData> load(String key) async {
    if (key != fontLicenceAsset) throw FlutterError('no asset $key');
    return ByteData.sublistView(utf8.encode('SIL OPEN FONT LICENSE Version 1.1'));
  }
}

void main() {
  test("the font's licence reaches the app's licence page", () async {
    registerFontLicences(_Bundle());

    final entries = await LicenseRegistry.licenses.toList();
    final ours = entries.where((e) => e.packages.contains('Noto Sans Bengali'));
    expect(ours, hasLength(1));
    expect(
      ours.single.paragraphs.map((p) => p.text).join(' '),
      contains('SIL OPEN FONT LICENSE'),
    );
  });
}
```

- [ ] **Step 3: Run them to see them fail**

Run: `cd mobile/packages/fd_ui_kit && fvm flutter test test/fonts_test.dart test/licences_test.dart`
Expected: FAIL to compile: `package:fd_ui_kit/testing.dart`, `registerFontLicences` and `fontLicenceAsset` don't exist.

- [ ] **Step 4: Declare the font and its licence**

In `mobile/packages/fd_ui_kit/pubspec.yaml`, replace the empty `flutter:` section at the end with:

```yaml
flutter:
  # Noto Sans Bengali, SIL OFL 1.1 (phase-1c decision P1c-2). Checksums: fonts/SHA256SUMS.
  fonts:
    - family: NotoSansBengali
      fonts:
        - asset: fonts/NotoSansBengali-Regular.ttf
        - asset: fonts/NotoSansBengali-SemiBold.ttf
          weight: 600
  assets:
    - fonts/OFL.txt
```

`mobile/packages/fd_ui_kit/lib/src/licences.dart`:

```dart
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

// Where the app finds the font's licence (a package asset, so it carries the prefix).
const fontLicenceAsset = 'packages/fd_ui_kit/fonts/OFL.txt';

// The SIL Open Font License travels with the font it covers. Call once, before runApp.
void registerFontLicences([AssetBundle? bundle]) {
  LicenseRegistry.addLicense(() async* {
    final text = await (bundle ?? rootBundle).loadString(fontLicenceAsset);
    yield LicenseEntryWithLineBreaks(const ['Noto Sans Bengali'], text);
  });
}
```

In `mobile/packages/fd_ui_kit/lib/fd_ui_kit.dart`, add after `export 'src/digits.dart';`:

```dart
export 'src/licences.dart';
```

`mobile/packages/fd_ui_kit/lib/testing.dart`:

```dart
// Test support only: nothing in the app imports this.
import 'dart:io';

import 'package:flutter/services.dart';

// Loads the kit's font and Flutter's Material icons from disk, so golden images show
// real glyphs instead of the test font's boxes (phase-1c decision P1c-4). [kitRoot] is
// fd_ui_kit's directory, relative to the package whose tests are running.
Future<void> loadFasolFonts({required String kitRoot}) async {
  await _load('packages/fd_ui_kit/NotoSansBengali', [
    '$kitRoot/fonts/NotoSansBengali-Regular.ttf',
    '$kitRoot/fonts/NotoSansBengali-SemiBold.ttf',
  ]);
  // The flutter tool exports FLUTTER_ROOT to the tests it runs.
  final flutterRoot = Platform.environment['FLUTTER_ROOT'];
  if (flutterRoot != null) {
    await _load('MaterialIcons', [
      '$flutterRoot/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf',
    ]);
  }
}

Future<void> _load(String family, List<String> paths) async {
  final loader = FontLoader(family);
  for (final path in paths) {
    loader.addFont(
      File(path).readAsBytes().then((bytes) => ByteData.sublistView(bytes)),
    );
  }
  await loader.load();
}
```

- [ ] **Step 5: Load the font before every test, and declare the golden tag**

`mobile/packages/fd_ui_kit/test/flutter_test_config.dart`:

```dart
import 'dart:async';

import 'package:fd_ui_kit/testing.dart';
import 'package:flutter_test/flutter_test.dart';

// Runs before every test file in this package: real glyphs for goldens (P1c-4).
Future<void> testExecutable(FutureOr<void> Function() testMain) async {
  TestWidgetsFlutterBinding.ensureInitialized();
  await loadFasolFonts(kitRoot: '.');
  await testMain();
}
```

`mobile/packages/fd_farmer_ui/test/flutter_test_config.dart`:

```dart
import 'dart:async';

import 'package:fd_ui_kit/testing.dart';
import 'package:flutter_test/flutter_test.dart';

// Runs before every test file in this package: real glyphs for goldens (P1c-4).
Future<void> testExecutable(FutureOr<void> Function() testMain) async {
  TestWidgetsFlutterBinding.ensureInitialized();
  await loadFasolFonts(kitRoot: '../fd_ui_kit');
  await testMain();
}
```

`mobile/packages/fd_ui_kit/dart_test.yaml` and `mobile/packages/fd_farmer_ui/dart_test.yaml` (identical):

```yaml
# Golden tests compare pixels, which only match on Linux (phase-1c decision P1c-4).
# Locally: fvm flutter test -x golden. CI's goldens job runs them.
tags:
  golden:
```

- [ ] **Step 6: Run the tests to see them pass**

Run: `cd mobile/packages/fd_ui_kit && fvm flutter test -x golden`
Expected: PASS, every kit test including `fonts_test.dart` and `licences_test.dart`.

Run: `cd ../fd_farmer_ui && fvm flutter test -x golden`
Expected: PASS, every existing screen test, now rendering in Noto Sans Bengali. If a test that taps a widget now misses because the real font lays text out taller, give that test `tallScreen(tester)` from `support/harness.dart`, as the result tests already do. Don't shrink the text.

- [ ] **Step 7: Register the licence in the app**

In `mobile/apps/farmer_app/lib/main.dart`, add the import after `import 'package:flutter/widgets.dart';`:

```dart
import 'package:fd_ui_kit/fd_ui_kit.dart';
```

and add `registerFontLicences();` on the line after `WidgetsFlutterBinding.ensureInitialized();`.

Run: `cd mobile/apps/farmer_app && fvm flutter test && fvm flutter analyze`
Expected: PASS, and `No issues found!`.

- [ ] **Step 8: CI runs goldens in their own job and proposes baselines**

In `.github/workflows/ci.yml`, in the `mobile` job's "package tests" step, change:

```yaml
              (cd "$p" && flutter test) || exit 1
```

to:

```yaml
              (cd "$p" && flutter test -x golden) || exit 1
```

Insert this job directly above the line `  # Layer rules from amendment-01 rev 2 §6.`:

```yaml
  # Pixel tests for the kit and the screens (phase-1c decision P1c-4): Linux only. When
  # they fail, the new images are uploaded as `goldens-proposed`. Look at them, then
  # commit the ones that are right.
  goldens:
    needs: changes
    if: needs.changes.outputs.mobile == 'true'
    runs-on: ubuntu-latest
    defaults:
      run:
        working-directory: mobile
    steps:
      - uses: actions/checkout@3d3c42e5aac5ba805825da76410c181273ba90b1 # v7.0.1
      - id: fvm
        working-directory: .
        run: echo "flutter=$(jq -r .flutter .fvmrc)" >> "$GITHUB_OUTPUT"
      - uses: subosito/flutter-action@1a449444c387b1966244ae4d4f8c696479add0b2 # v2.23.0
        with:
          flutter-version: ${{ steps.fvm.outputs.flutter }}
          channel: stable
          cache: true
      - run: flutter pub get
      - id: compare
        continue-on-error: true
        run: |
          (cd packages/fd_ui_kit && flutter test --tags golden)
          (cd packages/fd_farmer_ui && flutter test --tags golden)
      - name: propose new baselines
        if: steps.compare.outcome == 'failure'
        run: |
          (cd packages/fd_ui_kit && flutter test --tags golden --update-goldens)
          (cd packages/fd_farmer_ui && flutter test --tags golden --update-goldens)
      - if: steps.compare.outcome == 'failure'
        uses: actions/upload-artifact@ea165f8d65b6e75b540449e92b4886f43607fa02 # v4.6.2
        with:
          name: goldens-proposed
          path: mobile/packages/*/test/goldens/*.png
      - name: fail when the goldens didn't match
        if: steps.compare.outcome == 'failure'
        run: exit 1

```

In the `ci-ok` job, change:

```yaml
    needs: [changes, mobile, architecture, backend, e2e, content, tooling, pr-title]
```

to:

```yaml
    needs: [changes, mobile, goldens, architecture, backend, e2e, content, tooling, pr-title]
```

At the end of the repository's root `.gitignore`, add:

```gitignore
# Flutter golden-test failure images (phase-1c P1c-4)
mobile/packages/*/test/**/failures/
```

Run: `actionlint .github/workflows/ci.yml` (if installed; CI's `tooling` job runs it regardless).
Expected: no output.

- [ ] **Step 9: Commit**

```bash
git add mobile/packages/fd_ui_kit/fonts mobile/packages/fd_ui_kit/pubspec.yaml \
  mobile/packages/fd_ui_kit/lib/testing.dart mobile/packages/fd_ui_kit/lib/src/licences.dart \
  mobile/packages/fd_ui_kit/lib/fd_ui_kit.dart mobile/packages/fd_ui_kit/dart_test.yaml \
  mobile/packages/fd_ui_kit/test/flutter_test_config.dart mobile/packages/fd_ui_kit/test/fonts_test.dart \
  mobile/packages/fd_ui_kit/test/licences_test.dart mobile/packages/fd_farmer_ui/dart_test.yaml \
  mobile/packages/fd_farmer_ui/test/flutter_test_config.dart mobile/apps/farmer_app/lib/main.dart
git commit -m "feat(app): bundle Noto Sans Bengali with its licence, and load it in tests"
git add .github/workflows/ci.yml .gitignore
git commit -m "chore(infra): a goldens job that proposes new baselines as an artifact"
```

---

### Task 3: the kit's components

Four new widgets carry the prototype's look: `FasolCard` (the `.card`, with a header and a speaker), `SpeakButton` (the `.spk`), `StatusPill` (the `.pill`) and `NumberedStep` (the `.stepnum`). The existing kit widgets take the new look, and `BandPicture` drops to 3 dots (P1c-3). The result screen's dot mapping changes in this same task, so the build never has a band the picture can't show.

**Files:**
- Create: `mobile/packages/fd_ui_kit/lib/src/{fasol_card,speak_button,status_pill,numbered_step}.dart`
- Modify:
  - `mobile/packages/fd_ui_kit/lib/src/{band_picture,big_button,choice_tile,spoken_screen,sync_badge}.dart`
  - `mobile/packages/fd_ui_kit/lib/fd_ui_kit.dart`
  - `mobile/packages/fd_ui_kit/test/support/fake_voice.dart`
  - `mobile/packages/fd_farmer_ui/lib/features/result/presentation/band.dart`
- Test:
  - `mobile/packages/fd_ui_kit/test/components_test.dart` (new)
  - `mobile/packages/fd_ui_kit/test/band_picture_test.dart` (3 dots)
  - `mobile/packages/fd_ui_kit/test/goldens/kit_golden_test.dart` (new; its baselines come from CI in Task 7)
  - `mobile/packages/fd_farmer_ui/test/features/result_test.dart` (3 dots)

**Interfaces:**
- Consumes: `FasolColors`, `FasolSize`, `fasolTheme` (Task 1); `SpokenScope`, `SpokenText`, `banglaDigits`, `Voice` (Phase 1b).
- Produces (exported from `package:fd_ui_kit/fd_ui_kit.dart`):
  - `enum CardTone { plain, alt, accent, gold, warn }`; `class FasolCard({required Widget child, CardTone tone = CardTone.plain, String? titleKey, IconData? icon, List<String> speak = const []})`
  - `class SpeakButton({required List<String> lines})`: says the lines in order; tooltip = the first line's text
  - `enum PillTone { neutral, accent, gold, warn }`; `class StatusPill({required String textKey, IconData? icon, PillTone tone = PillTone.neutral})`
  - `class NumberedStep({required int number, required Widget child, Widget? trailing})`
  - `BandPicture.dots == 3`; `filled` must be 0–3
  - `SpokenScreen.repeatKey = 'ui.common.repeat'`: the repeat button's tooltip
  - `harness(Widget child, {required Voice voice, Map<String, String> texts, ThemeData? theme})` (test support)

- [ ] **Step 1: The test harness takes a theme**

In `mobile/packages/fd_ui_kit/test/support/fake_voice.dart`, replace the `harness` function with:

```dart
Widget harness(
  Widget child, {
  required Voice voice,
  Map<String, String> texts = const {},
  ThemeData? theme,
}) => MaterialApp(
  theme: theme,
  home: SpokenScope(
    lookup: (key) =>
        texts.containsKey(key) ? SpokenLine(key: key, text: texts[key]!) : null,
    voice: voice,
    child: child,
  ),
);
```

- [ ] **Step 2: Write the failing tests**

`mobile/packages/fd_ui_kit/test/components_test.dart`:

```dart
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
          body: ListView(
            padding: const EdgeInsets.all(16),
            children: [child],
          ),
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

    testWidgets('is a 48dp target labelled with its first line', (tester) async {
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
      expect((box.decoration as BoxDecoration).color, FasolColors.light.warnSoft);
    });
  });

  testWidgets("StatusPill shows its words in the tone's text colour", (
    tester,
  ) async {
    await pumpKit(
      tester,
      const StatusPill(textKey: 'k.pill', icon: Icons.schedule, tone: PillTone.warn),
    );

    final text = tester.widget<Text>(find.text('২–৩ দিনের মধ্যে'));
    expect(text.style!.color, FasolColors.light.warnText);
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

  testWidgets(
    'every kit control is a labelled target of at least 48dp, with readable text',
    (tester) async {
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
      await expectLater(tester, meetsGuideline(textContrastGuideline));
      handle.dispose();
    },
  );
}
```

Replace the test in `mobile/packages/fd_ui_kit/test/band_picture_test.dart` (keep its imports):

```dart
void main() {
  testWidgets('three dots, one filled per band step, with words and no number', (
    tester,
  ) async {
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
  });
}
```

- [ ] **Step 3: Run them to see them fail**

Run: `cd mobile/packages/fd_ui_kit && fvm flutter test -x golden test/components_test.dart test/band_picture_test.dart`
Expected: FAIL. `components_test.dart` doesn't compile (`FasolCard`, `SpeakButton`, `StatusPill`, `PillTone`, `CardTone`, `NumberedStep` and `SpokenScreen.repeatKey` are undefined). `band_picture_test.dart` finds 2 empty dots where it wants 1.

- [ ] **Step 4: Write the four new components**

`mobile/packages/fd_ui_kit/lib/src/speak_button.dart`:

```dart
import 'package:flutter/material.dart';

import 'spoken_scope.dart';
import 'tokens.dart';

// The prototype's speaker beside a block (phase-1c decision P1c-7): one tap says
// [lines] in order. A 48dp target, labelled with its first line for TalkBack.
class SpeakButton extends StatelessWidget {
  const SpeakButton({super.key, required this.lines});

  final List<String> lines;

  @override
  Widget build(BuildContext context) {
    final scope = SpokenScope.of(context);
    final c = FasolColors.of(context);
    return IconButton(
      tooltip: scope.line(lines.first).text,
      style: IconButton.styleFrom(
        backgroundColor: c.accentSoft,
        foregroundColor: c.accentStrong,
        minimumSize: const Size.square(FasolSize.tap),
      ),
      icon: const Icon(Icons.volume_up_outlined),
      onPressed: () async {
        await scope.voice.stop();
        for (final key in lines) {
          await scope.voice.say(scope.line(key));
        }
      },
    );
  }
}
```

`mobile/packages/fd_ui_kit/lib/src/fasol_card.dart`:

```dart
import 'package:flutter/material.dart';

import 'speak_button.dart';
import 'spoken_text.dart';
import 'tokens.dart';

enum CardTone { plain, alt, accent, gold, warn }

// The prototype's card (`.card`): 18dp corners, one tone per job. With a title, an icon
// or lines to say, it gets a header row: the icon, the title, and a speaker (P1c-7).
class FasolCard extends StatelessWidget {
  const FasolCard({
    super.key,
    required this.child,
    this.tone = CardTone.plain,
    this.titleKey,
    this.icon,
    this.speak = const [],
  });

  final Widget child;
  final CardTone tone;
  final String? titleKey;
  final IconData? icon;
  final List<String> speak;

  @override
  Widget build(BuildContext context) {
    final c = FasolColors.of(context);
    final (fill, edge, heading) = switch (tone) {
      CardTone.plain => (c.surface, c.border, c.inkSoft),
      CardTone.alt => (c.surfaceAlt, c.surfaceAlt, c.inkSoft),
      CardTone.accent => (c.accentSoft, c.accentSoft, c.accentStrong),
      CardTone.gold => (c.goldSoft, c.goldSoft, c.goldText),
      CardTone.warn => (c.warnSoft, c.warnSoft, c.warnText),
    };
    final title = titleKey;
    final hasHeader = title != null || icon != null || speak.isNotEmpty;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: fill,
        border: Border.all(color: edge),
        borderRadius: BorderRadius.circular(FasolSize.cardRadius),
      ),
      child: Padding(
        padding: const EdgeInsets.all(FasolSize.pad),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 8,
          children: [
            if (hasHeader)
              Row(
                children: [
                  if (icon != null) ...[
                    Icon(icon, color: heading),
                    const SizedBox(width: 8),
                  ],
                  Expanded(
                    child: title == null
                        ? const SizedBox.shrink()
                        : SpokenText(
                            title,
                            style: Theme.of(context).textTheme.labelLarge
                                ?.copyWith(color: heading),
                          ),
                  ),
                  if (speak.isNotEmpty) SpeakButton(lines: speak),
                ],
              ),
            child,
          ],
        ),
      ),
    );
  }
}
```

`mobile/packages/fd_ui_kit/lib/src/status_pill.dart`:

```dart
import 'package:flutter/material.dart';

import 'spoken_text.dart';
import 'tokens.dart';

enum PillTone { neutral, accent, gold, warn }

// A short status (`.pill`): when to act, what it costs, that it's saved.
class StatusPill extends StatelessWidget {
  const StatusPill({
    super.key,
    required this.textKey,
    this.icon,
    this.tone = PillTone.neutral,
  });

  final String textKey;
  final IconData? icon;
  final PillTone tone;

  @override
  Widget build(BuildContext context) {
    final c = FasolColors.of(context);
    final (fill, ink) = switch (tone) {
      PillTone.neutral => (c.surfaceAlt, c.inkSoft),
      PillTone.accent => (c.accentSoft, c.accentStrong),
      PillTone.gold => (c.goldSoft, c.goldText),
      PillTone.warn => (c.warnSoft, c.warnText),
    };
    return Align(
      alignment: AlignmentDirectional.centerStart,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: fill,
          borderRadius: BorderRadius.circular(100),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (icon != null) ...[
                Icon(icon, size: 18, color: ink),
                const SizedBox(width: 6),
              ],
              Flexible(
                child: SpokenText(
                  textKey,
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                    color: ink,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
```

`mobile/packages/fd_ui_kit/lib/src/numbered_step.dart`:

```dart
import 'package:flutter/material.dart';

import 'digits.dart';
import 'tokens.dart';

// A treatment step (`.stepnum`): a numbered disc, the step, and what's done about it.
class NumberedStep extends StatelessWidget {
  const NumberedStep({
    super.key,
    required this.number,
    required this.child,
    this.trailing,
  });

  final int number;
  final Widget child;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final c = FasolColors.of(context);
    final after = trailing;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 32,
          height: 32,
          alignment: Alignment.center,
          decoration: BoxDecoration(color: c.accentSoft, shape: BoxShape.circle),
          child: Text(
            banglaDigits(number),
            style: Theme.of(context).textTheme.labelLarge?.copyWith(
              color: c.accentStrong,
            ),
          ),
        ),
        const SizedBox(width: FasolSize.gap),
        Expanded(child: child),
        if (after != null) ...[const SizedBox(width: 8), after],
      ],
    );
  }
}
```

In `mobile/packages/fd_ui_kit/lib/fd_ui_kit.dart`, add these exports in alphabetical position among the existing ones:

```dart
export 'src/fasol_card.dart';
export 'src/numbered_step.dart';
export 'src/speak_button.dart';
export 'src/status_pill.dart';
```

- [ ] **Step 5: Restyle the existing kit widgets**

Replace `mobile/packages/fd_ui_kit/lib/src/band_picture.dart`:

```dart
import 'package:flutter/material.dart';

import 'spoken_text.dart';
import 'tokens.dart';

// Confidence as a picture plus words, never a number (PRD §10.6). Three dots, as in the
// prototype (phase-1c decision P1c-3); filled and empty differ in shape, not only colour.
class BandPicture extends StatelessWidget {
  const BandPicture({super.key, required this.filled, required this.labelKey})
    : assert(filled >= 0 && filled <= dots);

  static const dots = 3;

  final int filled;
  final String labelKey;

  @override
  Widget build(BuildContext context) {
    final c = FasolColors.of(context);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        ExcludeSemantics(
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (var i = 0; i < dots; i++)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 2),
                  child: Icon(
                    i < filled ? Icons.circle : Icons.circle_outlined,
                    size: 18,
                    color: i < filled ? c.accent : c.inkSoft,
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(width: 8),
        Flexible(
          child: SpokenText(
            labelKey,
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
              color: c.inkSoft,
            ),
          ),
        ),
      ],
    );
  }
}
```

Replace `mobile/packages/fd_ui_kit/lib/src/choice_tile.dart`:

```dart
import 'package:flutter/material.dart';

import 'spoken_text.dart';
import 'tokens.dart';

// A big picture-and-word answer: one tap answers the screen's one question. The
// prototype's row card: an icon disc, the words, a chevron.
class ChoiceTile extends StatelessWidget {
  const ChoiceTile({
    super.key,
    required this.textKey,
    required this.icon,
    required this.onTap,
  });

  final String textKey;
  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = FasolColors.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Material(
        color: c.surface,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(FasolSize.cardRadius),
          side: BorderSide(color: c.border),
        ),
        child: InkWell(
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 72),
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: FasolSize.pad,
                vertical: FasolSize.gap,
              ),
              child: Row(
                children: [
                  Container(
                    width: 48,
                    height: 48,
                    decoration: BoxDecoration(
                      color: c.accentSoft,
                      shape: BoxShape.circle,
                    ),
                    child: Icon(icon, color: c.accentStrong, size: 28),
                  ),
                  const SizedBox(width: FasolSize.pad),
                  Expanded(
                    child: SpokenText(
                      textKey,
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                  ),
                  Icon(Icons.chevron_right, color: c.inkSoft),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
```

Replace `mobile/packages/fd_ui_kit/lib/src/big_button.dart`:

```dart
import 'package:flutter/material.dart';

import 'spoken_text.dart';
import 'tokens.dart';

// The screen's main action (primary) or its alternative (outlined): 64dp tall, an icon
// and the words. Colours, corners and type come from the theme.
class BigButton extends StatelessWidget {
  const BigButton({
    super.key,
    required this.textKey,
    required this.icon,
    required this.onPressed,
    this.primary = true,
  });

  final String textKey;
  final IconData icon;
  final VoidCallback? onPressed;
  final bool primary;

  @override
  Widget build(BuildContext context) {
    final child = Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Icon(icon, size: 26),
        const SizedBox(width: FasolSize.gap),
        Flexible(child: SpokenText(textKey, textAlign: TextAlign.center)),
      ],
    );
    const style = ButtonStyle(
      minimumSize: WidgetStatePropertyAll(Size.fromHeight(FasolSize.bigButton)),
    );
    return primary
        ? FilledButton(onPressed: onPressed, style: style, child: child)
        : OutlinedButton(onPressed: onPressed, style: style, child: child);
  }
}
```

In `mobile/packages/fd_ui_kit/lib/src/spoken_screen.dart`:
- add `import 'tokens.dart';` after `import 'spoken_text.dart';`;
- add, after `static const soundUnavailableKey = 'ui.common.sound_unavailable';`:

```dart
  // The repeat button's label, for TalkBack and a long press.
  static const repeatKey = 'ui.common.repeat';
```

- replace the whole `build` method with:

```dart
  @override
  Widget build(BuildContext context) {
    final scope = SpokenScope.of(context);
    final c = FasolColors.of(context);
    return Scaffold(
      appBar: AppBar(
        actions: [
          ...widget.actions,
          if (_silent)
            Row(
              key: const Key('sound-unavailable'),
              children: [
                Icon(Icons.volume_off, color: c.warnText),
                const SizedBox(width: 4),
                SpokenText(
                  SpokenScreen.soundUnavailableKey,
                  style: TextStyle(color: c.warnText),
                ),
              ],
            ),
          Padding(
            padding: const EdgeInsetsDirectional.only(end: 8),
            child: IconButton(
              key: const Key('repeat'),
              tooltip: scope.line(SpokenScreen.repeatKey).text,
              iconSize: 28,
              style: IconButton.styleFrom(
                backgroundColor: c.accentSoft,
                foregroundColor: c.accentStrong,
                minimumSize: const Size.square(FasolSize.tap),
              ),
              icon: const Icon(Icons.replay),
              onPressed: _speak,
            ),
          ),
        ],
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(FasolSize.pad),
          child: widget.body,
        ),
      ),
    );
  }
```

In `mobile/packages/fd_ui_kit/lib/src/sync_badge.dart`, add `import 'tokens.dart';` and replace the `return IconButton(...)` statement with:

```dart
    return IconButton(
      key: const Key('sync-badge'),
      tooltip: scope.line(lineKey).text,
      onPressed: () => scope.voice.say(scope.line(lineKey)),
      icon: Badge(
        label: Text(banglaDigits(waiting)),
        child: Icon(
          Icons.cloud_upload_outlined,
          color: FasolColors.of(context).inkSoft,
        ),
      ),
    );
```

- [ ] **Step 6: The result screen maps bands to 3 dots**

In `mobile/packages/fd_farmer_ui/lib/features/result/presentation/band.dart`, replace `bandDots` with:

```dart
// Confidence as a picture plus spoken words, never a number (PRD §10.6). Three dots
// (phase-1c decision P1c-3); "don't know" fills none.
int bandDots(ConfidenceBand band) => switch (band) {
  ConfidenceBand.verySure => 3,
  ConfidenceBand.fairlySure => 2,
  ConfidenceBand.unsure => 1,
  ConfidenceBand.dontKnow => 0,
};
```

In `mobile/packages/fd_farmer_ui/test/features/result_test.dart`, in the test "a confident answer is spoken with its plan, and saved", change `expect(find.byIcon(Icons.circle), findsNWidgets(4));` to:

```dart
    expect(find.byIcon(Icons.circle), findsNWidgets(3));
```

- [ ] **Step 7: Run the tests to see them pass**

Run: `cd mobile/packages/fd_ui_kit && fvm flutter test -x golden`
Expected: PASS, including `components_test.dart` and the 3-dot `band_picture_test.dart`.

Run: `cd ../fd_farmer_ui && fvm flutter test -x golden && cd ../.. && fvm dart run tool/check_raw_strings.dart`
Expected: PASS, and `check_raw_strings: OK`. Every screen now uses the restyled kit.

- [ ] **Step 8: The kit's golden test**

`mobile/packages/fd_ui_kit/test/goldens/kit_golden_test.dart`:

```dart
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
            StatusPill(textKey: 'k.when', icon: Icons.schedule, tone: PillTone.warn),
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
```

Run: `cd mobile/packages/fd_ui_kit && fvm flutter analyze`
Expected: `No issues found!`. Don't run the golden locally: its baselines come from CI on Linux in Task 7 (P1c-4). Until then, CI's `goldens` job fails on this branch and proposes the images.

- [ ] **Step 9: Commit**

```bash
git add mobile/packages/fd_ui_kit mobile/packages/fd_farmer_ui/lib/features/result/presentation/band.dart \
  mobile/packages/fd_farmer_ui/test/features/result_test.dart
git commit -m "feat(app): the kit's cards, speaker, pills and steps; confidence in three dots"
```

---

### Task 4: the bar, Home, Help, Me, Coming soon and first run

The prototype's bottom bar (`.bottomnav`): four 56dp tabs and a raised camera circle in the middle. Home becomes the IA's empty state (IA §3.3): an all-clear card and a tip card, each with a speaker, then Diagnose. Help, Me and Coming soon put their sentences on cards, and first run's camera step gets the prototype's icon disc. No widget key, voice line or navigation changes.

**Files:**
- Modify:
  - `mobile/packages/fd_farmer_ui/lib/features/shell/presentation/app_shell.dart` (replace)
  - `mobile/packages/fd_farmer_ui/lib/features/home/presentation/home_screen.dart` (replace)
  - `mobile/packages/fd_farmer_ui/lib/features/help/presentation/help_screen.dart` (replace)
  - `mobile/packages/fd_farmer_ui/lib/features/coming_soon/presentation/coming_soon_screen.dart` (replace)
  - `mobile/packages/fd_farmer_ui/lib/features/me/presentation/me_screen.dart` (the `build` method)
  - `mobile/packages/fd_farmer_ui/lib/features/first_run/presentation/first_run_screen.dart` (the camera step)
- Test: `mobile/packages/fd_farmer_ui/test/features/{restyle,floors}_test.dart` (new)

**Interfaces:**
- Consumes: `FasolCard`, `CardTone`, `SpeakButton`, `FasolColors`, `FasolSize` (Tasks 1 and 3); `pumpApp`, `FakeVoice`, `bn` (`test/support/harness.dart`).
- Produces (test support, reused by Tasks 5 and 6): `Future<void> expectFloorsAfter(WidgetTester tester, Future<void> Function() reach)` in `floors_test.dart`.

- [ ] **Step 1: Write the failing tests**

`mobile/packages/fd_farmer_ui/test/features/restyle_test.dart`:

```dart
import 'package:fd_farmer_ui/fd_farmer_ui.dart';
import 'package:fd_ui_kit/fd_ui_kit.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/harness.dart';

// The prototype's layout, where it differs from Phase 1b's (phase-1c Tasks 4–6).
void main() {
  testWidgets('the diagnose button is a raised circle in the bar', (tester) async {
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

    expect(find.widgetWithText(FasolCard, bn(UiKeys.helpIntro)), findsOneWidget);
  });

  testWidgets('khata says "coming soon" on a quiet card', (tester) async {
    await pumpApp(tester);
    await tester.tap(find.byKey(const Key('tab-khata')));
    await tester.pumpAndSettle();

    expect(tester.widget<FasolCard>(find.byType(FasolCard)).tone, CardTone.alt);
  });
}
```

`mobile/packages/fd_farmer_ui/test/features/floors_test.dart`:

```dart
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/harness.dart';

// Every screen state meets the accessibility floors (reconciliation C10): 48dp targets,
// labelled targets, and 4.5:1 text (phase-1c decision P1c-8). Semantics are on before
// the screen is reached, so the guidelines see the real tree.
Future<void> expectFloorsAfter(
  WidgetTester tester,
  Future<void> Function() reach,
) async {
  final handle = tester.ensureSemantics();
  await reach();
  await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
  await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
  await expectLater(tester, meetsGuideline(textContrastGuideline));
  handle.dispose();
}

void main() {
  testWidgets(
    'first run',
    (tester) => expectFloorsAfter(tester, () => pumpApp(tester, firstRun: true)),
  );

  testWidgets(
    'home',
    (tester) => expectFloorsAfter(tester, () => pumpApp(tester)),
  );

  for (final tab in ['tab-khata', 'tab-help', 'tab-me']) {
    testWidgets(
      tab,
      (tester) => expectFloorsAfter(tester, () async {
        await pumpApp(tester);
        await tester.tap(find.byKey(Key(tab)));
        await tester.pumpAndSettle();
      }),
    );
  }
}
```

- [ ] **Step 2: Run them to see them fail**

Run: `cd mobile/packages/fd_farmer_ui && fvm flutter test -x golden test/features/restyle_test.dart test/features/floors_test.dart`
Expected: `restyle_test.dart` FAILS: the diagnose button's shape is a rounded rectangle, Home has no `FasolCard`, and Help and khata have none either. `floors_test.dart` may already pass; it's there to keep the floors from regressing.

- [ ] **Step 3: The bar**

Replace `mobile/packages/fd_farmer_ui/lib/features/shell/presentation/app_shell.dart`:

```dart
import 'package:fd_ui_kit/fd_ui_kit.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../src/app/router.dart';
import '../../../src/app/ui_keys.dart';

// Home · Khata · Diagnose · Help · Me (PRD §21). Diagnose is a raised circle in the
// centre that opens the camera directly (flows §5.1); it isn't a tab. The prototype's
// bar (`.bottomnav`), with 56dp targets (reconciliation C10).
class AppShell extends StatelessWidget {
  const AppShell({super.key, required this.shell});

  final StatefulNavigationShell shell;

  @override
  Widget build(BuildContext context) {
    final c = FasolColors.of(context);
    return Scaffold(
      body: shell,
      bottomNavigationBar: DecoratedBox(
        decoration: BoxDecoration(
          color: c.surface,
          border: Border(top: BorderSide(color: c.border)),
        ),
        child: SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(4, 6, 4, 8),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                _Tab('tab-home', Icons.home_outlined, UiKeys.navHome, shell, 0),
                _Tab(
                  'tab-khata',
                  Icons.menu_book_outlined,
                  UiKeys.navKhata,
                  shell,
                  1,
                ),
                const Expanded(child: _DiagnoseButton()),
                _Tab('tab-help', Icons.support_agent, UiKeys.navHelp, shell, 2),
                _Tab('tab-me', Icons.person_outline, UiKeys.navMe, shell, 3),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _DiagnoseButton extends StatelessWidget {
  const _DiagnoseButton();

  @override
  Widget build(BuildContext context) {
    final c = FasolColors.of(context);
    final label = SpokenScope.of(context).line(UiKeys.navDiagnose).text;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox.square(
          dimension: 64,
          child: FilledButton(
            key: const Key('tab-diagnose'),
            style: FilledButton.styleFrom(
              shape: const CircleBorder(),
              padding: EdgeInsets.zero,
              minimumSize: const Size.square(64),
            ),
            onPressed: () => context.push(Routes.capture),
            child: Icon(Icons.photo_camera, size: 30, semanticLabel: label),
          ),
        ),
        const SizedBox(height: 4),
        SpokenText(
          UiKeys.navDiagnose,
          style: Theme.of(context).textTheme.labelMedium?.copyWith(
            color: c.accentStrong,
          ),
        ),
      ],
    );
  }
}

class _Tab extends StatelessWidget {
  const _Tab(this.id, this.icon, this.textKey, this.shell, this.branch);

  final String id;
  final IconData icon;
  final String textKey;
  final StatefulNavigationShell shell;
  final int branch;

  @override
  Widget build(BuildContext context) {
    final c = FasolColors.of(context);
    final color = shell.currentIndex == branch ? c.accentStrong : c.inkSoft;
    return Expanded(
      child: InkWell(
        key: Key(id),
        borderRadius: BorderRadius.circular(FasolSize.buttonRadius),
        onTap: () => shell.goBranch(branch),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: FasolSize.primaryTap),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, color: color),
              const SizedBox(height: 2),
              SpokenText(
                textKey,
                style: Theme.of(context).textTheme.labelMedium?.copyWith(
                  color: color,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
```

- [ ] **Step 4: Home, Help and Coming soon**

Replace `mobile/packages/fd_farmer_ui/lib/features/home/presentation/home_screen.dart`:

```dart
import 'package:fd_ui_kit/fd_ui_kit.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../src/app/router.dart';
import '../../../src/app/ui_keys.dart';
import '../../shell/presentation/sync_status_badge.dart';

// Home answers "is there anything I need to do now, and if not, how do I start?"
// (flows §4). Phase 1 is its empty state: a spoken sentence, one tip, and Diagnose
// (IA §3.3). Phase 3 adds the ranked cards above the button.
class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) => SpokenScreen(
    lines: const [UiKeys.homeAllClear, UiKeys.homeTip],
    actions: const [SyncStatusBadge()],
    body: ListView(
      children: [
        FasolCard(
          tone: CardTone.accent,
          icon: Icons.check_circle_outline,
          speak: const [UiKeys.homeAllClear],
          child: SpokenText(
            UiKeys.homeAllClear,
            style: Theme.of(context).textTheme.titleMedium,
            speakOnTap: true,
          ),
        ),
        const SizedBox(height: FasolSize.gap),
        const FasolCard(
          tone: CardTone.alt,
          icon: Icons.lightbulb_outline,
          speak: [UiKeys.homeTip],
          child: SpokenText(UiKeys.homeTip, speakOnTap: true),
        ),
        const SizedBox(height: 20),
        BigButton(
          key: const Key('diagnose-now'),
          textKey: UiKeys.homeDiagnoseNow,
          icon: Icons.photo_camera,
          onPressed: () => context.push(Routes.capture),
        ),
      ],
    ),
  );
}
```

Replace `mobile/packages/fd_farmer_ui/lib/features/help/presentation/help_screen.dart`:

```dart
import 'package:fd_ui_kit/fd_ui_kit.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../src/app/ask_a_person.dart';
import '../../../src/app/providers.dart';
import '../../../src/app/ui_keys.dart';

class HelpScreen extends ConsumerWidget {
  const HelpScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final hasNumber = ref.watch(activeCopyProvider).callCentre != null;
    return SpokenScreen(
      lines: const [UiKeys.helpIntro],
      body: ListView(
        children: [
          const FasolCard(
            icon: Icons.support_agent,
            speak: [UiKeys.helpIntro],
            child: SpokenText(UiKeys.helpIntro, speakOnTap: true),
          ),
          const SizedBox(height: 20),
          if (hasNumber)
            BigButton(
              key: const Key('call-centre'),
              textKey: UiKeys.helpCallCentre,
              icon: Icons.call,
              onPressed: () => askAPerson(ref),
            ),
        ],
      ),
    );
  }
}
```

Replace `mobile/packages/fd_farmer_ui/lib/features/coming_soon/presentation/coming_soon_screen.dart`:

```dart
import 'package:fd_ui_kit/fd_ui_kit.dart';
import 'package:flutter/material.dart';

import '../../../src/app/ui_keys.dart';

// Labelled and spoken, never placeholder data (flows §15).
class ComingSoonScreen extends StatelessWidget {
  const ComingSoonScreen({super.key, required this.titleKey});

  final String titleKey;

  @override
  Widget build(BuildContext context) => SpokenScreen(
    lines: [titleKey, UiKeys.comingSoon],
    body: ListView(
      children: [
        FasolCard(
          tone: CardTone.alt,
          icon: Icons.hourglass_empty,
          titleKey: titleKey,
          speak: [titleKey, UiKeys.comingSoon],
          child: const SpokenText(UiKeys.comingSoon, speakOnTap: true),
        ),
      ],
    ),
  );
}
```

- [ ] **Step 5: Me and first run**

In `mobile/packages/fd_farmer_ui/lib/features/me/presentation/me_screen.dart`, replace the whole `build` method with:

```dart
  @override
  Widget build(BuildContext context) {
    final enrolled = _enrolled;
    if (enrolled == null) return const Scaffold(body: SizedBox.expand());
    if (enrolled) {
      return SpokenScreen(
        key: const ValueKey('connected'),
        lines: const [UiKeys.meConnected],
        body: ListView(
          children: const [
            FasolCard(
              tone: CardTone.accent,
              icon: Icons.verified_outlined,
              speak: [UiKeys.meConnected],
              child: SpokenText(UiKeys.meConnected),
            ),
          ],
        ),
      );
    }
    return SpokenScreen(
      key: const ValueKey('connect-screen'),
      lines: const [UiKeys.meConnect],
      body: ListView(
        children: [
          SpokenText(
            UiKeys.meConnect,
            style: Theme.of(context).textTheme.headlineSmall,
          ),
          const SizedBox(height: FasolSize.pad),
          const SpokenText(UiKeys.meCode, speakOnTap: true),
          const SizedBox(height: 8),
          TextField(
            key: const Key('enrolment-code'),
            controller: _code,
            autocorrect: false,
            enableSuggestions: false,
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: FasolSize.pad),
          BigButton(
            key: const Key('connect'),
            textKey: _connecting ? UiKeys.meConnecting : UiKeys.meConnect,
            icon: Icons.link,
            onPressed: _connecting ? null : _connect,
          ),
          if (_failed) ...[
            const SizedBox(height: FasolSize.gap),
            const FasolCard(
              tone: CardTone.warn,
              icon: Icons.error_outline,
              speak: [UiKeys.meConnectFailed],
              child: SpokenText(UiKeys.meConnectFailed, speakOnTap: true),
            ),
          ],
        ],
      ),
    );
  }
```

In `mobile/packages/fd_farmer_ui/lib/features/first_run/presentation/first_run_screen.dart`, in the `FirstRunStep.camera` branch, replace the line `const Icon(Icons.photo_camera, size: 96),` with:

```dart
            Center(
              child: Container(
                width: 128,
                height: 128,
                decoration: BoxDecoration(
                  color: FasolColors.of(context).accentSoft,
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  Icons.photo_camera,
                  size: 64,
                  color: FasolColors.of(context).accentStrong,
                ),
              ),
            ),
```

- [ ] **Step 6: Run the tests to see them pass**

Run: `cd mobile/packages/fd_farmer_ui && fvm flutter test -x golden && cd ../.. && fvm dart run tool/check_raw_strings.dart && fvm flutter analyze packages apps tool test`
Expected: PASS: every test, including `restyle_test.dart` and `floors_test.dart`. Then `check_raw_strings: OK` and `No issues found!`. If a floor fails, fix the widget (its size, its label or its colour), not the test.

- [ ] **Step 7: Phone check on the S23**

Install the dev flavor on the owner's Galaxy S23, as the Phase 1b phone checkpoints do (`phase-1b-plan.md` Task 6). Check, in Bangla:
- first run → Home;
- each tab, and the camera circle;
- everything again with the phone's dark mode on;
- Home and Help outdoors, in daylight.

Write what you saw in the task report. The screenshots come from the goldens in Task 7.

- [ ] **Step 8: Commit**

```bash
git add mobile/packages/fd_farmer_ui/lib/features/shell mobile/packages/fd_farmer_ui/lib/features/home \
  mobile/packages/fd_farmer_ui/lib/features/help mobile/packages/fd_farmer_ui/lib/features/coming_soon \
  mobile/packages/fd_farmer_ui/lib/features/me mobile/packages/fd_farmer_ui/lib/features/first_run \
  mobile/packages/fd_farmer_ui/test/features/restyle_test.dart mobile/packages/fd_farmer_ui/test/features/floors_test.dart
git commit -m "feat(app): the prototype's bar and Home, with Help, Me and first run on the kit"
```

---

### Task 5: capture, quality and diagnose

The prototype's camera (`.viewfinder`, `.shutter`): a rounded black viewfinder with the leaf frame and the coaching line, and a 76dp round shutter with an icon and a TalkBack label (P1c-6). The quality check names its problem on a warning card, and diagnose shows its progress on a quiet card. The shutter stays a `FilledButton` under the `shutter` key, so `capture_test.dart`'s `shutterEnabled` finder keeps working.

**Files:**
- Modify:
  - `mobile/packages/fd_farmer_ui/lib/features/capture/presentation/capture_screen.dart` (the `build` method)
  - `mobile/packages/fd_farmer_ui/lib/features/capture/presentation/quality_screen.dart` (the `build` method)
  - `mobile/packages/fd_farmer_ui/lib/features/diagnose/presentation/diagnose_screen.dart` (the `build` method)
- Test: `mobile/packages/fd_farmer_ui/test/features/{restyle,floors}_test.dart` (add cases)

**Interfaces:**
- Consumes: `FasolCard`, `CardTone`, `FasolColors`, `FasolSize` (Tasks 1 and 3); `expectFloorsAfter` (Task 4); `pumpApp`, `go`, `FakeEvidencePhotos`, `bn` (harness).
- Produces: nothing new.

- [ ] **Step 1: Write the failing tests**

At the top of `mobile/packages/fd_farmer_ui/test/features/restyle_test.dart`, and at the top of `floors_test.dart`, add these imports next to the existing ones (skip any a file already has):

```dart
import 'package:fd_domain/fd_domain.dart';
import 'package:fd_farmer_ui/features/capture/presentation/captured_photo.dart';
import 'package:fd_farmer_ui/fd_farmer_ui.dart';
```

Add inside `main()` of `restyle_test.dart`:

```dart
  testWidgets('the shutter is a round camera button, labelled for TalkBack', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await pumpApp(tester);
    await tester.tap(find.byKey(const Key('diagnose-now')));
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

    expect(tester.widget<FasolCard>(find.byType(FasolCard)).tone, CardTone.warn);
  });
```

Add inside `main()` of `floors_test.dart`:

```dart
  testWidgets(
    'the camera',
    (tester) => expectFloorsAfter(tester, () async {
      await pumpApp(tester);
      await tester.tap(find.byKey(const Key('diagnose-now')));
      await tester.pumpAndSettle();
    }),
  );

  testWidgets(
    'the quality check',
    (tester) => expectFloorsAfter(tester, () async {
      await pumpApp(tester);
      await go(
        tester,
        Routes.quality,
        extra: const CapturedPhoto(
          path: '/files/evidence/1.jpg',
          problems: [QualityProblem.blurry],
        ),
      );
    }),
  );

  testWidgets(
    'storage low',
    (tester) => expectFloorsAfter(tester, () async {
      await pumpApp(tester, photos: FakeEvidencePhotos(free: 0));
      await tester.tap(find.byKey(const Key('diagnose-now')));
      await tester.pumpAndSettle();
    }),
  );
```

- [ ] **Step 2: Run them to see them fail**

Run: `cd mobile/packages/fd_farmer_ui && fvm flutter test -x golden test/features/restyle_test.dart`
Expected: FAIL on the two new tests: the shutter's shape is a rounded rectangle and it has no semantics label, and the quality screen has no `FasolCard`.

- [ ] **Step 3: The camera**

In `mobile/packages/fd_farmer_ui/lib/features/capture/presentation/capture_screen.dart`, replace the whole `build` method with:

```dart
  @override
  Widget build(BuildContext context) => switch (_phase) {
    _Phase.checking => const Scaffold(body: SizedBox.expand()),
    _Phase.storageLow => SpokenScreen(
      key: const ValueKey('storage'),
      lines: const [UiKeys.captureStorageLow],
      body: ListView(
        children: [
          const FasolCard(
            tone: CardTone.gold,
            icon: Icons.sd_storage_outlined,
            speak: [UiKeys.captureStorageLow],
            child: SpokenText(UiKeys.captureStorageLow, speakOnTap: true),
          ),
          const SizedBox(height: 24),
          BigButton(
            key: const Key('clear-sent'),
            textKey: UiKeys.captureClearSent,
            icon: Icons.delete_sweep_outlined,
            onPressed: _freeUpSpace,
          ),
          const SizedBox(height: FasolSize.gap),
          BigButton(
            key: const Key('continue-anyway'),
            textKey: UiKeys.captureContinueAnyway,
            icon: Icons.photo_camera,
            primary: false,
            onPressed: _startCamera,
          ),
        ],
      ),
    ),
    _Phase.denied => SpokenScreen(
      key: const ValueKey('denied'),
      lines: const [UiKeys.captureCameraDenied],
      body: ListView(
        children: [
          const FasolCard(
            tone: CardTone.warn,
            icon: Icons.no_photography_outlined,
            speak: [UiKeys.captureCameraDenied],
            child: SpokenText(UiKeys.captureCameraDenied, speakOnTap: true),
          ),
          const SizedBox(height: 24),
          BigButton(
            key: const Key('ask-person'),
            textKey: UiKeys.resultAskPerson,
            icon: Icons.call,
            onPressed: () => askAPerson(ref),
          ),
          const SizedBox(height: FasolSize.gap),
          BigButton(
            textKey: UiKeys.goHome,
            icon: Icons.home_outlined,
            primary: false,
            onPressed: () => context.go(Routes.home),
          ),
        ],
      ),
    ),
    _Phase.starting || _Phase.camera => SpokenScreen(
      key: const ValueKey('camera'),
      lines: const [UiKeys.captureShowLeaf],
      body: Column(
        children: [
          Expanded(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(20),
              child: ColoredBox(
                color: Colors.black,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    if (_phase == _Phase.camera) _camera.preview(),
                    // Where the leaf goes.
                    Center(
                      child: FractionallySizedBox(
                        widthFactor: 0.8,
                        heightFactor: 0.6,
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            border: Border.all(
                              color: Colors.white70,
                              width: 2.5,
                            ),
                            borderRadius: BorderRadius.circular(
                              FasolSize.buttonRadius,
                            ),
                          ),
                        ),
                      ),
                    ),
                    Positioned(
                      left: FasolSize.gap,
                      right: FasolSize.gap,
                      top: FasolSize.gap,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: Colors.black54,
                          borderRadius: BorderRadius.circular(
                            FasolSize.buttonRadius,
                          ),
                        ),
                        child: Padding(
                          padding: const EdgeInsets.all(FasolSize.gap),
                          child: SpokenText(
                            _coach.hintKey,
                            textAlign: TextAlign.center,
                            style: Theme.of(context).textTheme.titleMedium
                                ?.copyWith(color: Colors.white),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: FasolSize.pad),
          // The prototype's shutter (phase-1c decision P1c-6): round, an icon, and a
          // label TalkBack reads. The key stays on the wrapper for the tests.
          SizedBox.square(
            key: const Key('shutter'),
            dimension: 76,
            child: FilledButton(
              style: FilledButton.styleFrom(
                shape: const CircleBorder(),
                padding: EdgeInsets.zero,
                minimumSize: const Size.square(76),
              ),
              onPressed:
                  _phase == _Phase.camera && _coach.shutterEnabled && !_taking
                  ? _take
                  : null,
              child: Icon(
                Icons.camera,
                size: 36,
                semanticLabel: SpokenScope.of(
                  context,
                ).line(UiKeys.captureShutter).text,
              ),
            ),
          ),
          // Never trap someone at the camera (flows §5.2). The Phase 2 describe path
          // replaces Help here.
          TextButton(
            key: const Key('cant-take-photo'),
            onPressed: () => context.go(Routes.help),
            child: const SpokenText(UiKeys.captureCant),
          ),
        ],
      ),
    ),
  };
```

- [ ] **Step 4: Quality and diagnose**

In `mobile/packages/fd_farmer_ui/lib/features/capture/presentation/quality_screen.dart`, replace the whole `build` method with:

```dart
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final wrong = problemKey(photo.problems.first);
    return SpokenScreen(
      lines: [wrong],
      body: ListView(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(FasolSize.cardRadius),
            child: Image.file(
              File(photo.path),
              height: 280,
              fit: BoxFit.cover,
              errorBuilder: (_, _, _) => SizedBox(
                height: 280,
                child: ColoredBox(
                  color: FasolColors.of(context).surfaceAlt,
                  child: const Icon(Icons.image_not_supported_outlined, size: 64),
                ),
              ),
            ),
          ),
          const SizedBox(height: FasolSize.pad),
          FasolCard(
            tone: CardTone.warn,
            icon: Icons.warning_amber_outlined,
            speak: [wrong],
            child: SpokenText(
              wrong,
              style: Theme.of(context).textTheme.titleMedium,
              speakOnTap: true,
            ),
          ),
          const SizedBox(height: 24),
          BigButton(
            key: const Key('retake'),
            textKey: UiKeys.qualityRetake,
            icon: Icons.replay,
            onPressed: () async {
              await ref.read(evidencePhotosProvider).discard(photo.path);
              if (context.mounted) context.pushReplacement(Routes.capture);
            },
          ),
          const SizedBox(height: FasolSize.gap),
          BigButton(
            key: const Key('use-anyway'),
            textKey: UiKeys.qualityUseAnyway,
            icon: Icons.check,
            primary: false,
            onPressed: () =>
                context.pushReplacement(Routes.diagnose, extra: photo),
          ),
        ],
      ),
    );
  }
```

In `mobile/packages/fd_farmer_ui/lib/features/diagnose/presentation/diagnose_screen.dart`, replace the whole `build` method with:

```dart
  @override
  Widget build(BuildContext context) {
    if (_failed) {
      return SpokenScreen(
        key: const ValueKey('failed'),
        lines: const [UiKeys.diagnoseFailed],
        body: ListView(
          children: [
            const FasolCard(
              tone: CardTone.warn,
              icon: Icons.error_outline,
              speak: [UiKeys.diagnoseFailed],
              child: SpokenText(UiKeys.diagnoseFailed, speakOnTap: true),
            ),
            const SizedBox(height: 24),
            BigButton(
              textKey: UiKeys.resultTryAgain,
              icon: Icons.photo_camera,
              onPressed: () => context.pushReplacement(Routes.capture),
            ),
            const SizedBox(height: FasolSize.gap),
            BigButton(
              textKey: UiKeys.resultAskPerson,
              icon: Icons.call,
              primary: false,
              onPressed: () => askAPerson(ref),
            ),
          ],
        ),
      );
    }
    return SpokenScreen(
      key: const ValueKey('looking'),
      lines: const [UiKeys.diagnoseLooking],
      body: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          FasolCard(
            tone: CardTone.alt,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const SpokenText(
                  UiKeys.diagnoseLooking,
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: FasolSize.pad),
                AnimatedBuilder(
                  animation: _progress,
                  builder: (_, _) => ClipRRect(
                    borderRadius: BorderRadius.circular(6),
                    child: LinearProgressIndicator(
                      value: _progress.value,
                      minHeight: 12,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
```

- [ ] **Step 5: Run the tests to see them pass**

Run: `cd mobile/packages/fd_farmer_ui && fvm flutter test -x golden && cd ../.. && fvm dart run tool/check_raw_strings.dart`
Expected: PASS, including `capture_test.dart` unchanged, and `check_raw_strings: OK`.

- [ ] **Step 6: Phone check on the S23**

On the dev flavor:
- open the camera, and check that the round shutter enables once the coaching line clears;
- take a blurry photo and read the warning card;
- let one diagnose run finish;
- with TalkBack on, check that the shutter reads its label.

Write what you saw in the task report.

- [ ] **Step 7: Commit**

```bash
git add mobile/packages/fd_farmer_ui/lib/features/capture mobile/packages/fd_farmer_ui/lib/features/diagnose \
  mobile/packages/fd_farmer_ui/test/features/restyle_test.dart mobile/packages/fd_farmer_ui/test/features/floors_test.dart
git commit -m "feat(app): the prototype's viewfinder and round shutter, and cards for quality and diagnose"
```

---

### Task 6: the result

The result reads like the prototype's (`resultConfident`, `resultUnsure`, `resultOOS`):
- **the answer card:** the name and 3 dots;
- **the plan card:** the act-within pill, numbered steps with "done", and a cost pill;
- **a do-not card** of equal weight, in the warn tone (PRD §10.8), and a safety card in gold;
- **quiet cards** for "also maybe", typical signs and what was ruled out.

Every card has a speaker that says its section again. The spoken lines on entry, and their order, don't change. "Not sure", "not rice" and "healthy" each become one quiet card. The test-model marker and the "saved" line become pills.

**Files:**
- Modify:
  - `mobile/packages/fd_farmer_ui/lib/features/result/presentation/diagnosis_view.dart` (replace)
  - `mobile/packages/fd_farmer_ui/lib/features/result/presentation/other_answers.dart` (replace)
  - `mobile/packages/fd_farmer_ui/test/support/harness.dart` (three score sets)
- Test: `mobile/packages/fd_farmer_ui/test/features/{restyle,floors}_test.dart` (add cases)

**Interfaces:**
- Consumes: `FasolCard`, `CardTone`, `StatusPill`, `PillTone`, `NumberedStep`, `BandPicture`, `FasolColors`, `FasolSize` (Tasks 1 and 3); `bandDots`, `bandKey` (Task 3); `expectFloorsAfter` (Task 4).
- Produces (test support, used by Task 7): `belowFloorScores`, `notRiceScores`, `healthyScores` (`Map<String, double>`) in `test/support/harness.dart`.

- [ ] **Step 1: Shared score sets for the other answers**

In `mobile/packages/fd_farmer_ui/test/support/harness.dart`, add after the `confidentBlb` constant:

```dart
// The other answers the result screen can give (flows §5.9–5.10).
const belowFloorScores = {
  'bacterial_leaf_blight': 0.3,
  'brown_spot': 0.28,
  'tungro': 0.22,
  'healthy': 0.12,
  'not_rice_leaf': 0.08,
};
const notRiceScores = {
  'not_rice_leaf': 0.7,
  'bacterial_leaf_blight': 0.1,
  'brown_spot': 0.1,
  'tungro': 0.05,
  'healthy': 0.05,
};
const healthyScores = {
  'healthy': 0.92,
  'bacterial_leaf_blight': 0.04,
  'brown_spot': 0.02,
  'tungro': 0.01,
  'not_rice_leaf': 0.01,
};
```

- [ ] **Step 2: Write the failing tests**

Add inside `main()` of `mobile/packages/fd_farmer_ui/test/features/restyle_test.dart`:

```dart
  const photo = CapturedPhoto(path: '/files/evidence/1.jpg', problems: []);

  Finder titled(String titleKey) => find.byWidgetPredicate(
    (w) => w is FasolCard && w.titleKey == titleKey,
  );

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
  }

  testWidgets(
    'the result: a plan card with steps and pills, and a do-not card of equal weight',
    (tester) async {
      await result(tester);

      expect(tester.widget<FasolCard>(titled(UiKeys.resultPlan)).tone, CardTone.plain);
      expect(tester.widget<FasolCard>(titled(UiKeys.resultDoNot)).tone, CardTone.warn);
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

  testWidgets("a result card's speaker says that section again", (tester) async {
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

  testWidgets('"not sure" is one quiet card, with no plan', (tester) async {
    await result(tester, scores: belowFloorScores);

    expect(tester.widget<FasolCard>(find.byType(FasolCard)).tone, CardTone.alt);
    expect(find.byType(NumberedStep), findsNothing);
  });
```

Add inside `main()` of `floors_test.dart`:

```dart
  for (final (name, scores) in [
    ('a confident result', confidentBlb),
    ('not sure', belowFloorScores),
    ('not a rice leaf', notRiceScores),
    ('healthy', healthyScores),
  ]) {
    testWidgets(
      name,
      (tester) => expectFloorsAfter(tester, () async {
        tallScreen(tester);
        await pumpApp(tester, copy: resultCopy(), models: testModels(scores));
        await go(
          tester,
          Routes.diagnose,
          extra: const CapturedPhoto(path: '/files/evidence/1.jpg', problems: []),
        );
      }),
    );
  }
```

- [ ] **Step 3: Run them to see them fail**

Run: `cd mobile/packages/fd_farmer_ui && fvm flutter test -x golden test/features/restyle_test.dart`
Expected: FAIL on the three new tests: there's no titled `FasolCard`, no `NumberedStep` and no `StatusPill` yet.

- [ ] **Step 4: The confident result**

Replace `mobile/packages/fd_farmer_ui/lib/features/result/presentation/diagnosis_view.dart`:

```dart
import 'package:fd_application/fd_application.dart';
import 'package:fd_domain/fd_domain.dart';
import 'package:fd_ui_kit/fd_ui_kit.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../src/app/ask_a_person.dart';
import '../../../src/app/providers.dart';
import '../../../src/app/ui_keys.dart';
import 'band.dart';
import 'other_answers.dart';
import 'result_notifier.dart';

// A candidate below this isn't worth naming as "it could also be" (flows §5.4).
const otherPossibilityFloor = 0.1;

// The prototype's confident result: the answer, then a card per section, each with a
// speaker that says it again (phase-1c Task 6).
class DiagnosisView extends ConsumerWidget {
  const DiagnosisView({super.key, required this.result, required this.problem});

  final ResultState result;
  final ProblemCopy problem;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final inference = result.diagnosis.result;
    final copy = result.copy;
    final treatment = result.treatment;
    final others = [
      for (final c in inference.candidates.skip(1))
        if (c.score >= otherPossibilityFloor &&
            copy.problem(c.problemId) != null)
          copy.problem(c.problemId)!,
    ].take(2).toList();
    final costKey = treatment == null
        ? null
        : treatment.needsPurchase
        ? UiKeys.resultCostPurchase
        : UiKeys.resultCostFree;

    return SpokenScreen(
      // The answer, the plan, the warning, when to act, the cost and the save. The
      // supporting sections play when their speaker is tapped.
      lines: [
        UiKeys.resultLikely,
        problem.nameKey,
        bandKey(inference.band),
        if (result.diagnosis.lessCertain) UiKeys.resultLessCertain,
        if (treatment != null) ...[
          UiKeys.resultPlan,
          for (final step in treatment.steps) step.key,
          UiKeys.resultDoNot,
          ...treatment.doNotKeys,
          ?treatment.actWithinKey,
          ?costKey,
        ],
        UiKeys.resultSaved,
      ],
      body: ListView(
        children: [
          if (ref.watch(showTestModelMarkerProvider)) ...[
            const TestModelMarker(),
            const SizedBox(height: FasolSize.gap),
          ],
          FasolCard(
            speak: [
              UiKeys.resultLikely,
              problem.nameKey,
              bandKey(inference.band),
            ],
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const SpokenText(UiKeys.resultLikely, speakOnTap: true),
                SpokenText(
                  problem.nameKey,
                  style: Theme.of(context).textTheme.headlineMedium,
                  textAlign: TextAlign.center,
                  speakOnTap: true,
                ),
                const SizedBox(height: 8),
                BandPicture(
                  filled: bandDots(inference.band),
                  labelKey: bandKey(inference.band),
                ),
                if (result.diagnosis.lessCertain) ...[
                  const SizedBox(height: 8),
                  const SpokenText(
                    UiKeys.resultLessCertain,
                    textAlign: TextAlign.center,
                    speakOnTap: true,
                  ),
                ],
              ],
            ),
          ),
          if (others.isNotEmpty) ...[
            const SizedBox(height: FasolSize.gap),
            FasolCard(
              tone: CardTone.alt,
              titleKey: UiKeys.resultAlsoMaybe,
              speak: [
                UiKeys.resultAlsoMaybe,
                for (final other in others) other.nameKey,
              ],
              child: _Lines([
                for (final other in others)
                  SpokenText(other.nameKey, speakOnTap: true),
              ]),
            ),
          ],
          const SizedBox(height: FasolSize.gap),
          FasolCard(
            titleKey: UiKeys.resultTypicalSigns,
            speak: [UiKeys.resultTypicalSigns, ...problem.typicalSignsKeys],
            child: _Lines([
              for (final key in problem.typicalSignsKeys)
                SpokenText(key, speakOnTap: true),
            ]),
          ),
          if (problem.lookAlikes.isNotEmpty) ...[
            const SizedBox(height: FasolSize.gap),
            FasolCard(
              titleKey: UiKeys.resultRuledOut,
              speak: [
                UiKeys.resultRuledOut,
                for (final lookAlike in problem.lookAlikes) lookAlike.whyKey,
              ],
              child: _Lines([
                for (final lookAlike in problem.lookAlikes) ...[
                  if (copy.problem(lookAlike.problemId) case final other?)
                    SpokenText(
                      other.nameKey,
                      style: const TextStyle(fontWeight: FontWeight.w600),
                      speakOnTap: true,
                    ),
                  SpokenText(lookAlike.whyKey, speakOnTap: true),
                ],
              ]),
            ),
          ],
          if (treatment != null) ...[
            const SizedBox(height: FasolSize.gap),
            FasolCard(
              titleKey: UiKeys.resultPlan,
              speak: [
                UiKeys.resultPlan,
                for (final step in treatment.steps) step.key,
              ],
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: FasolSize.gap,
                children: [
                  if (treatment.actWithinKey case final key?)
                    StatusPill(
                      textKey: key,
                      icon: Icons.schedule,
                      tone: PillTone.warn,
                    ),
                  for (final (i, step) in treatment.steps.indexed)
                    _StepRow(
                      number: i + 1,
                      step: step,
                      done: result.doneSteps.contains(step.key),
                      onDone: () =>
                          ref.read(resultProvider.notifier).markDone(step.key),
                    ),
                  StatusPill(
                    textKey: costKey!,
                    icon: Icons.payments_outlined,
                    tone: treatment.needsPurchase
                        ? PillTone.gold
                        : PillTone.accent,
                  ),
                ],
              ),
            ),
            // Equal visual weight to the steps: the common wrong instinct, named
            // (PRD §10.8).
            const SizedBox(height: FasolSize.gap),
            FasolCard(
              tone: CardTone.warn,
              icon: Icons.block,
              titleKey: UiKeys.resultDoNot,
              speak: [UiKeys.resultDoNot, ...treatment.doNotKeys],
              child: _Lines([
                for (final key in treatment.doNotKeys)
                  SpokenText(key, speakOnTap: true),
              ]),
            ),
            if (treatment.safetyKeys.isNotEmpty) ...[
              const SizedBox(height: FasolSize.gap),
              FasolCard(
                tone: CardTone.gold,
                icon: Icons.health_and_safety_outlined,
                titleKey: UiKeys.resultSafety,
                speak: [UiKeys.resultSafety, ...treatment.safetyKeys],
                child: _Lines([
                  for (final key in treatment.safetyKeys)
                    SpokenText(key, speakOnTap: true),
                ]),
              ),
            ],
          ],
          const SizedBox(height: FasolSize.pad),
          BigButton(
            key: const Key('ask-person'),
            textKey: UiKeys.resultAskPerson,
            icon: Icons.call,
            onPressed: () => askAPerson(ref),
          ),
          const SizedBox(height: FasolSize.pad),
          const SavedLine(),
        ],
      ),
    );
  }
}

// A card's body: its lines, stacked.
class _Lines extends StatelessWidget {
  const _Lines(this.children);

  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.start,
    spacing: 6,
    children: children,
  );
}

class _StepRow extends StatelessWidget {
  const _StepRow({
    required this.number,
    required this.step,
    required this.done,
    required this.onDone,
  });

  final int number;
  final TreatmentStep step;
  final bool done;
  final VoidCallback onDone;

  @override
  Widget build(BuildContext context) {
    final c = FasolColors.of(context);
    return NumberedStep(
      number: number,
      // A gated purchase step waits for the field worker's confirmation (Phase 2).
      trailing: step.requiresWorkerConfirmation
          ? null
          : done
          ? Icon(
              Icons.check_circle,
              key: Key('done-mark-${step.key}'),
              color: c.accent,
              size: 32,
            )
          : OutlinedButton(
              key: Key('done-${step.key}'),
              onPressed: onDone,
              child: const SpokenText(UiKeys.resultStepDone),
            ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SpokenText(step.key, speakOnTap: true),
          if (step.requiresWorkerConfirmation)
            SpokenText(
              UiKeys.resultAskWorkerFirst,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: c.warnText,
              ),
              speakOnTap: true,
            ),
        ],
      ),
    );
  }
}
```

- [ ] **Step 5: Not sure, not rice, healthy, and the two small markers**

Replace `mobile/packages/fd_farmer_ui/lib/features/result/presentation/other_answers.dart`:

```dart
import 'package:fd_ui_kit/fd_ui_kit.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../src/app/ask_a_person.dart';
import '../../../src/app/providers.dart';
import '../../../src/app/router.dart';
import '../../../src/app/ui_keys.dart';

// "I'm not sure what this is." No ranked list below the floor: a hedged wrong answer
// is still a wrong answer (flows §5.9).
class NotSureView extends ConsumerWidget {
  const NotSureView({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) => SpokenScreen(
    lines: const [UiKeys.resultNotSure, UiKeys.resultSaved],
    body: ListView(
      children: [
        if (ref.watch(showTestModelMarkerProvider)) ...[
          const TestModelMarker(),
          const SizedBox(height: FasolSize.gap),
        ],
        FasolCard(
          tone: CardTone.alt,
          speak: const [UiKeys.bandDontKnow, UiKeys.resultNotSure],
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const BandPicture(filled: 0, labelKey: UiKeys.bandDontKnow),
              const SizedBox(height: FasolSize.gap),
              SpokenText(
                UiKeys.resultNotSure,
                style: Theme.of(context).textTheme.headlineSmall,
                textAlign: TextAlign.center,
                speakOnTap: true,
              ),
            ],
          ),
        ),
        const SizedBox(height: 24),
        BigButton(
          key: const Key('ask-person'),
          textKey: UiKeys.resultAskPerson,
          icon: Icons.call,
          onPressed: () => askAPerson(ref),
        ),
        const SizedBox(height: FasolSize.gap),
        BigButton(
          key: const Key('try-again'),
          textKey: UiKeys.resultTryAgain,
          icon: Icons.photo_camera,
          primary: false,
          onPressed: () => context.pushReplacement(Routes.capture),
        ),
        const SizedBox(height: FasolSize.pad),
        const SavedLine(),
      ],
    ),
  );
}

// "This doesn't look like a rice leaf." Never guess (flows §5.10).
class NotRiceView extends ConsumerWidget {
  const NotRiceView({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) => SpokenScreen(
    lines: const [UiKeys.resultNotRice],
    body: ListView(
      children: [
        if (ref.watch(showTestModelMarkerProvider)) ...[
          const TestModelMarker(),
          const SizedBox(height: FasolSize.gap),
        ],
        FasolCard(
          tone: CardTone.alt,
          icon: Icons.help_outline,
          speak: const [UiKeys.resultNotRice],
          child: SpokenText(
            UiKeys.resultNotRice,
            style: Theme.of(context).textTheme.headlineSmall,
            speakOnTap: true,
          ),
        ),
        const SizedBox(height: 24),
        BigButton(
          key: const Key('try-again'),
          textKey: UiKeys.resultTryAgain,
          icon: Icons.photo_camera,
          onPressed: () => context.pushReplacement(Routes.capture),
        ),
        const SizedBox(height: FasolSize.gap),
        BigButton(
          key: const Key('ask-person'),
          textKey: UiKeys.resultAskPerson,
          icon: Icons.call,
          primary: false,
          onPressed: () => askAPerson(ref),
        ),
      ],
    ),
  );
}

class HealthyView extends ConsumerWidget {
  const HealthyView({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) => SpokenScreen(
    lines: const [UiKeys.resultHealthy, UiKeys.resultSaved],
    body: ListView(
      children: [
        if (ref.watch(showTestModelMarkerProvider)) ...[
          const TestModelMarker(),
          const SizedBox(height: FasolSize.gap),
        ],
        FasolCard(
          tone: CardTone.accent,
          speak: const [UiKeys.resultHealthy],
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.eco_outlined,
                size: 64,
                color: FasolColors.of(context).accentStrong,
              ),
              const SizedBox(height: FasolSize.gap),
              SpokenText(
                UiKeys.resultHealthy,
                style: Theme.of(context).textTheme.headlineSmall,
                textAlign: TextAlign.center,
                speakOnTap: true,
              ),
            ],
          ),
        ),
        const SizedBox(height: 24),
        BigButton(
          key: const Key('ask-person'),
          textKey: UiKeys.resultAskPerson,
          icon: Icons.call,
          primary: false,
          onPressed: () => askAPerson(ref),
        ),
        const SizedBox(height: FasolSize.gap),
        BigButton(
          key: const Key('go-home'),
          textKey: UiKeys.goHome,
          icon: Icons.home_outlined,
          onPressed: () => context.go(Routes.home),
        ),
        const SizedBox(height: FasolSize.pad),
        const SavedLine(),
      ],
    ),
  );
}

// dev and staging only (phase-1b decision P1b-13): the answer came from the test model.
class TestModelMarker extends StatelessWidget {
  const TestModelMarker({super.key});

  @override
  Widget build(BuildContext context) => const StatusPill(
    textKey: UiKeys.testModel,
    icon: Icons.science_outlined,
    tone: PillTone.gold,
  );
}

// "Written in your field's khata" (PRD §10.7, part 12): quiet, at the bottom.
class SavedLine extends StatelessWidget {
  const SavedLine({super.key});

  @override
  Widget build(BuildContext context) => const StatusPill(
    textKey: UiKeys.resultSaved,
    icon: Icons.check_circle_outline,
    tone: PillTone.accent,
  );
}
```

- [ ] **Step 6: Run the tests to see them pass**

Run: `cd mobile/packages/fd_farmer_ui && fvm flutter test -x golden && cd ../.. && fvm dart run tool/check_raw_strings.dart && cd apps/farmer_app && fvm flutter test`
Expected: PASS: every `fd_farmer_ui` test (including `result_test.dart`'s spoken-order test, unchanged), then `check_raw_strings: OK`, then `farmer_app`'s tests including the Phase 1b vertical slice.

- [ ] **Step 7: Phone check on the S23**

In aeroplane mode, walk the demo script (P1b-13): confident BLB, a look-alike, not rice, brown spot, and below the floor. On each result:
- tap each card's speaker;
- mark a step done;
- check the do-not card reads as equal in weight to the plan.

Do it once in dark mode as well. Write what you saw in the task report.

- [ ] **Step 8: Commit**

```bash
git add mobile/packages/fd_farmer_ui/lib/features/result mobile/packages/fd_farmer_ui/test/support/harness.dart \
  mobile/packages/fd_farmer_ui/test/features/restyle_test.dart mobile/packages/fd_farmer_ui/test/features/floors_test.dart
git commit -m "feat(app): the prototype's result: an answer card, a plan card with pills, an equal do-not card"
```

---

### Task 7: screen goldens, their baselines, and closing Phase 1c

Every Phase 1 screen state gets a phone-sized golden: 14 images, plus the kit's 2 from Task 3. Baselines are recorded on Linux by CI's `goldens` job (P1c-4). An engineer downloads the proposed images, looks at each one against the prototype, and commits them. CI's `goldens` job has been red on the phase branch since Task 3 for exactly this reason; this task turns it green. Then the reconciliation rows and the status files record the phase.

**Files:**
- Create:
  - `mobile/packages/fd_farmer_ui/test/goldens/screens_golden_test.dart`
  - `mobile/packages/fd_farmer_ui/test/goldens/*.png` (14, from CI)
  - `mobile/packages/fd_ui_kit/test/goldens/kit_{light,dark}.png` (from CI)
- Modify: `docs/ux/reconciliation.md`, `proposals/active/farmer-app-mvp/status.yaml`, `Project_Status.md`

**Interfaces:**
- Consumes: `pumpApp`, `go`, `resultCopy`, `testModels`, `confidentBlb`, `belowFloorScores`, `notRiceScores`, `healthyScores`, `FakeEvidencePhotos` (harness, Task 6); the `golden` tag and the `goldens` job (Task 2).
- Produces: the committed baselines. CI's `goldens` job passes.

- [ ] **Step 1: Write the screen golden test**

`mobile/packages/fd_farmer_ui/test/goldens/screens_golden_test.dart`:

```dart
@Tags(['golden'])
library;

import 'package:fd_domain/fd_domain.dart';
import 'package:fd_farmer_ui/features/capture/presentation/captured_photo.dart';
import 'package:fd_farmer_ui/fd_farmer_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/harness.dart';

// Every screen state Phase 1 has, as a 390dp-wide phone shows it (phase-1c decision
// P1c-4). The text is the harness's "bn:<key>" copy: these images guard layout, colour
// and type. The kit golden guards real Bangla.
const photo = CapturedPhoto(path: '/files/evidence/1.jpg', problems: []);

void phone(
  WidgetTester tester, {
  double height = 844,
  Brightness brightness = Brightness.light,
}) {
  tester.view.physicalSize = Size(390, height);
  tester.view.devicePixelRatio = 1;
  tester.platformDispatcher.platformBrightnessTestValue = brightness;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
}

Future<void> snap(WidgetTester tester, String name) =>
    expectLater(find.byType(FasolApp), matchesGoldenFile('$name.png'));

Future<void> result(WidgetTester tester, Map<String, double> scores) async {
  await pumpApp(tester, copy: resultCopy(), models: testModels(scores));
  await go(tester, Routes.diagnose, extra: photo);
}

void main() {
  testWidgets('first run', (tester) async {
    phone(tester);
    await pumpApp(tester, firstRun: true);
    await snap(tester, 'first_run_role');
  });

  for (final brightness in Brightness.values) {
    testWidgets('home, ${brightness.name}', (tester) async {
      phone(tester, brightness: brightness);
      await pumpApp(tester);
      await snap(tester, 'home_${brightness.name}');
    });
  }

  for (final (name, tab) in [
    ('khata', 'tab-khata'),
    ('help', 'tab-help'),
    ('me', 'tab-me'),
  ]) {
    testWidgets(name, (tester) async {
      phone(tester);
      await pumpApp(tester);
      await tester.tap(find.byKey(Key(tab)));
      await tester.pumpAndSettle();
      await snap(tester, name);
    });
  }

  testWidgets('camera', (tester) async {
    phone(tester);
    await pumpApp(tester);
    await tester.tap(find.byKey(const Key('diagnose-now')));
    await tester.pumpAndSettle();
    await snap(tester, 'camera');
  });

  testWidgets('storage low', (tester) async {
    phone(tester);
    await pumpApp(tester, photos: FakeEvidencePhotos(free: 0));
    await tester.tap(find.byKey(const Key('diagnose-now')));
    await tester.pumpAndSettle();
    await snap(tester, 'storage_low');
  });

  testWidgets('quality check', (tester) async {
    phone(tester);
    await pumpApp(tester);
    await go(
      tester,
      Routes.quality,
      extra: const CapturedPhoto(
        path: '/files/evidence/1.jpg',
        problems: [QualityProblem.blurry],
      ),
    );
    // The photo path doesn't exist: let the real file read fail, so the image is the
    // error placeholder every time, not sometimes blank.
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
    await tester.pumpAndSettle();
    await snap(tester, 'quality_blurry');
  });

  for (final brightness in Brightness.values) {
    testWidgets('result, confident, ${brightness.name}', (tester) async {
      phone(tester, height: 2600, brightness: brightness);
      await result(tester, confidentBlb);
      await snap(tester, 'result_confident_${brightness.name}');
    });
  }

  for (final (name, scores) in [
    ('result_not_sure', belowFloorScores),
    ('result_not_rice', notRiceScores),
    ('result_healthy', healthyScores),
  ]) {
    testWidgets(name, (tester) async {
      phone(tester);
      await result(tester, scores);
      await snap(tester, name);
    });
  }
}
```

Run: `cd mobile/packages/fd_farmer_ui && fvm flutter analyze && fvm flutter test -x golden`
Expected: `No issues found!`, and every non-golden test passes. Don't run the goldens locally (P1c-4).

- [ ] **Step 2: Commit the test, and let CI propose the baselines**

```bash
git add mobile/packages/fd_farmer_ui/test/goldens/screens_golden_test.dart
git commit -m "test(app): goldens for every Phase 1 screen state, light and dark where it matters"
git push
```

Wait for CI on the phase PR. Expected: every job passes except `goldens`, which fails on missing baselines and uploads an artifact named `goldens-proposed`.

- [ ] **Step 3: Download the proposed images and look at every one**

```bash
run=$(gh run list --repo NeamulMorshed/foshol-doctor --branch "$(git branch --show-current)" \
  --workflow ci.yml --limit 1 --json databaseId --jq '.[0].databaseId')
rm -rf /tmp/goldens-proposed
gh run download "$run" --repo NeamulMorshed/foshol-doctor -n goldens-proposed -D /tmp/goldens-proposed
find /tmp/goldens-proposed -name '*.png' | sort
```

Expected: 16 files, under `fd_ui_kit/test/goldens/` (2) and `fd_farmer_ui/test/goldens/` (14). The artifact keeps paths below `mobile/packages/`.

Open each image next to the prototype, and check:
- **In `kit_light.png` and `kit_dark.png`, the Bangla is whole.** Conjuncts (ন্ত, ক্ষ) and vowel signs sit correctly, with no boxes and no clipped tops.
- Icons show as icons, not boxes. If they're boxes, the Material icons font didn't load: check `FLUTTER_ROOT` in the job.
- The colours are the tokens (cream ground, green primary, warn and gold cards) and nothing is the old seed green.
- No text is cut off, and dark mode is readable.

If an image is wrong, fix the code, push, and download again. Don't commit a wrong image as the baseline.

- [ ] **Step 4: Commit the baselines**

```bash
cp -R /tmp/goldens-proposed/fd_ui_kit/test/goldens/*.png mobile/packages/fd_ui_kit/test/goldens/
cp -R /tmp/goldens-proposed/fd_farmer_ui/test/goldens/*.png mobile/packages/fd_farmer_ui/test/goldens/
git add mobile/packages/fd_ui_kit/test/goldens/*.png mobile/packages/fd_farmer_ui/test/goldens/*.png
git commit -m "test(app): golden baselines for the kit and the Phase 1 screens, recorded on Linux"
git push
```

Expected: CI's `goldens` job passes, and so does `ci-ok`.

- [ ] **Step 5: Record the phase**

In `docs/ux/reconciliation.md` §2, add ` · restyled in 1c` to the end of the **Today** cell of rows 3, 5, 8, 8b, 13, 17, 20, 26, 28 and 32. Change row 13's last cell to: "Three dots: 3 = `very_sure`, 2 = `fairly_sure`, 1 = `unsure`; `dont_know` shows none and replaces the screen (C3; decided in phase-1c P1c-3)".

In `proposals/active/farmer-app-mvp/status.yaml`, under `phase_plans:`, add after the `phase-1b:` entry:

```yaml
  phase-1c:
    file: phase-1c-plan.md
    source: amendment-03 §5
    status: done   # tasks 1-7; goldens baselined from CI; S23 checks recorded in the task reports. The formal Phase 1 exit (A6) runs phase-1b's phone checklist on this UI
```

In `Project_Status.md`, set `next_action` to:

```yaml
next_action: "Phase 1c (design foundations) done: prototype palette and font, kit components, restyled Phase 1 screens, goldens in CI. The formal Phase 1 exit is phase-1b's phone checklist on the cheapest phone (A6), now on this UI. Next: phase-2-plan.md (amendment-03 calendar: weeks 4-7), building to docs/ux/reconciliation.md rows marked Phase 2"
```

Run: `backend/.venv/bin/python -c "import yaml; yaml.safe_load(open('proposals/active/farmer-app-mvp/status.yaml')); yaml.safe_load(open('Project_Status.md').read().split('---')[1]); print('ok')"`
Expected: `ok`.

- [ ] **Step 6: Commit**

```bash
git add docs/ux/reconciliation.md proposals/active/farmer-app-mvp/status.yaml Project_Status.md
git commit -m "docs(infra): record Phase 1c and the restyled reconciliation rows"
```

## Phase 1c exit checklist

- [ ] `fd_ui_kit` and `fd_farmer_ui` tests pass (`-x golden`), and so do `farmer_app`'s, including the Phase 1b vertical slice.
- [ ] CI's `goldens` job passes with 16 committed baselines.
- [ ] The token contrast test passes in both brightnesses, and `floors_test.dart` passes for every screen state.
- [ ] `check_raw_strings: OK`; `flutter analyze` is clean; no hex colour appears in `fd_farmer_ui/lib`.
- [ ] S23 checks (Tasks 4–6) are recorded: light, dark, daylight readability, and TalkBack from first run to a result.
- [ ] `reconciliation.md` rows are updated, and the status files record Phase 1c.
- [ ] The formal Phase 1 exit waits only on A6 and phase-1b's phone checklist, which now runs on this UI.

## Self-review record

**Spec coverage** (amendment-03 §5, reconciliation §3):

| Requirement | Task |
|---|---|
| §5.1 tokens (light and dark), type scale, radii, spacing | T1 |
| §5.2 accessibility floors, with contrast as a test | T1 (tokens, theme), T3 (kit guidelines), T4–T6 (`floors_test.dart` per screen) |
| §5.3 fonts bundled; goldens follow what ships | T2 (font, loader, CI), T3 and T7 (goldens) |
| §5.4 about 8 components | T3: `FasolCard`, `SpeakButton`, `StatusPill`, `NumberedStep`, plus restyled `BandPicture`, `ChoiceTile`, `BigButton`, `SpokenScreen`, `SyncBadge` |
| §5.5 restyle the 8 built screens | T4 (bar, Home, Help, Me, Coming soon, first run), T5 (capture, quality, diagnose), T6 (result and its three variants) |
| C3 three-dot bands | T3 |
| C10 floors · C11 fonts · C16 dark mode | T1–T3 · T2 · T1 and T7 |
| Definition of done §4 (every state, goldens, Friday demo) | T4–T7; the S23 checks stand in for the Friday demo until A6 |

**Placeholder scan:** none. Every code step has its code. The one number an engineer must look up at run time is the CI run id (Task 7 Step 3), and the step gives the command for it.

**Consistency:** these names match everywhere they're used:
- `FasolCard.titleKey`, `CardTone`, `PillTone` (T3, used by T4–T6 and their tests);
- `expectFloorsAfter` (defined in T4, used by T5 and T6);
- `belowFloorScores`, `notRiceScores`, `healthyScores` (defined in T6, used by T6 and T7);
- `harness(..., theme:)` (T3, used by T3's golden);
- `SpokenScreen.repeatKey` (T3, the same key as `UiKeys.repeat`);
- `bandDots` returns 0–3, matching `BandPicture.dots`.
