# fasol-ml

Turns the ML team's delivered zip into the app's Stage 1 model pack, reproducibly
([amendment-05](../proposals/active/farmer-app-mvp/amendment-05-stage1-model.md)).

The zip (`fasol_doctor_stage1.zip`, from the ML team) is **not** committed -- it's
too large for git and it's a build input, not source. Put it wherever you like and
pass its path to `install`. It arrived truncated (no end-of-central-directory
record): `fasol_doctor.onnx` and `classes.json` recover with CRCs intact; `best.pt`
(the PyTorch checkpoint) is cut short and is skipped -- nothing here needs it.

```bash
uv sync --extra convert   # TensorFlow, onnx2tf, onnxruntime -- only needed to convert

# Build model.tflite and the pack's JSON files, writing model.lock (first time only):
uv run fasol-ml install /path/to/fasol_doctor_stage1.zip \
  --dest ../mobile/apps/farmer_app/assets/models/rice-v0.1.0 --write-lock

# Generate the synthetic parity fixtures fd_inference_litert's tests read:
uv run fasol-ml reference --dest ../mobile/packages/fd_inference_litert/test/fixtures

# Rebuild and verify against the committed model.lock (CI-shaped: no --write-lock):
uv run fasol-ml install /path/to/fasol_doctor_stage1.zip \
  --dest ../mobile/apps/farmer_app/assets/models/rice-v0.1.0
```

`install` without `--write-lock` exits non-zero if the rebuilt `model.tflite`'s
sha256 or size differ from the committed `model.lock` -- a converter-version drift,
caught before it ships. The pack's JSON files (`labels.json`, `calibration.json`,
`eval_report.json`, `model.lock`) are committed; `model.tflite` itself is gitignored
and rebuilt from the zip on demand.

## Commands

- `fasol-ml recover <zip> --dest <dir>` -- the complete entries, CRC-32 checked; a
  truncated entry is reported and skipped.
- `fasol-ml convert <onnx> --variant float16 --dest <file>` -- ONNX to FP16 TFLite
  via onnx2tf, supplying its own sample data (onnx2tf otherwise downloads a sample
  `.npy` and crashes loading it).
- `fasol-ml pack --recovered <dir> --version rice-v0.1.0 --model <tflite> --dest <dir>`
  -- writes `labels.json`, `calibration.json`, `eval_report.json` and `model.lock`.
- `fasol-ml install <zip> --dest <dir> [--write-lock]` -- recover, convert, pack, and
  check the result against `model.lock` (or write it, with `--write-lock`).
- `fasol-ml reference --dest <fixtures dir>` -- 3 seeded synthetic JPEGs and
  `reference.json` (onnxruntime probabilities, amendment-05 M8 preprocessing).
- `fasol-ml parity <assets dir> --photos <dir>` -- TFLite vs ONNX agreement and max
  probability difference over any folder of photos.

## Why FP16, and why the hash might differ from yours

Only the FP16 variant is converted (amendment-05 M2): it's the smallest variant that
keeps 100% top-1 agreement with ONNX. Int8 needs a real calibration set the ML team
hasn't sent yet (owner item O5), so it isn't produced here.

Two conversions on the machine that built this pack were byte-identical, so with the
pinned converter versions in `model.lock`, rebuilding is exact.

A different sha256 is acceptable in **exactly one** situation: you ran `install
--write-lock` yourself (you're establishing a new lock, not checking an existing
one) *and* you then ran `fasol-ml parity` against a folder of real photos and got
9/9 top-1 agreement with ONNX and a max probability difference of 0.02 or less.
Only then does the lock get to record *your* hash.

A plain `install` (no `--write-lock`) whose hash differs from the committed
`model.lock` is **not** "probably fine" -- it is a failure. It means this machine's
rebuild doesn't match what's checked in, and the mismatch must be resolved (pin
drift, a different platform, a stale `.work/`) before the result is trusted or
shipped. That's the whole point of `install` without `--write-lock`: it exits
non-zero exactly so a bad rebuild can't quietly become `assets/models/rice-v0.1.0/model.tflite`.
