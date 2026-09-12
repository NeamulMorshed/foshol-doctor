import 'package:flutter/material.dart';

import 'spoken_text.dart';
import 'tokens.dart';

// The screen's main action (primary) or its alternative (outlined): 64dp tall, an icon
// and the words. Colours, corners and type come from the theme.
class BigButton extends StatelessWidget {
  const BigButton({
    super.key,
    required this.textKey,
    required this.icon,
    required this.onPressed,
    this.primary = true,
  });

  final String textKey;
  final IconData icon;
  final VoidCallback? onPressed;
  final bool primary;

  @override
  Widget build(BuildContext context) {
    final child = Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Icon(icon, size: 26),
        const SizedBox(width: FasolSize.gap),
        Flexible(child: SpokenText(textKey, textAlign: TextAlign.center)),
      ],
    );
    const style = ButtonStyle(
      minimumSize: WidgetStatePropertyAll(Size.fromHeight(FasolSize.bigButton)),
    );
    return primary
        ? FilledButton(onPressed: onPressed, style: style, child: child)
        : OutlinedButton(onPressed: onPressed, style: style, child: child);
  }
}
