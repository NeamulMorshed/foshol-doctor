# Model Stage 1 — The rice model on the phone: Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** In `dev` and `staging`, a photo is scored by the ML team's Stage 1 rice model, on the phone, offline, instead of the scripted placeholder. `prod` keeps the placeholder until the ML gate passes. Nothing above the `DiagnosisModel` port changes.

**Status:** approved by the owner, 2026-09-12, together with `amendment-05-stage1-model.md` ("Approve, run all 5 tasks"; one commit per task, no push). Executed subagent-driven. Runs in parallel with Phase 2a on `feat/model-litert` (worktree `.worktrees/model-litert`, from `main` at `039063e`).

**Architecture:** A new adapter package, `fd_inference_litert`, implements `DiagnosisModel`. It downscales the photo, builds a normalised NHWC tensor, runs an FP16 TFLite model on a LiteRT `IsolateInterpreter` (XNNPACK, no NNAPI), applies softmax, and returns `ModelScores` keyed by the pack's labels. A model-pack loader checks the pack's files, hash, labels and gate flag. A registry keyed by version holds both the placeholder and `rice-v0.1.0`. `farmer_app`'s bootstrap chooses the active model from the flavor. `ml/` holds the Python tooling that recovers, converts and packs the model; the 8.45 MB `.tflite` stays out of git and is rebuilt byte-for-byte from `raw/fasol_doctor_stage1.zip`.

**Tech Stack:** Flutter 3.41.7 / Dart 3.11.5 (fvm). New Dart dependencies: `flutter_litert` 3.8.0 (Phase 0's pick, `spikes/RESULTS.md`), `image` 4.8.0; `flutter_image_compress` 2.5.1 and `crypto` ^3.0.7 are already in the workspace. New Python project `ml/` (uv, Python 3.12): numpy 2.1.3 and pillow as base dependencies; an optional `convert` extra with onnx 1.22.0, onnxruntime 1.30.0, onnx2tf 1.28.8, tensorflow 2.19.1, tf_keras, onnx_graphsurgeon, sng4onnx, psutil, ai-edge-litert 2.2.0. CI installs the base only.

**Spec:**
- `amendment-05-stage1-model.md` (decisions M1–M11, findings F1–F7).
- `raw/onnx-integration-brief.md`: the input, preprocessing and output spec. Not its code, which is for the other build.
- `plan.md` §2 (packages), §3.2 (pinning, `DecisionPolicy`), §4.1 (inference contract), §4.4 (model pack), §7 (ML track), §11 S2 and S3.
- ADR-0002, ADR-0004, ADR-0006, ADR-0010.

## Where things stand (2026-09-12)

| Item | State | Effect on this plan |
|---|---|---|
| `DiagnosisModel`, `ModelRegistry`, `InstalledModel` | ports in `fd_application/lib/src/diagnosis/ports/` | implemented, not changed |
| `PlaceholderModel`, `StaticModelRegistry` | `fd_inference`; bootstrap loads `assets/models/placeholder/` | the placeholder stays; the registry is replaced in bootstrap |
| `DecisionPolicy` | `fd_domain`; takes `log p`, then a temperature softmax | the adapter emits probabilities |
| Result screens | a top problem with no content → `NotSureView` | `leaf_blast` is answered "not sure, ask a person" |
| `tool/check_layers.dart` | already lists `fd_inference_litert` as an adapter | no rule change |
| Large-file guard | pre-commit refuses files over 1 MB | the `.tflite` and the zip stay out of git |
| Model delivery | a truncated zip; ONNX and `classes.json` recovered, CRC-checked | O1 asks for a complete copy |
| Conversion spike | FP16: 8.45 MB, 9/9 agreement, max difference 0.014; reproducible (sha256 `a0410ab4…eb7a9`) | Task 1 turns the spike into tooling |
| Phase 2a | executing in another terminal (`feat/phase-2a`, Task 1 committed) | no shared files except `farmer_app/pubspec.yaml` and `mobile/pubspec.lock` |

## Global Constraints

Inherited from `plan.md`, `phase-1b-plan.md`, amendment-03 and amendment-05. The ones this plan touches:
- **Offline-first.** Inference never touches the network. Nothing downloads a model in this plan.
- **Nothing above the port changes:** contracts, `DecisionPolicy`, use cases, result screens and their spoken order.
- **`prod` never runs an ungated model.** The loader refuses `gated: false` in `prod`, and bootstrap falls back to the placeholder.
- **Labels come from the pack**, never typed in code (F2).
- **No file over 1 MB in git.** `model.tflite`, the zip and `best.pt` never get staged.
- **Hands off Phase 2a's files:** no edits to `content/`, `contracts/`, `status.yaml` or `Project_Status.md` on this branch (M11).
- **Vault rules:** Claude never auto-commits. Each "Commit" step is run by an engineer, or by Claude only after explicit approval in that session.
- **Commits:** Conventional Commits; scopes `ml`, `inference`, `app`, `infra` (the `pr-title` job's list).

## Decisions this plan makes

All are in amendment-05 §6: M1 LiteRT, M2 FP16, M3 `rice-v0.1.0`, M4 flavors, M5 out of git, M6 labels, M7 calibration, M8 preprocessing, M9 isolate, M10 registry, M11 file ownership. This plan adds:

| # | Decision |
|---|---|
| S1-1 | Parity fixtures are **synthetic** JPEGs, generated from a fixed seed by `fasol-ml reference`, not the Phase 2a web photos. There are no licences to carry, and they don't depend on Phase 2a merging. |
| S1-2 | The model's logic is unit-tested through a `TensorRunner` seam with a fake. The real LiteRT runner is tested in `integration_test` on the emulator, because host `flutter test` doesn't bundle plugin native libraries. |
| S1-3 | Two downscalers behind one interface: `ImageDownscaler` (pure Dart, `package:image`) and `NativeDownscaler` (`flutter_image_compress`, then `package:image` on the small image). The app uses the native one; the on-device parity test must pass with it. |
| S1-4 | When the model can't load, the app still starts, on the placeholder, and reports the reason once (Sentry message when a DSN is set; `debugPrint` otherwise). `Telemetry` isn't widened for this. |
| S1-5 | CI gets an `ml` job with the base dependencies only: `ruff` and `pytest` for recovery, packing and preprocessing. Conversion, which needs TensorFlow, runs on an engineer's machine. |

## File Structure

```
ml/                                                    # T1 (new uv project)
  pyproject.toml  uv.lock  README.md
  src/fasol_ml/{__init__,cli,recover,convert,reference,parity,pack}.py
  tests/{test_recover,test_pack,test_reference}.py
mobile/apps/farmer_app/assets/models/rice-v0.1.0/      # T1
  labels.json  calibration.json  eval_report.json  model.lock      (committed)
  model.tflite                                                     (gitignored, built by fasol-ml install)
mobile/packages/fd_inference_litert/                   # T2, T3 (new)
  pubspec.yaml  analysis_options.yaml  README.md
  lib/fd_inference_litert.dart
  lib/src/{rgb_image,downscaler,native_downscaler,nhwc_tensor,softmax,
           tensor_runner,litert_runner,litert_diagnosis_model,model_pack}.dart
  test/{nhwc_tensor,softmax,image_downscaler,litert_diagnosis_model,model_pack}_test.dart
  test/fixtures/{synthetic-1..3.jpg, reference.json}
mobile/packages/fd_inference/lib/src/versioned_model_registry.dart          # T3
mobile/packages/fd_inference/test/versioned_model_registry_test.dart        # T3
mobile/apps/farmer_app/lib/bootstrap/{model_pack,bootstrap,config}.dart     # T4 (modify)
mobile/apps/farmer_app/test/model_choice_test.dart                          # T4
mobile/apps/farmer_app/integration_test/model_litert_test.dart              # T5
mobile/pubspec.yaml  mobile/pubspec.lock  mobile/apps/farmer_app/pubspec.yaml   # T2, T4
.gitignore  .github/workflows/ci.yml                                        # T1
decisions/0002, 0004, 0006 (as-built notes)                                 # T5
```

## Task order and parallelism

```
T1 ml tooling + pack files ─────────────┐
T2 fd_inference_litert: tensor + model ─┼─▶ T3 pack loader + registry ─▶ T4 bootstrap ─▶ T5 device check + docs
```

T1 and T2 share no files and can run at the same time. T3 needs T2's package and T1's pack files. T4 needs T3. T5 needs everything.

---

### Task 1: `ml/` — recover, convert and pack the model

`fasol-ml` turns the delivered zip into the app's model pack, reproducibly. It recovers entries from a truncated zip, converts ONNX to FP16 TFLite with onnx2tf (supplying its sample data), writes the pack's JSON files, and checks the built model against `model.lock`.

**Files:**
- Create: `ml/pyproject.toml`, `ml/uv.lock`, `ml/README.md`, `ml/src/fasol_ml/{__init__,cli,recover,convert,reference,parity,pack}.py`, `ml/tests/{test_recover,test_pack,test_reference}.py`, `mobile/apps/farmer_app/assets/models/rice-v0.1.0/{labels,calibration,eval_report}.json`, `…/model.lock`
- Modify: `.gitignore` (add `raw/*.zip`, `mobile/apps/farmer_app/assets/models/*/model.tflite`, `ml/.work/`), `.github/workflows/ci.yml` (`changes` filter `ml/**`, new `ml` job, `ci-ok` needs it)

**Interfaces (CLI):**
- `fasol-ml recover <zip> --dest <dir>` → the complete entries, each CRC-32 checked; a truncated entry is reported and skipped.
- `fasol-ml convert <onnx> --variant float16 --dest <file>`
- `fasol-ml pack --recovered <dir> --version rice-v0.1.0 --model <tflite> --dest <assets dir>` → `labels.json`, `calibration.json`, `eval_report.json`, `model.lock`
- `fasol-ml install <zip> --dest <assets dir>` → recover, convert, check against `model.lock`, place `model.tflite`. Exits non-zero on any mismatch.
- `fasol-ml reference --dest <fixtures dir>` → 3 synthetic JPEGs (seeded) and `reference.json` (onnxruntime probabilities, M8 preprocessing)
- `fasol-ml parity <assets dir> --photos <dir>` → the §3 table for any photo folder

**Pack file shapes:**

```jsonc
// labels.json — classes.json's order, verbatim
["bacterial_leaf_blight", "brown_spot", "leaf_blast", "tungro", "healthy", "not_rice_leaf"]
// calibration.json — Calibration.fromJson's shape (M7)
{ "temperature": 1.0, "default_floor": 0.6, "bands": { "very_sure": 0.85, "fairly_sure": 0.65 },
  "class_floors": {}, "out_of_scope_id": "not_rice_leaf" }
// eval_report.json
{ "model_version": "rice-v0.1.0", "gated": false, "architecture": "mobilenetv3_large (timm)",
  "source": "ML team Stage 1, 2026-09-12", "metrics": { "macro_f1": 0.9916, "ece": 0.0433, "split": "public held-out" } }
// model.lock
{ "file": "model.tflite", "sha256": "a0410ab4…", "size": 8450000, "variant": "float16",
  "input": [1, 224, 224, 3], "output": [1, 6],
  "source_zip_sha256": "bc56aec9…", "onnx_sha256": "079c2538…",
  "converter": { "onnx2tf": "1.28.8", "tensorflow": "2.19.1" } }
```

(The full hashes and the exact byte size are written by `fasol-ml pack`, not typed.)

- [ ] **Step 1: Write the failing tests** (base dependencies only; no TensorFlow or onnxruntime)
  - `test_recover.py`: build a zip with `zipfile` (two entries), cut off its last 200 bytes; `recover` returns the first entry with its bytes intact, reports the second as truncated, and refuses an entry whose CRC doesn't match.
  - `test_pack.py`: `labels.json` equals the given `classes.json` order (use the delivered order: index 3 is `tungro`, index 5 `not_rice_leaf`); `calibration.json` loads with the fields `Calibration.fromJson` reads; `eval_report.json` has `gated: false`; `verify_lock` raises on a different sha256 or size.
  - `test_reference.py`: `preprocess` on a 2×2 image gives the hand-computed NHWC values (ImageNet mean and std), and the synthetic generator is deterministic for a seed.
- [ ] **Step 2: Run them and watch them fail** — `cd ml && uv run pytest`
- [ ] **Step 3: Implement** `recover.py` (walk local file headers, inflate with `zlib`, check `zlib.crc32`), `pack.py`, `reference.py`'s pure parts, then `convert.py` (the spike's onnx2tf wrapper: replace `download_test_image_data` with the reference photos) and `cli.py`.
- [ ] **Step 4: Tests pass; lint** — `uv run pytest && uv run ruff check . && uv run ruff format --check .`
- [ ] **Step 5: Build the pack**

```bash
cd ml && uv sync --extra convert
uv run fasol-ml install ../raw/fasol_doctor_stage1.zip --dest ../mobile/apps/farmer_app/assets/models/rice-v0.1.0 --write-lock
uv run fasol-ml reference --dest ../mobile/packages/fd_inference_litert/test/fixtures
uv run fasol-ml install ../raw/fasol_doctor_stage1.zip --dest ../mobile/apps/farmer_app/assets/models/rice-v0.1.0
```

Expected: the first run writes `model.lock` with sha256 `a0410ab45e1a2a9c9f0b398a735309ceb1d27baef41f7178c72726edea7eb7a9` (the spike's value). The second run rebuilds and matches the lock. If the hash differs, stop: a converter version drifted.
- [ ] **Step 6: Confirm nothing large is staged** — `scripts/check-large-files.sh` after `git add`; `git status` shows no `.tflite`, zip or `.pt`.
- [ ] **Step 7: Commit** — `feat(ml): recover, convert and pack the Stage 1 rice model`

---

### Task 2: `fd_inference_litert` — the tensor, the runner and the model

**Files:**
- Create: the package skeleton, `lib/src/{rgb_image,downscaler,native_downscaler,nhwc_tensor,softmax,tensor_runner,litert_runner,litert_diagnosis_model}.dart`, `test/{nhwc_tensor,softmax,image_downscaler,litert_diagnosis_model}_test.dart`
- Modify: `mobile/pubspec.yaml` (workspace member), `mobile/pubspec.lock`

**Interfaces:**

```dart
final class RgbImage {                        // row-major RGB bytes, no alpha
  const RgbImage({required this.width, required this.height, required this.rgb});
  final int width, height;
  final Uint8List rgb;
}

abstract interface class Downscaler {         // orientation baked in, stretched to size × size
  Future<RgbImage> load(String jpegPath, {required int size});
}
final class ImageDownscaler implements Downscaler { const ImageDownscaler(); }   // package:image
final class NativeDownscaler implements Downscaler { const NativeDownscaler(); } // flutter_image_compress, then package:image

Float32List nhwcTensor(RgbImage image);       // (v / 255 - mean) / std, ImageNet constants
List<double> softmax(List<double> logits);    // max-subtracted

abstract interface class TensorRunner {
  Future<List<double>> run(Float32List input);
  Future<void> close();
}
final class LiteRtRunner implements TensorRunner {
  static Future<LiteRtRunner> fromBytes(Uint8List model, {int threads = 2}); // IsolateInterpreter, XNNPACK, no NNAPI
}

final class LiteRtDiagnosisModel implements DiagnosisModel {
  LiteRtDiagnosisModel({
    required String modelVersion,
    required List<String> labels,
    required Future<TensorRunner> Function() openRunner,   // lazy: opened on warmUp() or the first score
    required Downscaler downscaler,
    int inputSize = 224,
  });
  Future<void> warmUp();                                    // opens the runner, scores one zero tensor
}
```

- [ ] **Step 1: Write the failing tests**
  - `nhwc_tensor_test`: a 2×2 image of known pixels gives the exact 12 floats, in NHWC order.
  - `softmax_test`: sums to 1 within 1e-9; logits of 1000 and 999 don't overflow; order is kept.
  - `litert_diagnosis_model_test` (with `FakeTensorRunner` returning fixed logits):
    - scores come back keyed by `labels`, with index 3 → `tungro` and 5 → `not_rice_leaf` for the delivered order;
    - `modelVersion` is set on the `ModelScores`, and `latencyMs` is ≥ 0;
    - a runner output whose length isn't `labels.length` throws `StateError`;
    - the runner is opened once across three scores and on `warmUp`.
  - `image_downscaler_test`: a 640×480 JPEG made in the test with EXIF orientation 6 comes back 224×224, with the colour that was at the image's top-left now at the top-right.
- [ ] **Step 2: Run them and watch them fail** — `cd mobile/packages/fd_inference_litert && fvm flutter test`
- [ ] **Step 3: Implement.** `LiteRtRunner` follows `flutter_litert` 3.8.0: `InterpreterOptions()..threads = threads..addDelegate(XNNPackDelegate(...))`, `Interpreter.fromBuffer`, `IsolateInterpreter.create`, `run(input.reshape([1, 224, 224, 3]), output)`.
- [ ] **Step 4: Check whether host tests can load LiteRT.** Write a throwaway test that opens `LiteRtRunner` on the built `model.tflite`. If it loads under `flutter test` on macOS, keep it as `test/litert_runner_test.dart`, tagged `model` and skipped when the file is absent. If not, delete it; T5 covers the runner on the emulator (S1-2). Record which in the package README.
- [ ] **Step 5: Tests, analyze, format, layers**

```bash
cd mobile && fvm flutter pub get && fvm dart format --output=none --set-exit-if-changed .
fvm flutter analyze packages apps tool test && (cd packages/fd_inference_litert && fvm flutter test)
fvm dart run tool/check_layers.dart
```
- [ ] **Step 6: Commit** — `feat(inference): LiteRT diagnosis model behind the DiagnosisModel port`

---

### Task 3: the model-pack loader and a registry keyed by version

**Files:**
- Create: `fd_inference_litert/lib/src/model_pack.dart`, `fd_inference_litert/test/model_pack_test.dart`, `fd_inference/lib/src/versioned_model_registry.dart`, `fd_inference/test/versioned_model_registry_test.dart`
- Modify: both packages' library files (exports)

**Interfaces:**

```dart
sealed class ModelPackRefusal { const ModelPackRefusal(); }
final class MissingFile extends ModelPackRefusal { const MissingFile(this.name); final String name; }
final class HashMismatch extends ModelPackRefusal { const HashMismatch(this.expected, this.actual); final String expected, actual; }
final class LabelsMissingProblems extends ModelPackRefusal { const LabelsMissingProblems(this.problemIds); final Set<String> problemIds; }
final class Ungated extends ModelPackRefusal { const Ungated(); }

sealed class ModelPackResult { const ModelPackResult(); }
final class LoadedModelPack extends ModelPackResult {
  final String modelVersion; final List<String> labels; final Calibration calibration;
  final Uint8List modelBytes; final Set<String> extraLabels;          // labels with no content (M6)
}
final class RefusedModelPack extends ModelPackResult { final ModelPackRefusal reason; }

Future<ModelPackResult> loadModelPack({
  required Future<Uint8List?> Function(String name) read,            // null when the file is absent
  required Set<String> contentProblemIds,
  required bool allowUngated,
});

final class VersionedModelRegistry implements ModelRegistry {
  VersionedModelRegistry({required String active, required Map<String, InstalledModel> installed}); // ArgumentError if active isn't installed
}
```

- [ ] **Step 1: Write the failing tests**
  - `model_pack_test`, with an in-memory `read`:
    - a complete pack loads, and `extraLabels` is `{leaf_blast}` against the fixture pack's five `problem_ids`;
    - a missing `model.tflite` gives `MissingFile('model.tflite')`;
    - one flipped byte gives `HashMismatch`;
    - content with an extra problem gives `LabelsMissingProblems`;
    - `gated: false` with `allowUngated: false` gives `Ungated`.
  - `versioned_model_registry_test`: `forVersion` finds both `placeholder-0.1.0` and `rice-v0.1.0`; an unknown version gives null; `activeVersion` is the one given; an active version that isn't installed throws.
- [ ] **Step 2: Watch them fail.**
- [ ] **Step 3: Implement.** sha256 via `package:crypto`, as `fd_content` does.
- [ ] **Step 4: Tests, analyze, format, layers** (as in T2).
- [ ] **Step 5: Commit** — `feat(inference): model-pack loader and a registry keyed by version`

---

### Task 4: bootstrap chooses the model

**Files:**
- Modify: `mobile/apps/farmer_app/lib/bootstrap/{model_pack,bootstrap,config}.dart`, `mobile/apps/farmer_app/pubspec.yaml` (dependency `fd_inference_litert`; asset folder `assets/models/rice-v0.1.0/`), `mobile/pubspec.lock`
- Create: `mobile/apps/farmer_app/test/model_choice_test.dart`

**Interfaces:**
- `AppConfig.model = String.fromEnvironment('FASOL_MODEL')`: `''` means the flavor's default, and `placeholder` forces the placeholder.
- `AppConfig.allowsUngatedModel => flavor != 'prod'`.
- `ModelChoice chooseModel({required String flavor, required String override, required ModelPackResult rice})` → the active version plus an optional fallback reason. Pure, so it's unit-tested.
- `Future<ModelRegistry> loadModels(AssetBundle bundle, {required Set<String> contentProblemIds})` → a `VersionedModelRegistry` with the placeholder always installed, and `rice-v0.1.0` when it loaded.

- [ ] **Step 1: Write the failing test** (`model_choice_test.dart`):
  - `prod` → placeholder, even when rice loaded;
  - `dev` with rice loaded → `rice-v0.1.0`;
  - `dev` with `RefusedModelPack(MissingFile)` → placeholder, with the reason;
  - `staging` with `FASOL_MODEL=placeholder` → placeholder;
  - `prod` with rice → `Ungated` (the loader is called with `allowUngated: false`).
- [ ] **Step 2: Watch it fail.**
- [ ] **Step 3: Implement.** In `bootstrap.dart`, replace `StaticModelRegistry(await loadPlaceholderModel(rootBundle))` with `await loadModels(rootBundle, contentProblemIds: …)`, taking the problem IDs from the active `PackCopy`. After the first frame, call `warmUp()` on the active LiteRT model (`SchedulerBinding.instance.addPostFrameCallback`). Report a fallback once (S1-4).
- [ ] **Step 4: Full mobile check** — the T2 commands, then `(cd apps/farmer_app && fvm flutter test)` and `fvm flutter build apk --debug --flavor dev`.
- [ ] **Step 5: Confirm the exit tests don't move.** `fd_data`'s `p1b_exit_test` builds its own graph with the placeholder; `fvm dart analyze` on it stays clean. Goldens in `fd_farmer_ui` don't depend on bootstrap.
- [ ] **Step 6: Commit** — `feat(app): run the Stage 1 rice model in dev and staging`

---

### Task 5: on the emulator, the S2 numbers, and the docs

**Files:**
- Create: `mobile/apps/farmer_app/integration_test/model_litert_test.dart`
- Modify: `mobile/apps/farmer_app/pubspec.yaml` (dev dependency `integration_test: {sdk: flutter}`), `decisions/0002-flutter-with-native-escape-hatch.md` (S2 row: emulator, informational), `decisions/0004-…md` and `decisions/0006-…md` (as-built bullets), `fd_inference_litert/README.md`, `amendment-05-stage1-model.md` (status)

- [ ] **Step 1: Write the integration test.** On the `fd_lowend_2gb` emulator, with the model installed:
  - for each synthetic fixture, `LiteRtDiagnosisModel` with `NativeDownscaler` gives the same top label as `reference.json`, and every probability within 0.02;
  - it prints the cold time (open + first score) and the median of 10 warm scores.
- [ ] **Step 2: Run it** — `cd mobile/apps/farmer_app && fvm flutter test integration_test/model_litert_test.dart -d <emulator>`. If the 0.02 bar fails only with `NativeDownscaler`, try `ImageDownscaler` and record which passes (S1-3).
- [ ] **Step 3: Size and alignment.** Build `fvm flutter build appbundle --release --flavor staging`, then:
  - measure the download size with bundletool's arm64 low-end spec (`mobile/tool/device-specs`), before and after this branch;
  - check 16 KB alignment of the new native libraries with `zipalign -c -P 16 -v 4` on the universal APK.
- [ ] **Step 4: Write up.**
  - ADR-0002's S2 row: the emulator numbers, marked informational; the pass/fail stays pending for the S23 and A6.
  - ADR-0004: "`fd_inference_litert` implements `DiagnosisModel` (amendment-05)".
  - ADR-0006: "the first model pack ships in app assets; its `.tflite` is rebuilt from `model.lock`".
- [ ] **Step 5: Commit** — `docs(infra): record the Stage 1 model's emulator run and S2 numbers`

## Exit checklist

- [ ] `fasol-ml install` rebuilds `model.tflite` and matches `model.lock` (sha256 `a0410ab4…`).
- [ ] `ml` CI job green; the mobile job green with `fd_inference_litert`'s tests included; `check_layers` clean.
- [ ] On the emulator, all three fixtures agree with onnxruntime within 0.02, and the model loads after the first frame.
- [ ] A `dev` build with the model shows a real diagnosis, the "test model" marker, `NotRiceView` for out of scope, and `NotSureView` below the 0.60 floor.
- [ ] A `prod` build runs the placeholder.
- [ ] Download size and 16 KB alignment recorded. The S3 budget (≤ 40 MB) still holds.
- [ ] Owner phone check added to the checklist at merge (M11): S2 on the S23, then the A6.
- [ ] No `.tflite`, zip or `.pt` in git; no edits to `content/`, `contracts/`, `status.yaml` or `Project_Status.md`.

## Self-review record

- **Spec coverage:** M1 T2; M2 T1; M3–M4 T3–T4; M5 T1; M6 T3; M7 T1; M8 T1–T2, T5; M9 T2, T4; M10 T3; M11 all tasks.
- **Measured, not assumed:** the ONNX signature, the class order, the variant table, and the conversion's reproducibility are from the 2026-09-12 spike (amendment-05 §2–§3).
- **Known gaps:**
  - phone numbers wait for the S23 and A6;
  - int8 waits for a calibration set (O5);
  - `leaf_blast` content waits for an agronomist (O3);
  - the preprocessing choice waits for the ML team's answer (O2).
