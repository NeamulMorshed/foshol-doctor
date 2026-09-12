// Copy for screens: text, audio and the pack's presentation data. Presentation only:
// no use case reads it (amendment-01 rev 2 §3.3). Keyed by version, so a case's screens
// read the pack the case opened with (plan §3.2).
final class CopyLine {
  const CopyLine({
    required this.key,
    required this.text,
    this.audioUri,
    this.placeholderAudio = false,
  });

  final String key;
  final String text;

  // The recorded clip, when the pack ships one: an asset: or file: URI.
  final Uri? audioUri;

  // The pack marks this key's audio as a TTS placeholder (dev and staging only).
  final bool placeholderAudio;
}

final class LookAlike {
  const LookAlike({required this.problemId, required this.whyKey});

  final String problemId;
  final String whyKey;
}

// One Gallery photo (amendment-04 G2). It shows exactly one problem.
final class GalleryPhoto {
  const GalleryPhoto({
    required this.key,
    required this.problemId,
    required this.imageUri,
    required this.credit,
  });

  final String key;
  final String problemId;

  // An asset: or file: URI, like CopyLine.audioUri.
  final Uri imageUri;

  // Who took it, and its licence (the pack's images.lock).
  final String credit;
}

final class ProblemCopy {
  ProblemCopy({
    required this.problemId,
    required this.nameKey,
    required List<String> typicalSignsKeys,
    required List<LookAlike> lookAlikes,
    this.descriptionKey,
    List<GalleryPhoto> photos = const [],
  }) : typicalSignsKeys = List.unmodifiable(typicalSignsKeys),
       lookAlikes = List.unmodifiable(lookAlikes),
       photos = List.unmodifiable(photos);

  final String problemId;
  final String nameKey;
  final List<String> typicalSignsKeys;

  // "What I ruled out, and why" (PRD §10.7).
  final List<LookAlike> lookAlikes;

  // The disease details page's paragraph (amendment-04 §2.4). Null in older packs.
  final String? descriptionKey;

  // This problem's Gallery photos, in the pack's order.
  final List<GalleryPhoto> photos;
}

// A district, upazila or union. Union-level location only (PRD §20).
final class Place {
  Place({
    required this.id,
    required this.nameKey,
    List<Place> children = const [],
  }) : children = List.unmodifiable(children);

  final String id;
  final String nameKey;
  final List<Place> children;
}

final class PackCopy {
  PackCopy({
    required this.contentVersion,
    required this.language,
    required this.callCentre,
    required List<Place> districts,
    required Map<String, CopyLine> lines,
    required Map<String, ProblemCopy> problems,
  }) : districts = List.unmodifiable(districts),
       _lines = Map.unmodifiable(lines),
       _problems = Map.unmodifiable(problems);

  final String contentVersion;
  final String language;
  final String? callCentre;
  final List<Place> districts;
  final Map<String, CopyLine> _lines;
  final Map<String, ProblemCopy> _problems;

  // Every problem's photos, one from each problem in turn, so neighbouring photos show
  // different problems (phase-2a decision P2a-9). The same order every time.
  late final List<GalleryPhoto> gallery = _takeTurns([
    for (final problem in _problems.values) problem.photos,
  ]);

  CopyLine? line(String key) => _lines[key];

  ProblemCopy? problem(String problemId) => _problems[problemId];

  static List<GalleryPhoto> _takeTurns(List<List<GalleryPhoto>> lists) {
    final longest = lists.fold(
      0,
      (most, list) => list.length > most ? list.length : most,
    );
    return List.unmodifiable([
      for (var i = 0; i < longest; i++)
        for (final list in lists)
          if (i < list.length) list[i],
    ]);
  }

  // Every problem ID this pack has content for (Task 4 controller ruling 1):
  // the model must have a label for each of these, or its pack is refused.
  Set<String> get problemIds => _problems.keys.toSet();
}

abstract interface class Catalogue {
  // The pack a new case opens with.
  String get activeVersion;

  // Null when that pack version is not installed on this device.
  Future<PackCopy?> forVersion(String contentVersion);
}
