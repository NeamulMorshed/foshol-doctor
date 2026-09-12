"""Writes the app's model-pack JSON files and checks a built model.tflite against
model.lock (amendment-05 §6 M5-M7).
"""

from __future__ import annotations

import hashlib
import json
from dataclasses import dataclass
from pathlib import Path
from typing import Any

ARCHITECTURE = "mobilenetv3_large (timm)"
SOURCE = "ML team Stage 1, 2026-09-12"
# From the brief, on public data only (amendment-05 §1).
METRICS: dict[str, Any] = {"macro_f1": 0.9916, "ece": 0.0433, "split": "public held-out"}

# Provisional (amendment-05 M7): temperature 1.0, the brief's 0.60 floor, bands
# unchanged, no per-class floors. Ratification stays with the ML lead and agronomist.
CALIBRATION: dict[str, Any] = {
    "temperature": 1.0,
    "default_floor": 0.6,
    "bands": {"very_sure": 0.85, "fairly_sure": 0.65},
    "class_floors": {},
    "out_of_scope_id": "not_rice_leaf",
}


def _write_json(path: Path, doc: Any) -> None:
    path.write_text(json.dumps(doc, indent=2) + "\n", encoding="utf-8")


def write_labels(labels: list[str], dest: Path) -> Path:
    """labels.json: classes.json's order, verbatim (amendment-05 F2 -- never the
    brief's prose order)."""
    path = dest / "labels.json"
    _write_json(path, labels)
    return path


def write_calibration(dest: Path) -> Path:
    path = dest / "calibration.json"
    _write_json(path, CALIBRATION)
    return path


def eval_report(model_version: str, *, gated: bool = False) -> dict[str, Any]:
    return {
        "model_version": model_version,
        "gated": gated,
        "architecture": ARCHITECTURE,
        "source": SOURCE,
        "metrics": METRICS,
    }


def write_eval_report(model_version: str, dest: Path) -> Path:
    path = dest / "eval_report.json"
    _write_json(path, eval_report(model_version))
    return path


def write_pack(labels: list[str], model_version: str, dest: Path) -> None:
    """The three JSON files that don't depend on the built model's bytes."""
    dest.mkdir(parents=True, exist_ok=True)
    write_labels(labels, dest)
    write_calibration(dest)
    write_eval_report(model_version, dest)


@dataclass(frozen=True)
class ModelLock:
    file: str
    sha256: str
    size: int
    variant: str
    input: list[int]
    output: list[int]
    source_zip_sha256: str
    onnx_sha256: str
    converter: dict[str, str]

    def to_json(self) -> dict[str, Any]:
        return {
            "file": self.file,
            "sha256": self.sha256,
            "size": self.size,
            "variant": self.variant,
            "input": self.input,
            "output": self.output,
            "source_zip_sha256": self.source_zip_sha256,
            "onnx_sha256": self.onnx_sha256,
            "converter": self.converter,
        }

    @classmethod
    def from_json(cls, doc: dict[str, Any]) -> ModelLock:
        return cls(
            file=doc["file"],
            sha256=doc["sha256"],
            size=doc["size"],
            variant=doc["variant"],
            input=list(doc["input"]),
            output=list(doc["output"]),
            source_zip_sha256=doc["source_zip_sha256"],
            onnx_sha256=doc["onnx_sha256"],
            converter=dict(doc["converter"]),
        )


class LockMismatch(RuntimeError):
    """The built model.tflite doesn't match the committed model.lock."""


def sha256_file(path: Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()


def build_lock(
    model_path: Path,
    *,
    variant: str,
    input: list[int],
    output: list[int],
    source_zip_sha256: str,
    onnx_sha256: str,
    converter: dict[str, str],
    file_name: str | None = None,
) -> ModelLock:
    """Hashes `model_path` as it is on disk right now. `file_name` overrides the
    recorded file name -- for building the lock from a working file (e.g.
    `model_float16.tflite`) before it's copied into the pack as `model.tflite`.
    """
    data = model_path.read_bytes()
    return ModelLock(
        file=file_name or model_path.name,
        sha256=hashlib.sha256(data).hexdigest(),
        size=len(data),
        variant=variant,
        input=list(input),
        output=list(output),
        source_zip_sha256=source_zip_sha256,
        onnx_sha256=onnx_sha256,
        converter=dict(converter),
    )


def write_lock(lock: ModelLock, dest: Path) -> Path:
    path = dest / "model.lock"
    _write_json(path, lock.to_json())
    return path


def load_lock(path: Path) -> ModelLock:
    return ModelLock.from_json(json.loads(path.read_text(encoding="utf-8")))


def verify_lock(model_path: Path, lock: ModelLock) -> None:
    """Raises LockMismatch if `model_path`'s sha256 or size differ from `lock`."""
    data = model_path.read_bytes()
    actual_sha256 = hashlib.sha256(data).hexdigest()
    actual_size = len(data)
    if actual_sha256 != lock.sha256 or actual_size != lock.size:
        raise LockMismatch(
            f"{model_path.name}: sha256 {actual_sha256} (expected {lock.sha256}), "
            f"size {actual_size} (expected {lock.size})"
        )
