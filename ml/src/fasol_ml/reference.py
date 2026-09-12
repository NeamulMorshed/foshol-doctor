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


def synthetic_image(seed: int, size: int = INPUT_SIZE) -> Image.Image:
    """A deterministic random RGB photo -- no licence to carry, no dependency on
    Phase 2a's photos (plan S1-1)."""
    rng = np.random.default_rng(seed)
    pixels = rng.integers(0, 256, size=(size, size, 3), dtype=np.uint8)
    return Image.fromarray(pixels, mode="RGB")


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

    dest.mkdir(parents=True, exist_ok=True)
    session = ort.InferenceSession(str(onnx_path), providers=["CPUExecutionProvider"])
    input_name = session.get_inputs()[0].name
    output_name = session.get_outputs()[0].name

    report: dict[str, Any] = {}
    for index in range(count):
        name = f"synthetic-{index + 1}.jpg"
        image = synthetic_image(seed + index)
        image.save(dest / name, format="JPEG", quality=90)

        nhwc = preprocess(image)
        nchw = nhwc.transpose(0, 3, 1, 2)  # the model's input is NCHW (amendment-05 §1)
        logits = session.run([output_name], {input_name: nchw})[0][0]
        probabilities = softmax(logits)
        top = int(probabilities.argmax())
        report[name] = {
            "top": labels[top],
            "probs": {label: float(p) for label, p in zip(labels, probabilities, strict=True)},
        }

    (dest / "reference.json").write_text(json.dumps(report, indent=2) + "\n", encoding="utf-8")
    return report
