"""The pack's JSON files (amendment-05 §6 M5-M7) and model.lock's verification."""

import json

import pytest

from fasol_ml.pack import (
    LockMismatch,
    build_lock,
    load_lock,
    verify_lock,
    write_calibration,
    write_eval_report,
    write_labels,
    write_lock,
    write_pack,
)

# classes.json's order, verbatim (amendment-05 F2: the brief's prose lists a
# different order; the delivered file is the truth).
CLASSES = [
    "bacterial_leaf_blight",
    "brown_spot",
    "leaf_blast",
    "tungro",
    "healthy",
    "not_rice_leaf",
]

CONVERTER = {"onnx2tf": "1.28.8", "tensorflow": "2.19.1"}


def test_labels_json_is_classes_json_order_verbatim(tmp_path):
    write_labels(CLASSES, tmp_path)

    labels = json.loads((tmp_path / "labels.json").read_text())
    assert labels == CLASSES
    assert labels[3] == "tungro"
    assert labels[5] == "not_rice_leaf"


def test_calibration_json_has_the_fields_calibration_fromjson_reads(tmp_path):
    write_calibration(tmp_path)

    doc = json.loads((tmp_path / "calibration.json").read_text())
    assert doc["temperature"] == 1.0
    assert doc["default_floor"] == 0.6
    assert doc["bands"] == {"very_sure": 0.85, "fairly_sure": 0.65}
    assert doc["class_floors"] == {}
    assert doc["out_of_scope_id"] == "not_rice_leaf"


def test_eval_report_is_ungated(tmp_path):
    write_eval_report("rice-v0.1.0", tmp_path)

    doc = json.loads((tmp_path / "eval_report.json").read_text())
    assert doc["gated"] is False
    assert doc["model_version"] == "rice-v0.1.0"
    assert doc["metrics"]["macro_f1"] == pytest.approx(0.9916)


def test_write_pack_writes_all_three_json_files(tmp_path):
    write_pack(CLASSES, "rice-v0.1.0", tmp_path)

    assert {p.name for p in tmp_path.iterdir()} == {
        "labels.json",
        "calibration.json",
        "eval_report.json",
    }


def test_build_lock_can_record_a_canonical_file_name(tmp_path):
    # install builds the tflite file under a working name (e.g. model_float16.tflite)
    # and verifies it before ever copying it into the pack as model.tflite -- the
    # lock's "file" field must say "model.tflite" regardless of that working name.
    model_path = tmp_path / "model_float16.tflite"
    model_path.write_bytes(b"a" * 100)

    lock = build_lock(
        model_path,
        variant="float16",
        input=[1, 224, 224, 3],
        output=[1, 6],
        source_zip_sha256="s" * 64,
        onnx_sha256="o" * 64,
        converter=CONVERTER,
        file_name="model.tflite",
    )

    assert lock.file == "model.tflite"


def test_verify_lock_raises_on_a_different_sha256(tmp_path):
    model_path = tmp_path / "model.tflite"
    model_path.write_bytes(b"a" * 100)
    lock = build_lock(
        model_path,
        variant="float16",
        input=[1, 224, 224, 3],
        output=[1, 6],
        source_zip_sha256="s" * 64,
        onnx_sha256="o" * 64,
        converter=CONVERTER,
    )

    verify_lock(model_path, lock)  # matches itself: no raise

    model_path.write_bytes(b"b" * 100)  # same size, different content -> different sha256
    with pytest.raises(LockMismatch):
        verify_lock(model_path, lock)


def test_verify_lock_raises_on_a_different_size(tmp_path):
    model_path = tmp_path / "model.tflite"
    model_path.write_bytes(b"a" * 100)
    lock = build_lock(
        model_path,
        variant="float16",
        input=[1, 224, 224, 3],
        output=[1, 6],
        source_zip_sha256="s" * 64,
        onnx_sha256="o" * 64,
        converter=CONVERTER,
    )

    model_path.write_bytes(b"a" * 50)
    with pytest.raises(LockMismatch):
        verify_lock(model_path, lock)


def test_lock_round_trips_through_json(tmp_path):
    model_path = tmp_path / "model.tflite"
    model_path.write_bytes(b"a" * 100)
    lock = build_lock(
        model_path,
        variant="float16",
        input=[1, 224, 224, 3],
        output=[1, 6],
        source_zip_sha256="s" * 64,
        onnx_sha256="o" * 64,
        converter=CONVERTER,
    )

    write_lock(lock, tmp_path)

    assert load_lock(tmp_path / "model.lock") == lock
    on_disk = json.loads((tmp_path / "model.lock").read_text())
    assert on_disk["file"] == "model.tflite"
    assert on_disk["size"] == 100
