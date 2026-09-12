import 'package:flutter/material.dart';

import 'spoken_scope.dart';
import 'spoken_text.dart';
import 'tokens.dart';

enum PillTone { neutral, accent, gold, warn }

// A short status (`.pill`): when to act, what it costs, that it's saved. With
// [speakOnTap], a tap anywhere on the pill says its line.
class StatusPill extends StatelessWidget {
  const StatusPill({
    super.key,
    required this.textKey,
    this.icon,
    this.tone = PillTone.neutral,
    this.speakOnTap = false,
  });

  final String textKey;
  final IconData? icon;
  final PillTone tone;
  final bool speakOnTap;

  @override
  Widget build(BuildContext context) {
    final c = FasolColors.of(context);
    final (fill, ink) = switch (tone) {
      PillTone.neutral => (c.surfaceAlt, c.inkSoft),
      PillTone.accent => (c.accentSoft, c.accentStrong),
      PillTone.gold => (c.goldSoft, c.goldText),
      PillTone.warn => (c.warnSoft, c.warnText),
    };
    final pill = DecoratedBox(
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
                style: Theme.of(
                  context,
                ).textTheme.labelSmall?.copyWith(color: ink),
              ),
            ),
          ],
        ),
      ),
    );
    if (!speakOnTap) {
      return Align(alignment: AlignmentDirectional.centerStart, child: pill);
    }
    final scope = SpokenScope.of(context);
    void say() => scope.play([textKey]);
    return Align(
      alignment: AlignmentDirectional.centerStart,
      // One button for TalkBack, named by the line it says.
      child: Semantics(
        container: true,
        button: true,
        label: scope.line(textKey).text,
        onTap: say,
        excludeSemantics: true,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          excludeFromSemantics: true,
          onTap: say,
          // The 48dp floor (reconciliation C10) is the tap area's: the pill keeps its
          // own size, centred vertically in a box at least that tall.
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              minWidth: FasolSize.tap,
              minHeight: FasolSize.tap,
            ),
            child: Align(
              alignment: AlignmentDirectional.centerStart,
              widthFactor: 1,
              heightFactor: 1,
              child: pill,
            ),
          ),
        ),
      ),
    );
  }
}
