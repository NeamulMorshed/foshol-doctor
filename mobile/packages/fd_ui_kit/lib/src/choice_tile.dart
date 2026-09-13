import 'package:flutter/material.dart';

import 'spoken_text.dart';
import 'tokens.dart';

// A big picture-and-word answer: one tap answers the screen's one question. The
// prototype's row card: an icon disc, the words, a chevron. `.picture` swaps the icon
// disc for a picture above the words (the describe path's symptom pictures, phase-2b).
class ChoiceTile extends StatelessWidget {
  const ChoiceTile({
    super.key,
    required this.textKey,
    required IconData this.icon,
    required this.onTap,
  }) : picture = null;

  const ChoiceTile.picture({
    super.key,
    required this.textKey,
    required this.picture,
    required this.onTap,
  }) : icon = null;

  final String textKey;
  final IconData? icon;
  final Widget? picture;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => _ChoiceCard(
    onTap: onTap,
    child: picture != null ? _pictureContent(context) : _iconContent(context),
  );

  Widget _iconContent(BuildContext context) {
    final c = FasolColors.of(context);
    return ConstrainedBox(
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
    );
  }

  Widget _pictureContent(BuildContext context) => Padding(
    padding: const EdgeInsets.all(FasolSize.gap),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: FasolSize.gap,
      children: [
        picture!,
        SpokenText(textKey, style: Theme.of(context).textTheme.titleMedium),
      ],
    ),
  );
}

// The row card's shell, shared by every ChoiceTile variant: rounded, bordered, tappable.
class _ChoiceCard extends StatelessWidget {
  const _ChoiceCard({required this.child, required this.onTap});

  final Widget child;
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
        child: InkWell(onTap: onTap, child: child),
      ),
    );
  }
}
