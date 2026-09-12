import 'package:flutter_riverpod/flutter_riverpod.dart';

// The photos the farmer marked, by key, in the order they were marked. In memory only:
// nothing to keep or sync (phase-2a decision P2a-10). "Start over" or a restart
// clears it.
final galleryMarksProvider = NotifierProvider<GalleryMarks, List<String>>(
  GalleryMarks.new,
);

class GalleryMarks extends Notifier<List<String>> {
  @override
  List<String> build() => const [];

  void toggle(String photoKey) => state = state.contains(photoKey)
      ? [
          for (final key in state)
            if (key != photoKey) key,
        ]
      : [...state, photoKey];

  void clear() => state = const [];
}
