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
                  style: Theme.of(
                    context,
                  ).textTheme.labelSmall?.copyWith(color: ink),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
