import 'package:flutter/material.dart';

import 'spoken_scope.dart';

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
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => scope.voice.say(line),
      child: text,
    );
  }
}
