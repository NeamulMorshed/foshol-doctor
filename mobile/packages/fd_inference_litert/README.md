# fd_inference_litert

A `DiagnosisModel` (the port defined in `fd_application`) backed by the ML
team's real rice-disease model, running on-device via
[`flutter_litert`](https://pub.dev/packages/flutter_litert) (LiteRT/TFLite).
`DecisionPolicy` in `fd_domain` still makes every decision — this package
only returns raw softmax probabilities.

## Pieces

- `RgbImage` — a decoded photo as row-major RGB bytes (no alpha).
- `pilBilinearResize` — a PIL-exact `Image.BILINEAR` resize (separable,
  antialiasing triangle filter). Both downscalers below end with this, not
  `package:image`'s own resize: amendment-05 M8 needs Dart and Python to
  agree within 0.02 on every probability, and plain point-sampled bilinear
  (`package:image`'s `Interpolation.linear`) doesn't antialiase on shrink —
  measured off by up to 0.49 on real photos. See the doc comment on
  `pilBilinearResize` for the exact algorithm.
- `Downscaler` — decodes a JPEG, applies its EXIF orientation, and stretches
  it to `size x size` with `pilBilinearResize`.
  - `ImageDownscaler`: pure Dart (`package:image` decode + `bakeOrientation`,
    then `pilBilinearResize`). Works anywhere, including this package's
    tests.
  - `NativeDownscaler`: decodes and downscales natively via
    `flutter_image_compress` (orientation applied, `autoCorrectionAngle:
    true`) to a small lossless PNG at least 896px (4x the model's 224px
    input) on its shorter side — so a big camera photo shrinks natively
    first — then `pilBilinearResize` does the exact `size x size` stretch;
    that final filter is where the real antialiasing happens, not the
    native step. Needs a platform channel, so it isn't exercised here — see
    "What Step 4 found" below for how the on-device path is checked
    instead.
- `nhwcTensor` — builds the model's NHWC float32 input tensor:
  `(pixel / 255 - mean) / std` per channel, ImageNet constants.
- `softmax` — max-subtracted, so large logits don't overflow.
- `TensorRunner` / `LiteRtRunner` — runs a single-input, single-output
  float32 model on an `IsolateInterpreter` (XNNPACK only; never NNAPI or a
  GPU/NPU delegate). The input crosses the isolate boundary as a raw
  `Uint8List` byte view of the `Float32List`, not a nested list — flutter_litert
  copies it into the tensor with one memcpy, well inside the plan's <800ms
  warm latency budget.
- `LiteRtDiagnosisModel` — wires the above into the `DiagnosisModel` port.
  The runner opens lazily (on `warmUp()` or the first `score()`) and is
  reused after that.

## What Step 4 found

The plan's Step 4 asks whether `flutter_litert` loads under `fvm flutter
test` on macOS. It does not, out of the box: `flutter test` runs on the bare
Dart VM, not inside a built macOS app bundle, so the plugin can't find its
bundled `libtensorflowlite_c-mac.dylib` (it only looks in a built app's
`Frameworks`/`Resources`, none of which exist for a plain `flutter test`
run). The failure names a `TFLITE_LIB_PATH` escape hatch, and pointing it at
the library inside the `flutter_litert` pub package does make it load — but
that requires an out-of-band environment variable no CI or teammate's
checkout will have set, so it doesn't count as loading under `flutter test`
as shipped. Per the plan's ruling, no `test/litert_runner_test.dart` is
committed; Task 5's on-device test is what actually exercises `LiteRtRunner`
end to end (plan §S1-2).

With `TFLITE_LIB_PATH` set locally, the same pipeline this package's unit
tests exercise (`ImageDownscaler` — decode + `bakeOrientation` +
`pilBilinearResize` — + `nhwcTensor` + `LiteRtRunner` + `softmax`) was run
once, ad hoc, against the real `model.tflite` and the three fixtures in
`test/fixtures/`, for a sanity check beyond what's committed:

| fixture | reference.json top-1 | this pipeline's top-1 | max probability diff |
|---|---|---|---|
| synthetic-1.jpg | brown_spot | brown_spot | 0.036 |
| synthetic-2.jpg | brown_spot | brown_spot | 0.028 |
| synthetic-3.jpg | tungro | tungro | 0.010 |

3/3 top-1 agreement. amendment-05 M8's bar is every probability within
0.02 of `reference.json` (`ml`'s Python pipeline: PIL decode, PIL
`Image.BILINEAR`, onnxruntime on the original ONNX model). Two of the three
fixtures above are outside that bar. Isolating each stage separately (same
3 fixtures, same TFLite model, run once in Python for comparison) shows why:

| stage held different | max probability diff |
|---|---|
| resize algorithm alone (PIL decode, `pilBilinearResize` vs PIL's own resize, both through ONNX) | 0.0015 – 0.0056 |
| model conversion alone (PIL decode + resize, ONNX vs this TFLite model) | 0.0017 – 0.0089 |
| resize + model conversion together (PIL decode, everything else as shipped) | 0.0046 – 0.0105 |
| **JPEG decoder alone** (`package:image` vs PIL/libjpeg decode of the same file, both then through PIL resize + ONNX) | **0.017 – 0.040** |

`pilBilinearResize` itself is not the gap: measured against real PIL output
directly (see `test/pil_bilinear_test.dart`), it's within 1 pixel level, and
in isolation it moves probabilities by at most 0.0056 — consistent with
`resize_drift.py`'s own measurement. The remaining drift is `package:image`'s
JPEG decoder disagreeing with PIL's (libjpeg-turbo-backed) one: decoding
the same fixture JPEG through each gives pixels that differ by up to 100
(of 255) on some channels — 92-94% of pixels differ in at least one
channel, and 58-62% is the share of differing *bytes* (each channel of
each pixel counted separately, so this is the per-byte figure, not the
per-pixel one). That decoder difference alone, run through the *reference*
resize and model, already reproduces most of the end-to-end gap. This
package has no pure-Dart JPEG decoder that matches libjpeg-turbo bit-for-bit
available to it; closing this fully would mean either accepting `package:image`'s
decoder (as here) or decoding natively (which is what `NativeDownscaler`
does for a different reason — speed — and would need its own on-device
measurement, since it can't run on this host).

## What Task 5 found (on-device)

Task 5's `farmer_app/integration_test/model_litert_test.dart` runs the real
pipeline — the pack's own labels, `LiteRtRunner`, and `NativeDownscaler` (the
platform-channel path Step 4 couldn't exercise on the host) — on the
`fd_lowend_2gb` emulator, against the same three fixtures:

| fixture | reference.json top-1 | on-device top-1 | max probability diff |
|---|---|---|---|
| synthetic-1.jpg | brown_spot | brown_spot | 0.0099 |
| synthetic-2.jpg | brown_spot | brown_spot | 0.0046 |
| synthetic-3.jpg | tungro | tungro | 0.0105 |

3/3 top-1 agreement, and every probability within amendment-05 M8's 0.02 bar
(max diff 0.0105, on synthetic-3 — the fixture whose top-two margin is
narrowest at 0.034, and it still didn't flip). `NativeDownscaler`'s Android
decoder + native pre-shrink, unlike `ImageDownscaler`'s `package:image`
decoder, doesn't carry the ~0.02–0.04 JPEG-decoder drift measured above — this
is the parity bar the plan actually gates on.

Latency (**debug build**, `assembleDevDebug`/Dart JIT, on `fd_lowend_2gb`;
informational — ADR-0002 S2; the pass/fail signal is still the day-1 phone,
S23 and the A6):

| measurement | input size | value |
|---|---|---|
| cold — a stopwatch around the first `score()` call, which also lazily opens the runner, synthetic-1.jpg | 320x240 | 181 ms |
| median of 10 warm scores — the model's own `latencyMs` (downscale + run only; runner already open) | 320x240 | 38 ms |
| `loadModelPack` over app assets (reads + hashes the 8.45 MB `.tflite`) | n/a (model file, not an image) | 120 ms |
| cold — fresh runner + first score, scored through `NativeDownscaler` | 1600x1200 (generated) | not yet measured — see below |
| median of 10 warm scores | 1600x1200 (generated) | not yet measured — see below |

`model_litert_test.dart` (final review, item C) now also times a
production-sized 1600x1200 generated image the same way, through
`NativeDownscaler`, printed next to the numbers above with its input size
stated on every line. It wasn't run this session: booting a second,
`-read-only` `fd_lowend_2gb` instance alongside the one already running
failed (`ERROR | Another emulator instance is running. Please close it or
run all emulators with -read-only flag.` — the already-running instance
wasn't itself started `-read-only`, so a second instance can't attach to
it), and the already-running instance was left untouched rather than
force-run through. The next run of this test will produce those numbers.

An informational large-image check (a structured 1600x1200 JPEG, not a real
photo) found `NativeDownscaler` and `ImageDownscaler` disagreeing by up to
0.027 in probability — consistent with the JPEG-decoder gap above; not
asserted.

Logcat showed XNNPACK's delegate applied once per opened interpreter (once
for the model used by the parity/latency checks, once more for a second,
throwaway interpreter this test opens only for the large-image comparison):
`Created TensorFlow Lite XNNPACK delegate for CPU.` once, then two
`Replacing 245 out of 253 node(s) with delegate (TfLiteXNNPackDelegate)...`
lines — one per interpreter, not two for the same one. No sign of
`flutter_litert`'s own default delegate stacking with `LiteRtRunner`'s
explicit one on a single interpreter.

## Labels

This package never hardcodes the model's label list — callers (the model
pack, loaded in Task 3) supply it. Tests use the delivered order
(`bacterial_leaf_blight`, `brown_spot`, `leaf_blast`, `tungro`, `healthy`,
`not_rice_leaf`) only because that's what the fixtures were generated
against.
