"""Converts fasol_doctor.onnx to FP16 TFLite with onnx2tf.

onnx2tf 1.28.8 always downloads a sample .npy for a 4-D, 3-channel image input (to
sanity-check the ONNX-vs-TF conversion), and fails to load what it gets back --
`numpy.load` refuses the pickled file it downloads in this environment. We supply
our own sample data instead, replacing `download_test_image_data` in both places
onnx2tf imports it (amendment-05 §3; ruling 2: the samples are our own synthetic
reference images, not the spike's photos).

Only the `float16` variant is ever produced here -- ruling 2 forbids `-oiqt`
(int8 isn't shipped yet; the ML team hasn't sent a real calibration set, amendment-05
owner item O5).
"""

from __future__ import annotations

import shutil
import sys
import tempfile
from importlib import metadata
from pathlib import Path

import numpy as np

from fasol_ml.reference import synthetic_image

# onnx2tf's own default sample set is 20 images; a handful is enough to stand in for
# it here (only used to let the conversion's internal sanity check run at all).
_SAMPLE_COUNT = 9

SUPPORTED_VARIANTS = ("float16",)

# The pinned versions (ml/pyproject.toml's `convert` extra). Used as a fallback so
# `model.lock`'s `converter` field is still correct when this runs without the
# extra installed (e.g. `fasol-ml pack` assembling a pack someone else converted).
_PINNED_ONNX2TF_VERSION = "1.28.8"
_PINNED_TENSORFLOW_VERSION = "2.19.1"


def onnx2tf_version() -> str:
    try:
        return metadata.version("onnx2tf")
    except metadata.PackageNotFoundError:
        return _PINNED_ONNX2TF_VERSION


def tensorflow_version() -> str:
    try:
        return metadata.version("tensorflow")
    except metadata.PackageNotFoundError:
        return _PINNED_TENSORFLOW_VERSION


def _sample_batch(size: int = 224, count: int = _SAMPLE_COUNT) -> np.ndarray:
    """NHWC float32 in [0, 1], stacked -- the shape onnx2tf's own sample data takes."""
    images = [
        np.asarray(synthetic_image(seed, width=size, height=size), dtype=np.float32) / 255.0
        for seed in range(count)
    ]
    return np.stack(images, axis=0)


def convert(onnx_path: Path, dest: Path, *, variant: str = "float16") -> Path:
    """Converts `onnx_path` to a `variant` TFLite file at `dest`. Only `float16` is
    supported: it's the smallest variant with 100% top-1 agreement with ONNX
    (amendment-05 M2), and the only one this project ships.
    """
    if variant not in SUPPORTED_VARIANTS:
        raise ValueError(f"unsupported variant {variant!r}; only {SUPPORTED_VARIANTS} is shipped")

    import onnx2tf.onnx2tf as cli
    import onnx2tf.utils.common_functions as common

    samples = _sample_batch()
    common.download_test_image_data = lambda: samples
    cli.download_test_image_data = lambda: samples

    with tempfile.TemporaryDirectory(prefix="fasol-ml-onnx2tf-") as tmp:
        out_dir = Path(tmp)
        argv = [
            "onnx2tf",
            "-i",
            str(onnx_path),
            "-o",
            str(out_dir),
            "-b",
            "1",
            "-n",  # non-verbose
        ]
        original_argv = sys.argv
        sys.argv = argv
        try:
            cli.main()
        finally:
            sys.argv = original_argv

        produced = sorted(out_dir.glob(f"*_{variant}.tflite"))
        if not produced:
            raise RuntimeError(f"onnx2tf produced no {variant} tflite file in {out_dir}")

        dest.parent.mkdir(parents=True, exist_ok=True)
        shutil.copy2(produced[0], dest)

    return dest
