import 'package:fd_application/fd_application.dart';
import 'package:fd_domain/fd_domain.dart';
import 'package:fd_ui_kit/fd_ui_kit.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../src/app/pack_photo.dart';
import '../../../src/app/providers.dart';
import '../../../src/app/router.dart';
import '../../../src/app/ui_keys.dart';
import 'gallery_marks.dart';

// The second tab (amendment-04): the pack's disease photos, one at a time. The farmer
// marks the ones that look like their crop; three marks open the disease they point
// to. Opens no case and writes no event (P2a-5).
class GalleryScreen extends ConsumerStatefulWidget {
  const GalleryScreen({super.key});

  @override
  ConsumerState<GalleryScreen> createState() => _GalleryScreenState();
}

class _GalleryScreenState extends ConsumerState<GalleryScreen> {
  var _index = 0;

  void _toggle(GalleryPhoto photo, List<GalleryPhoto> gallery) {
    final notifier = ref.read(galleryMarksProvider.notifier);
    final before = _verdict(
      _countedMarks(ref.read(galleryMarksProvider), gallery),
      gallery,
    );
    notifier.toggle(photo.key);
    final after = _verdict(
      _countedMarks(ref.read(galleryMarksProvider), gallery),
      gallery,
    );
    // Say so the moment the third mark opens View Disease.
    if (before is GalleryNeedsMarks && after is! GalleryNeedsMarks) {
      SpokenScope.of(context).play(const [UiKeys.galleryReady]);
    }
  }

  void _startOver() {
    ref.read(galleryMarksProvider.notifier).clear();
    setState(() => _index = 0);
  }

  void _viewDisease(GalleryVerdict verdict) {
    switch (verdict) {
      case GalleryNeedsMarks():
        return;
      case GalleryPointsTo(:final problemId):
        context.push(Routes.disease(problemId));
      case GalleryTie(:final problemIds):
        context.push(Routes.which, extra: problemIds);
    }
  }

  @override
  Widget build(BuildContext context) {
    final gallery = ref.watch(activeCopyProvider).gallery;
    if (gallery.isEmpty) {
      return const SpokenScreen(
        lines: [UiKeys.galleryEmpty],
        body: FasolCard(
          tone: CardTone.alt,
          icon: Icons.photo_library_outlined,
          speak: [UiKeys.galleryEmpty],
          child: SpokenText(UiKeys.galleryEmpty, speakOnTap: true),
        ),
      );
    }
    final index = _index < gallery.length ? _index : 0;
    final photo = gallery[index];
    final marks = ref.watch(galleryMarksProvider);
    final marked = marks.contains(photo.key);
    // Only marks on photos still in the active gallery count toward the circles and
    // the verdict, so the two can never disagree (review fix round 1).
    final counted = _countedMarks(marks, gallery);
    final verdict = _verdict(counted, gallery);
    final ready = verdict is! GalleryNeedsMarks;
    return SpokenScreen(
      lines: const [UiKeys.galleryIntro],
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: Stack(
              children: [
                PackPhotoFrame(photo.imageUri, key: const Key('gallery-photo')),
                if (marked)
                  const PositionedDirectional(
                    top: 12,
                    end: 12,
                    child: _MarkedBadge(),
                  ),
              ],
            ),
          ),
          const SizedBox(height: FasolSize.gap),
          Row(
            spacing: FasolSize.gap,
            children: [
              Expanded(
                child: BigButton(
                  key: const Key('gallery-previous'),
                  textKey: UiKeys.galleryPrevious,
                  icon: Icons.chevron_left,
                  primary: false,
                  onPressed: index == 0
                      ? null
                      : () => setState(() => _index = index - 1),
                ),
              ),
              Expanded(
                child: BigButton(
                  key: const Key('gallery-next'),
                  textKey: UiKeys.galleryNext,
                  icon: Icons.chevron_right,
                  primary: false,
                  onPressed: index == gallery.length - 1
                      ? null
                      : () => setState(() => _index = index + 1),
                ),
              ),
            ],
          ),
          const SizedBox(height: FasolSize.gap),
          BigButton(
            key: const Key('gallery-mark'),
            textKey: marked ? UiKeys.galleryUnmatch : UiKeys.galleryMatch,
            icon: marked
                ? Icons.remove_circle_outline
                : Icons.check_circle_outline,
            primary: !marked,
            onPressed: () => _toggle(photo, gallery),
          ),
          const SizedBox(height: FasolSize.gap),
          _MarkCount(
            marks: counted.length,
            ready: ready,
            onStartOver: counted.isEmpty ? null : _startOver,
          ),
          const SizedBox(height: FasolSize.gap),
          BigButton(
            key: const Key('view-disease'),
            textKey: UiKeys.galleryViewDisease,
            icon: Icons.visibility_outlined,
            onPressed: ready ? () => _viewDisease(verdict) : null,
          ),
        ],
      ),
    );
  }
}

// Marks whose photo is still in the active gallery, in marking order. A stale mark
// (its photo dropped from the current pack) counts toward neither the circles nor the
// verdict (review fix round 1).
List<String> _countedMarks(List<String> marks, List<GalleryPhoto> gallery) {
  final inGallery = {for (final p in gallery) p.key};
  return [
    for (final key in marks)
      if (inGallery.contains(key)) key,
  ];
}

GalleryVerdict _verdict(List<String> counted, List<GalleryPhoto> gallery) {
  final problemOf = {for (final p in gallery) p.key: p.problemId};
  return GalleryMatch.decide([
    for (final key in counted)
      if (problemOf[key] case final problemId?) problemId,
  ]);
}

// Three circles fill as photos are marked, beside the words for where the farmer is:
// a picture of progress, not a count to read.
class _MarkCount extends StatelessWidget {
  const _MarkCount({
    required this.marks,
    required this.ready,
    required this.onStartOver,
  });

  final int marks;
  final bool ready;
  final VoidCallback? onStartOver;

  @override
  Widget build(BuildContext context) {
    final c = FasolColors.of(context);
    final startOver = onStartOver;
    return Row(
      children: [
        for (var i = 0; i < GalleryMatch.marksNeeded; i++)
          Padding(
            padding: const EdgeInsetsDirectional.only(end: 4),
            child: Icon(
              i < marks ? Icons.check_circle : Icons.radio_button_unchecked,
              key: Key('mark-slot-$i'),
              color: i < marks ? c.accentStrong : c.inkSoft,
              size: 28,
            ),
          ),
        const SizedBox(width: 8),
        Expanded(
          child: SpokenText(
            ready ? UiKeys.galleryReady : UiKeys.galleryNeedThree,
            speakOnTap: true,
          ),
        ),
        if (startOver != null)
          TextButton(
            key: const Key('gallery-start-over'),
            style: TextButton.styleFrom(
              minimumSize: const Size(FasolSize.tap, FasolSize.tap),
            ),
            onPressed: startOver,
            child: const SpokenText(UiKeys.galleryStartOver),
          ),
      ],
    );
  }
}

class _MarkedBadge extends StatelessWidget {
  const _MarkedBadge();

  @override
  Widget build(BuildContext context) {
    final c = FasolColors.of(context);
    return DecoratedBox(
      key: const Key('gallery-marked-badge'),
      decoration: BoxDecoration(color: c.accentStrong, shape: BoxShape.circle),
      child: Padding(
        padding: const EdgeInsets.all(6),
        child: Icon(Icons.check, color: c.onAccent, size: 28),
      ),
    );
  }
}
