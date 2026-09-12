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
                            style: Theme.of(
                              context,
                            ).textTheme.labelLarge?.copyWith(color: heading),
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
