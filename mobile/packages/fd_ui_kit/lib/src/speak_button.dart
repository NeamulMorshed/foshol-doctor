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
