import 'package:flutter/material.dart';

import 'spoken_scope.dart';
import 'tokens.dart';

// Every user-facing word goes through this (plan §9, the raw-string check).
class SpokenText extends StatelessWidget {
  const SpokenText(
    this.textKey, {
    super.key,
    this.style,
    this.textAlign,
    this.speakOnTap = false,
  });

  final String textKey;
  final TextStyle? style;
  final TextAlign? textAlign;

  // Off inside buttons, where the tap belongs to the button.
  final bool speakOnTap;

  @override
  Widget build(BuildContext context) {
    final scope = SpokenScope.of(context);
    final line = scope.line(textKey);
    final text = Text(line.text, style: style, textAlign: textAlign);
    if (!speakOnTap) return text;
    // Follows the text's own alignment, so the tap box grows around it in the same
    // direction it's read.
    final alignment = switch (textAlign) {
      TextAlign.center => Alignment.center,
      TextAlign.end || TextAlign.right => AlignmentDirectional.centerEnd,
      _ => AlignmentDirectional.centerStart,
    };
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => scope.voice.say(line),
      // Meets the 48dp Android tap-target floor on its own (reconciliation C10): the
      // minimum height is given to this outer box, with the text aligned inside it at
      // its own natural size, so its own render box (and the colour the text-contrast
      // guideline samples from it) doesn't grow to match.
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: FasolSize.tap),
        child: Align(alignment: alignment, child: text),
      ),
    );
  }
}
