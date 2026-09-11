import 'package:flutter/material.dart';

import 'spoken_text.dart';

// Confidence as a picture plus words, never a number (PRD §10.6).
class BandPicture extends StatelessWidget {
  const BandPicture({super.key, required this.filled, required this.labelKey})
    : assert(filled >= 0 && filled <= 4);

  final int filled;
  final String labelKey;

  @override
  Widget build(BuildContext context) {
    final color = Theme.of(context).colorScheme.primary;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 0; i < 4; i++)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 2),
            child: Icon(
              i < filled ? Icons.circle : Icons.circle_outlined,
              size: 20,
              color: color,
            ),
          ),
        const SizedBox(width: 8),
        Flexible(child: SpokenText(labelKey)),
      ],
    );
  }
}
