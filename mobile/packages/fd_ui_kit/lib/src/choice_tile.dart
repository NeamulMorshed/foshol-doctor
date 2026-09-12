import 'package:flutter/material.dart';

import 'spoken_text.dart';
import 'tokens.dart';

// A big picture-and-word answer: one tap answers the screen's one question. The
// prototype's row card: an icon disc, the words, a chevron.
class ChoiceTile extends StatelessWidget {
  const ChoiceTile({
    super.key,
    required this.textKey,
    required this.icon,
    required this.onTap,
  });

  final String textKey;
  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = FasolColors.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Material(
        color: c.surface,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(FasolSize.cardRadius),
          side: BorderSide(color: c.border),
        ),
        child: InkWell(
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 72),
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: FasolSize.pad,
                vertical: FasolSize.gap,
              ),
              child: Row(
                children: [
                  Container(
                    width: 48,
                    height: 48,
                    decoration: BoxDecoration(
                      color: c.accentSoft,
                      shape: BoxShape.circle,
                    ),
                    child: Icon(icon, color: c.accentStrong, size: 28),
                  ),
                  const SizedBox(width: FasolSize.pad),
                  Expanded(
                    child: SpokenText(
                      textKey,
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                  ),
                  Icon(Icons.chevron_right, color: c.inkSoft),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
