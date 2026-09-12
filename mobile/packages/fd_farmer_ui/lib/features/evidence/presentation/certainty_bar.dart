import 'package:fd_ui_kit/fd_ui_kit.dart';
import 'package:flutter/material.dart';

// Rising certainty as a filling bar under a spoken word: never a number, a percentage or
// a step count (flows §5.5; phase-2b decision P2b-5). The progress indicator's own
// semantics would read a percentage aloud, so TalkBack gets the word only.
class CertaintyBar extends StatelessWidget {
  const CertaintyBar({super.key, required this.value, required this.labelKey});

  final double value;
  final String labelKey;

  @override
  Widget build(BuildContext context) {
    final c = FasolColors.of(context);
    return Semantics(
      container: true,
      label: SpokenScope.of(context).line(labelKey).text,
      child: ExcludeSemantics(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SpokenText(labelKey, textAlign: TextAlign.center),
            const SizedBox(height: 6),
            ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: LinearProgressIndicator(
                value: value.clamp(0.0, 1.0),
                minHeight: 12,
                color: c.accent,
                backgroundColor: c.accentSoft,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
