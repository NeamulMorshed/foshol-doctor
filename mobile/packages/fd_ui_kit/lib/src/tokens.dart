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
    required this.onGold,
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
  // Text on a gold fill.
  final Color onGold;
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
    onGold: Color(0xFF141C10),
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
    onGold: Color(0xFF141C10),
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
  // The gap between a screen's heading/question card and its first action button.
  static const actionGap = 24.0;
}

// The WCAG 2.x contrast ratio between two opaque colours.
double contrastRatio(Color a, Color b) {
  final la = a.computeLuminance();
  final lb = b.computeLuminance();
  final hi = la > lb ? la : lb;
  final lo = la > lb ? lb : la;
  return (hi + 0.05) / (lo + 0.05);
}
