import 'dart:convert';

import 'package:fd_application/fd_application.dart';
import 'package:fd_domain/fd_domain.dart';
import 'package:fd_inference/fd_inference.dart';
import 'package:fd_inference_litert/fd_inference_litert.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:sentry_flutter/sentry_flutter.dart';

// The bundled placeholder model pack (phase-1b decision P1b-13). Model v1 replaces it
// in Phase 4, with its calibration shipped in the same pack (plan §4.4).
Future<InstalledModel> loadPlaceholderModel(AssetBundle bundle) async {
  Future<Map<String, Object?>> json(String name) async =>
      jsonDecode(await bundle.loadString('assets/models/placeholder/$name'))
          as Map<String, Object?>;
  return InstalledModel(
    model: PlaceholderModel.fromJson(await json('model.json')),
    calibration: Calibration.fromJson(await json('calibration.json')),
  );
}

const _riceModelId = 'rice-v0.1.0';
const _riceAssetRoot = 'assets/models/rice-v0.1.0';

/// Returned by [chooseModel] to mean "run the scripted placeholder". Not a
/// real model version — [chooseModel] is pure and never sees the
/// placeholder's actual version, so [loadModels] resolves this sentinel to
/// whichever version [loadPlaceholderModel] installs.
const placeholderChoice = 'placeholder';

/// The model bootstrap picked for this run, and why — when that wasn't just
/// the flavor's plain default (plan §S1-4).
final class ModelChoice {
  const ModelChoice({required this.activeVersion, this.fallbackReason});

  /// Either the rice pack's `modelVersion`, or [placeholderChoice].
  final String activeVersion;

  /// Set when the choice wasn't simply "prod" or "an unforced flavor
  /// default": an unrecognised `FASOL_MODEL`, or a rice pack that refused to
  /// load. Null when nothing unusual happened.
  final String? fallbackReason;
}

/// Picks between the Stage 1 rice model and the scripted placeholder. Pure —
/// [rice] is already loaded (or refused) before this runs — so it's trivially
/// unit-tested without touching an [AssetBundle].
///
/// `prod` always chooses the placeholder (a build defect here would mean an
/// ungated model in production, which the loader's own `allowUngated` gate
/// already refuses; this is the second, independent guard). `dev` and
/// `staging` run the rice model once its pack loads.
ModelChoice chooseModel({
  required String flavor,
  required String override,
  required ModelPackResult rice,
}) {
  String? overrideReason;
  var effectiveOverride = override;
  if (override != '' && override != placeholderChoice) {
    overrideReason =
        'unknown FASOL_MODEL "$override": using the $flavor default';
    effectiveOverride = '';
  }

  if (effectiveOverride == placeholderChoice) {
    return ModelChoice(
      activeVersion: placeholderChoice,
      fallbackReason: overrideReason,
    );
  }

  if (flavor == 'prod') {
    return ModelChoice(
      activeVersion: placeholderChoice,
      fallbackReason: overrideReason,
    );
  }

  return switch (rice) {
    LoadedModelPack(:final modelVersion) => ModelChoice(
      activeVersion: modelVersion,
      fallbackReason: overrideReason,
    ),
    RefusedModelPack(:final reason) => ModelChoice(
      activeVersion: placeholderChoice,
      fallbackReason:
          overrideReason ??
          '$_riceModelId refused: ${_describeRefusal(reason)}',
    ),
  };
}

String _describeRefusal(ModelPackRefusal reason) => switch (reason) {
  MissingFile(:final name) => 'missing $name',
  HashMismatch() => 'model.tflite does not match model.lock',
  LabelsMissingProblems(:final problemIds) =>
    'no label for: ${(problemIds.toList()..sort()).join(', ')}',
  Ungated() => 'not gated for production',
};

Future<Uint8List?> _readRiceAsset(AssetBundle bundle, String name) async {
  try {
    final data = await bundle.load('$_riceAssetRoot/$name');
    return data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes);
  } catch (_) {
    // Flutter throws (rather than resolving to null) when the asset is
    // absent — CI never bundles the gitignored model.tflite (Task 4
    // controller ruling 2).
    return null;
  }
}

/// Sends a fallback reason to Sentry (as a warning) and to the console.
/// [loadModels]'s default for its `report` parameter — overridden in tests
/// to observe what would have been reported, without a real Sentry client
/// (Task 4 fix round 1, item 2b).
void _reportFallback(String reason) {
  Sentry.captureMessage(reason, level: SentryLevel.warning);
  debugPrint(reason);
}

/// Builds the registry bootstrap installs. The placeholder is always there;
/// the Stage 1 rice model joins it whenever its pack loads in `dev`/`staging`
/// — installed even when it isn't the *active* model (an unrecognised
/// `FASOL_MODEL=placeholder` override, say), because a case already open on
/// `rice-v0.1.0` must still resolve it (amendment-05 M10; Task 4 fix round 1,
/// item 1). A case keeps using the model version it opened with, so both
/// stay installed rather than one replacing the other.
///
/// Never throws: any problem loading the rice pack — a refusal, or any
/// throwable at all, since `Calibration.fromJson` can throw more than
/// [FormatException] — falls back to the placeholder, so a bad pack never
/// stops the app from starting (Task 4 controller ruling 6).
Future<ModelRegistry> loadModels(
  AssetBundle bundle, {
  required Set<String> contentProblemIds,
  required String flavor,
  required String override,
  required bool allowUngated,
  void Function(String reason) report = _reportFallback,
}) async {
  final placeholder = await loadPlaceholderModel(bundle);

  ModelPackResult? rice;
  String? loadFailureReason;
  try {
    rice = await loadModelPack(
      read: (name) => _readRiceAsset(bundle, name),
      contentProblemIds: contentProblemIds,
      allowUngated: allowUngated,
    );
  } catch (e, st) {
    loadFailureReason = '$_riceModelId failed to load: $e';
    // Ruling 6: this catches more than FormatException, so it's an
    // unexpected throwable — the stack trace is the only diagnostic for it,
    // and `report`'s own reason string never carries one.
    debugPrint('$loadFailureReason\n$st');
  }

  final choice = rice != null
      ? chooseModel(flavor: flavor, override: override, rice: rice)
      : ModelChoice(
          activeVersion: placeholderChoice,
          fallbackReason: loadFailureReason,
        );

  final installed = <String, InstalledModel>{
    placeholder.model.modelVersion: placeholder,
  };

  // Installed whenever it loaded, regardless of which model is active: a
  // case opened earlier on rice-v0.1.0 must still resolve it even on a run
  // where the placeholder is the new active model.
  if (rice case LoadedModelPack loaded) {
    installed[loaded.modelVersion] = InstalledModel(
      model: LiteRtDiagnosisModel(
        modelVersion: loaded.modelVersion,
        labels: loaded.labels,
        openRunner: () => LiteRtRunner.fromBytes(loaded.modelBytes),
        downscaler: const NativeDownscaler(),
      ),
      calibration: loaded.calibration,
    );
  }

  final active = choice.activeVersion == placeholderChoice
      ? placeholder.model.modelVersion
      : choice.activeVersion;

  if (choice.fallbackReason case final reason?) {
    report(reason);
  }
  // Labels the model knows that the content pack has nothing to show for yet
  // (amendment-05 M6) — answered "not sure, ask a person", not a failure, so
  // this is a plain debugPrint, never routed through `report` (no Sentry).
  if (rice case LoadedModelPack(
    extraLabels: final extra,
  ) when extra.isNotEmpty) {
    debugPrint(
      '$_riceModelId has labels with no content yet: ${extra.join(', ')}',
    );
  }

  return VersionedModelRegistry(active: active, installed: installed);
}
