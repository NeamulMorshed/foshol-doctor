import 'dart:math' as math;

import '../list_equality.dart';

// Which disease the farmer's marked Gallery photos point to (amendment-04 G3, phase-2a
// decision P2a-4). Each photo shows one problem; the problem with the most marks wins,
// and a tie goes back to the farmer. Not a diagnosis: no case, no band (P2a-5).
sealed class GalleryVerdict {
  const GalleryVerdict();
}

final class GalleryNeedsMarks extends GalleryVerdict {
  const GalleryNeedsMarks(this.missing);

  final int missing;

  @override
  bool operator ==(Object other) =>
      other is GalleryNeedsMarks && other.missing == missing;

  @override
  int get hashCode => missing.hashCode;

  @override
  String toString() => 'GalleryNeedsMarks($missing)';
}

final class GalleryPointsTo extends GalleryVerdict {
  const GalleryPointsTo(this.problemId);

  final String problemId;

  @override
  bool operator ==(Object other) =>
      other is GalleryPointsTo && other.problemId == problemId;

  @override
  int get hashCode => problemId.hashCode;

  @override
  String toString() => 'GalleryPointsTo($problemId)';
}

// Two or more problems share the most marks, in the order each was first marked.
final class GalleryTie extends GalleryVerdict {
  GalleryTie(List<String> problemIds)
    : problemIds = List.unmodifiable(problemIds);

  final List<String> problemIds;

  @override
  bool operator ==(Object other) =>
      other is GalleryTie && listEquals(other.problemIds, problemIds);

  @override
  int get hashCode => Object.hashAll(problemIds);

  @override
  String toString() => 'GalleryTie($problemIds)';
}

abstract final class GalleryMatch {
  static const marksNeeded = 3;

  // [marked] holds each marked photo's problem id, in the order they were marked.
  static GalleryVerdict decide(List<String> marked) {
    if (marked.length < marksNeeded) {
      return GalleryNeedsMarks(marksNeeded - marked.length);
    }
    // A map keeps insertion order, so ties come out first-marked first.
    final counts = <String, int>{};
    for (final problemId in marked) {
      counts[problemId] = (counts[problemId] ?? 0) + 1;
    }
    final most = counts.values.reduce(math.max);
    final top = [
      for (final MapEntry(:key, :value) in counts.entries)
        if (value == most) key,
    ];
    return top.length == 1 ? GalleryPointsTo(top.single) : GalleryTie(top);
  }
}
