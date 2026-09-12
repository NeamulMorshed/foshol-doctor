"""Preprocessing (amendment-05 M8) and synthetic parity fixtures.

Only `numpy` and `pillow` (the base dependencies) are needed to preprocess an image
or make a synthetic one -- both are exercised directly by `ml`'s CI job. Running the
ONNX model itself needs `onnxruntime`, which lives behind the `convert` extra, so
that import is deferred into `generate_fixtures`.
"""

from __future__ import annotations

import json
from pathlib import Path
from typing import Any

import numpy as np
from PIL import Image, ImageOps

INPUT_SIZE = 224
MEAN = np.array([0.485, 0.456, 0.406], dtype=np.float32)
STD = np.array([0.229, 0.224, 0.225], dtype=np.float32)

# Distinct, non-square sizes for the fixture photos (width, height), cycled by
# index. Every real photo is some non-square aspect ratio; a fixture that's
# already 224x224 never exercises the stretch-resize step at all.
_FIXTURE_SIZES = [(320, 240), (240, 320), (360, 270)]


def preprocess(image: Image.Image, size: int = INPUT_SIZE) -> np.ndarray:
    """EXIF orientation applied, RGB, stretched to size x size (bilinear), /255,
    ImageNet mean and std -- amendment-05 M8. Returns NHWC float32, batch size 1.
    """
    oriented = ImageOps.exif_transpose(image)
    rgb = oriented.convert("RGB")
    resized = rgb.resize((size, size), Image.BILINEAR)
    array = (np.asarray(resized, dtype=np.float32) / 255.0 - MEAN) / STD
    return array[np.newaxis, ...]


def softmax(logits: np.ndarray) -> np.ndarray:
    shifted = logits - logits.max()
    exp = np.exp(shifted)
    return exp / exp.sum()


def synthetic_image(seed: int, width: int = INPUT_SIZE, height: int = INPUT_SIZE) -> Image.Image:
    """A deterministic, *structured* RGB photo: independent per-channel gradients
    plus a seed-placed colour block, rather than flat per-pixel noise. Flat noise
    barely moves under a channel swap or a rotation (averages out); a gradient
    with an off-centre block does, so it actually exercises preprocessing bugs
    (amendment-05 S1-1: no licence to carry, no dependency on Phase 2a's photos).
    """
    rng = np.random.default_rng(seed)
    y, x = np.mgrid[0:height, 0:width].astype(np.float32)
    red = x * (255.0 / max(width - 1, 1))
    green = y * (255.0 / max(height - 1, 1))
    # Blue is red's mirror image (255 - red), not an independent gradient: a
    # red/blue swap then changes *every* pixel by a large amount, so it's not
    # left to chance whether a given seed happens to make the two channels look
    # alike (measured: this reliably moves fixture probabilities by >0.05).
    blue = 255.0 - red
    pixels = np.stack([red, green, blue], axis=-1)

    # A distinct-colour block, off-centre and seed-randomised: breaks the
    # gradient's symmetry, so a 180-degree rotation moves real content instead
    # of landing back on a value that was already there.
    block_h, block_w = max(height // 6, 1), max(width // 6, 1)
    top = int(rng.integers(0, max(height - block_h, 1)))
    left = int(rng.integers(0, max(width - block_w, 1)))
    pixels[top : top + block_h, left : left + block_w] = rng.integers(0, 256, size=3)

    return Image.fromarray(np.clip(pixels, 0, 255).astype(np.uint8), mode="RGB")


def _generate_fixtures_with(
    infer,
    labels: list[str],
    dest: Path,
    *,
    count: int,
    seed: int,
) -> dict[str, Any]:
    """The pure orchestration behind `generate_fixtures`: saves each synthetic
    JPEG, then -- this is the part that matters -- reopens *that saved file* and
    preprocesses the decoded image, so `reference.json` reflects exactly what a
    test loading the shipped fixture will see, JPEG compression included. `infer`
    takes an NCHW float32 tensor and returns the model's raw logits.
    """
    dest.mkdir(parents=True, exist_ok=True)
    report: dict[str, Any] = {}
    for index in range(count):
        name = f"synthetic-{index + 1}.jpg"
        width, height = _FIXTURE_SIZES[index % len(_FIXTURE_SIZES)]
        image = synthetic_image(seed + index, width=width, height=height)
        path = dest / name
        image.save(path, format="JPEG", quality=90)

        saved = Image.open(path)  # not `image`: the fixture is the file on disk
        nhwc = preprocess(saved)
        nchw = nhwc.transpose(0, 3, 1, 2)  # the model's input is NCHW (amendment-05 §1)
        logits = infer(nchw)
        probabilities = softmax(logits)
        top = int(probabilities.argmax())
        report[name] = {
            "top": labels[top],
            "probs": {label: float(p) for label, p in zip(labels, probabilities, strict=True)},
        }

    (dest / "reference.json").write_text(json.dumps(report, indent=2) + "\n", encoding="utf-8")
    return report


def generate_fixtures(
    onnx_path: Path,
    labels: list[str],
    dest: Path,
    *,
    count: int = 3,
    seed: int = 0,
) -> dict[str, Any]:
    """Writes `count` synthetic JPEGs and reference.json: each fixture's onnxruntime
    top label and full probability vector, keyed in `labels`' order.
    """
    import onnxruntime as ort  # convert extra only

    session = ort.InferenceSession(str(onnx_path), providers=["CPUExecutionProvider"])
    input_name = session.get_inputs()[0].name
    output_name = session.get_outputs()[0].name

    def infer(nchw: np.ndarray) -> np.ndarray:
        return session.run([output_name], {input_name: nchw})[0][0]

    return _generate_fixtures_with(infer, labels, dest, count=count, seed=seed)
