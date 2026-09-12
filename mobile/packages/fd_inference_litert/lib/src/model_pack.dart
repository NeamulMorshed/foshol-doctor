import 'dart:convert';
import 'dart:typed_data';

import 'package:crypto/crypto.dart' show sha256;
import 'package:fd_domain/fd_domain.dart';

/// Why [loadModelPack] refused to use a model pack. These are device-state
/// outcomes — a pack that failed to sync completely, was tampered with, or
/// isn't cleared for production — not build defects. Compare with `==`.
sealed class ModelPackRefusal {
  const ModelPackRefusal();
}

/// A required file is absent from the pack.
final class MissingFile extends ModelPackRefusal {
  const MissingFile(this.name);

  final String name;

  @override
  bool operator ==(Object other) => other is MissingFile && other.name == name;

  @override
  int get hashCode => name.hashCode;

  @override
  String toString() => 'MissingFile($name)';
}

/// The model file's sha256 (or size) doesn't match `model.lock`.
final class HashMismatch extends ModelPackRefusal {
  const HashMismatch(this.expected, this.actual);

  final String expected;
  final String actual;

  @override
  bool operator ==(Object other) =>
      other is HashMismatch &&
      other.expected == expected &&
      other.actual == actual;

  @override
  int get hashCode => Object.hash(expected, actual);

  @override
  String toString() => 'HashMismatch(expected: $expected, actual: $actual)';
}

/// The content pack has problem IDs the model has no label for.
final class LabelsMissingProblems extends ModelPackRefusal {
  const LabelsMissingProblems(this.problemIds);

  final Set<String> problemIds;

  @override
  bool operator ==(Object other) =>
      other is LabelsMissingProblems &&
      other.problemIds.length == problemIds.length &&
      other.problemIds.containsAll(problemIds);

  @override
  int get hashCode => problemIds.fold(0, (hash, id) => hash ^ id.hashCode);

  @override
  String toString() => 'LabelsMissingProblems($problemIds)';
}

/// `eval_report.json` says `gated: false` and the caller didn't allow that
/// (production never runs an ungated model).
final class Ungated extends ModelPackRefusal {
  const Ungated();

  @override
  bool operator ==(Object other) => other is Ungated;

  @override
  int get hashCode => (Ungated).hashCode;

  @override
  String toString() => 'Ungated()';
}

/// The outcome of [loadModelPack]: either a usable pack, or a refusal.
sealed class ModelPackResult {
  const ModelPackResult();
}

/// A model pack that passed every check and is ready to install/use.
final class LoadedModelPack extends ModelPackResult {
  const LoadedModelPack({
    required this.modelVersion,
    required this.labels,
    required this.calibration,
    required this.modelBytes,
    required this.extraLabels,
  });

  final String modelVersion;
  final List<String> labels;
  final Calibration calibration;
  final Uint8List modelBytes;

  /// Labels the model can predict that the content pack has nothing to show
  /// for (M6) — e.g. `{leaf_blast}` when content hasn't caught up yet.
  final Set<String> extraLabels;
}

/// A model pack that failed a check; see [reason].
final class RefusedModelPack extends ModelPackResult {
  const RefusedModelPack(this.reason);

  final ModelPackRefusal reason;
}

/// Reads and validates a model pack through [read], which resolves to `null`
/// when the named file is absent. This function never touches `dart:io` or
/// an `AssetBundle` itself — callers supply `read`, which keeps this
/// testable in memory (Task 4's bootstrap backs it with an `AssetBundle`).
///
/// [contentProblemIds] are the problem IDs the content pack currently has
/// material for; the model must have a label for each of them, or the pack
/// is refused. [allowUngated] lets a build accept a pack whose
/// `eval_report.json` says `gated: false` (never `true` in `prod` — that's
/// how the caller enforces the production gate).
///
/// Checks run in a fixed order, not a cheapest-first one: the four small
/// JSON files' presence, then the gate flag, then the model file's
/// presence, then its hash, then the content pack's problem IDs against
/// the model's labels. The order is fixed, so a pack with one fault always
/// gives the same refusal; the tests cover each single fault, not
/// combinations of faults.
///
/// Malformed JSON, or a required field missing (or wrongly typed) in an
/// otherwise-present file, always throws [FormatException] — never a
/// refusal — regardless of which field or file it is, and regardless of
/// whether the model file itself happens to be present on this device.
/// That's a build defect (a bad pack was shipped), not a device state this
/// function is designed to handle: every required field is validated right
/// after its file is decoded, before any refusal (`Ungated`, `MissingFile`
/// for the model file, `HashMismatch`) is decided, so the same defect
/// reads the same way everywhere. Task 4's bootstrap catches
/// [FormatException] and falls back to the placeholder model.
Future<ModelPackResult> loadModelPack({
  required Future<Uint8List?> Function(String name) read,
  required Set<String> contentProblemIds,
  required bool allowUngated,
}) async {
  final lockBytes = await read('model.lock');
  if (lockBytes == null) {
    return const RefusedModelPack(MissingFile('model.lock'));
  }

  final evalBytes = await read('eval_report.json');
  if (evalBytes == null) {
    return const RefusedModelPack(MissingFile('eval_report.json'));
  }

  final labelsBytes = await read('labels.json');
  if (labelsBytes == null) {
    return const RefusedModelPack(MissingFile('labels.json'));
  }

  final calibrationBytes = await read('calibration.json');
  if (calibrationBytes == null) {
    return const RefusedModelPack(MissingFile('calibration.json'));
  }

  final lock = _decodeObject(lockBytes, 'model.lock');
  final evalReport = _decodeObject(evalBytes, 'eval_report.json');
  final labels = _decodeLabels(labelsBytes);
  final calibration = _decodeCalibration(calibrationBytes);

  // Every required field, from every file, is validated now — before any
  // refusal is decided — so a pack defect never depends on device state
  // (fix round 1, finding 2).
  final modelFileName = lock['file'];
  if (modelFileName is! String) {
    throw const FormatException('model.lock: "file" must be a string');
  }
  final expectedSha256 = lock['sha256'];
  if (expectedSha256 is! String) {
    throw const FormatException('model.lock: "sha256" must be a string');
  }
  final expectedSize = lock['size'];
  if (expectedSize is! int) {
    throw const FormatException('model.lock: "size" must be an int');
  }

  final gated = evalReport['gated'];
  if (gated is! bool) {
    throw const FormatException('eval_report.json: "gated" must be a bool');
  }
  final modelVersion = evalReport['model_version'];
  if (modelVersion is! String) {
    throw const FormatException(
      'eval_report.json: "model_version" must be a string',
    );
  }

  if (!gated && !allowUngated) {
    return const RefusedModelPack(Ungated());
  }

  final modelBytes = await read(modelFileName);
  if (modelBytes == null) {
    return RefusedModelPack(MissingFile(modelFileName));
  }

  final actualSha256 = '${sha256.convert(modelBytes)}';
  if (modelBytes.length != expectedSize || actualSha256 != expectedSha256) {
    return RefusedModelPack(HashMismatch(expectedSha256, actualSha256));
  }

  final labelSet = labels.toSet();
  final missingProblems = contentProblemIds.difference(labelSet);
  if (missingProblems.isNotEmpty) {
    return RefusedModelPack(LabelsMissingProblems(missingProblems));
  }

  return LoadedModelPack(
    modelVersion: modelVersion,
    labels: labels,
    calibration: calibration,
    modelBytes: modelBytes,
    extraLabels: labelSet.difference(contentProblemIds),
  );
}

Map<String, Object?> _decodeObject(Uint8List bytes, String fileName) {
  final Object? decoded;
  try {
    decoded = jsonDecode(utf8.decode(bytes));
  } on FormatException catch (error) {
    throw FormatException('$fileName: ${error.message}');
  }
  if (decoded is! Map) {
    throw FormatException('$fileName: expected a JSON object');
  }
  return Map<String, Object?>.from(decoded);
}

// Calibration.fromJson (fd_domain) uses `!` and `as num`/`as Map`, which
// throw TypeError on a missing or wrongly-typed field, and ArgumentError on
// a bad value (e.g. a non-positive temperature). Both are build defects
// here too — this call site is where that conversion to FormatException
// belongs, since fd_domain's own contract isn't specific to model packs.
Calibration _decodeCalibration(Uint8List bytes) {
  final json = _decodeObject(bytes, 'calibration.json');
  try {
    return Calibration.fromJson(json);
  } on TypeError catch (error) {
    throw FormatException('calibration.json: $error');
  } on ArgumentError catch (error) {
    throw FormatException('calibration.json: $error');
  }
}

List<String> _decodeLabels(Uint8List bytes) {
  final Object? decoded;
  try {
    decoded = jsonDecode(utf8.decode(bytes));
  } on FormatException catch (error) {
    throw FormatException('labels.json: ${error.message}');
  }
  if (decoded is! List) {
    throw const FormatException('labels.json: expected a JSON array');
  }
  return [
    for (final label in decoded)
      if (label is String)
        label
      else
        throw const FormatException(
          'labels.json: every label must be a string',
        ),
  ];
}
