"""convert.py's environment-independent behaviour. The actual onnx2tf conversion
needs the `convert` extra (TensorFlow, onnx2tf) and is exercised by the acceptance
run (task brief Step 5), not by this base-dependency test file.
"""

import numpy as np
import pytest

from fasol_ml.convert import (
    SUPPORTED_VARIANTS,
    _sample_batch,
    convert,
    onnx2tf_version,
    tensorflow_version,
)


def test_only_float16_is_supported():
    # amendment-05 M2 / ruling 2: FP16 is the smallest variant with 100% top-1
    # agreement with ONNX; int8 isn't shipped without a real calibration set.
    assert SUPPORTED_VARIANTS == ("float16",)


def test_convert_rejects_an_unsupported_variant_before_importing_onnx2tf(tmp_path):
    # No onnx2tf/tensorflow installed in this (base-dependency) test environment.
    # If convert() imported them before validating `variant`, this would fail with
    # ModuleNotFoundError instead of the intended ValueError.
    with pytest.raises(ValueError, match="unsupported variant"):
        convert(tmp_path / "model.onnx", tmp_path / "out.tflite", variant="int8")


def test_sample_batch_is_nhwc_float32_in_0_1():
    batch = _sample_batch(size=8, count=3)
    assert batch.shape == (3, 8, 8, 3)
    assert batch.dtype == np.float32
    assert batch.min() >= 0.0
    assert batch.max() <= 1.0


def test_sample_batch_is_deterministic():
    first = _sample_batch(size=8, count=2)
    second = _sample_batch(size=8, count=2)
    np.testing.assert_array_equal(first, second)


def test_converter_versions_fall_back_to_the_pinned_values_when_not_installed():
    # This test file runs with the base dependencies only: onnx2tf/tensorflow
    # aren't installed, so these must fall back rather than raising.
    assert onnx2tf_version() == "1.28.8"
    assert tensorflow_version() == "2.19.1"
