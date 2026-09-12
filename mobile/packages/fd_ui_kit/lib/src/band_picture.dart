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
            style: Theme.of(
              context,
            ).textTheme.bodyMedium?.copyWith(color: c.inkSoft),
          ),
        ),
      ],
    );
  }
}
