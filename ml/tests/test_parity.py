"""parity.py's environment-independent bits. The actual TFLite-vs-ONNX comparison
needs onnxruntime and ai-edge-litert (the `convert` extra) and real model files; it's
exercised by the acceptance run (task brief ruling 2), not by this test file.
"""

import numpy as np
import pytest

from fasol_ml.parity import compare_probabilities


def test_compare_probabilities_reports_agreement_and_max_difference():
    labels = ["a", "b", "c"]
    onnx = {"one.jpg": np.array([0.7, 0.2, 0.1]), "two.jpg": np.array([0.1, 0.8, 0.1])}
    tflite = {"one.jpg": np.array([0.69, 0.21, 0.10]), "two.jpg": np.array([0.05, 0.15, 0.80])}

    report = compare_probabilities(onnx, tflite, labels=labels)

    assert report["agree"] == "1/2"
    assert report["rows"]["one.jpg"]["agree"] is True
    assert report["rows"]["one.jpg"]["onnx_top"] == "a"
    assert report["rows"]["two.jpg"]["agree"] is False
    assert report["rows"]["two.jpg"]["onnx_top"] == "b"
    assert report["rows"]["two.jpg"]["tflite_top"] == "c"
    assert report["max_dp"] == pytest.approx(0.7)


def test_compare_probabilities_all_agree_gives_zero_max_difference():
    labels = ["a", "b"]
    probs = {"only.jpg": np.array([0.9, 0.1])}

    report = compare_probabilities(probs, probs, labels=labels)

    assert report["agree"] == "1/1"
    assert report["max_dp"] == 0.0
