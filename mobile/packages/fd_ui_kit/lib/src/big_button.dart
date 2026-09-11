import 'package:flutter/material.dart';

import 'spoken_text.dart';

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
        Icon(icon, size: 28),
        const SizedBox(width: 12),
        Flexible(child: SpokenText(textKey, textAlign: TextAlign.center)),
      ],
    );
    const style = ButtonStyle(
      minimumSize: WidgetStatePropertyAll(Size.fromHeight(64)),
    );
    return primary
        ? FilledButton(onPressed: onPressed, style: style, child: child)
        : OutlinedButton(onPressed: onPressed, style: style, child: child);
  }
}
