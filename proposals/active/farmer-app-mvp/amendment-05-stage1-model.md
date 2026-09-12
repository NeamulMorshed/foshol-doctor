# Amendment 05 — The Stage 1 rice model on the phone, behind the model port (rev 1)

- Status: **approved** (2026-09-12). The owner approved in conversation ("Approve, run all 5 tasks"; commits per task, no push).
- Status: **executed** (2026-09-13), on `feat/model-litert`, from dc9aa5e (this plan) through the Task 5 commits — Tasks 1-5 all landed, including Task 5's emulator run (`fd_lowend_2gb`); the phone checks (S23, then the A6) are still pending.
- The owner delegated the open choices ("now do this on your own", 2026-09-12), so §6 records the recommended defaults as decisions.
- Amends: `plan.md` §7 (when a real model first runs on the phone), §4.4 (where the first model pack lives, and the labels rule), §11 S2 (it can now run with a real model).
- Does **not** amend: the contracts frozen in Phase 0 (`contracts/inference/v1`, `contracts/events/v1`), `DecisionPolicy`, the result screens, ADR-0004's "the model returns raw scores only", the ML gate (§7.2) or the rollout (§7.5). `prod` keeps the placeholder until the gate passes.
- Runs in parallel with Phase 2a, on its own branch (§7).
- References: [`raw/onnx-integration-brief.md`](../../../raw/onnx-integration-brief.md), `raw/fasol_doctor_stage1.zip` (sha256 `bc56aec9…87635b16`), [`raw/fosol-doctor-ai-training-plan.md`](../../../raw/fosol-doctor-ai-training-plan.md), [ADR-0002](../../../decisions/0002-flutter-with-native-escape-hatch.md), [ADR-0004](../../../decisions/0004-inference-contract-and-decision-policy.md), [ADR-0006](../../../decisions/0006-content-and-model-pack-format-v1.md).

## 1. What arrived

The ML team delivered a Stage 1 model on 2026-09-12:

- **`fasol_doctor.onnx`**: MobileNetV3-Large (timm), ONNX FP32, opset 17, 16.8 MB. Input `image` `[batch, 3, 224, 224]` float32, output `logits` `[batch, 6]` float32. Verified with onnxruntime 1.30.
- **`classes.json`**: `["bacterial_leaf_blight", "brown_spot", "leaf_blast", "tungro", "healthy", "not_rice_leaf"]`.
- Metrics from the brief, on public data only: macro-F1 0.9916, ECE 0.0433. The brief itself calls it "a strong foundation, not a production-calibrated classifier".

## 2. Findings from reading and running it

| # | Finding | Effect |
|---|---|---|
| F1 | **The zip is truncated.** Its end-of-central-directory record is missing. `fasol_doctor.onnx` and `classes.json` were recovered with CRCs intact; the third entry, `best.pt` (the PyTorch checkpoint), is cut off. The brief's `test_samples/` folder isn't in this zip. | Ask the ML team for a complete zip, its sha256, and the test samples (owner item O1). Nothing here depends on `best.pt`. |
| F2 | **`classes.json`'s order differs from the brief's text.** The brief lists `…, leaf_blast, not_rice_leaf, healthy, tungro`; the file says `…, leaf_blast, tungro, healthy, not_rice_leaf`. | Hardcoding the brief's list would call tungro "not a rice leaf". The labels are read from the pack, never typed in code (M6). |
| F3 | **The brief is written for the other build** (React, Vite, Capacitor, ONNX Runtime Web). The owner confirmed on 2026-09-12 that `raw/fasol-doctor-source-of-truth.md` specifies that separate build. | This app keeps its own runtime (M1). The brief's model spec is used: input, preprocessing, softmax, the 0.60 threshold. |
| F4 | **The model has `leaf_blast`; the content pack doesn't.** `raw/fosol-doctor-ai-training-plan.md` says blast was "deliberately" left out, and `content/packs/fixture-rice` has 5 `problem_ids` without it. | A top answer of `leaf_blast` shows "not sure, ask a person": `result_screen.dart` already does this for a problem with no content. Blast content is an agronomist's job, outside this track (M6, O3). |
| F5 | **A sanity run on the 9 Phase 2a placeholder photos** (CC BY web photos, not a test set): 7 of 9 match the photo's label. Two are confidently wrong: `brown-spot-3.jpg` → tungro at 0.89, and `tungro-1.jpg` → bacterial leaf blight at 0.90. `tungro-1` is a whole-plant field photo; the model was trained on leaf close-ups. Some of the other photos come from a public dataset the model may have trained on, so 7/9 is optimistic. | This is why `prod` stays on the placeholder (M4). A 0.60 floor doesn't stop a confident wrong answer; field calibration does (plan §7.2). |
| F6 | **Preprocessing choice.** Stretching to 224 (the brief) and timm's resize-then-center-crop give the same top class on all 9 photos, with different probabilities. | Follow the brief (stretch) and ask the ML team to confirm what validation used (O2). |
| F7 | **The repo refuses files over 1 MB** (`scripts/check-large-files.sh`; ADR-0006: binaries live outside git). | The `.tflite` isn't committed. Its sha256 is (M5). |

## 3. Runtime: LiteRT, converted from ONNX

The plan chose LiteRT (`plan.md` §2, §11 S2), and Phase 0's dependency review picked `flutter_litert` (3.8.0; `spikes/RESULTS.md`). This amendment keeps both.

- Conversion: `onnx2tf` 1.28.8 (TensorFlow 2.19.1) → TFLite, NHWC input `[1, 224, 224, 3]` float32, output `[1, 6]` float32. onnx2tf always downloads its own sample images for a 3-channel image input and then fails to load them; the conversion script supplies the sample photos instead.
- Variants measured against onnxruntime on the 9 sample photos, same preprocessing (2026-09-12; ai-edge-litert 2.2.0 on a Mac, so the timings only rank the variants):

| Variant | Size | Top-1 agrees with ONNX | Max probability difference | Host time |
|---|---|---|---|---|
| FP32 | 16.83 MB | 9/9 | 0.000 | 2.4 ms |
| **FP16 weights** | **8.45 MB** | **9/9** | **0.014** | 2.4 ms |
| Dynamic-range int8 | 4.52 MB | 9/9 | 0.069 | 2.8 ms |
| Full int8 (float in and out), calibrated on the 9 photos | 4.74 MB | 7/9 | 0.652 | 1.4 ms |
| int8 with int16 activations | 4.99 MB | 9/9 | 0.097 | 50.9 ms |

- **FP16 is the only variant that meets M2's rule.** Full int8 fails because 9 calibration photos are far too few. A proper int8 build needs a representative set of about 200 training photos from the ML team; the brief already plans INT8 for Stage 2 (owner item O5).
- ONNX Runtime in Flutter was considered and not chosen: it ships the full 16.8 MB FP32 model plus ORT's native libraries, against S3's 40 MB download budget, and it would reopen ADR-0002's runtime decision. The adapter sits behind `DiagnosisModel`, so this stays swappable.

## 4. How it fits the existing seams

Nothing above the port changes (ADR-0004: "Swapping the placeholder for the trained model is a model-pack change").

```
camera JPEG ─▶ LiteRtDiagnosisModel.score(ModelInput)            fd_inference_litert (adapter, new)
                 ├─ downscale (native) → 224×224 RGB → normalise → Float32 NHWC
                 ├─ IsolateInterpreter (XNNPACK, no NNAPI) → logits[6]
                 └─ softmax → ModelScores {labels[i]: p[i]}       raw scores, per the port
             ─▶ DecisionPolicy (unchanged): log p → temperature softmax → floor, out of scope, band
             ─▶ result screens (unchanged): NotRiceView / NotSureView / HealthyView / DiagnosisView
```

The adapter emits probabilities, not logits. `DecisionPolicy` computes `softmax(log p / T)`, which equals `softmax(logits / T)`, so nothing is lost.

## 5. What doesn't change

- The contracts. `problem_id` is `^[a-z_]+$`, so `leaf_blast` is valid in `diagnosis_presented`; the backend doesn't check IDs against the pack.
- `DecisionPolicy`, `DiagnoseEvidence`, `PresentResult`, the result screens and their spoken order.
- Case pinning. A case opened on `placeholder-0.1.0` still resolves after the switch (M10).
- Offline-first. Inference never touches the network.

## 6. Decisions

| # | Decision | Why |
|---|---|---|
| M1 | Runtime **LiteRT via `flutter_litert` 3.8.0**, in a new adapter package `fd_inference_litert` (named in `plan.md` §2; already listed as an adapter in `tool/check_layers.dart`). | §3 |
| M2 | Model variant: **FP16 weights, 8.45 MB.** The rule: the smallest variant whose top-1 agreement with ONNX is 100% on the samples and whose max probability difference is ≤ 0.02 (§3). Replace it with int8 once a proper calibration set gives the same agreement (O5). | Size budget S3; accuracy kept |
| M3 | Version id **`rice-v0.1.0`**. `rice-v1.0.0` stays reserved for the gated model (plan §4.4 naming). | Stage 1 isn't v1 |
| M4 | **`dev` and `staging` run `rice-v0.1.0`; `prod` runs the placeholder.** The pack's `eval_report.json` says `gated: false`, and the loader refuses an ungated pack in `prod`. dev and staging already show the "test model" marker (P1b-13). | F5; plan §7.2 gate |
| M5 | **The `.tflite` stays out of git.** Committed: `labels.json`, `calibration.json`, `eval_report.json`, `model.lock` (sha256, size, source zip sha256, converter version). `fasol-ml install` rebuilds the file from `raw/fasol_doctor_stage1.zip` and checks it against `model.lock`. The spike converted twice and got byte-identical output for every variant, so with pinned converter versions the rebuild is exact (FP16 sha256 `a0410ab45e1a2a9c9f0b398a735309ceb1d27baef41f7178c72726edea7eb7a9`). When the file is absent the app falls back to the placeholder and reports it through telemetry. Delivering the model as a downloadable pack stays in Phase 4. | F7; ADR-0006 |
| M6 | **Labels come from the pack**, in `classes.json`'s order. The loader requires every content `problem_id` to be a model label. Extra model labels (`leaf_blast`) are allowed and logged; the result screen already answers them with "not sure, ask a person". | F2, F4 |
| M7 | Calibration (provisional): temperature **1.0**, default floor **0.60** (the brief's threshold), bands unchanged (very sure 0.85, fairly sure 0.65), no per-class floors. Ratification stays with the ML lead and agronomist (plan §16 Q4). | Brief; ECE 0.043 needs no temperature yet on public data |
| M8 | Preprocessing per the brief: orientation from EXIF, RGB, **stretch to 224×224** (bilinear), ÷255, ImageNet mean and std. A Python reference and a Dart test must agree within 0.02 on every probability. | Brief; F6 |
| M9 | One interpreter per app process: `IsolateInterpreter`, XNNPACK with 2 threads, no NNAPI (plan §2). Loaded after the first frame, so start-up isn't slower. | plan §2, S2 |
| M10 | A registry keyed by version holds **both** models, so old placeholder cases still resolve. `activeVersion` comes from the flavor. | plan §3.2 pinning |
| M11 | No change to `content/`, `status.yaml` or `Project_Status.md` on this branch. The other terminal owns them while Phase 2a runs; this track's status lands in one commit after Phase 2a merges. | §7 |

As-built (final review): CI's `mobile-release` job (M4) has no way to produce `model.tflite` (conversion needs TensorFlow and the uncommitted zip, per M5), so a CI-built staging APK ships the placeholder and reports `rice-v0.1.0 refused: missing model.tflite` to Sentry once per start — the 25.91 MB staging download figure (`status.yaml` → `model-stage1.measured`) is from a local build, not a CI one. Decided 2026-09-13 (owner-delegated): accept that per-start report until Phase 4 delivers downloadable model packs; the model file is not published anywhere else (`status.yaml` → `model-stage1.ci_gap`).

## 7. Running beside Phase 2a

- Branch `feat/model-litert`, worktree `.worktrees/model-litert`, from `main` at `039063e`.
- Phase 2a touches `content/`, `contracts/content*`, `fd_content`, `fd_domain` (gallery), `fd_farmer_ui` (gallery, disease pages), `farmer_app/pubspec.yaml` and `asset_pack_source.dart`.
- This track touches `ml/`, `mobile/packages/fd_inference_litert/` (new), `fd_inference` (registry), `farmer_app/lib/bootstrap/{model_pack,bootstrap,config}.dart`, `farmer_app/assets/models/`, `mobile/pubspec.yaml` (workspace list), `farmer_app/pubspec.yaml` (one dependency, one asset folder) and ADR-0002's S2 row.
- Overlap: `farmer_app/pubspec.yaml` and `mobile/pubspec.lock`. Rebase after Phase 2a merges and regenerate the lock with `fvm flutter pub get`; never hand-merge it.

## 8. Owner items

- **O1.** Ask the ML team for a complete zip, its sha256, and the `test_samples/` the brief mentions (F1).
- **O2.** Ask which resize validation used: a plain 224 stretch, or resize to 256 and center-crop 224 (F6).
- **O3.** Leaf blast content: a problem page, a treatment with agronomist sign-off, and audio. Until then a blast answer says "not sure, ask a person" (F4).
- **O4.** Tell the ML team that the brief's class list is out of date (F2).
- **O5.** Ask the ML team for about 200 representative training photos (or their own int8 export), so an int8 model of about 4.7 MB can replace FP16 (§3).
