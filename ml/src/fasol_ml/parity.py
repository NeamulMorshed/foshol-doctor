"""TFLite vs ONNX parity: the §3 table (amendment-05) for any folder of photos.

Running both models needs onnxruntime and ai-edge-litert (the `convert` extra);
`compare_probabilities` itself is pure and needs neither, so it's tested with the
base dependencies only.
"""

from __future__ import annotations

from pathlib import Path
from typing import Any

import numpy as np
from PIL import Image

from fasol_ml.reference import preprocess, softmax


def compare_probabilities(
    onnx_probs: dict[str, np.ndarray],
    tflite_probs: dict[str, np.ndarray],
    *,
    labels: list[str],
) -> dict[str, Any]:
    """Top-1 agreement and the max absolute probability difference, per photo and
    overall, between two probability vectors keyed by photo name.
    """
    names = sorted(onnx_probs)
    agree = 0
    max_dp = 0.0
    rows: dict[str, Any] = {}
    for name in names:
        onnx_p = np.asarray(onnx_probs[name])
        tflite_p = np.asarray(tflite_probs[name])
        onnx_top = labels[int(onnx_p.argmax())]
        tflite_top = labels[int(tflite_p.argmax())]
        ok = onnx_top == tflite_top
        agree += int(ok)
        dp = float(np.abs(onnx_p - tflite_p).max())
        max_dp = max(max_dp, dp)
        rows[name] = {
            "onnx_top": onnx_top,
            "tflite_top": tflite_top,
            "agree": ok,
            "max_dp": round(dp, 4),
        }
    return {"agree": f"{agree}/{len(names)}", "max_dp": round(max_dp, 4), "rows": rows}


def _onnx_probabilities(onnx_path: Path, photos: list[Path]) -> dict[str, np.ndarray]:
    import onnxruntime as ort  # convert extra only

    session = ort.InferenceSession(str(onnx_path), providers=["CPUExecutionProvider"])
    input_name = session.get_inputs()[0].name
    output_name = session.get_outputs()[0].name
    out: dict[str, np.ndarray] = {}
    for photo in photos:
        nhwc = preprocess(Image.open(photo))
        nchw = nhwc.transpose(0, 3, 1, 2)  # the ONNX model's input is NCHW
        logits = session.run([output_name], {input_name: nchw})[0][0]
        out[photo.name] = softmax(logits)
    return out


def _tflite_probabilities(tflite_path: Path, photos: list[Path]) -> dict[str, np.ndarray]:
    from ai_edge_litert.interpreter import Interpreter  # convert extra only

    interpreter = Interpreter(model_path=str(tflite_path))
    interpreter.allocate_tensors()
    input_details = interpreter.get_input_details()[0]
    output_details = interpreter.get_output_details()[0]
    out: dict[str, np.ndarray] = {}
    for photo in photos:
        nhwc = preprocess(Image.open(photo)).astype(np.float32)
        interpreter.set_tensor(input_details["index"], nhwc)
        interpreter.invoke()
        logits = interpreter.get_tensor(output_details["index"])[0].astype(np.float32)
        out[photo.name] = softmax(logits)
    return out


def parity_report(
    assets_dir: Path,
    photos_dir: Path,
    *,
    onnx_path: Path,
    labels: list[str],
) -> dict[str, Any]:
    """The §3 table: TFLite (`assets_dir/model.tflite`) vs ONNX (`onnx_path`),
    same preprocessing, over every photo in `photos_dir`.
    """
    photos = sorted(
        p for p in photos_dir.iterdir() if p.suffix.lower() in (".jpg", ".jpeg", ".png")
    )
    onnx_probs = _onnx_probabilities(onnx_path, photos)
    tflite_probs = _tflite_probabilities(assets_dir / "model.tflite", photos)
    return compare_probabilities(onnx_probs, tflite_probs, labels=labels)
