import 'package:flutter/material.dart';

import 'digits.dart';
import 'tokens.dart';

// A treatment step (`.stepnum`): a numbered disc, the step, and what's done about it.
class NumberedStep extends StatelessWidget {
  const NumberedStep({
    super.key,
    required this.number,
    required this.child,
    this.trailing,
  });

  final int number;
  final Widget child;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final c = FasolColors.of(context);
    final after = trailing;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 32,
          height: 32,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: c.accentSoft,
            shape: BoxShape.circle,
          ),
          child: Text(
            banglaDigits(number),
            style: Theme.of(
              context,
            ).textTheme.labelLarge?.copyWith(color: c.accentStrong),
          ),
        ),
        const SizedBox(width: FasolSize.gap),
        Expanded(child: child),
        if (after != null) ...[const SizedBox(width: 8), after],
      ],
    );
  }
}
