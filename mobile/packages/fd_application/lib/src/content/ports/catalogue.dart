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

final class ProblemCopy {
  ProblemCopy({
    required this.problemId,
    required this.nameKey,
    required List<String> typicalSignsKeys,
    required List<LookAlike> lookAlikes,
  }) : typicalSignsKeys = List.unmodifiable(typicalSignsKeys),
       lookAlikes = List.unmodifiable(lookAlikes);

  final String problemId;
  final String nameKey;
  final List<String> typicalSignsKeys;

  // "What I ruled out, and why" (PRD §10.7).
  final List<LookAlike> lookAlikes;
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

  CopyLine? line(String key) => _lines[key];

  ProblemCopy? problem(String problemId) => _problems[problemId];
}

abstract interface class Catalogue {
  // The pack a new case opens with.
  String get activeVersion;

  // Null when that pack version is not installed on this device.
  Future<PackCopy?> forVersion(String contentVersion);
}
