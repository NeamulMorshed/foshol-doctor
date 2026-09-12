"""The CLI's base-dependency subcommands (recover, pack) end to end, and its
argument handling. `convert`, `install`, `reference` and `parity` need the
`convert` extra for real work and are exercised by the acceptance run instead
(task brief Step 5).
"""

import hashlib
import json
import zipfile
from pathlib import Path

from fasol_ml.cli import main


def _make_zip(path: Path, entries: list[tuple[str, bytes]]) -> None:
    with zipfile.ZipFile(path, "w", zipfile.ZIP_STORED) as zf:
        for name, data in entries:
            zf.writestr(name, data)


def test_recover_subcommand_writes_complete_entries_and_reports_the_rest(tmp_path, capsys):
    zip_path = tmp_path / "stage1.zip"
    _make_zip(zip_path, [("classes.json", b'["a", "b"]'), ("big.bin", b"y" * 5000)])
    zip_path.write_bytes(zip_path.read_bytes()[:-200])
    dest = tmp_path / "recovered"

    rc = main(["recover", str(zip_path), "--dest", str(dest)])

    assert rc == 0
    assert (dest / "classes.json").read_bytes() == b'["a", "b"]'
    assert not (dest / "big.bin").exists()
    out = capsys.readouterr().out
    assert "classes.json" in out
    assert "truncated" in out


def test_pack_subcommand_writes_the_json_files_and_lock(tmp_path):
    recovered = tmp_path / "recovered"
    recovered.mkdir()
    classes = [
        "bacterial_leaf_blight",
        "brown_spot",
        "leaf_blast",
        "tungro",
        "healthy",
        "not_rice_leaf",
    ]
    (recovered / "classes.json").write_text(json.dumps(classes))
    model_path = tmp_path / "model.tflite"
    model_path.write_bytes(b"x" * 4096)
    dest = tmp_path / "assets"

    rc = main(
        [
            "pack",
            "--recovered",
            str(recovered),
            "--version",
            "rice-v0.1.0",
            "--model",
            str(model_path),
            "--dest",
            str(dest),
            "--source-zip-sha256",
            "s" * 64,
        ]
    )

    assert rc == 0
    assert json.loads((dest / "labels.json").read_text()) == classes
    lock = json.loads((dest / "model.lock").read_text())
    assert lock["size"] == 4096
    assert lock["variant"] == "float16"
    assert lock["source_zip_sha256"] == "s" * 64
    assert (dest / "model.tflite").read_bytes() == b"x" * 4096


def test_pack_subcommand_reads_source_zip_sha256_from_the_recover_manifest(tmp_path):
    recovered = tmp_path / "recovered"
    recovered.mkdir()
    classes = [
        "bacterial_leaf_blight",
        "brown_spot",
        "leaf_blast",
        "tungro",
        "healthy",
        "not_rice_leaf",
    ]
    (recovered / "classes.json").write_text(json.dumps(classes))
    (recovered / "source.json").write_text(json.dumps({"source_zip_sha256": "z" * 64}))
    model_path = tmp_path / "model.tflite"
    model_path.write_bytes(b"x" * 10)
    dest = tmp_path / "assets"

    rc = main(
        [
            "pack",
            "--recovered",
            str(recovered),
            "--version",
            "rice-v0.1.0",
            "--model",
            str(model_path),
            "--dest",
            str(dest),
        ]
    )

    assert rc == 0
    lock = json.loads((dest / "model.lock").read_text())
    assert lock["source_zip_sha256"] == "z" * 64


def test_pack_subcommand_fails_clearly_without_a_zip_hash(tmp_path, capsys):
    recovered = tmp_path / "recovered"
    recovered.mkdir()
    (recovered / "classes.json").write_text(json.dumps(["a", "b"]))
    model_path = tmp_path / "model.tflite"
    model_path.write_bytes(b"x" * 10)

    rc = main(
        [
            "pack",
            "--recovered",
            str(recovered),
            "--version",
            "rice-v0.1.0",
            "--model",
            str(model_path),
            "--dest",
            str(tmp_path / "assets"),
        ]
    )

    assert rc != 0
    assert "source-zip-sha256" in capsys.readouterr().err


def test_install_records_the_onnx_hash_from_before_conversion_mutates_it(tmp_path, monkeypatch):
    # Regression: onnx2tf can rewrite its input file in place as a side effect (a
    # shape-estimation cleanup step it sometimes runs). model.lock's onnx_sha256
    # must be the delivered model's own hash, not whatever the file looks like
    # after convert() has run.
    classes = ["a", "b"]
    onnx_bytes = b"pristine-onnx-bytes"
    zip_path = tmp_path / "stage1.zip"
    _make_zip(
        zip_path,
        [("classes.json", json.dumps(classes).encode()), ("fasol_doctor.onnx", onnx_bytes)],
    )

    def fake_convert(onnx_path, dest, *, variant):
        onnx_path.write_bytes(b"mutated-in-place-by-onnx2tf")  # the side effect
        dest.parent.mkdir(parents=True, exist_ok=True)
        dest.write_bytes(b"fake-tflite-bytes")
        return dest

    monkeypatch.setattr("fasol_ml.convert.convert", fake_convert)
    monkeypatch.setattr("fasol_ml.convert.onnx2tf_version", lambda: "1.28.8")
    monkeypatch.setattr("fasol_ml.convert.tensorflow_version", lambda: "2.19.1")

    dest = tmp_path / "assets"
    rc = main(
        [
            "install",
            str(zip_path),
            "--dest",
            str(dest),
            "--work-dir",
            str(tmp_path / "work"),
            "--write-lock",
        ]
    )

    assert rc == 0
    lock = json.loads((dest / "model.lock").read_text())
    assert lock["onnx_sha256"] == hashlib.sha256(onnx_bytes).hexdigest()


def test_unknown_command_is_a_usage_error(capsys):
    try:
        main(["bogus"])
    except SystemExit as exc:
        assert exc.code != 0
    else:
        raise AssertionError("expected SystemExit for an unknown subcommand")
